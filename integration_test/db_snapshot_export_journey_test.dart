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
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:sqflite/sqflite.dart';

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

  const nativeFlow = String.fromEnvironment('DB_SNAPSHOT_EXPORT_NATIVE_FLOW');

  testWidgets(
    'database snapshot export native channels, backup exclusion, and repository lifecycle',
    (tester) async {
      expect(Platform.isAndroid || Platform.isIOS, isTrue);

      final harness = DeviceTestHarness();
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Snapshot Tester',
        preloadWorkouts: false,
      );

      await _openProfileTab(tester, harness);
      final snapshotButton = find.byKey(const ValueKey('data-export-snapshot'));
      await tester.scrollUntilVisible(
        snapshotButton,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('profile-data-export')), findsOneWidget);
      expect(snapshotButton, findsOneWidget);

      // 1. Verify native storage staging and backup exclusion channel.
      final storage = LocalFileStorageService.create();
      final exportsDir = await storage.getExportsDirectory();
      expect(await exportsDir.exists(), isTrue);

      final helper = DatabaseHelper();
      final stagedFile = await storage.saveExportSnapshot(
        helper.exportSnapshotTo,
      );
      expect(await stagedFile.exists(), isTrue);
      expect(stagedFile.path, endsWith('.db'));
      expect(await stagedFile.length(), greaterThan(0));
      await storage.cleanupExportFiles(directory: exportsDir);
      expect(await stagedFile.exists(), isFalse);

      // 2. Verify BackupRepository.exportDatabaseSnapshot() completion,
      // integrity check on real Android/iOS SQLite, cancellation, and cleanup.
      File? completedFile;
      String? integrityResult;
      int? snapshotVersion;
      List<Map<String, Object?>>? snapshotProfiles;
      List<Map<String, Object?>>? snapshotSystems;

      final completingRepo = BackupRepository.create(
        databaseHelper: helper,
        fileStorageService: LocalFileStorageService.create(
          fileExportHandler: (file) async {
            completedFile = file;
            expect(await file.exists(), isTrue);
            expect(file.path, endsWith('.db'));
            final snapshotDb = await openReadOnlyDatabase(file.path);
            try {
              final integrity = await snapshotDb.rawQuery(
                'PRAGMA integrity_check',
              );
              integrityResult = integrity.single.values.single as String?;
              snapshotVersion = await snapshotDb.getVersion();
              snapshotProfiles = await snapshotDb.query(Profile.table);
              snapshotSystems = await snapshotDb.query(System.table);
            } finally {
              await snapshotDb.close();
            }
            return true;
          },
        ),
      );

      final completedResult = await completingRepo.exportDatabaseSnapshot();
      expect(completedResult.isOk(), isTrue);
      final dto = completedResult.value!;
      expect(dto.fileName, startsWith('my_fitness_tale_snapshot_'));
      expect(dto.fileName, endsWith('.db'));
      expect(dto.migrationVersion, 1);
      expect(dto.sizeBytes, greaterThan(0));
      expect(dto.filePath, isNull);
      expect(completedFile, isNotNull);
      expect(await completedFile!.exists(), isFalse);

      expect(integrityResult, 'ok');
      expect(snapshotVersion, 1);
      expect(snapshotProfiles, hasLength(1));
      expect(
        snapshotProfiles!.single[ProfileColumns.name.value],
        'Snapshot Tester',
      );
      expect(snapshotSystems, hasLength(1));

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
      final cancelledResult = await cancellingRepo.exportDatabaseSnapshot();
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
            throw StateError('simulated snapshot export failure');
          },
        ),
      );
      final failedResult = await failingRepo.exportDatabaseSnapshot();
      expect(failedResult.isErr(), isTrue);
      expect(failedResult.error.type, OperationErrorTypes.operationFailure);
      expect(failedFile, isNotNull);
      expect(await failedFile!.exists(), isFalse);

      // 3. Verify native file_export MethodChannel with SQLite MIME type.
      const exportChannel = MethodChannel('myfitnesstale/file_export');
      await expectLater(
        () =>
            exportChannel.invokeMethod<bool>('saveExportFile', <String, String>{
              'path': '',
              'fileName': '',
              'mimeType': 'application/vnd.sqlite3',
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
              'path': '${exportsDir.path}/does_not_exist.db',
              'fileName': 'does_not_exist.db',
              'mimeType': 'application/vnd.sqlite3',
            }),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'FILE_NOT_FOUND',
          ),
        ),
      );

      // 4. On iOS, verify presenting UIActivityViewController for a .db file
      // does not prematurely fail while the remote share sheet scene loads.
      if (Platform.isIOS) {
        final shareFile = await storage.saveExportSnapshot(
          helper.exportSnapshotTo,
        );
        Object? shareError;
        final shareFuture = storage
            .presentExportFile(shareFile, mimeType: 'application/vnd.sqlite3')
            .catchError((Object error) {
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

  testWidgets('database snapshot export native picker journey ($nativeFlow)', (
    tester,
  ) async {
    expect(nativeFlow, isIn(['save', 'cancel']));
    expect(Platform.isAndroid || Platform.isIOS, isTrue);

    final harness = DeviceTestHarness();
    addTearDown(() => harness.dispose(tester));
    await harness.launchFresh(tester);
    await harness.onboard(
      tester,
      name: 'Native Snapshot Tester',
      preloadWorkouts: false,
    );

    await _openProfileTab(tester, harness);
    final snapshotButton = find.byKey(const ValueKey('data-export-snapshot'));
    await tester.scrollUntilVisible(
      snapshotButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(snapshotButton);
    await tester.pump();

    final expectedSnackBar = nativeFlow == 'save'
        ? find.textContaining('Database snapshot exported to ')
        : find.text('Database snapshot export cancelled');

    await harness.pumpUntilFound(
      tester,
      expectedSnackBar,
      timeout: const Duration(minutes: 3),
    );
    expect(find.text('Failed to export database snapshot'), findsNothing);

    final storage = LocalFileStorageService.create();
    final exportsDir = await storage.getExportsDirectory();
    expect(await exportsDir.list().isEmpty, isTrue);
  }, skip: nativeFlow.isEmpty);
}
