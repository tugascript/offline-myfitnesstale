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

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/ui/home/screens/home_screen.dart';
import 'package:myfitnesstale/src/ui/home/screens/profile/onboarding_screen.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/import_password_modal.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const nativeFlow = String.fromEnvironment('ENCRYPTED_BACKUP_NATIVE_FLOW');
  const nativePassword = String.fromEnvironment(
    'ENCRYPTED_BACKUP_PASSWORD',
    defaultValue: 'device-e2e-strong-password',
  );

  testWidgets(
    'encrypted (.emftbackup) and compressed (.umftbackup) backup E2E journey on Android & iOS',
    (tester) async {
      expect(Platform.isAndroid || Platform.isIOS, isTrue);

      final harness = DeviceTestHarness();
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);

      final importButton = find.byKey(const ValueKey('onboarding-import-data'));
      await harness.pumpUntilFound(tester, importButton);

      final helper = DatabaseHelper();
      final db = await helper.db;
      const now = 1764840000;
      const backupPassword = 'device-e2e-strong-password';

      // 1. Verify BackupPasskeys Argon2id hashing & verification on real native SodiumSumo.
      final passkeyRepo = BackupRepository.create(databaseHelper: helper);
      expect((await passkeyRepo.hasBackupPasskey()).value, isFalse);
      final savePasskeyResult = await passkeyRepo.saveBackupPasskey(
        backupPassword,
      );
      expect(savePasskeyResult.isOk(), isTrue);
      expect((await passkeyRepo.hasBackupPasskey()).value, isTrue);

      final passkeyRows = await db.query(BackupPasskeys.table);
      expect(passkeyRows, hasLength(1));
      final storedHash =
          passkeyRows.single[BackupPasskeysColumns.passkey.value]! as String;
      expect(storedHash, startsWith(r'$argon2id$'));
      expect(storedHash, isNot(contains(backupPassword)));
      expect(
        (await passkeyRepo.verifyBackupPasskey('wrong-password')).value,
        isFalse,
      );
      expect(
        (await passkeyRepo.verifyBackupPasskey(backupPassword)).value,
        isTrue,
      );
      final updatedPasskeyRows = await db.query(BackupPasskeys.table);
      expect(
        updatedPasskeyRows.single[BackupPasskeysColumns.lastUsedAt.value],
        isNotNull,
      );

      // 2. Seed realistic user data into integration_test.db.
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Encrypted E2E Athlete',
          height: 182,
          gender: Gender.male,
          birthdate: 19920614,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        System.table,
        System(
          theme: ThemeType.dark,
          units: Units.metric,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
          profileId: profileId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        RemindersConfig.table,
        RemindersConfig(
          workoutsOn: false,
          workoutsReminderTime: 480,
          weightRecordsOn: false,
          weightRecordsReminderTime: 480,
          macroTrackingOn: false,
          macroTrackingReminderTime: 480,
          profileId: profileId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      final goalId = await db.insert(
        WeightGoal.table,
        const WeightGoal(
          targetWeight: 78000,
          startDate: now,
          status: ProgressStatus.inProgress,
          phase: WeightGoalPhase.cut,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        WeightRecord.table,
        WeightRecord(
          weight: 81500,
          recordDate: now,
          weightGoalId: goalId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      final exerciseId = await db.insert(
        Exercise.table,
        const Exercise(
          name: 'E2E Bench Press',
          description: 'Round-trip verification exercise',
          type: ExerciseType.strength,
          isFavorite: true,
          difficulty: Difficulty.intermediate,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        StrengthExercise.table,
        StrengthExercise.fromDetails(
          exerciseId: exerciseId,
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(
              primary: {Muscle.chest},
              secondary: {Muscle.triceps},
            ),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ).toMap(),
      );

      // 3. Export two .emftbackup files using production v1 Argon2id (64 MiB, ops=3)
      // + XChaCha20-Poly1305 + GZIP (level 6) in a worker isolate.
      Uint8List? encBytes1;
      Uint8List? encBytes2;
      String? encFileName;
      final encExportRepo1 = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileExportHandler: (file) async {
            encBytes1 = await file.readAsBytes();
            encFileName = file.uri.pathSegments.last;
            return true;
          },
        ),
      );
      final encExportResult1 = await encExportRepo1.exportEncryptedBackup(
        backupPassword,
      );
      expect(encExportResult1.isOk(), isTrue);
      expect(encExportResult1.value!.fileName, endsWith('.emftbackup'));
      expect(encBytes1, isNotNull);
      expect(encBytes1!.sublist(0, 4), BackupBinaryCodec.magicBytes);
      expect(encBytes1![4], BackupBinaryCodec.currentFormatVersion);
      expect(encBytes1![5], BackupBinaryCodec.flagsEncryptedCompressed);

      final encExportRepo2 = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileExportHandler: (file) async {
            encBytes2 = await file.readAsBytes();
            return true;
          },
        ),
      );
      final encExportResult2 = await encExportRepo2.exportEncryptedBackup(
        backupPassword,
      );
      expect(encExportResult2.isOk(), isTrue);
      expect(encBytes2, isNotNull);
      // Fresh random 16B salt and 24B nonce per export.
      expect(
        encBytes1!.sublist(6, 22),
        isNot(equals(encBytes2!.sublist(6, 22))),
      );
      expect(
        encBytes1!.sublist(22, 46),
        isNot(equals(encBytes2!.sublist(22, 46))),
      );

      // 4. Export unencrypted GZIP .umftbackup file.
      Uint8List? unencBytes;
      String? unencFileName;
      final unencExportRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileExportHandler: (file) async {
            unencBytes = await file.readAsBytes();
            unencFileName = file.uri.pathSegments.last;
            return true;
          },
        ),
      );
      final unencExportResult = await unencExportRepo.exportCompressedBackup();
      expect(unencExportResult.isOk(), isTrue);
      expect(unencExportResult.value!.fileName, endsWith('.umftbackup'));
      expect(unencBytes, isNotNull);
      expect(unencBytes!.sublist(0, 4), BackupBinaryCodec.magicBytes);
      expect(unencBytes![4], BackupBinaryCodec.currentFormatVersion);
      expect(unencBytes![5], BackupBinaryCodec.flagsUnencryptedCompressed);
      expect(unencBytes![6], BackupBinaryCodec.gzipMagicByte0);
      expect(unencBytes![7], BackupBinaryCodec.gzipMagicByte1);

      // 5. Wipe user tables back to pre-onboarding state.
      await db.delete(WeightRecord.table);
      await db.delete(WeightGoal.table);
      await db.delete(RemindersConfig.table);
      await db.delete(System.table);
      await db.delete(Profile.table);
      expect(await db.query(Profile.table), isEmpty);

      // 6. Verify extension/header mismatch rejection and cleanup.
      final mismatchRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(encBytes1!, flush: true);
            return 'wrong_ext.umftbackup';
          },
        ),
      );
      expect((await mismatchRepo.pickImportBackup()).isErr(), isTrue);
      final storage = LocalFileStorageService.create();
      final importsDir = await storage.getImportsDirectory();
      expect(await importsDir.list().isEmpty, isTrue);

      // 7. Verify tampered header (AAD) is rejected and leaves DB untouched.
      final tampered = Uint8List.fromList(encBytes1!);
      tampered[22] ^= 0x01;
      final tamperedRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(tampered, flush: true);
            return encFileName!;
          },
        ),
      );
      final tamperedStaged = (await tamperedRepo.pickImportBackup()).value!;
      final tamperedImport = await tamperedRepo.importBackupFromStagedFile(
        staged: tamperedStaged,
        password: backupPassword,
        cleanupOnDecryptionError: true,
      );
      expect(tamperedImport.isErr(), isTrue);
      expect(await db.query(Profile.table), isEmpty);
      expect(await importsDir.list().isEmpty, isTrue);

      // 8. Verify .emftbackup wrong-password rejection + correct-password restore
      // and OnboardingScreen -> HomeScreen transition.
      final encImportRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(encBytes1!, flush: true);
            return encFileName!;
          },
        ),
      );
      final stagedEnc = (await encImportRepo.pickImportBackup()).value!;
      expect(stagedEnc.requiresPassword, isTrue);

      final wrongPwd = await encImportRepo.importBackupFromStagedFile(
        staged: stagedEnc,
        password: 'not-the-right-password',
      );
      expect(wrongPwd.isErr(), isTrue);
      expect(await db.query(Profile.table), isEmpty);
      expect(await File(stagedEnc.filePath).exists(), isTrue);

      final rightPwd = await encImportRepo.importBackupFromStagedFile(
        staged: stagedEnc,
        password: backupPassword,
      );
      expect(rightPwd.isOk(), isTrue);
      expect(rightPwd.value.tableCounts[Profile.table], 1);
      expect(rightPwd.value.tableCounts[WeightRecord.table], 1);
      expect(rightPwd.value.tableCounts[Exercise.table], 1);
      expect(rightPwd.value.tableCounts[StrengthExercise.table], 1);
      expect(await File(stagedEnc.filePath).exists(), isFalse);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(await db.query(BackupPasskeys.table), isEmpty);

      Future<void> expectPopulatedRoundTripData() async {
        final restoredProfiles = await db.query(Profile.table);
        expect(restoredProfiles, hasLength(1));
        expect(
          restoredProfiles.single[ProfileColumns.name.value],
          'Encrypted E2E Athlete',
        );
        expect(restoredProfiles.single[ProfileColumns.height.value], 182);

        final restoredGoals = await db.query(WeightGoal.table);
        expect(restoredGoals, hasLength(1));
        expect(
          restoredGoals.single[WeightGoalColumns.targetWeight.value],
          78000,
        );

        final restoredWeights = await db.query(WeightRecord.table);
        expect(restoredWeights, hasLength(1));
        expect(restoredWeights.single[WeightRecordColumns.weight.value], 81500);

        final restoredExercises = await db.query(Exercise.table);
        expect(restoredExercises, hasLength(1));
        expect(
          restoredExercises.single[ExerciseColumns.name.value],
          'E2E Bench Press',
        );
        expect(await db.query(StrengthExercise.table), hasLength(1));
      }

      await expectPopulatedRoundTripData();

      // 8b. Verify failure safety against a POPULATED database: tampered header,
      // wrong password, and post-decryption exercise subtype integrity rollback
      // must all leave existing user data untouched.
      final populatedTampered = await tamperedRepo.pickImportBackup();
      final populatedTamperedImport = await tamperedRepo
          .importBackupFromStagedFile(
            staged: populatedTampered.value!,
            password: backupPassword,
            cleanupOnDecryptionError: true,
          );
      expect(populatedTamperedImport.isErr(), isTrue);
      await expectPopulatedRoundTripData();

      final populatedWrongPwdStaged =
          (await encImportRepo.pickImportBackup()).value!;
      final populatedWrongPwd = await encImportRepo.importBackupFromStagedFile(
        staged: populatedWrongPwdStaged,
        password: 'wrong-password-on-populated-db',
        cleanupOnDecryptionError: true,
      );
      expect(populatedWrongPwd.isErr(), isTrue);
      expect(
        populatedWrongPwd.error.type,
        BackupImportErrorTypes.incorrectPassword,
      );
      await expectPopulatedRoundTripData();

      final latestMigrations = await db.query(
        Migration.table,
        where: '${MigrationColumns.status.value} = ?',
        whereArgs: [MigrationStatus.applied.value],
        orderBy:
            '${MigrationColumns.version.value} DESC, ${MigrationColumns.id.value} DESC',
        limit: 1,
      );
      final latestMigration = Migration.fromMap(latestMigrations.single);
      final brokenSnapshot = BackupExportSnapshot(
        latestMigration: latestMigration,
        tables: [
          const BackupExportTableRows.models(Profile.table, [
            Profile(
              id: 1,
              name: 'Should Roll Back',
              height: 170,
              gender: Gender.other,
              birthdate: 19950101,
              createdAt: now,
              updatedAt: now,
            ),
          ]),
          BackupExportTableRows.models(System.table, [
            System(
              id: 1,
              theme: ThemeType.light,
              units: Units.metric,
              initialSetup: SetUpStatus.completed,
              notificationsOn: false,
              profileId: 1,
              createdAt: now,
              updatedAt: now,
            ),
          ]),
          const BackupExportTableRows.models(Exercise.table, [
            Exercise(
              id: 1,
              name: 'Broken Exercise Missing Subtype',
              type: ExerciseType.strength,
              isFavorite: false,
              createdBy: CreatedBy.user,
              createdAt: now,
              updatedAt: now,
            ),
          ]),
        ],
      );
      final brokenEncoded =
          await BackupBinaryCodec.encodeEncryptedExportInIsolate(
            brokenSnapshot,
            backupPassword,
          );
      final brokenRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(brokenEncoded.bytes, flush: true);
            return 'broken_integrity.emftbackup';
          },
        ),
      );
      final brokenStaged = (await brokenRepo.pickImportBackup()).value!;
      final brokenImport = await brokenRepo.importBackupFromStagedFile(
        staged: brokenStaged,
        password: backupPassword,
      );
      expect(brokenImport.isErr(), isTrue);
      expect(brokenImport.error.type, BackupImportErrorTypes.operationFailure);
      expect(await File(brokenStaged.filePath).exists(), isFalse);
      await expectPopulatedRoundTripData();

      // 9. Verify .umftbackup restore after wiping DB again.
      await db.delete(StrengthExercise.table);
      await db.delete(Exercise.table);
      await db.delete(WeightRecord.table);
      await db.delete(WeightGoal.table);
      await db.delete(RemindersConfig.table);
      await db.delete(System.table);
      await db.delete(Profile.table);

      final unencImportRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(unencBytes!, flush: true);
            return unencFileName!;
          },
        ),
      );
      final stagedUnenc = (await unencImportRepo.pickImportBackup()).value!;
      expect(stagedUnenc.requiresPassword, isFalse);
      final unencImport = await unencImportRepo.importBackupFromStagedFile(
        staged: stagedUnenc,
      );
      expect(unencImport.isOk(), isTrue);
      expect(unencImport.value.tableCounts[Profile.table], 1);
      expect(unencImport.value.tableCounts[Exercise.table], 1);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      await expectPopulatedRoundTripData();

      // 10. Verify native export/import channel argument validation for binary backups.
      const exportChannel = MethodChannel('myfitnesstale/file_export');
      final exportsDir = await storage.getExportsDirectory();
      await expectLater(
        () =>
            exportChannel.invokeMethod<bool>('saveExportFile', <String, String>{
              'path': '${exportsDir.path}/missing.emftbackup',
              'fileName': 'missing.emftbackup',
              'mimeType': 'application/octet-stream',
            }),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'FILE_NOT_FOUND',
          ),
        ),
      );

      // 11. Reload ProfileCubit on OnboardingScreen and verify transition to HomeScreen.
      final onboardingContext = tester.element(find.byType(OnboardingScreen));
      await onboardingContext.read<ProfileCubit>().loadInitialData();
      await harness.pumpUntilFound(tester, find.byType(HomeScreen));
      await harness.pumpUntilFound(
        tester,
        find.text('Welcome back Encrypted E2E Athlete!'),
      );
    },
    skip: nativeFlow.isNotEmpty,
  );

  testWidgets('encrypted backup native picker restore journey ($nativeFlow)', (
    tester,
  ) async {
    expect(
      nativeFlow,
      isIn(['import_encrypted', 'import_compressed', 'cancel']),
    );
    expect(Platform.isAndroid || Platform.isIOS, isTrue);

    final harness = DeviceTestHarness();
    addTearDown(() => harness.dispose(tester));
    await harness.launchFresh(tester);

    final importButton = find.byKey(const ValueKey('onboarding-import-data'));
    await harness.pumpUntilFound(tester, importButton);
    await tester.tap(importButton);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('import-data-from-files')));
    await tester.pump();

    if (nativeFlow == 'cancel') {
      await harness.pumpUntilFound(
        tester,
        find.text('Data import cancelled'),
        timeout: const Duration(minutes: 3),
      );
    } else if (nativeFlow == 'import_encrypted') {
      await harness.pumpUntilFound(
        tester,
        find.byType(ImportPasswordModal),
        timeout: const Duration(minutes: 3),
      );
      await tester.enterText(
        find.byKey(const ValueKey('import-password-input')),
        nativePassword,
      );
      await tester.tap(find.text('SAVE'));
      await tester.pump();
      await harness.pumpUntilFound(
        tester,
        find.byType(HomeScreen),
        timeout: const Duration(minutes: 2),
      );
    } else {
      await harness.pumpUntilFound(
        tester,
        find.byType(HomeScreen),
        timeout: const Duration(minutes: 3),
      );
    }

    final storage = LocalFileStorageService.create();
    final importsDir = await storage.getImportsDirectory();
    expect(await importsDir.list().isEmpty, isTrue);
  }, skip: nativeFlow.isEmpty);
}
