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
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/home/screens/home_screen.dart';
import 'package:myfitnesstale/src/ui/home/screens/profile/onboarding_screen.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/import_data_modal.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/onboarding_form.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const nativeFlow = String.fromEnvironment('JSON_IMPORT_NATIVE_FLOW');

  testWidgets(
    'json import modal, native file_import channel, and real-device round-trip restore',
    (tester) async {
      expect(Platform.isAndroid || Platform.isIOS, isTrue);

      final harness = DeviceTestHarness();
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);

      // 1. Verify OnboardingScreen has Import Data button above OnboardingForm
      // and opens ImportDataModal with platform-specific disabled Drive button.
      final importButton = find.byKey(const ValueKey('onboarding-import-data'));
      final onboardingForm = find.byType(OnboardingForm);
      await harness.pumpUntilFound(tester, importButton);
      expect(onboardingForm, findsOneWidget);
      expect(
        tester.getTopLeft(importButton).dy,
        lessThan(tester.getTopLeft(onboardingForm).dy),
      );

      await tester.tap(importButton);
      await tester.pumpAndSettle();

      expect(find.byType(ImportDataModal), findsOneWidget);
      expect(
        find.byKey(const ValueKey('import-data-from-files')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('import-data-from-drive')),
        findsOneWidget,
      );
      final expectedDriveLabel = Platform.isIOS
          ? 'FROM ICLOUD'
          : 'FROM GOOGLE DRIVE';
      expect(find.text(expectedDriveLabel), findsOneWidget);

      final driveButton = tester.widget<OutlinedButton>(
        find.descendant(
          of: find.byKey(const ValueKey('import-data-from-drive')),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(driveButton.onPressed, isNull);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.byType(ImportDataModal), findsNothing);

      // 2. Verify native file_import MethodChannel validation and imports dir.
      final storage = LocalFileStorageService.create();
      final importsDir = await storage.getImportsDirectory();
      expect(await importsDir.exists(), isTrue);

      const importChannel = MethodChannel('myfitnesstale/file_import');
      await expectLater(
        () => importChannel.invokeMethod<bool>(
          'pickImportFile',
          <String, String>{'destinationPath': ''},
        ),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'INVALID_ARGS',
          ),
        ),
      );
      await expectLater(
        () => importChannel.invokeMethod<bool>('unknownMethod'),
        throwsA(isA<MissingPluginException>()),
      );

      // 3. Seed & export JSON on real integration_test.db, wipe DB, and verify
      // BackupRepository.importDataFromJson() round-trip + ProfileCubit reload.
      final helper = DatabaseHelper();
      final db = await helper.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Device Import Tester',
          height: 179,
          gender: Gender.other,
          birthdate: 19940203,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        System.table,
        System(
          theme: ThemeType.system,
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
          targetWeight: 75000,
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
          weight: 79200,
          recordDate: now,
          weightGoalId: goalId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      String? exportedJson;
      final exportingRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileExportHandler: (file) async {
            exportedJson = await file.readAsString();
            return true;
          },
        ),
      );
      final exportResult = await exportingRepo.exportDataToJson();
      expect(exportResult.isOk(), isTrue);
      expect(exportedJson, isNotNull);

      // Wipe database back to clean pre-onboarding state.
      await db.delete(WeightRecord.table);
      await db.delete(WeightGoal.table);
      await db.delete(RemindersConfig.table);
      await db.delete(System.table);
      await db.delete(Profile.table);

      // Verify cancellation leaves DB untouched.
      final cancellingRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileImportHandler: (_) async => false,
        ),
      );
      final cancelled = await cancellingRepo.importDataFromJson();
      expect(cancelled.isOk(), isTrue);
      expect(cancelled.value, isNull);
      expect(await db.query(Profile.table), isEmpty);

      // Verify invalid JSON returns operationFailure and cleans up staging.
      final invalidRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileImportHandler: (dest) async {
            await dest.writeAsString('{invalid');
            return true;
          },
        ),
      );
      final invalidResult = await invalidRepo.importDataFromJson();
      expect(invalidResult.isErr(), isTrue);
      expect(invalidResult.error.type, OperationErrorTypes.operationFailure);
      expect(await importsDir.list().isEmpty, isTrue);

      // Verify real import restores all rows and transitions Onboarding -> Home.
      File? stagedFile;
      final importingRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileImportHandler: (dest) async {
            stagedFile = dest;
            await dest.writeAsString(exportedJson!);
            return true;
          },
        ),
      );
      final importResult = await importingRepo.importDataFromJson();
      expect(importResult.isOk(), isTrue);
      expect(importResult.value!.tableCounts[Profile.table], 1);
      expect(importResult.value!.tableCounts[WeightRecord.table], 1);
      expect(stagedFile, isNotNull);
      expect(await stagedFile!.exists(), isFalse);
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);

      // Reload ProfileCubit from the live OnboardingScreen context to verify
      // automatic transition to HomeScreen with the imported profile.
      final onboardingContext = tester.element(find.byType(OnboardingScreen));
      await onboardingContext.read<ProfileCubit>().loadInitialData();
      await harness.pumpUntilFound(tester, find.byType(HomeScreen));
      await harness.pumpUntilFound(
        tester,
        find.text('Welcome back Device Import Tester!'),
      );

      // 4. On iOS, verify presenting UIDocumentPickerViewController does not
      // prematurely fail.
      if (Platform.isIOS) {
        Object? pickerError;
        final pickerFuture = storage.pickImportJsonFile().catchError((
          Object error,
        ) {
          pickerError = error;
          return null;
        });
        await tester.pump(const Duration(seconds: 2));
        expect(pickerError, isNull);
        // Native document picker remains presented until user interaction.
        // ignore: unawaited_futures
        pickerFuture;
      }
    },
    skip: nativeFlow.isNotEmpty,
  );

  testWidgets('json import native picker journey ($nativeFlow)', (
    tester,
  ) async {
    expect(nativeFlow, isIn(['import', 'cancel']));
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
