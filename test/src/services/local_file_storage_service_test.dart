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
}
