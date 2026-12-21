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
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_crypto.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_destination.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_scheduler_service.dart';
import 'package:myfitnesstale/src/data/services/network/network_connectivity_service.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/home/screens/home_screen.dart';
import 'package:myfitnesstale/src/ui/home/screens/profile/onboarding_screen.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/backup_passkey_modal.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/import_password_modal.dart';

import '../../support/backup_test_fakes.dart';
import '../../support/e2e_domain_fixtures.dart';
import '../../support/full_app_e2e_harness.dart';

const _fastCrypto = BackupCrypto(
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

void _seedManagedRemoteFile(
  FakeBackupDestination destination, {
  required String id,
  required String fileName,
  required DateTime modifiedAt,
}) {
  final payload = Uint8List.fromList([1, 2, 3, 4]);
  destination.storedBytes[id] = payload;
  destination.files.add(
    RemoteBackupFileDto(
      id: id,
      fileName: fileName,
      sizeBytes: payload.length,
      modifiedAt: modifiedAt,
      isEncrypted: fileName.endsWith('.emftbackup'),
    ),
  );
}

BackupRepository _createBackupRepo({
  required Directory tempDir,
  required SecureStorageService secureStorage,
  required FakeBackupSchedulerClient schedulerClient,
  required Map<BackupProvider, BackupDestination> destinations,
  required DateTime Function() nowProvider,
}) {
  return BackupRepository.create(
    databaseHelper: DatabaseHelper(),
    fileStorageService: LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
    ),
    backupCrypto: _fastCrypto,
    secureStorageService: secureStorage,
    schedulerService: BackupSchedulerService(client: schedulerClient),
    connectivityService: NetworkConnectivityService(
      client: FakeNetworkConnectivityClient(),
    ),
    destinations: destinations,
    nowProvider: nowProvider,
    isIos: false,
  );
}

Future<void> _scrollIntoViewAndTap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await Scrollable.ensureVisible(
    tester.element(finder),
    alignment: 0.5,
    duration: Duration.zero,
  );
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _submitPasskeyModal(
  WidgetTester tester,
  FullAppE2eHarness harness,
  String passkey,
) async {
  await harness.pumpUntilFound(tester, find.byType(BackupPasskeyModal));
  await tester.enterText(
    find.byKey(const ValueKey('backup-passkey-input')),
    passkey,
  );
  await tester.enterText(
    find.byKey(const ValueKey('backup-passkey-confirm-input')),
    passkey,
  );
  await tester.tap(find.text('SAVE'));
  await tester.pump();
}

void main() {
  testWidgets(
    'scheduled encrypted cloud backup, passkey rotation, pruning, and onboarding restore',
    (tester) => runIsolatedHostE2e(tester, (harness, database) async {
      final tempDir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('backup_host_e2e_'),
      ))!;
      try {
        var currentUtc = DateTime.utc(2026, 12, 20, 10, 0, 0);
        final rawSecureStorage = InMemoryFlutterSecureStorage();
        final secureStorage = SecureStorageService(storage: rawSecureStorage);
        final schedulerClient = FakeBackupSchedulerClient();
        final driveDest = FakeBackupDestination(BackupProvider.googleDrive);

        for (var i = 1; i <= 7; i++) {
          _seedManagedRemoteFile(
            driveDest,
            id: 'seed-$i',
            fileName: 'my_fitness_tale_backup_20250101_00000$i.emftbackup',
            modifiedAt: DateTime.utc(2025, 1, 1, 0, 0, i),
          );
        }

        await tester.runAsync(() async {
          await harness.seedOnboardedUser(name: 'Cloud Host E2E');
          await seedExerciseGoals(
            equipmentName: 'Cloud Host Rack',
            strengthExerciseName: 'Cloud Host Deadlift',
            cardioExerciseName: 'Cloud Host Row',
            strengthGoalName: 'Deadlift 160',
            cardioGoalName: 'Row 5k',
            targetWeightGrams: 160000,
            targetReps: 5,
            targetMaxStrengthGrams: 180000,
            targetDurationSecs: 1200,
            cardioUnit: 'm',
            recordedWeightGrams: 140000,
            recordedReps: 5,
          );
          await createFoodAndRecipe(
            foodName: 'Cloud Host Oats',
            category: FoodCategory.grainsAndCereals,
            caloriesBase: 389,
            proteinBase: 17000,
            carbsBase: 66000,
            fatBase: 7000,
            portionName: 'Cup',
            portionGrams: 90,
            recipeName: 'Cloud Host Bowl',
          );
        });

        final repo = _createBackupRepo(
          tempDir: tempDir,
          secureStorage: secureStorage,
          schedulerClient: schedulerClient,
          destinations: {BackupProvider.googleDrive: driveDest},
          nowProvider: () => currentUtc,
        );

        await harness.launch(tester, backupRepository: repo);
        await harness.waitForHomeReady(tester, userName: 'Cloud Host E2E');

        await harness.selectBottomNavigation(tester, 'Profile');
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('profile-backup-settings')),
        );

        await _scrollIntoViewAndTap(
          tester,
          find.byKey(const ValueKey('backup-backups-on')),
        );
        final backupNowFinder = find.byKey(const ValueKey('backup-now-button'));
        await harness.pumpUntilFound(tester, backupNowFinder);

        await _scrollIntoViewAndTap(
          tester,
          find.byKey(const ValueKey('backup-encrypted')),
        );
        await _submitPasskeyModal(tester, harness, 'host-e2e-pass-1');
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('backup-change-passkey')),
        );

        await _scrollIntoViewAndTap(tester, backupNowFinder);
        await harness.pumpUntilFound(
          tester,
          find.text('Backup completed'),
          timeout: const Duration(seconds: 30),
        );

        expect(driveDest.files, hasLength(BackupRepository.maxRetainedBackups));
        expect(driveDest.deletedIds, contains('seed-1'));

        await tester.runAsync(() async {
          final db = await database.db;
          final backupRows = await db.query(Backup.table);
          expect(backupRows, hasLength(1));
          expect(
            Backup.fromMap(backupRows.single).status,
            BackupRunStatus.completed,
          );
          final configRows = await db.query(BackupConfig.table);
          expect(configRows, hasLength(1));
          final config = BackupConfig.fromMap(configRows.single);
          expect(config.backupsOn, isTrue);
          expect(config.encrypted, isTrue);
          expect(
            await secureStorage.readScheduledBackupPasskey(),
            'host-e2e-pass-1',
          );
        });

        // Rotate passkey & run a second backup.
        currentUtc = currentUtc.add(const Duration(seconds: 10));
        await _scrollIntoViewAndTap(
          tester,
          find.byKey(const ValueKey('backup-change-passkey')),
        );
        await _submitPasskeyModal(tester, harness, 'host-e2e-pass-2');
        await harness.pumpUntilFound(
          tester,
          find.text('Backup passkey updated'),
          timeout: const Duration(seconds: 30),
        );

        await _scrollIntoViewAndTap(tester, backupNowFinder);
        await harness.pumpUntilFound(
          tester,
          find.text('Backup completed'),
          timeout: const Duration(seconds: 30),
        );
        final deadline = DateTime.now().add(const Duration(seconds: 30));
        while (!driveDest.deletedIds.contains('seed-2') &&
            DateTime.now().isBefore(deadline)) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 25));
        }
        expect(driveDest.deletedIds, contains('seed-2'));
        expect(driveDest.files, hasLength(BackupRepository.maxRetainedBackups));

        final newestRemote = driveDest.files.firstWhere(
          (f) => f.id == 'remote-2',
        );

        // Reset DB and restore from cloud via OnboardingScreen.
        await harness.disposeWidgetTree(tester);
        await tester.runAsync(() async {
          await database.destroy();
          await database.initialize();
        });

        final restoreRepo = _createBackupRepo(
          tempDir: tempDir,
          secureStorage: secureStorage,
          schedulerClient: FakeBackupSchedulerClient(),
          destinations: {BackupProvider.googleDrive: driveDest},
          nowProvider: () => currentUtc,
        );
        await harness.launch(tester, backupRepository: restoreRepo);
        await harness.pumpUntilFound(tester, find.byType(OnboardingScreen));

        await harness.tapAndWait(
          tester,
          control: find.byKey(const ValueKey('onboarding-import-data')),
          destination: find.byKey(const ValueKey('import-data-from-drive')),
        );
        await harness.tapAndWait(
          tester,
          control: find.byKey(const ValueKey('import-data-from-drive')),
          destination: find.byKey(const ValueKey('cloud-backup-picker-list')),
        );
        await harness.tapAndWait(
          tester,
          control: find.byKey(ValueKey('cloud-backup-item-${newestRemote.id}')),
          destination: find.byType(ImportPasswordModal),
        );

        // Wrong password leaves DB untouched and shows error.
        await tester.enterText(
          find.byKey(const ValueKey('import-password-input')),
          'wrong-host-passkey',
        );
        await tester.tap(find.text('SAVE'));
        await tester.pump();
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('import-password-error')),
          timeout: const Duration(seconds: 30),
        );
        await tester.runAsync(() async {
          final db = await database.db;
          expect(await db.query(Profile.table), isEmpty);
        });

        // Submit rotated passkey and verify full restore + cleanup.
        await tester.enterText(
          find.byKey(const ValueKey('import-password-input')),
          'host-e2e-pass-2',
        );
        await tester.tap(find.text('SAVE'));
        await tester.pump();
        await harness.pumpUntilFound(
          tester,
          find.byType(HomeScreen),
          timeout: const Duration(seconds: 30),
        );
        await harness.waitForHomeReady(tester, userName: 'Cloud Host E2E');

        await tester.runAsync(() async {
          final db = await database.db;
          final profiles = await db.query(Profile.table);
          expect(profiles, hasLength(1));
          expect(profiles.single[ProfileColumns.name.value], 'Cloud Host E2E');

          final exercises = await db.query(
            Exercise.table,
            where: '${ExerciseColumns.name.value} = ?',
            whereArgs: const ['Cloud Host Deadlift'],
          );
          expect(exercises, hasLength(1));

          final foods = await db.query(
            Food.table,
            where: '${FoodColumns.name.value} = ?',
            whereArgs: const ['Cloud Host Oats'],
          );
          expect(foods, hasLength(1));

          expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
          expect(await db.query(BackupConfig.table), isEmpty);
          expect(await db.query(Backup.table), isEmpty);
          expect(await db.query(BackupPasskeys.table), isEmpty);
          expect(await secureStorage.readScheduledBackupPasskey(), isNull);
        });
      } finally {
        await harness.disposeWidgetTree(tester);
        await tester.runAsync(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
      }
    }),
  );

  testWidgets(
    'foreground resume refresh, passkeyMissing recovery, and local folder destination switch',
    (tester) => runIsolatedHostE2e(tester, (harness, _) async {
      final tempDir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('backup_host_e2e_resume_'),
      ))!;
      try {
        var currentUtc = DateTime.utc(2026, 12, 20, 12, 0, 0);
        final rawSecureStorage = InMemoryFlutterSecureStorage();
        final secureStorage = SecureStorageService(storage: rawSecureStorage);
        final schedulerClient = FakeBackupSchedulerClient();
        final driveDest = FakeBackupDestination(BackupProvider.googleDrive);
        final localDest = FakeBackupDestination(BackupProvider.localFile)
          ..connectResult = const BackupDestinationSetupResult(
            destinationUri: 'content://local/folder-1',
            destinationLabel: 'Backups Folder',
          );

        await tester.runAsync(
          () => harness.seedOnboardedUser(name: 'Resume Host E2E'),
        );

        final repo = _createBackupRepo(
          tempDir: tempDir,
          secureStorage: secureStorage,
          schedulerClient: schedulerClient,
          destinations: {
            BackupProvider.googleDrive: driveDest,
            BackupProvider.localFile: localDest,
          },
          nowProvider: () => currentUtc,
        );

        await harness.launch(tester, backupRepository: repo);
        await harness.waitForHomeReady(tester, userName: 'Resume Host E2E');

        await harness.selectBottomNavigation(tester, 'Profile');
        await _scrollIntoViewAndTap(
          tester,
          find.byKey(const ValueKey('backup-backups-on')),
        );
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('backup-now-button')),
        );
        await _scrollIntoViewAndTap(
          tester,
          find.byKey(const ValueKey('backup-encrypted')),
        );
        await _submitPasskeyModal(tester, harness, 'resume-pass-1');
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('backup-change-passkey')),
        );

        await harness.selectBottomNavigation(tester, 'Home');
        await harness.waitForHomeReady(tester, userName: 'Resume Host E2E');

        // Simulate a background backup completing while suspended.
        final bgResult = (await tester.runAsync(
          () => repo.runScheduledBackupIfDue(
            isBackground: true,
            nativeLockAlreadyHeld: true,
          ),
        ))!;
        expect(bgResult.isOk(), isTrue);
        expect(bgResult.value.outcome, ScheduledBackupRunOutcome.completed);

        schedulerClient.lockAcquireCalls = 0;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        expect(schedulerClient.lockAcquireCalls, 0);

        await harness.selectBottomNavigation(tester, 'Profile');
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('backup-status-summary')),
        );
        await harness.pumpUntilFound(
          tester,
          find.textContaining('Last backup:'),
        );

        // Delete passkey to trigger passkeyMissing recovery callout.
        await tester.runAsync(
          () => secureStorage.deleteScheduledBackupPasskey(),
        );
        currentUtc = currentUtc.add(const Duration(days: 2));
        await _scrollIntoViewAndTap(
          tester,
          find.byKey(const ValueKey('backup-now-button')),
        );
        await harness.pumpUntilFound(
          tester,
          find.byKey(const ValueKey('backup-error-callout')),
        );
        expect(find.text('Set passkey'), findsOneWidget);

        await _scrollIntoViewAndTap(
          tester,
          find.byKey(const ValueKey('backup-error-action')),
        );
        await _submitPasskeyModal(tester, harness, 'resume-pass-2');
        await harness.pumpUntilFound(
          tester,
          find.text('Backup passkey updated'),
          timeout: const Duration(seconds: 30),
        );
        await harness.pumpUntilAbsent(
          tester,
          find.byKey(const ValueKey('backup-error-callout')),
        );

        // Switch provider dropdown to Local File and run backup.
        final providerDropdown = find.byKey(const ValueKey('backup-provider'));
        await _scrollIntoViewAndTap(tester, providerDropdown);
        final localOption = find
            .text(BackupProvider.localFile.displayName)
            .last;
        await harness.pumpUntilFound(tester, localOption);
        await tester.tap(localOption);
        await tester.pump();

        await harness.pumpUntilFound(tester, find.text('Backups Folder'));
        await _scrollIntoViewAndTap(
          tester,
          find.byKey(const ValueKey('backup-now-button')),
        );
        await harness.pumpUntilFound(
          tester,
          find.text('Backup completed'),
          timeout: const Duration(seconds: 30),
        );
        expect(localDest.files, hasLength(1));
      } finally {
        await harness.disposeWidgetTree(tester);
        await tester.runAsync(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
      }
    }),
  );
}
