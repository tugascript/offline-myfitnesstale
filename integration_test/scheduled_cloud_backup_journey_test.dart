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

import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_crypto.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_destination.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_scheduler_service.dart';
import 'package:myfitnesstale/src/data/services/network/network_connectivity_service.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/home/screens/home_screen.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/backup_passkey_modal.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/import_password_modal.dart';
import 'package:path/path.dart' as p;

import 'support/device_test_harness.dart';

final class _FakeWifiConnectivityClient implements NetworkConnectivityClient {
  const _FakeWifiConnectivityClient();

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => const [
    ConnectivityResult.wifi,
  ];
}

final class _StoredCloudFile {
  final RemoteBackupFileDto meta;
  final Uint8List bytes;

  const _StoredCloudFile({required this.meta, required this.bytes});
}

final class _InMemoryCloudBackupDestination implements BackupDestination {
  @override
  final BackupProvider provider;

  final Map<String, _StoredCloudFile> files = {};
  int uploadCount = 0;
  final List<String> deletedIds = [];

  _InMemoryCloudBackupDestination(this.provider);

  void seedManagedFile({
    required String id,
    required String fileName,
    required DateTime modifiedAt,
    Uint8List? bytes,
  }) {
    final payload = bytes ?? Uint8List.fromList([1, 2, 3, 4]);
    files[id] = _StoredCloudFile(
      meta: RemoteBackupFileDto(
        id: id,
        fileName: fileName,
        sizeBytes: payload.length,
        modifiedAt: modifiedAt,
        isEncrypted: fileName.endsWith('.emftbackup'),
      ),
      bytes: payload,
    );
  }

  @override
  Future<BackupDestinationSetupResult> connect() async =>
      BackupDestinationSetupResult(destinationLabel: provider.displayName);

  @override
  Future<void> disconnect({String? destinationUri}) async {}

  @override
  Future<bool> isAvailable({String? destinationUri}) async => true;

  @override
  Future<UploadedBackupFile> uploadBackup({
    required File stagedFile,
    required String fileName,
    required bool encrypted,
    required int schemaVersion,
    String? destinationUri,
  }) async {
    final bytes = await stagedFile.readAsBytes();
    final nextCount = uploadCount + 1;
    final id = 'cloud-file-$nextCount-$fileName';
    files[id] = _StoredCloudFile(
      meta: RemoteBackupFileDto(
        id: id,
        fileName: fileName,
        sizeBytes: bytes.length,
        modifiedAt: DateTime.now().toUtc(),
        isEncrypted: encrypted,
      ),
      bytes: bytes,
    );
    uploadCount = nextCount;
    return UploadedBackupFile(
      remoteFileId: id,
      fileName: fileName,
      sizeBytes: bytes.length,
      destinationLabel: provider.displayName,
    );
  }

  @override
  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
  }) async {
    final list = [for (final entry in files.values) entry.meta];
    list.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return list;
  }

  @override
  Future<void> downloadBackup({
    required RemoteBackupFileDto file,
    required File destinationFile,
    String? destinationUri,
    bool interactiveAuth = false,
  }) async {
    final stored = files[file.id];
    if (stored == null) {
      throw BackupDestinationException(
        BackupErrorCode.networkError,
        'Missing remote file: ${file.id}',
      );
    }
    await destinationFile.writeAsBytes(stored.bytes, flush: true);
  }

  @override
  Future<void> deleteBackups({
    required List<String> remoteFileIds,
    String? destinationUri,
  }) async {
    for (final id in remoteFileIds) {
      deletedIds.add(id);
      files.remove(id);
    }
  }

  @override
  void dispose() {}
}

SecureStorageService _createIsolatedSecureStorage() => SecureStorageService(
  storage: const FlutterSecureStorage(
    aOptions: AndroidOptions(
      preferencesKeyPrefix: 'integration_test_',
      resetOnError: false,
    ),
    iOptions: IOSOptions(accountName: 'myfitnesstale.integration_test'),
  ),
);

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 150));
  await tester.tap(finder);
  await tester.pump();
}

class _InMemoryBackupSchedulerClient implements BackupSchedulerClient {
  bool _locked = false;

  @override
  Future<void> syncSchedule({
    required bool enabled,
    required int intervalHours,
    required int earliestBeginSeconds,
    required bool requiresNetwork,
    required bool requiresUnmetered,
    int? lastCompletedAt,
  }) async {}

  @override
  Future<void> cancelSchedule() async {}

  @override
  Future<void> recordLastCompletedAt(int unixSeconds) async {}

  @override
  Future<bool> tryAcquireExecutionLock() async {
    if (_locked) return false;
    _locked = true;
    return true;
  }

  @override
  Future<void> releaseExecutionLock() async {
    _locked = false;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'scheduled cloud backup, pruning, native channels, and restore E2E journey',
    (tester) async {
      expect(Platform.isAndroid || Platform.isIOS, isTrue);

      final cloudProvider = Platform.isIOS
          ? BackupProvider.iCloud
          : BackupProvider.googleDrive;
      final helper = DatabaseHelper();
      final storage = LocalFileStorageService.create();
      final secureStorage = _createIsolatedSecureStorage();
      final scheduler = BackupSchedulerService.create();
      final inMemoryScheduler = BackupSchedulerService(
        client: _InMemoryBackupSchedulerClient(),
      );
      final connectivity = NetworkConnectivityService(
        client: const _FakeWifiConnectivityClient(),
      );
      final destination = _InMemoryCloudBackupDestination(cloudProvider);

      File? siblingExportFile;
      final harness = DeviceTestHarness();
      addTearDown(() async {
        final existingSibling = siblingExportFile;
        if (existingSibling != null && await existingSibling.exists()) {
          await existingSibling.delete();
        }
        await secureStorage.deleteScheduledBackupPasskey();
        await secureStorage.deleteLocalFolderBookmark();
        await scheduler.cancelSchedule();
        await harness.dispose(tester);
      });

      // Phase A: Real native platform channels & security confinement
      final acquiredFirst = await scheduler.tryAcquireExecutionLock();
      expect(acquiredFirst, isTrue);
      try {
        final acquiredWhileHeld = await scheduler.tryAcquireExecutionLock();
        expect(acquiredWhileHeld, isFalse);
      } finally {
        await scheduler.releaseExecutionLock();
      }
      final reacquired = await scheduler.tryAcquireExecutionLock();
      expect(reacquired, isTrue);
      await scheduler.releaseExecutionLock();

      final acquiredForScheduleCheck = await scheduler
          .tryAcquireExecutionLock();
      expect(acquiredForScheduleCheck, isTrue);
      try {
        await scheduler.syncSchedule(
          BackupConfig.create(
            provider: cloudProvider,
            schedule: BackupSchedule.daily,
            backupsOn: true,
            encrypted: true,
          ),
          lastCompletedAt:
              DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000,
        );
        await scheduler.cancelSchedule();
      } finally {
        await scheduler.releaseExecutionLock();
      }

      final outsideFile = File(
        p.join(Directory.systemTemp.path, 'outside_exports_test.emftbackup'),
      );
      await outsideFile.writeAsBytes(const [1, 2, 3, 4], flush: true);
      try {
        if (Platform.isIOS) {
          const iCloudChannel = MethodChannel('myfitnesstale/icloud_backup');
          await expectLater(
            () => iCloudChannel.invokeMethod<dynamic>(
              'uploadFile',
              <String, dynamic>{
                'sourcePath': outsideFile.path,
                'fileName': 'my_fitness_tale_backup_20260101_000000.emftbackup',
              },
            ),
            throwsA(
              isA<PlatformException>().having(
                (e) => e.code,
                'code',
                'INVALID_ARGS',
              ),
            ),
          );
        } else {
          const localChannel = MethodChannel(
            'myfitnesstale/local_folder_backup',
          );
          await expectLater(
            () => localChannel.invokeMethod<dynamic>(
              'writeFile',
              <String, dynamic>{
                'treeUri': 'content://invalid',
                'sourcePath': outsideFile.path,
                'fileName': 'my_fitness_tale_backup_20260101_000000.emftbackup',
              },
            ),
            throwsA(
              isA<PlatformException>().having(
                (e) => e.code,
                'code',
                'INVALID_ARGS',
              ),
            ),
          );
        }
      } finally {
        if (await outsideFile.exists()) {
          await outsideFile.delete();
        }
      }

      // Phase B: Full UI scheduled encrypted backup, pruning, sibling isolation
      var currentUtc = DateTime.utc(2026, 6, 15, 10, 0, 0);
      final repo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: storage,
        backupCrypto: BackupCrypto.create(),
        secureStorageService: secureStorage,
        schedulerService: inMemoryScheduler,
        connectivityService: connectivity,
        destinations: {cloudProvider: destination},
        nowProvider: () => currentUtc,
        isIos: Platform.isIOS,
      );

      await harness.launchFresh(tester, backupRepository: repo);
      await harness.onboard(
        tester,
        name: 'Cloud E2E Athlete',
        preloadWorkouts: false,
      );

      final db = await helper.db;
      const nowUnix = 1781517600;
      final indexRows = await db.rawQuery("PRAGMA index_list('backups')");
      expect(
        indexRows.any(
          (row) => row['name'] == 'idx_backups_provider_status_finished_at',
        ),
        isTrue,
      );

      final goalId = await db.insert(
        WeightGoal.table,
        const WeightGoal(
          targetWeight: 76000,
          startDate: nowUnix,
          status: ProgressStatus.inProgress,
          phase: WeightGoalPhase.cut,
          createdAt: nowUnix,
          updatedAt: nowUnix,
        ).toMap(),
      );
      await db.insert(
        WeightRecord.table,
        WeightRecord(
          weight: 80500,
          recordDate: nowUnix,
          weightGoalId: goalId,
          createdAt: nowUnix,
          updatedAt: nowUnix,
        ).toMap(),
      );
      final exerciseId = await db.insert(
        Exercise.table,
        const Exercise(
          name: 'Cloud E2E Deadlift',
          description: 'Cloud round-trip test',
          type: ExerciseType.strength,
          isFavorite: true,
          difficulty: Difficulty.intermediate,
          createdBy: CreatedBy.user,
          createdAt: nowUnix,
          updatedAt: nowUnix,
        ).toMap(),
      );
      await db.insert(
        StrengthExercise.table,
        StrengthExercise.fromDetails(
          exerciseId: exerciseId,
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.pull,
            muscles: TargetMuscles(
              primary: {Muscle.hamstrings},
              secondary: {Muscle.lowerBack},
            ),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ).toMap(),
      );
      await db.insert(
        Food.table,
        const Food(
          name: 'Cloud E2E Oats',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 389,
          proteinBase: 17000,
          carbsBase: 66000,
          fatBase: 7000,
          micros: Micronutrients(ironMg: 5),
          createdBy: CreatedBy.user,
          createdAt: nowUnix,
          updatedAt: nowUnix,
        ).toMap(),
      );

      // Seed 7 pre-existing backups so uploading the 8th triggers pruning.
      for (var i = 1; i <= 7; i++) {
        final name = 'my_fitness_tale_backup_20250101_00000$i.emftbackup';
        destination.seedManagedFile(
          id: 'seed-$i',
          fileName: name,
          modifiedAt: DateTime.utc(2025, 1, 1, 0, 0, i),
        );
      }

      // Create sibling export file that must survive scheduled backup cleanup.
      final exportsDir = await storage.getExportsDirectory();
      siblingExportFile = File(
        p.join(exportsDir.path, 'manual_sibling_export.umftbackup'),
      );
      await siblingExportFile.writeAsBytes(const [9, 8, 7, 6], flush: true);

      await harness.selectBottomNavigation(tester, 'Profile');
      final backupSettingsFinder = find.byKey(
        const ValueKey('profile-backup-settings'),
      );
      await tester.scrollUntilVisible(
        backupSettingsFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );

      await _scrollAndTap(
        tester,
        find.byKey(const ValueKey('backup-backups-on')),
      );
      final nowButtonFinder = find.byKey(const ValueKey('backup-now-button'));
      await harness.pumpUntilFound(tester, nowButtonFinder);

      await _scrollAndTap(
        tester,
        find.byKey(const ValueKey('backup-encrypted')),
      );
      await harness.pumpUntilFound(tester, find.byType(BackupPasskeyModal));
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-input')),
        'cloud-e2e-passkey-1',
      );
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-confirm-input')),
        'cloud-e2e-passkey-1',
      );
      await tester.tap(find.text('SAVE'));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('backup-change-passkey')),
      );

      await _scrollAndTap(tester, nowButtonFinder);
      await harness.pumpUntilFound(
        tester,
        find.text('Backup completed'),
        timeout: const Duration(minutes: 1),
      );

      // Verify sibling export preservation, retention pruning, DB & Keychain state.
      expect(await siblingExportFile.exists(), isTrue);
      expect(destination.uploadCount, 1);
      expect(destination.files, hasLength(BackupRepository.maxRetainedBackups));
      expect(destination.files.containsKey('seed-1'), isFalse);

      final firstUploaded = destination.files.values.singleWhere(
        (f) => f.meta.id.startsWith('cloud-file-1-'),
      );
      expect(firstUploaded.bytes.sublist(0, 4), BackupBinaryCodec.magicBytes);
      expect(firstUploaded.bytes[4], BackupBinaryCodec.currentFormatVersion);
      expect(
        firstUploaded.bytes[5],
        BackupBinaryCodec.flagsEncryptedCompressed,
      );

      final backupRows = await db.query(Backup.table);
      expect(backupRows, hasLength(1));
      final backupModel = Backup.fromMap(backupRows.single);
      expect(backupModel.status, BackupRunStatus.completed);
      expect(backupModel.backupPasskeyId, isNotNull);
      expect(backupModel.path, firstUploaded.meta.fileName);

      final configRows = await db.query(BackupConfig.table);
      expect(configRows, hasLength(1));
      final configModel = BackupConfig.fromMap(configRows.single);
      expect(configModel.backupsOn, isTrue);
      expect(configModel.encrypted, isTrue);
      expect(
        await secureStorage.readScheduledBackupPasskey(),
        'cloud-e2e-passkey-1',
      );

      // Empty cloud destination regression check (Critical #1).
      final emptyDestination = _InMemoryCloudBackupDestination(cloudProvider);
      final emptyRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: storage,
        destinations: {cloudProvider: emptyDestination},
        isIos: Platform.isIOS,
      );
      final emptyListResult = await emptyRepo.listCloudBackups(cloudProvider);
      expect(emptyListResult.isOk(), isTrue);
      expect(emptyListResult.value, isEmpty);

      // Rotate passkey via UI & run second backup.
      currentUtc = currentUtc.add(const Duration(seconds: 10));
      await _scrollAndTap(
        tester,
        find.byKey(const ValueKey('backup-change-passkey')),
      );
      await harness.pumpUntilFound(tester, find.byType(BackupPasskeyModal));
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-input')),
        'cloud-e2e-passkey-2',
      );
      await tester.enterText(
        find.byKey(const ValueKey('backup-passkey-confirm-input')),
        'cloud-e2e-passkey-2',
      );
      await tester.tap(find.text('SAVE'));
      await harness.pumpUntilFound(
        tester,
        find.text('Backup passkey updated'),
        timeout: const Duration(minutes: 1),
      );

      await _scrollAndTap(tester, nowButtonFinder);
      final deadline = DateTime.now().add(const Duration(minutes: 1));
      while (destination.files.containsKey('seed-2') &&
          DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(destination.uploadCount, 2);
      expect(destination.files, hasLength(BackupRepository.maxRetainedBackups));
      expect(destination.files.containsKey('seed-2'), isFalse);

      final newestRemoteFile = destination.files.values
          .singleWhere((f) => f.meta.id.startsWith('cloud-file-2-'))
          .meta;

      // Phase C: Fresh install wipe & full cloud restore UI journey
      final restoreRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: storage,
        backupCrypto: BackupCrypto.create(),
        secureStorageService: secureStorage,
        schedulerService: scheduler,
        connectivityService: connectivity,
        destinations: {cloudProvider: destination},
        isIos: Platform.isIOS,
      );
      await harness.launchFresh(tester, backupRepository: restoreRepo);

      final importButton = find.byKey(const ValueKey('onboarding-import-data'));
      await harness.pumpUntilFound(tester, importButton);
      await tester.tap(importButton);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('import-data-from-drive')));
      await tester.pump();

      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('cloud-backup-picker-list')),
      );
      await tester.tap(
        find.byKey(ValueKey('cloud-backup-item-${newestRemoteFile.id}')),
      );
      await tester.pump();

      // Wrong password must fail safely without writing DB, then re-prompt.
      await harness.pumpUntilFound(
        tester,
        find.byType(ImportPasswordModal),
        timeout: const Duration(minutes: 1),
      );
      await tester.enterText(
        find.byKey(const ValueKey('import-password-input')),
        'wrong-cloud-passkey',
      );
      await tester.tap(find.text('SAVE'));
      await tester.pump();

      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('import-password-error')),
        timeout: const Duration(minutes: 1),
      );
      final restoredDb = await helper.db;
      expect(await restoredDb.query(Profile.table), isEmpty);

      // Submit rotated passkey and complete restore -> HomeScreen.
      await tester.enterText(
        find.byKey(const ValueKey('import-password-input')),
        'cloud-e2e-passkey-2',
      );
      await tester.tap(find.text('SAVE'));
      await tester.pump();

      await harness.pumpUntilFound(
        tester,
        find.byType(HomeScreen),
        timeout: const Duration(minutes: 1),
      );
      await harness.pumpUntilFound(
        tester,
        find.text('Welcome back Cloud E2E Athlete!'),
      );

      // Verify restored SQLite records, FK integrity, and post-restore cleanup.
      final profiles = await restoredDb.query(Profile.table);
      expect(profiles, hasLength(1));
      expect(profiles.single[ProfileColumns.name.value], 'Cloud E2E Athlete');

      final goals = await restoredDb.query(WeightGoal.table);
      expect(goals, hasLength(1));
      expect(goals.single[WeightGoalColumns.targetWeight.value], 76000);

      final weights = await restoredDb.query(WeightRecord.table);
      expect(weights, hasLength(1));
      expect(weights.single[WeightRecordColumns.weight.value], 80500);

      final allExercises = await restoredDb.query(Exercise.table);
      expect(allExercises.length, greaterThanOrEqualTo(90));
      final exercises = await restoredDb.query(
        Exercise.table,
        where: '${ExerciseColumns.name.value} = ?',
        whereArgs: const ['Cloud E2E Deadlift'],
      );
      expect(exercises, hasLength(1));
      final restoredExerciseId =
          exercises.single[ExerciseColumns.id.value]! as int;

      final strengthRows = await restoredDb.query(
        StrengthExercise.table,
        where: '${StrengthExerciseColumns.exerciseId.value} = ?',
        whereArgs: [restoredExerciseId],
      );
      expect(strengthRows, hasLength(1));
      final strengthDetails = StrengthExercise.fromMap(strengthRows.single)
          .toDetails();
      expect(strengthDetails.muscles.primary, contains(Muscle.hamstrings));
      expect(strengthDetails.muscles.secondary, contains(Muscle.lowerBack));

      final foods = await restoredDb.query(
        Food.table,
        where: '${FoodColumns.name.value} = ?',
        whereArgs: const ['Cloud E2E Oats'],
      );
      expect(foods, hasLength(1));
      final foodModel = Food.fromMap(foods.single);
      expect(foodModel.name, 'Cloud E2E Oats');
      expect(foodModel.micros?.ironMg, 5);

      expect(await restoredDb.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(await restoredDb.query(BackupConfig.table), isEmpty);
      expect(await restoredDb.query(Backup.table), isEmpty);
      expect(await restoredDb.query(BackupPasskeys.table), isEmpty);
      expect(await secureStorage.readScheduledBackupPasskey(), isNull);

      final importsDir = await storage.getImportsDirectory();
      expect(await importsDir.list().isEmpty, isTrue);
    },
  );
}
