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
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;
  late LocalFileStorageService storage;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mft_storage_test_');
    storage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'savePictureBytes saves inside pictures dir and returns relative filename',
    () async {
      final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      final uri = await storage.savePictureBytes(bytes, prefix: 'equip!@#');

      expect(p.isRelative(uri), isTrue);
      expect(uri, startsWith('equip____'));
      expect(uri, endsWith('.jpg'));
      expect(await storage.pictureExists(uri), isTrue);

      final resolved = await storage.resolvePictureFile(uri);
      expect(resolved, isNotNull);
      expect(await resolved!.readAsBytes(), bytes);
    },
  );

  test('resolvePictureFile rejects empty strings and path traversal', () async {
    expect(await storage.resolvePictureFile(''), isNull);
    expect(await storage.resolvePictureFile('   '), isNull);
    expect(await storage.resolvePictureFile('../outside.jpg'), isNull);
    expect(await storage.resolvePictureFile('sub/../../outside.jpg'), isNull);
  });

  test('resolvePictureFile rejects absolute paths outside pictures root and allows inside', () async {
    final externalFile = File(p.join(tempDir.path, 'outside.jpg'));
    await externalFile.writeAsBytes([1, 2, 3]);
    expect(await storage.resolvePictureFile(externalFile.path), isNull);

    final savedUri = await storage.savePictureBytes(
      Uint8List.fromList([4, 5, 6]),
      prefix: 'inside',
    );
    final picturesDir = await storage.getPicturesDirectory();
    final insideAbsPath = p.join(picturesDir.path, savedUri);
    final resolved = await storage.resolvePictureFile(insideAbsPath);
    expect(resolved, isNotNull);
    expect(await resolved!.readAsBytes(), [4, 5, 6]);
  });

  test(
    'deletePicture deletes managed file and refuses external files',
    () async {
      final externalFile = File(p.join(tempDir.path, 'outside.jpg'));
      await externalFile.writeAsBytes([9, 9, 9]);

      final savedUri = await storage.savePictureBytes(
        Uint8List.fromList([10, 20, 30]),
        prefix: 'test',
      );
      expect(await storage.pictureExists(savedUri), isTrue);

      expect(await storage.deletePicture(externalFile.path), isFalse);
      expect(await externalFile.exists(), isTrue);

      expect(await storage.deletePicture(savedUri), isTrue);
      expect(await storage.pictureExists(savedUri), isFalse);
      expect(await storage.deletePicture(savedUri), isFalse);
    },
  );

  test(
    'getExportsDirectory creates exports folder under base directory',
    () async {
      final exportsDir = await storage.getExportsDirectory();
      expect(await exportsDir.exists(), isTrue);
      expect(
        exportsDir.path,
        p.join(tempDir.path, LocalFileStorageService.exportsFolderName),
      );
    },
  );

  test(
    'saveExportJson writes UTF-8 JSON inside exports dir with sanitized prefix',
    () async {
      const payload =
          '{"latest_migration_data":{"version":1},"tables_data":{}}';
      final file = await storage.saveExportJson(
        payload,
        prefix: 'backup!export@#',
      );

      final exportsDir = await storage.getExportsDirectory();
      expect(p.dirname(file.path), exportsDir.path);
      final fileName = p.basename(file.path);
      expect(fileName, startsWith('backup_export___'));
      expect(fileName, endsWith('.json'));
      expect(await file.exists(), isTrue);
      expect(await file.readAsString(), payload);
    },
  );

  test('getExportsDirectory and saveExportJson mark exports dir and file excluded from backup', () async {
    final excludedPaths = <String>[];
    final guardedStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      backupExclusionHandler: (entity) async {
        expect(await entity.exists(), isTrue);
        excludedPaths.add(entity.path);
      },
    );

    final file = await guardedStorage.saveExportJson('{"ok":true}');
    final expectedExportsDir = p.join(
      tempDir.path,
      LocalFileStorageService.exportsFolderName,
    );

    expect(excludedPaths, [expectedExportsDir, file.path]);
  });

  test('saveExportJson aborts without writing file if exports dir backup exclusion fails', () async {
    final guardedStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      backupExclusionHandler: (entity) async {
        throw StateError('failed to exclude');
      },
    );

    await expectLater(
      () => guardedStorage.saveExportJson('{"ok":true}'),
      throwsStateError,
    );

    final exportsDir = Directory(
      p.join(tempDir.path, LocalFileStorageService.exportsFolderName),
    );
    expect(await exportsDir.list().isEmpty, isTrue);
  });

  test(
    'saveExportJson deletes written file if per-file backup exclusion fails',
    () async {
      final guardedStorage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        backupExclusionHandler: (entity) async {
          if (entity is File) {
            throw StateError('failed to exclude file');
          }
        },
      );

      await expectLater(
        () => guardedStorage.saveExportJson('{"ok":true}'),
        throwsStateError,
      );

      final exportsDir = Directory(
        p.join(tempDir.path, LocalFileStorageService.exportsFolderName),
      );
      expect(await exportsDir.list().isEmpty, isTrue);
    },
  );

  test('Android backup rules exclude app_flutter/exports across legacy, cloud-backup, and device-transfer', () async {
    final legacyRules = await File(
      'android/app/src/main/res/xml/backup_rules.xml',
    ).readAsString();
    final extractionRules = await File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsString();

    expect(
      legacyRules,
      contains('<exclude domain="root" path="app_flutter/exports" />'),
    );
    expect(
      RegExp(r'<exclude domain="root" path="app_flutter/exports" />')
          .allMatches(extractionRules)
          .length,
      2,
    );
  });

  test('presentExportFile delegates to fileExportHandler and returns its completion state', () async {
    File? presentedFile;
    final approvingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (file) async {
        presentedFile = file;
        return true;
      },
    );
    final cancellingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (file) async => false,
    );

    final saved = await approvingStorage.saveExportJson('{"ok":true}');
    expect(await approvingStorage.presentExportFile(saved), isTrue);
    expect(presentedFile?.path, saved.path);
    expect(await cancellingStorage.presentExportFile(saved), isFalse);
  });

  test('cleanupExportFiles prunes prior exports or clears directory when keepFile is omitted', () async {
    final first = await storage.saveExportJson('{"first":true}');
    final second = await storage.saveExportJson('{"second":true}');

    expect(await first.exists(), isTrue);
    expect(await second.exists(), isTrue);

    await storage.cleanupExportFiles(keepFile: second);
    expect(await first.exists(), isFalse);
    expect(await second.exists(), isTrue);

    await storage.cleanupExportFiles();
    expect(await second.exists(), isFalse);
    final exportsDir = await storage.getExportsDirectory();
    expect(await exportsDir.list().isEmpty, isTrue);
  });

  test('saveExportSnapshot stages .db file inside exports dir with sanitized prefix and backup exclusion', () async {
    final excludedPaths = <String>[];
    final guardedStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      backupExclusionHandler: (entity) async {
        expect(await entity.exists(), isTrue);
        excludedPaths.add(entity.path);
      },
    );

    final file = await guardedStorage.saveExportSnapshot((
      destinationPath,
    ) async {
      expect(await File(destinationPath).exists(), isFalse);
      await File(destinationPath).writeAsBytes([1, 2, 3, 4]);
    }, prefix: 'db!snap@#');

    final exportsDir = await guardedStorage.getExportsDirectory();
    expect(p.dirname(file.path), exportsDir.path);
    final fileName = p.basename(file.path);
    expect(fileName, startsWith('db_snap___'));
    expect(fileName, endsWith('.db'));
    expect(await file.readAsBytes(), [1, 2, 3, 4]);
    expect(excludedPaths.first, exportsDir.path);
    expect(excludedPaths, contains(file.path));
  });

  test('saveExportSnapshot deletes partial file when writer or per-file backup exclusion fails', () async {
    await expectLater(
      () => storage.saveExportSnapshot((destinationPath) async {
        await File(destinationPath).writeAsBytes([1, 2, 3]);
        throw StateError('snapshot write failed');
      }),
      throwsStateError,
    );

    final exportsDir = await storage.getExportsDirectory();
    expect(await exportsDir.list().isEmpty, isTrue);

    final guardedStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      backupExclusionHandler: (entity) async {
        if (entity is File) {
          throw StateError('failed to exclude snapshot file');
        }
      },
    );

    await expectLater(
      () => guardedStorage.saveExportSnapshot((destinationPath) async {
        await File(destinationPath).writeAsBytes([4, 5, 6]);
      }),
      throwsStateError,
    );
    expect(await exportsDir.list().isEmpty, isTrue);
  });

  test('Android backup rules exclude app_flutter/imports across legacy, cloud-backup, and device-transfer', () async {
    final legacyRules = await File(
      'android/app/src/main/res/xml/backup_rules.xml',
    ).readAsString();
    final extractionRules = await File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsString();

    expect(
      legacyRules,
      contains('<exclude domain="root" path="app_flutter/imports" />'),
    );
    expect(
      RegExp(r'<exclude domain="root" path="app_flutter/imports" />')
          .allMatches(extractionRules)
          .length,
      2,
    );
  });

  test('pickImportJsonFile stages file with backup exclusion and cleans up on cancel or failure', () async {
    final excludedPaths = <String>[];
    final pickingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      backupExclusionHandler: (entity) async {
        expect(await entity.exists(), isTrue);
        excludedPaths.add(entity.path);
      },
      fileImportHandler: (destinationFile) async {
        await destinationFile.writeAsString('{"ok":true}');
        return true;
      },
    );

    final picked = await pickingStorage.pickImportJsonFile();
    expect(picked, isNotNull);
    expect(await picked!.readAsString(), '{"ok":true}');
    final importsDir = await pickingStorage.getImportsDirectory();
    expect(p.dirname(picked.path), importsDir.path);
    expect(excludedPaths, containsAll([importsDir.path, picked.path]));

    await pickingStorage.cleanupImportFiles(directory: importsDir);
    expect(await picked.exists(), isFalse);

    final cancellingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileImportHandler: (destinationFile) async {
        await destinationFile.writeAsString('partial');
        return false;
      },
    );
    expect(await cancellingStorage.pickImportJsonFile(), isNull);
    expect(await importsDir.list().isEmpty, isTrue);

    final failingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileImportHandler: (destinationFile) async {
        await destinationFile.writeAsString('partial');
        throw StateError('picker failed');
      },
    );
    await expectLater(
      () => failingStorage.pickImportJsonFile(),
      throwsStateError,
    );
    expect(await importsDir.list().isEmpty, isTrue);
  });

  test('saveExportBytes saves binary backup with requested extension and backup exclusion', () async {
    final excludedPaths = <String>[];
    final guardedStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      backupExclusionHandler: (entity) async {
        expect(await entity.exists(), isTrue);
        excludedPaths.add(entity.path);
      },
    );

    final bytes = Uint8List.fromList([0x4D, 0x46, 0x54, 0x42, 1, 3]);
    final file = await guardedStorage.saveExportBytes(
      bytes,
      extension: 'emftbackup',
      prefix: 'enc_backup',
    );
    final exportsDir = await guardedStorage.getExportsDirectory();

    expect(p.dirname(file.path), exportsDir.path);
    expect(p.basename(file.path), startsWith('enc_backup_'));
    expect(p.basename(file.path), endsWith('.emftbackup'));
    expect(await file.readAsBytes(), bytes);
    expect(excludedPaths, containsAll([exportsDir.path, file.path]));
  });

  test(
    'pickImportBackupFile preserves original filename and cleans up on cancel',
    () async {
      final pickingStorage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        backupFileImportHandler: (destinationFile) async {
          await destinationFile.writeAsBytes([1, 2, 3, 4]);
          return 'my_backup.emftbackup';
        },
      );

      final staged = await pickingStorage.pickImportBackupFile();
      expect(staged, isNotNull);
      expect(staged!.originalFileName, 'my_backup.emftbackup');
      expect(await staged.file.readAsBytes(), [1, 2, 3, 4]);

      final importsDir = await pickingStorage.getImportsDirectory();
      await pickingStorage.cleanupImportFiles(directory: importsDir);
      expect(await staged.file.exists(), isFalse);

      final cancellingStorage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        backupFileImportHandler: (destinationFile) async {
          await destinationFile.writeAsBytes([9, 9]);
          return null;
        },
      );
      expect(await cancellingStorage.pickImportBackupFile(), isNull);
      expect(await importsDir.list().isEmpty, isTrue);

      final legacyBoolStorage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        fileImportHandler: (destinationFile) async {
          await destinationFile.writeAsString('{"ok":true}');
          return true;
        },
      );
      final legacyStaged = await legacyBoolStorage.pickImportBackupFile();
      expect(legacyStaged, isNotNull);
      expect(legacyStaged!.originalFileName, endsWith('.json'));
    },
  );
}
