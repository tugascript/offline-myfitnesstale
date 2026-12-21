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
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_crypto.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_scheduler_service.dart';
import 'package:myfitnesstale/src/data/services/network/network_connectivity_service.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/home/view_models/backup_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/backup_state.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import '../../support/backup_test_fakes.dart';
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

  test(
    'exportDatabaseSnapshot emits exporting then lastSnapshotExport on success',
    () async {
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
              .having(
                (s) => s.activeExportKind,
                'activeExportKind',
                BackupExportKind.snapshot,
              )
              .having(
                (s) => s.isExportingSnapshot,
                'isExportingSnapshot',
                isTrue,
              )
              .having((s) => s.isExportingJson, 'isExportingJson', isFalse)
              .having((s) => s.error, 'error', isNull),
          isA<BackupState>()
              .having((s) => s.isExporting, 'isExporting', isFalse)
              .having((s) => s.activeExportKind, 'activeExportKind', isNull)
              .having(
                (s) => s.lastCompletedExportKind,
                'lastCompletedExportKind',
                BackupExportKind.snapshot,
              )
              .having(
                (s) => s.lastSnapshotExport,
                'lastSnapshotExport',
                isNotNull,
              )
              .having(
                (s) => s.lastSnapshotExport?.migrationVersion,
                'migrationVersion',
                1,
              )
              .having(
                (s) => s.lastSnapshotExport?.sizeBytes,
                'sizeBytes',
                greaterThan(0),
              )
              .having((s) => s.error, 'error', isNull),
        ]),
      );

      await cubit.exportDatabaseSnapshot();
      await expectation;

      expect(cubit.state.lastSnapshotExport, isNotNull);
      expect(
        await File(cubit.state.lastSnapshotExport!.filePath!).exists(),
        isTrue,
      );
    },
  );

  test('exportDatabaseSnapshot emits error state on failure', () async {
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
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isTrue)
            .having(
              (s) => s.activeExportKind,
              'activeExportKind',
              BackupExportKind.snapshot,
            ),
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isFalse)
            .having((s) => s.activeExportKind, 'activeExportKind', isNull)
            .having((s) => s.lastSnapshotExport, 'lastSnapshotExport', isNull)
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

    await cubit.exportDatabaseSnapshot();
    await expectation;
  });

  test('exportDatabaseSnapshot ignores concurrent snapshot and JSON calls while exporting', () async {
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

    final firstFuture = cubit.exportDatabaseSnapshot();
    expect(cubit.state.isExportingSnapshot, isTrue);

    await cubit.exportDatabaseSnapshot();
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
    await cubit.exportDatabaseSnapshot();
    expect(directoryRequests, 1);

    dirCompleter.complete(tempDir);
    await firstFuture;

    expect(cubit.state.isExporting, isFalse);
    expect(cubit.state.lastSnapshotExport, isNotNull);
    expect(directoryRequests, 1);
  });

  test('exportDatabaseSnapshot emits exportCancelled and clears prior lastSnapshotExport when external save is cancelled', () async {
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

    await cubit.exportDatabaseSnapshot();
    expect(cubit.state.lastSnapshotExport, isNotNull);
    expect(cubit.state.exportCancelled, isFalse);

    allowSave = false;
    final expectation = expectLater(
      cubit.stream,
      emitsInOrder([
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isTrue)
            .having(
              (s) => s.activeExportKind,
              'activeExportKind',
              BackupExportKind.snapshot,
            )
            .having((s) => s.exportCancelled, 'exportCancelled', isFalse),
        isA<BackupState>()
            .having((s) => s.isExporting, 'isExporting', isFalse)
            .having((s) => s.activeExportKind, 'activeExportKind', isNull)
            .having(
              (s) => s.lastCompletedExportKind,
              'lastCompletedExportKind',
              BackupExportKind.snapshot,
            )
            .having((s) => s.exportCancelled, 'exportCancelled', isTrue)
            .having((s) => s.lastSnapshotExport, 'lastSnapshotExport', isNull)
            .having((s) => s.error, 'error', isNull),
      ]),
    );

    await cubit.exportDatabaseSnapshot();
    await expectation;
  });

  test(
    'importDataFromJson emits importing then lastImport on success',
    () async {
      const now = 1764840000;
      final payload = jsonEncode({
        'latest_migration_data': {
          'id': 1,
          'version': 1,
          'name': 'initial_schema',
        },
        'tables_data': {
          Profile.table: [
            const Profile(
              id: 1,
              name: 'Imported User',
              height: 176,
              gender: Gender.male,
              birthdate: 19950101,
              createdAt: now,
              updatedAt: now,
            ).toJson(),
          ],
          System.table: [
            const System(
              id: 1,
              theme: ThemeType.system,
              units: Units.metric,
              initialSetup: SetUpStatus.completed,
              notificationsOn: false,
              profileId: 1,
              createdAt: now,
              updatedAt: now,
            ).toJson(),
          ],
        },
      });

      final importStorage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        fileImportHandler: (dest) async {
          await dest.writeAsString(payload);
          return true;
        },
      );
      final cubit = BackupCubit(
        backupRepository: BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          fileStorageService: importStorage,
        ),
      );
      addTearDown(cubit.close);

      final expectation = expectLater(
        cubit.stream,
        emitsInOrder([
          isA<BackupState>()
              .having((s) => s.isImporting, 'isImporting', isTrue)
              .having((s) => s.isBusy, 'isBusy', isTrue)
              .having((s) => s.error, 'error', isNull),
          isA<BackupState>()
              .having((s) => s.isImporting, 'isImporting', isFalse)
              .having((s) => s.lastImport, 'lastImport', isNotNull)
              .having((s) => s.lastImport?.totalRows, 'totalRows', 3)
              .having((s) => s.error, 'error', isNull),
        ]),
      );

      await cubit.importDataFromJson();
      await expectation;
    },
  );

  test('importDataFromJson emits importCancelled when picker is cancelled and error on invalid JSON', () async {
    var cancel = true;
    final dynamicStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileImportHandler: (dest) async {
        if (cancel) return false;
        await dest.writeAsString('not-valid-json');
        return true;
      },
    );
    final cubit = BackupCubit(
      backupRepository: BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: dynamicStorage,
      ),
    );
    addTearDown(cubit.close);

    await cubit.importDataFromJson();
    expect(cubit.state.isImporting, isFalse);
    expect(cubit.state.importCancelled, isTrue);
    expect(cubit.state.lastImport, isNull);
    expect(cubit.state.error, isNull);

    cancel = false;
    await cubit.importDataFromJson();
    expect(cubit.state.isImporting, isFalse);
    expect(cubit.state.importCancelled, isFalse);
    expect(cubit.state.error, isNotNull);
    expect(cubit.state.error!.description, 'Selected file is not valid JSON');
  });

  test('importDataFromJson ignores concurrent import and export calls while importing', () async {
    final importRequested = Completer<void>();
    final importCompleter = Completer<bool>();
    var importRequests = 0;
    var exportRequests = 0;
    final gatingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileImportHandler: (_) {
        importRequests++;
        if (!importRequested.isCompleted) {
          importRequested.complete();
        }
        return importCompleter.future;
      },
      fileExportHandler: (_) async {
        exportRequests++;
        return true;
      },
    );
    final cubit = BackupCubit(
      backupRepository: BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: gatingStorage,
      ),
    );
    addTearDown(cubit.close);

    final firstFuture = cubit.importDataFromJson();
    expect(cubit.state.isImporting, isTrue);
    expect(cubit.state.isBusy, isTrue);

    await cubit.importDataFromJson();
    await cubit.exportDataToJson();
    await cubit.exportDatabaseSnapshot();
    await importRequested.future;
    await cubit.importDataFromJson();
    expect(importRequests, 1);
    expect(exportRequests, 0);

    importCompleter.complete(false);
    await firstFuture;

    expect(cubit.state.isImporting, isFalse);
    expect(cubit.state.importCancelled, isTrue);
    expect(importRequests, 1);
    expect(exportRequests, 0);
  });

  group('encrypted and compressed backup cubit flows', () {
    const fastCrypto = BackupCrypto(
      params: BackupCryptoParams(
        formatVersion: 1,
        memLimitBytes: 8 * 1024,
        opsLimit: 1,
        saltBytes: 16,
        nonceBytes: 24,
        keyBytes: 32,
        authTagBytes: 16,
      ),
    );

    test('exportEncryptedBackup, importBackupFromFile, wrong password retry, and success', () async {
      final db = await database.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Cubit Encrypted User',
          height: 175,
          gender: Gender.other,
          birthdate: 19900101,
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

      Uint8List? exportedBytes;
      String? exportedName;
      final exportCubit = BackupCubit(
        backupRepository: BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          backupCrypto: fastCrypto,
          fileStorageService: LocalFileStorageService.create(
            directoryProvider: () async => tempDir,
            fileExportHandler: (file) async {
              exportedBytes = await file.readAsBytes();
              exportedName = file.uri.pathSegments.last;
              return true;
            },
          ),
        ),
      );
      addTearDown(exportCubit.close);

      await exportCubit.exportEncryptedBackup('super-secret-pass');
      expect(
        exportCubit.state.lastCompletedExportKind,
        BackupExportKind.encrypted,
      );
      expect(exportCubit.state.lastExport?.fileName, endsWith('.emftbackup'));
      expect(exportedBytes, isNotNull);

      final importCubit = BackupCubit(
        backupRepository: BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          backupCrypto: fastCrypto,
          fileStorageService: LocalFileStorageService.create(
            directoryProvider: () async => tempDir,
            backupFileImportHandler: (dest) async {
              await dest.writeAsBytes(exportedBytes!, flush: true);
              return exportedName!;
            },
          ),
        ),
      );
      addTearDown(importCubit.close);

      await importCubit.importBackupFromFile();
      expect(importCubit.state.isImporting, isFalse);
      expect(importCubit.state.pendingEncryptedImport, isNotNull);
      expect(
        importCubit.state.pendingEncryptedImport!.format,
        BackupFileFormat.encryptedBackup,
      );

      // Wrong password keeps pendingEncryptedImport staged for retry.
      await importCubit.submitImportPassword('wrong-password');
      expect(importCubit.state.error, isNotNull);
      expect(importCubit.state.pendingEncryptedImport, isNotNull);

      // Correct password completes import and clears staged state.
      await importCubit.submitImportPassword('super-secret-pass');
      expect(importCubit.state.error, isNull);
      expect(importCubit.state.pendingEncryptedImport, isNull);
      expect(importCubit.state.lastImport, isNotNull);
    });

    test('exportCompressedBackup and importBackupFromFile round-trip without password', () async {
      final db = await database.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Cubit Compressed User',
          height: 175,
          gender: Gender.other,
          birthdate: 19900101,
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

      Uint8List? exportedBytes;
      String? exportedName;
      final cubit = BackupCubit(
        backupRepository: BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          backupCrypto: fastCrypto,
          fileStorageService: LocalFileStorageService.create(
            directoryProvider: () async => tempDir,
            fileExportHandler: (file) async {
              exportedBytes = await file.readAsBytes();
              exportedName = file.uri.pathSegments.last;
              return true;
            },
            backupFileImportHandler: (dest) async {
              await dest.writeAsBytes(exportedBytes!, flush: true);
              return exportedName!;
            },
          ),
        ),
      );
      addTearDown(cubit.close);

      await cubit.exportCompressedBackup();
      expect(cubit.state.lastCompletedExportKind, BackupExportKind.compressed);
      expect(cubit.state.lastExport?.fileName, endsWith('.umftbackup'));

      await cubit.importBackupFromFile();
      expect(cubit.state.pendingEncryptedImport, isNull);
      expect(cubit.state.lastImport, isNotNull);
      expect(cubit.state.error, isNull);
    });

    test(
      'cancelPendingImport deletes staged file and sets importCancelled',
      () async {
        final db = await database.db;
        const now = 1764840000;
        final profileId = await db.insert(
          Profile.table,
          const Profile(
            name: 'Cancel User',
            height: 175,
            gender: Gender.other,
            birthdate: 19900101,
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

        Uint8List? exportedBytes;
        final cubit = BackupCubit(
          backupRepository: BackupRepository.create(
            databaseHelper: DatabaseHelper(),
            backupCrypto: fastCrypto,
            fileStorageService: LocalFileStorageService.create(
              directoryProvider: () async => tempDir,
              fileExportHandler: (file) async {
                exportedBytes = await file.readAsBytes();
                return true;
              },
              backupFileImportHandler: (dest) async {
                await dest.writeAsBytes(exportedBytes!, flush: true);
                return 'cancelled.emftbackup';
              },
            ),
          ),
        );
        addTearDown(cubit.close);

        await cubit.exportEncryptedBackup('super-secret-pass');
        await cubit.importBackupFromFile();
        final stagedPath = cubit.state.pendingEncryptedImport!.filePath;
        expect(await File(stagedPath).exists(), isTrue);

        await cubit.cancelPendingImport();
        expect(cubit.state.pendingEncryptedImport, isNull);
        expect(cubit.state.importCancelled, isTrue);
        expect(await File(stagedPath).exists(), isFalse);
      },
    );

    test('isBusy blocks re-entrant importBackupFromFile while pendingEncryptedImport awaits password', () async {
      final db = await database.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Race User',
          height: 175,
          gender: Gender.other,
          birthdate: 19900101,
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

      Uint8List? exportedBytes;
      var pickCalls = 0;
      final cubit = BackupCubit(
        backupRepository: BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          backupCrypto: fastCrypto,
          fileStorageService: LocalFileStorageService.create(
            directoryProvider: () async => tempDir,
            fileExportHandler: (file) async {
              exportedBytes = await file.readAsBytes();
              return true;
            },
            backupFileImportHandler: (dest) async {
              pickCalls++;
              if (pickCalls == 1) {
                await dest.writeAsBytes(exportedBytes!, flush: true);
                return 'first.emftbackup';
              }
              return null;
            },
          ),
        ),
      );
      addTearDown(cubit.close);

      await cubit.exportEncryptedBackup('super-secret-pass');
      await cubit.importBackupFromFile();
      expect(cubit.state.pendingEncryptedImport, isNotNull);
      expect(cubit.state.isBusy, isTrue);
      final stagedPath = cubit.state.pendingEncryptedImport!.filePath;

      // Re-entrant import must be blocked while password prompt is active,
      // preserving the staged encrypted file until cancel or success.
      await cubit.importBackupFromFile();
      expect(pickCalls, 1);
      expect(cubit.state.pendingEncryptedImport, isNotNull);
      expect(await File(stagedPath).exists(), isTrue);

      // After cancelling pending import, a new import is allowed.
      await cubit.cancelPendingImport();
      expect(cubit.state.isBusy, isFalse);
      expect(cubit.state.pendingEncryptedImport, isNull);
      await cubit.importBackupFromFile();
      expect(pickCalls, 2);
    });

    test('submitImportPassword retains staged import on invalidInput and clears on non-retryable operationFailure', () async {
      final db = await database.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Error Branch User',
          height: 175,
          gender: Gender.other,
          birthdate: 19900101,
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

      Uint8List? exportedBytes;
      final cubit = BackupCubit(
        backupRepository: BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          backupCrypto: fastCrypto,
          fileStorageService: LocalFileStorageService.create(
            directoryProvider: () async => tempDir,
            fileExportHandler: (file) async {
              exportedBytes = await file.readAsBytes();
              return true;
            },
            backupFileImportHandler: (dest) async {
              await dest.writeAsBytes(exportedBytes!, flush: true);
              return 'branch.emftbackup';
            },
          ),
        ),
      );
      addTearDown(cubit.close);

      await cubit.exportEncryptedBackup('super-secret-pass');
      await cubit.importBackupFromFile();
      expect(cubit.state.pendingEncryptedImport, isNotNull);

      // Empty password -> invalidInput keeps pendingEncryptedImport staged.
      await cubit.submitImportPassword('');
      expect(cubit.state.error?.type, BackupImportErrorTypes.invalidInput.name);
      expect(cubit.state.pendingEncryptedImport, isNotNull);

      // Oversized password -> invalidInput keeps pendingEncryptedImport staged.
      await cubit.submitImportPassword('a' * 257);
      expect(cubit.state.error?.type, BackupImportErrorTypes.invalidInput.name);
      expect(cubit.state.pendingEncryptedImport, isNotNull);

      // Missing migration metadata -> operationFailure clears pendingEncryptedImport.
      await db.delete(Migration.table);
      await cubit.submitImportPassword('super-secret-pass');
      expect(
        cubit.state.error?.type,
        BackupImportErrorTypes.operationFailure.name,
      );
      expect(cubit.state.pendingEncryptedImport, isNull);
    });

    test(
      'cancelPendingImport is a no-op when no pending import exists',
      () async {
        final cubit = BackupCubit(
          backupRepository: BackupRepository.create(
            databaseHelper: DatabaseHelper(),
            backupCrypto: fastCrypto,
            fileStorageService: storage,
          ),
        );
        addTearDown(cubit.close);

        final emitted = <BackupState>[];
        final sub = cubit.stream.listen(emitted.add);
        addTearDown(sub.cancel);

        await cubit.cancelPendingImport();
        expect(emitted, isEmpty);
        expect(cubit.state.importCancelled, isFalse);
      },
    );
  });

  group('Scheduled backups & cloud restore in BackupCubit', () {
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

    test('loads config, enables scheduled encrypted backup, runs backup now, and restores from cloud', () async {
      final db = await DatabaseHelper().db;
      final now = DateTime.utc(2026, 12, 16).millisecondsSinceEpoch ~/ 1000;
      await db.insert(Profile.table, {
        ProfileColumns.id.value: 1,
        ProfileColumns.name.value: 'Cubit Cloud User',
        ProfileColumns.height.value: 175,
        ProfileColumns.gender.value: Gender.female.value,
        ProfileColumns.birthdate.value: 19950101,
        ProfileColumns.createdAt.value: now,
        ProfileColumns.updatedAt.value: now,
      });
      await db.insert(System.table, {
        SystemColumns.id.value: 1,
        SystemColumns.profileId.value: 1,
        SystemColumns.units.value: Units.metric.value,
        SystemColumns.theme.value: ThemeType.system.value,
        SystemColumns.initialSetup.value: SetUpStatus.completed.value,
        SystemColumns.notificationsOn.value: 0,
        SystemColumns.createdAt.value: now,
        SystemColumns.updatedAt.value: now,
      });
      await db.insert(RemindersConfig.table, {
        RemindersConfigColumns.id.value: 1,
        RemindersConfigColumns.profileId.value: 1,
        RemindersConfigColumns.workoutsOn.value: 0,
        RemindersConfigColumns.workoutsReminderTime.value: 480,
        RemindersConfigColumns.weightRecordsOn.value: 0,
        RemindersConfigColumns.weightRecordsReminderTime.value: 1920,
        RemindersConfigColumns.macroTrackingOn.value: 0,
        RemindersConfigColumns.macroTrackingReminderTime.value: 480,
        RemindersConfigColumns.createdAt.value: now,
        RemindersConfigColumns.updatedAt.value: now,
      });

      final secureStorage = SecureStorageService(
        storage: InMemoryFlutterSecureStorage(),
      );
      final dest = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: secureStorage,
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: dest},
        isIos: false,
      );

      final cubit = BackupCubit(backupRepository: repo);
      addTearDown(cubit.close);

      await cubit.loadBackupConfig();
      expect(cubit.state.config?.backupsOn, isFalse);

      await cubit.toggleBackupsOn(true);
      expect(cubit.state.config?.backupsOn, isTrue);

      await cubit.toggleBackupEncryption(
        encrypted: true,
        passkey: 'cubit-pass-123',
      );
      expect(cubit.state.config?.encrypted, isTrue);

      await cubit.updateBackupSchedule(BackupSchedule.weekly);
      expect(cubit.state.config?.schedule, BackupSchedule.weekly);

      await cubit.toggleWifiOnly(false);
      expect(cubit.state.config?.wifiOnly, isFalse);

      await cubit.runBackupNow();
      expect(cubit.state.lastScheduledBackup, isNotNull);
      expect(cubit.state.error, isNull);

      await cubit.loadCloudBackupsForRestore(BackupProvider.googleDrive);
      expect(cubit.state.cloudBackups, hasLength(1));

      await cubit.restoreFromCloudBackup(
        provider: BackupProvider.googleDrive,
        file: cubit.state.cloudBackups.first,
      );
      expect(cubit.state.pendingEncryptedImport, isNotNull);

      await cubit.submitImportPassword('cubit-pass-123');
      expect(cubit.state.lastImport, isNotNull);
      expect(cubit.state.pendingEncryptedImport, isNull);
      expect(cubit.state.config, isNull);
      expect(cubit.state.lastScheduledBackup, isNull);
    });

    test('checkDueBackupIfNeeded short-circuits in memory when disabled or not due', () async {
      final scheduler = FakeBackupSchedulerClient();
      final dest = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
        ),
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: scheduler),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: dest},
        isIos: false,
      );
      final cubit = BackupCubit(backupRepository: repo);
      addTearDown(cubit.close);

      await cubit.loadBackupConfig();
      expect(cubit.state.config?.backupsOn, isFalse);

      // Should skip without triggering any uploads or scheduler calls.
      await cubit.checkDueBackupIfNeeded(force: true);
      expect(dest.files, isEmpty);
      expect(scheduler.syncCalls, 0);
    });

    test(
      'runBackupNow surfaces error when backup is already running',
      () async {
        final scheduler = FakeBackupSchedulerClient()..lockAcquired = false;
        final repo = BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          fileStorageService: LocalFileStorageService.create(
            directoryProvider: () async => tempDir,
          ),
          secureStorageService: SecureStorageService(
            storage: InMemoryFlutterSecureStorage(),
          ),
          schedulerService: BackupSchedulerService(client: scheduler),
          connectivityService: NetworkConnectivityService(
            client: FakeNetworkConnectivityClient(),
          ),
          destinations: {
            BackupProvider.googleDrive: FakeBackupDestination(
              BackupProvider.googleDrive,
            ),
          },
        );
        final cubit = BackupCubit(backupRepository: repo);
        addTearDown(cubit.close);

        await cubit.runBackupNow();
        expect(
          cubit.state.error?.description,
          'A backup is already in progress',
        );
      },
    );

    test('checkDueBackupIfNeeded refreshes cached config when background run makes check notDue', () async {
      final db = await DatabaseHelper().db;
      final now =
          DateTime.utc(2026, 12, 20, 12, 0).millisecondsSinceEpoch ~/ 1000;
      await db.insert(Profile.table, {
        ProfileColumns.id.value: 1,
        ProfileColumns.name.value: 'Bg Refresh User',
        ProfileColumns.height.value: 175,
        ProfileColumns.gender.value: Gender.female.value,
        ProfileColumns.birthdate.value: 19950101,
        ProfileColumns.createdAt.value: now,
        ProfileColumns.updatedAt.value: now,
      });
      await db.insert(System.table, {
        SystemColumns.id.value: 1,
        SystemColumns.profileId.value: 1,
        SystemColumns.units.value: Units.metric.value,
        SystemColumns.theme.value: ThemeType.system.value,
        SystemColumns.initialSetup.value: SetUpStatus.completed.value,
        SystemColumns.notificationsOn.value: 0,
        SystemColumns.createdAt.value: now,
        SystemColumns.updatedAt.value: now,
      });

      final dest = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: dest},
        nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        isIos: false,
      );

      final cubit = BackupCubit(backupRepository: repo);
      addTearDown(cubit.close);

      await cubit.loadBackupConfig();
      await cubit.toggleBackupsOn(true);
      expect(cubit.state.config?.backupsOn, isTrue);
      expect(cubit.state.config?.lastCompletedBackup, isNull);

      final bgResult = await repo.runScheduledBackupIfDue(
        isBackground: true,
        nativeLockAlreadyHeld: true,
      );
      expect(bgResult.isOk(), isTrue);
      expect(bgResult.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(dest.files, hasLength(1));
      expect(cubit.state.config?.lastCompletedBackup, isNull);

      await cubit.checkDueBackupIfNeeded(force: true);
      expect(cubit.state.isRunningScheduledBackup, isFalse);
      expect(cubit.state.config?.lastCompletedBackup, isNotNull);
      expect(dest.files, hasLength(1));
    });

    test('submitImportPassword retains pendingEncryptedImport on backupInProgress and succeeds on retry', () async {
      final db = await DatabaseHelper().db;
      final now =
          DateTime.utc(2026, 12, 20, 12, 0).millisecondsSinceEpoch ~/ 1000;
      await db.insert(Profile.table, {
        ProfileColumns.id.value: 1,
        ProfileColumns.name.value: 'Retry Lock User',
        ProfileColumns.height.value: 175,
        ProfileColumns.gender.value: Gender.female.value,
        ProfileColumns.birthdate.value: 19950101,
        ProfileColumns.createdAt.value: now,
        ProfileColumns.updatedAt.value: now,
      });
      await db.insert(System.table, {
        SystemColumns.id.value: 1,
        SystemColumns.profileId.value: 1,
        SystemColumns.units.value: Units.metric.value,
        SystemColumns.theme.value: ThemeType.system.value,
        SystemColumns.initialSetup.value: SetUpStatus.completed.value,
        SystemColumns.notificationsOn.value: 0,
        SystemColumns.createdAt.value: now,
        SystemColumns.updatedAt.value: now,
      });

      final schedulerClient = FakeBackupSchedulerClient();
      final dest = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: dest},
        nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        isIos: false,
      );

      final cubit = BackupCubit(backupRepository: repo);
      addTearDown(cubit.close);

      await cubit.loadBackupConfig();
      await cubit.toggleBackupsOn(true);
      await cubit.toggleBackupEncryption(
        encrypted: true,
        passkey: 'retry-pass-123',
      );
      await cubit.runBackupNow();
      await cubit.loadCloudBackupsForRestore(BackupProvider.googleDrive);
      await cubit.restoreFromCloudBackup(
        provider: BackupProvider.googleDrive,
        file: cubit.state.cloudBackups.first,
      );
      expect(cubit.state.pendingEncryptedImport, isNotNull);

      schedulerClient.lockAcquired = false;
      await cubit.submitImportPassword('retry-pass-123');
      expect(
        cubit.state.error?.type,
        BackupImportErrorTypes.backupInProgress.name,
      );
      expect(cubit.state.pendingEncryptedImport, isNotNull);

      schedulerClient.lockAcquired = true;
      await cubit.submitImportPassword('retry-pass-123');
      expect(cubit.state.lastImport, isNotNull);
      expect(cubit.state.pendingEncryptedImport, isNull);
      expect(cubit.state.error, isNull);
    });

    test('refreshBackupConfigIfIdle updates stale config without toggling isLoadingConfig', () async {
      final db = await DatabaseHelper().db;
      final now =
          DateTime.utc(2026, 12, 20, 12, 0).millisecondsSinceEpoch ~/ 1000;
      await db.insert(Profile.table, {
        ProfileColumns.id.value: 1,
        ProfileColumns.name.value: 'Idle Refresh User',
        ProfileColumns.height.value: 175,
        ProfileColumns.gender.value: Gender.female.value,
        ProfileColumns.birthdate.value: 19950101,
        ProfileColumns.createdAt.value: now,
        ProfileColumns.updatedAt.value: now,
      });
      await db.insert(System.table, {
        SystemColumns.id.value: 1,
        SystemColumns.profileId.value: 1,
        SystemColumns.units.value: Units.metric.value,
        SystemColumns.theme.value: ThemeType.system.value,
        SystemColumns.initialSetup.value: SetUpStatus.completed.value,
        SystemColumns.notificationsOn.value: 0,
        SystemColumns.createdAt.value: now,
        SystemColumns.updatedAt.value: now,
      });

      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.googleDrive: FakeBackupDestination(
            BackupProvider.googleDrive,
          ),
        },
        nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        isIos: false,
      );

      final cubit = BackupCubit(backupRepository: repo);
      addTearDown(cubit.close);

      await cubit.loadBackupConfig();
      await cubit.toggleBackupsOn(true);
      expect(cubit.state.config?.lastCompletedBackup, isNull);

      final bgResult = await repo.runScheduledBackupIfDue(
        isBackground: true,
        nativeLockAlreadyHeld: true,
      );
      expect(bgResult.isOk(), isTrue);
      expect(cubit.state.config?.lastCompletedBackup, isNull);

      await cubit.refreshBackupConfigIfIdle();
      expect(cubit.state.isLoadingConfig, isFalse);
      expect(cubit.state.config?.lastCompletedBackup, isNotNull);
    });

    test('handleAppResumed refreshes completed background backup without acquiring lock', () async {
      final db = await DatabaseHelper().db;
      final now =
          DateTime.utc(2026, 12, 20, 12, 0).millisecondsSinceEpoch ~/ 1000;
      await db.insert(Profile.table, {
        ProfileColumns.id.value: 1,
        ProfileColumns.name.value: 'Resume Perf User',
        ProfileColumns.height.value: 175,
        ProfileColumns.gender.value: Gender.female.value,
        ProfileColumns.birthdate.value: 19950101,
        ProfileColumns.createdAt.value: now,
        ProfileColumns.updatedAt.value: now,
      });
      await db.insert(System.table, {
        SystemColumns.id.value: 1,
        SystemColumns.profileId.value: 1,
        SystemColumns.units.value: Units.metric.value,
        SystemColumns.theme.value: ThemeType.system.value,
        SystemColumns.initialSetup.value: SetUpStatus.completed.value,
        SystemColumns.notificationsOn.value: 0,
        SystemColumns.createdAt.value: now,
        SystemColumns.updatedAt.value: now,
      });

      final schedulerClient = FakeBackupSchedulerClient();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.googleDrive: FakeBackupDestination(
            BackupProvider.googleDrive,
          ),
        },
        nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        isIos: false,
      );

      final cubit = BackupCubit(backupRepository: repo);
      addTearDown(cubit.close);

      await cubit.loadBackupConfig();
      await cubit.toggleBackupsOn(true);
      expect(cubit.state.config?.lastCompletedBackup, isNull);

      final bgResult = await repo.runScheduledBackupIfDue(
        isBackground: true,
        nativeLockAlreadyHeld: true,
      );
      expect(bgResult.isOk(), isTrue);
      expect(cubit.state.config?.lastCompletedBackup, isNull);

      schedulerClient.lockAcquireCalls = 0;
      await cubit.handleAppResumed();
      expect(cubit.state.isRunningScheduledBackup, isFalse);
      expect(cubit.state.config?.lastCompletedBackup, isNotNull);
      expect(schedulerClient.lockAcquireCalls, 0);
    });
  });
}
