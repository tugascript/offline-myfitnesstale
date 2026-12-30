// Copyright (C) 2026 Afonso Barracha
//
// This file is part of My Fitness Tale.
//
// My Fitness Tale is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// My Fitness Tale is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with My Fitness Tale.  If not, see <https://www.gnu.org/licenses/>.

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_config_store.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/scheduled_backup_coordinator.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/reminders_config_dto.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_crypto.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_scheduler_service.dart';
import 'package:myfitnesstale/src/data/services/backup/icloud_backup_destination.dart';
import 'package:myfitnesstale/src/data/services/backup/local_folder_backup_destination.dart';
import 'package:myfitnesstale/src/data/services/diagnostics/local_crash_log_service.dart';
import 'package:myfitnesstale/src/data/services/network/network_connectivity_service.dart';
import 'package:myfitnesstale/src/data/services/notifications/local_notifications_service.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/time_of_day_value.dart';
import 'package:myfitnesstale/src/data/utils/weekday_time_of_day_value.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/log_formatting.dart';
import 'package:myfitnesstale/src/utils/result.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../support/backup_test_fakes.dart';
import '../../support/test_database.dart';

final class _FakeNotificationsClient implements LocalNotificationsClient {
  int failScheduleCount = 0;
  int failCancelCount = 0;
  final List<PendingNotificationRequest> pending = [];

  @override
  Future<void> initialize(InitializationSettings settings) async {}

  @override
  Future<void> zonedSchedule({
    required int id,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? title,
    String? body,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    if (failScheduleCount > 0) {
      failScheduleCount--;
      throw StateError('schedule failed for $id');
    }
  }

  @override
  Future<void> cancel({required int id}) async {
    if (failCancelCount > 0) {
      failCancelCount--;
      throw StateError('cancel failed for $id');
    }
  }

  @override
  Future<List<PendingNotificationRequest>>
  pendingNotificationRequests() async => pending;
}

final class _ThrowingLocalFolderClient implements LocalFolderBackupClient {
  @override
  Future<void> deleteFiles({
    required String folderRef,
    required List<String> fileRefs,
  }) async {
    throw PlatformException(code: 'DELETE_ERR', message: 'delete failed');
  }

  @override
  Future<bool> isFolderAccessible({required String folderRef}) async {
    throw PlatformException(code: 'ACCESS_ERR', message: 'access failed');
  }

  @override
  Future<List<Map<String, dynamic>>> listFiles({
    required String folderRef,
  }) async => const [];

  @override
  Future<Map<String, dynamic>?> pickFolder() async => null;

  @override
  Future<void> releaseFolder({required String folderRef}) async {
    throw PlatformException(code: 'RELEASE_ERR', message: 'release failed');
  }

  @override
  Future<Map<String, dynamic>> writeFile({
    required String folderRef,
    required String sourcePath,
    required String fileName,
  }) async => const {};
}

final class _ThrowingICloudClient implements ICloudBackupClient {
  @override
  Future<void> deleteFiles({required List<String> remoteIds}) async {}

  @override
  Future<void> downloadFile({
    required String remoteId,
    required String destinationPath,
  }) async {}

  @override
  Future<bool> isAvailable() async {
    throw PlatformException(code: 'ICLOUD_ERR', message: 'unavailable');
  }

  @override
  Future<List<Map<String, dynamic>>> listFiles({
    bool includeCloudDiscovery = true,
  }) async => const [];

  @override
  Future<Map<String, dynamic>> uploadFile({
    required String sourcePath,
    required String fileName,
  }) async => const {};
}

void main() {
  late Level previousRootLevel;
  late List<LogRecord> records;
  late StreamSubscription<LogRecord> subscription;

  setUp(() {
    previousRootLevel = Logger.root.level;
    Logger.root.level = Level.ALL;
    records = <LogRecord>[];
    subscription = Logger.root.onRecord.listen(records.add);
  });

  tearDown(() async {
    await subscription.cancel();
    Logger.root.level = previousRootLevel;
  });

  group('LocalNotificationsService logging', () {
    test(
      'syncReminders logs summary and logs every failing reminder',
      () async {
        final client = _FakeNotificationsClient();
        final service = LocalNotificationsService(
          client: client,
          timezoneNameResolver: () async => 'UTC',
          nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 30, 8, 0),
        );
        const config = RemindersConfigDto(
          id: 1,
          workoutsOn: true,
          workoutsReminderTime: TimeOfDayValue(hour: 9, minute: 0),
          weightRecordsOn: false,
          weightRecordsReminderTime: WeekdayTimeOfDayValue(
            dayOfWeek: DayOfWeek.monday,
            timeOfDay: TimeOfDayValue(hour: 10, minute: 0),
          ),
          macroTrackingOn: true,
          macroTrackingReminderTime: TimeOfDayValue(hour: 18, minute: 0),
        );

        await service.syncReminders(config, preserveUnchanged: false);
        expect(
          records.any(
            (r) =>
                r.loggerName == 'LocalNotificationsService' &&
                r.level == Level.INFO &&
                r.message == 'Synced local reminders: timezone=UTC scheduled=2 preserved=0 cancelled=1',
          ),
          isTrue,
        );

        records.clear();
        client.failScheduleCount = 2;
        await expectLater(
          service.syncReminders(config, preserveUnchanged: false),
          throwsA(isA<StateError>()),
        );
        final warnings = records
            .where(
              (r) =>
                  r.loggerName == 'LocalNotificationsService' &&
                  r.level == Level.WARNING &&
                  r.message.startsWith('Failed to sync reminder id='),
            )
            .toList();
        expect(warnings, hasLength(2));
        expect(
          warnings.every((r) => r.error != null && r.stackTrace != null),
          isTrue,
        );

        records.clear();
        client.failCancelCount = 3;
        await expectLater(
          service.cancelAllReminders(),
          throwsA(isA<StateError>()),
        );
        final cancelWarnings = records
            .where(
              (r) =>
                  r.loggerName == 'LocalNotificationsService' &&
                  r.level == Level.WARNING &&
                  r.message.startsWith('Failed to cancel reminder id='),
            )
            .toList();
        expect(cancelWarnings, hasLength(3));
      },
    );
  });

  group('Backup destination and scheduler logging', () {
    test('LocalFolderBackupDestination and ICloudBackupDestination log warnings without leaking secrets', () async {
      const secretBookmark = 'SECRET_BOOKMARK_VALUE_XYZ';
      final secureStorage = InMemoryFlutterSecureStorage();
      await secureStorage.write(
        key: SecureStorageService.localBackupFolderBookmarkKey,
        value: secretBookmark,
      );

      final localDest = LocalFolderBackupDestination(
        client: _ThrowingLocalFolderClient(),
        secureStorageService: SecureStorageService(storage: secureStorage),
        isIos: true,
      );
      final androidLocalDest = LocalFolderBackupDestination(
        client: _ThrowingLocalFolderClient(),
        secureStorageService: SecureStorageService(storage: secureStorage),
        isIos: false,
      );

      expect(
        await localDest.isAvailable(destinationUri: 'ios_bookmark'),
        isFalse,
      );
      await localDest.deleteBackups(
        remoteFileIds: const ['file-1', 'file-2'],
        destinationUri: 'ios_bookmark',
      );
      await androidLocalDest.disconnect(
        destinationUri: 'content://secret-tree-uri',
      );

      final iCloudDest = ICloudBackupDestination(
        client: _ThrowingICloudClient(),
      );
      expect(await iCloudDest.isAvailable(), isFalse);

      final warnings = records
          .where((r) => r.level == Level.WARNING)
          .map((r) => r.message)
          .toList();
      expect(
        warnings,
        contains('Failed to check local backup folder accessibility'),
      );
      expect(warnings, contains('Failed to delete 2 old local backup(s)'));
      expect(warnings, contains('Failed to release local backup folder grant'));
      expect(warnings, contains('Failed to check iCloud backup availability'));
      for (final record in records) {
        final formatted = formatLogRecord(record);
        expect(formatted, isNot(contains(secretBookmark)));
        expect(formatted, isNot(contains('content://secret-tree-uri')));
      }
    });

    test('BackupSchedulerService logs sync success and failure', () async {
      final client = FakeBackupSchedulerClient();
      final service = BackupSchedulerService(client: client);
      final config = BackupConfig.create(
        provider: BackupProvider.localFile,
        schedule: BackupSchedule.daily,
        backupsOn: true,
        encrypted: false,
      );

      await service.syncSchedule(config);
      expect(
        records.any(
          (r) =>
              r.loggerName == 'BackupSchedulerService' &&
              r.level == Level.INFO &&
              r.message == 'Synced backup schedule: provider=local_file intervalHours=24 requiresNetwork=false requiresUnmetered=false',
        ),
        isTrue,
      );

      records.clear();
      client.throwOnSync = true;
      await expectLater(
        service.syncSchedule(config),
        throwsA(isA<PlatformException>()),
      );
      expect(
        records.any(
          (r) =>
              r.loggerName == 'BackupSchedulerService' &&
              r.level == Level.WARNING &&
              r.message ==
                  'Failed to sync backup schedule: provider=local_file',
        ),
        isTrue,
      );
    });
  });

  group('ScheduledBackupCoordinator logging', () {
    final testDb = TestDatabase();
    late Directory tempDir;

    setUp(() async {
      await testDb.initialize();
      tempDir = await Directory.systemTemp.createTemp('mft_backup_log_test_');
    });

    tearDown(() async {
      await testDb.destroy();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('logs entryPoint, skip outcome, completion summary, and never leaks passkey', () async {
      const secretPasskey = 'SuperSecretPasskey123!';
      final helper = DatabaseHelper();
      final secureStorage = InMemoryFlutterSecureStorage();
      await secureStorage.write(
        key: SecureStorageService.scheduledBackupPasskeyKey,
        value: secretPasskey,
      );
      final storageService = LocalFileStorageService(
        directoryProvider: () async => tempDir,
      );
      const fastCrypto = BackupCrypto(
        params: BackupCryptoParams(
          formatVersion: 1,
          memLimitBytes: 1024 * 1024,
          opsLimit: 1,
          saltBytes: 16,
          nonceBytes: 24,
          keyBytes: 32,
          authTagBytes: 16,
        ),
      );
      final backupPasskeysDao = Dao<BackupPasskeys>(
        databaseHelper: helper,
        tableName: BackupPasskeys.table,
        fromMap: BackupPasskeys.fromMap,
      );
      final backupConfigDao = Dao<BackupConfig>(
        databaseHelper: helper,
        tableName: BackupConfig.table,
        fromMap: BackupConfig.fromMap,
      );
      final backupDao = Dao<Backup>(
        databaseHelper: helper,
        tableName: Backup.table,
        fromMap: Backup.fromMap,
      );
      final profileDao = Dao<Profile>(
        databaseHelper: helper,
        tableName: Profile.table,
        fromMap: Profile.fromMap,
      );
      final secureStorageService = SecureStorageService(storage: secureStorage);
      final schedulerService = BackupSchedulerService(
        client: FakeBackupSchedulerClient(),
      );
      final fakeDest = FakeBackupDestination(BackupProvider.localFile);
      final configStore = BackupConfigStore(
        backupCrypto: fastCrypto,
        backupPasskeysDao: backupPasskeysDao,
        backupConfigDao: backupConfigDao,
        backupDao: backupDao,
        secureStorageService: secureStorageService,
        schedulerService: schedulerService,
        requireDestination: (_) => fakeDest,
        nowProvider: () => DateTime.utc(2026, 12, 30, 12, 0),
        isIos: false,
        validateNewPasskey: (_, {required label}) => ok(null),
      );
      final coordinator = ScheduledBackupCoordinator(
        fileStorageService: storageService,
        backupCrypto: fastCrypto,
        backupPasskeysDao: backupPasskeysDao,
        backupDao: backupDao,
        profileDao: profileDao,
        secureStorageService: secureStorageService,
        schedulerService: schedulerService,
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.localFile: fakeDest},
        configStore: configStore,
        nowProvider: () => DateTime.utc(2026, 12, 30, 12, 0),
        isIos: false,
        captureRawExportSnapshot: ({required failureDescription}) async => ok(
          BackupRawSnapshot(
            latestMigration: Migration.create(
              version: 1,
              name: 'initial_schema',
              status: MigrationStatus.applied,
              direction: MigrationDirection.up,
              appliedAt: 1764840000,
            ),
            tables: const [],
          ),
        ),
        selectLatestAppliedMigration:
            ({required missingDescription, trx}) async => err(
              const ServiceError(
                type: OperationErrorTypes.operationFailure,
                description: 'unused',
              ),
            ),
      );

      final skipped = await coordinator.executeScheduledBackup(
        isBackground: true,
        forceImmediate: false,
        nativeLockAlreadyHeld: false,
      );
      expect(skipped.isOk(), isTrue);
      expect(
        records.any(
          (r) =>
              r.loggerName == 'Scheduled Backup Coordinator' &&
              r.message == 'Scheduled backup started: entryPoint=background',
        ),
        isTrue,
      );
      expect(
        records.any(
          (r) => r.loggerName == 'Scheduled Backup Coordinator' && r.message == 'Scheduled backup skipped: entryPoint=background outcome=disabled',
        ),
        isTrue,
      );

      // Seed profile and enabled encrypted config to test completion log.
      await profileDao.insert(
        Profile.create(
          name: 'Test User',
          height: 180,
          gender: Gender.other,
          birthdate: DateTime.utc(1995, 1, 1),
        ),
      );
      await backupConfigDao.insert(
        BackupConfig.create(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: true,
        ),
      );

      records.clear();
      final completed = await coordinator.executeScheduledBackup(
        isBackground: false,
        forceImmediate: true,
        nativeLockAlreadyHeld: false,
      );
      expect(completed.isOk(), isTrue);
      expect(
        records.any(
          (r) =>
              r.loggerName == 'Scheduled Backup Coordinator' &&
              r.message == 'Scheduled backup started: entryPoint=manual',
        ),
        isTrue,
      );
      expect(
        records.any(
          (r) =>
              r.loggerName == 'Scheduled Backup Coordinator' &&
              r.message.startsWith(
                'Scheduled backup completed: entryPoint=manual provider=local_file encrypted=true sizeBytes=',
              ),
        ),
        isTrue,
      );
      for (final record in records) {
        expect(formatLogRecord(record), isNot(contains(secretPasskey)));
      }
    });
  });

  group('LocalCrashLogService logging', () {
    test('listCrashLogs logs warning when directory lookup throws', () async {
      final service = LocalCrashLogService(
        directoryProvider: () async =>
            throw const FileSystemException('denied'),
      );

      expect(await service.listCrashLogs(), isEmpty);
      expect(
        records.any(
          (r) =>
              r.loggerName == 'LocalCrashLogService' &&
              r.level == Level.WARNING &&
              r.message == 'Failed to list local crash logs' &&
              r.error is FileSystemException &&
              r.stackTrace != null,
        ),
        isTrue,
      );
    });
  });
}
