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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/ui/home/view_models/backup_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/backup_state.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import '../../support/test_database.dart';

void main() {
  final database = TestDatabase();
  late Directory tempDir;
  late LocalFileStorageService storage;

  setUp(() async {
    await database.initialize();
    tempDir = await Directory.systemTemp.createTemp('mft_backup_cubit_test_');
    storage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    await database.destroy();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('initial state has isExporting=false, null lastExport and error', () {
    final cubit = BackupCubit(
      backupRepository: BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
      ),
    );
    addTearDown(cubit.close);

    expect(cubit.state, BackupState.initial());
    expect(cubit.state.isExporting, isFalse);
    expect(cubit.state.lastExport, isNull);
    expect(cubit.state.error, isNull);
  });

  test('exportDataToJson emits exporting then lastExport on success', () async {
    final cubit = BackupCubit(
      backupRepository: BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
      ),
    );
    addTearDown(cubit.close);

    final expectation = expectLater(
      cubit.stream,
      emitsInOrder([
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isTrue)
            .having((s) => s.error, 'error', isNull),
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isFalse)
            .having((s) => s.lastExport, 'lastExport', isNotNull)
            .having(
              (s) => s.lastExport?.migrationVersion,
              'migrationVersion',
              1,
            )
            .having((s) => s.error, 'error', isNull),
      ]),
    );

    await cubit.exportDataToJson();
    await expectation;

    expect(cubit.state.lastExport, isNotNull);
    expect(await File(cubit.state.lastExport!.filePath!).exists(), isTrue);
  });

  test('exportDataToJson emits error state on failure', () async {
    final db = await database.db;
    await db.delete(Migration.table);

    final cubit = BackupCubit(
      backupRepository: BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
      ),
    );
    addTearDown(cubit.close);

    final expectation = expectLater(
      cubit.stream,
      emitsInOrder([
        isA<BackupState>().having((s) => s.isExporting, 'isExporting', isTrue),
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isFalse)
            .having((s) => s.lastExport, 'lastExport', isNull)
            .having(
              (s) => s.error?.type,
              'error.type',
              OperationErrorTypes.operationFailure.name,
            )
            .having(
              (s) => s.error?.description,
              'error.description',
              'No applied migration metadata found for export',
            ),
      ]),
    );

    await cubit.exportDataToJson();
    await expectation;
  });

  test('exportDataToJson ignores concurrent calls while exporting', () async {
    final dirRequested = Completer<void>();
    final dirCompleter = Completer<Directory>();
    var directoryRequests = 0;
    final gatingStorage = LocalFileStorageService.create(
      directoryProvider: () {
        directoryRequests++;
        if (!dirRequested.isCompleted) {
          dirRequested.complete();
        }
        return dirCompleter.future;
      },
    );
    final cubit = BackupCubit(
      backupRepository: BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: gatingStorage,
      ),
    );
    addTearDown(cubit.close);

    final firstFuture = cubit.exportDataToJson();
    expect(cubit.state.isExporting, isTrue);

    await cubit.exportDataToJson();
    await Future.any<void>([
      dirRequested.future,
      firstFuture.then((_) {
        if (!dirRequested.isCompleted) {
          fail(
            'firstFuture finished before directoryProvider was called; '
            'state=${cubit.state}',
          );
        }
      }),
    ]);
    await cubit.exportDataToJson();
    expect(directoryRequests, 1);

    dirCompleter.complete(tempDir);
    await firstFuture;

    expect(cubit.state.isExporting, isFalse);
    expect(cubit.state.lastExport, isNotNull);
    expect(directoryRequests, 1);
  });

  test('exportDataToJson emits exportCancelled and clears prior lastExport when external save is cancelled', () async {
    var allowSave = true;
    final dynamicStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (_) async => allowSave,
    );
    final cubit = BackupCubit(
      backupRepository: BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: dynamicStorage,
      ),
    );
    addTearDown(cubit.close);

    await cubit.exportDataToJson();
    expect(cubit.state.lastExport, isNotNull);
    expect(cubit.state.exportCancelled, isFalse);

    allowSave = false;
    final expectation = expectLater(
      cubit.stream,
      emitsInOrder([
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isTrue)
            .having((s) => s.exportCancelled, 'exportCancelled', isFalse),
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isFalse)
            .having((s) => s.exportCancelled, 'exportCancelled', isTrue)
            .having((s) => s.lastExport, 'lastExport', isNull)
            .having((s) => s.error, 'error', isNull),
      ]),
    );

    await cubit.exportDataToJson();
    await expectation;
  });
}
