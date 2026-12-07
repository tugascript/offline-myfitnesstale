import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import 'support/device_test_harness.dart';

Future<void> _openProfileTab(
  WidgetTester tester,
  DeviceTestHarness harness,
) async {
  final navFinder = find.byKey(const ValueKey('main-bottom-navigation'));
  final profileTab = find.descendant(
    of: navFinder,
    matching: find.text('Profile'),
  );
  await harness.pumpUntilFound(tester, profileTab);
  for (var attempt = 0; attempt < 5; attempt++) {
    await tester.tap(profileTab);
    await tester.pump(const Duration(milliseconds: 400));
    if (tester.widget<BottomNavigationBar>(navFinder).currentIndex == 3) {
      break;
    }
  }
  await harness.pumpUntilFound(
    tester,
    find.byKey(const ValueKey('profile-edit')),
  );
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const nativeFlow = String.fromEnvironment('JSON_EXPORT_NATIVE_FLOW');

  testWidgets(
    'json export native channels, backup exclusion, and repository lifecycle',
    (tester) async {
      expect(Platform.isAndroid || Platform.isIOS, isTrue);

      final harness = DeviceTestHarness();
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Export Tester',
        preloadWorkouts: false,
      );

      await _openProfileTab(tester, harness);
      final exportButton = find.byKey(const ValueKey('data-export-json'));
      await tester.scrollUntilVisible(
        exportButton,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('profile-data-export')), findsOneWidget);
      expect(exportButton, findsOneWidget);

      // 1. Verify native storage staging and backup exclusion channel.
      final storage = LocalFileStorageService.create();
      final exportsDir = await storage.getExportsDirectory();
      expect(await exportsDir.exists(), isTrue);

      final stagedFile = await storage.saveExportJson('{"device_check":true}');
      expect(await stagedFile.exists(), isTrue);
      expect(await stagedFile.readAsString(), '{"device_check":true}');
      await storage.cleanupExportFiles(directory: exportsDir);
      expect(await stagedFile.exists(), isFalse);

      if (Platform.isIOS) {
        const backupExclusionChannel = MethodChannel(
          'myfitnesstale/storage_backup_exclusion',
        );
        await expectLater(
          () => backupExclusionChannel.invokeMethod<void>(
            'excludeFromBackup',
            <String, String>{'path': '   '},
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
          () => backupExclusionChannel.invokeMethod<void>('unknownMethod'),
          throwsA(isA<MissingPluginException>()),
        );
      }

      // 2. Verify BackupRepository.exportDataToJson() completion, cancellation,
      // and failure cleanup on real integration_test.db and Isolate.run.
      final helper = DatabaseHelper();
      Map<String, dynamic>? capturedJson;
      File? completedFile;
      final completingRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileExportHandler: (file) async {
            completedFile = file;
            capturedJson =
                jsonDecode(await file.readAsString()) as Map<String, dynamic>;
            return true;
          },
        ),
      );

      final completedResult = await completingRepo.exportDataToJson();
      expect(completedResult.isOk(), isTrue);
      final dto = completedResult.value!;
      expect(dto.migrationVersion, 1);
      expect(dto.tableCounts.length, 41);
      expect(dto.filePath, isNull);
      expect(completedFile, isNotNull);
      expect(await completedFile!.exists(), isFalse);

      expect(capturedJson, isNotNull);
      expect(capturedJson!.keys.toSet(), {
        'latest_migration_data',
        'tables_data',
      });
      final tablesData = capturedJson!['tables_data'] as Map<String, dynamic>;
      expect(tablesData.length, 41);
      expect((tablesData[Profile.table] as List).length, 1);
      expect((tablesData[System.table] as List).length, 1);
      expect(tablesData.containsKey(Migration.table), isFalse);
      expect(tablesData.containsKey(BackupConfig.table), isFalse);
      expect(tablesData.containsKey(BackupPasskeys.table), isFalse);
      expect(tablesData.containsKey(Backup.table), isFalse);

      File? cancelledFile;
      final cancellingRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileExportHandler: (file) async {
            cancelledFile = file;
            expect(await file.exists(), isTrue);
            return false;
          },
        ),
      );
      final cancelledResult = await cancellingRepo.exportDataToJson();
      expect(cancelledResult.isOk(), isTrue);
      expect(cancelledResult.value, isNull);
      expect(cancelledFile, isNotNull);
      expect(await cancelledFile!.exists(), isFalse);

      File? failedFile;
      final failingRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileExportHandler: (file) async {
            failedFile = file;
            expect(await file.exists(), isTrue);
            throw StateError('simulated export failure');
          },
        ),
      );
      final failedResult = await failingRepo.exportDataToJson();
      expect(failedResult.isErr(), isTrue);
      expect(failedResult.error.type, OperationErrorTypes.operationFailure);
      expect(failedFile, isNotNull);
      expect(await failedFile!.exists(), isFalse);

      // 3. Verify native file_export MethodChannel argument and error handling.
      const exportChannel = MethodChannel('myfitnesstale/file_export');
      await expectLater(
        () =>
            exportChannel.invokeMethod<bool>('saveExportFile', <String, String>{
              'path': '',
              'fileName': '',
              'mimeType': 'application/json',
            }),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'INVALID_ARGS',
          ),
        ),
      );
      await expectLater(
        () =>
            exportChannel.invokeMethod<bool>('saveExportFile', <String, String>{
              'path': '${exportsDir.path}/does_not_exist.json',
              'fileName': 'does_not_exist.json',
              'mimeType': 'application/json',
            }),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'FILE_NOT_FOUND',
          ),
        ),
      );
      await expectLater(
        () => exportChannel.invokeMethod<bool>('unknownMethod'),
        throwsA(isA<MissingPluginException>()),
      );

      // 4. On iOS, verify presenting the native UIActivityViewController does
      // not prematurely fail while the remote share sheet scene loads.
      if (Platform.isIOS) {
        final shareFile = await storage.saveExportJson('{"share_sheet":true}');
        Object? shareError;
        final shareFuture = storage.presentExportFile(shareFile).catchError((
          Object error,
        ) {
          shareError = error;
          return false;
        });
        await tester.pump(const Duration(seconds: 2));
        expect(shareError, isNull);
        await storage.cleanupExportFiles(directory: exportsDir);
        // Native share sheet stays presented until user interaction.
        // ignore: unawaited_futures
        shareFuture;
      }
    },
    skip: nativeFlow.isNotEmpty,
  );

  testWidgets('json export native picker journey ($nativeFlow)', (
    tester,
  ) async {
    expect(nativeFlow, isIn(['save', 'cancel']));
    expect(Platform.isAndroid || Platform.isIOS, isTrue);

    final harness = DeviceTestHarness();
    addTearDown(() => harness.dispose(tester));
    await harness.launchFresh(tester);
    await harness.onboard(
      tester,
      name: 'Native Export Tester',
      preloadWorkouts: false,
    );

    await _openProfileTab(tester, harness);
    final exportButton = find.byKey(const ValueKey('data-export-json'));
    await tester.scrollUntilVisible(
      exportButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(exportButton);
    await tester.pumpAndSettle();

    final plainJsonOption = find.byKey(
      const ValueKey('export-data-plain-json'),
    );
    await harness.pumpUntilFound(tester, plainJsonOption);
    await tester.tap(plainJsonOption);
    await tester.pump();

    final expectedSnackBar = nativeFlow == 'save'
        ? find.textContaining('Data exported to ')
        : find.text('Data export cancelled');

    await harness.pumpUntilFound(
      tester,
      expectedSnackBar,
      timeout: const Duration(minutes: 3),
    );
    expect(find.text('Failed to export data to JSON'), findsNothing);

    final storage = LocalFileStorageService.create();
    final exportsDir = await storage.getExportsDirectory();
    expect(await exportsDir.list().isEmpty, isTrue);
  }, skip: nativeFlow.isEmpty);
}
