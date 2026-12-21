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
import 'package:path/path.dart' as p;

import '../../support/backup_test_fakes.dart';

import 'package:myfitnesstale/src/data/services/backup/backup_destination.dart';
import 'package:myfitnesstale/src/data/services/backup/icloud_backup_destination.dart';
import 'package:myfitnesstale/src/data/services/backup/local_folder_backup_destination.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';

class _FakeICloudBackupClient implements ICloudBackupClient {
  bool available = true;
  final List<Map<String, dynamic>> files = [];
  final List<String> deletedIds = [];

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<Map<String, dynamic>> uploadFile({
    required String sourcePath,
    required String fileName,
  }) async {
    return {'id': fileName, 'sizeBytes': await File(sourcePath).length()};
  }

  @override
  Future<List<Map<String, dynamic>>> listFiles({
    bool includeCloudDiscovery = true,
  }) async => files;

  @override
  Future<void> downloadFile({
    required String remoteId,
    required String destinationPath,
  }) async {
    await File(destinationPath).writeAsBytes([1, 2, 3]);
  }

  @override
  Future<void> deleteFiles({required List<String> remoteIds}) async {
    deletedIds.addAll(remoteIds);
  }
}

class _FakeLocalFolderClient implements LocalFolderBackupClient {
  Map<String, dynamic>? pickedFolder;
  bool accessible = true;
  final List<String> deletedRefs = [];
  String? lastFolderRef;

  @override
  Future<Map<String, dynamic>?> pickFolder() async => pickedFolder;

  @override
  Future<bool> isFolderAccessible({required String folderRef}) async {
    lastFolderRef = folderRef;
    return accessible;
  }

  @override
  Future<Map<String, dynamic>> writeFile({
    required String folderRef,
    required String sourcePath,
    required String fileName,
  }) async {
    lastFolderRef = folderRef;
    return {
      'id': 'doc-$fileName',
      'sizeBytes': await File(sourcePath).length(),
    };
  }

  @override
  Future<List<Map<String, dynamic>>> listFiles({
    required String folderRef,
  }) async {
    lastFolderRef = folderRef;
    return const [];
  }

  @override
  Future<void> deleteFiles({
    required String folderRef,
    required List<String> fileRefs,
  }) async {
    deletedRefs.addAll(fileRefs);
  }

  @override
  Future<void> releaseFolder({required String folderRef}) async {}
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('icloud_local_dest_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ICloudBackupDestination', () {
    test(
      'connect throws icloudUnavailable when iCloud is signed out',
      () async {
        final client = _FakeICloudBackupClient()..available = false;
        final dest = ICloudBackupDestination(client: client);

        await expectLater(
          dest.connect,
          throwsA(
            isA<BackupDestinationException>().having(
              (e) => e.code,
              'code',
              BackupErrorCode.icloudUnavailable,
            ),
          ),
        );
      },
    );

    test('uploadBackup and listBackups map managed files', () async {
      final client = _FakeICloudBackupClient()
        ..files.addAll([
          {
            'id': 'my_fitness_tale_backup_20261216_010000.umftbackup',
            'fileName': 'my_fitness_tale_backup_20261216_010000.umftbackup',
            'sizeBytes': 512,
            'modifiedAtMs': 1765846800000,
            'isDownloaded': false,
          },
          {
            'id': 'ignore.txt',
            'fileName': 'ignore.txt',
            'sizeBytes': 10,
            'modifiedAtMs': 1765846800000,
          },
        ]);

      final staged = File(p.join(tempDir.path, 'test.umftbackup'));
      await staged.writeAsBytes([10, 20, 30]);

      final dest = ICloudBackupDestination(client: client);
      final uploaded = await dest.uploadBackup(
        stagedFile: staged,
        fileName: 'my_fitness_tale_backup_20261216_010000.umftbackup',
        encrypted: false,
        schemaVersion: 1,
      );
      expect(uploaded.sizeBytes, 3);

      final listed = await dest.listBackups();
      expect(listed, hasLength(1));
      expect(listed.first.isDownloaded, isFalse);
      expect(listed.first.isEncrypted, isFalse);
    });
  });

  group('LocalFolderBackupDestination', () {
    test(
      'iOS connect stages bookmark until committed and disconnect clears it',
      () async {
        final storage = InMemoryFlutterSecureStorage();
        final secure = SecureStorageService(storage: storage);
        final client = _FakeLocalFolderClient()
          ..pickedFolder = {
            'uri': 'ios_bookmark',
            'bookmark': 'base64-bookmark-data',
            'displayName': 'Fitness Backups',
          };
        final dest = LocalFolderBackupDestination(
          client: client,
          secureStorageService: secure,
          isIos: true,
        );

        final setup = await dest.connect();
        expect(
          LocalFolderBackupDestination.isStagedIosBookmarkUri(
            setup.destinationUri,
          ),
          isTrue,
        );
        expect(setup.destinationLabel, 'Fitness Backups');
        // Staged bookmark must not overwrite Keychain before commit.
        expect(
          storage.data[SecureStorageService.localBackupFolderBookmarkKey],
          isNull,
        );
        expect(dest.hasStagedBookmark, isTrue);
        // Unrelated committed URI does not see the staged bookmark.
        expect(
          await dest.isAvailable(
            destinationUri: LocalFolderBackupDestination.iosBookmarkUri,
          ),
          isFalse,
        );
        expect(
          await dest.isAvailable(destinationUri: setup.destinationUri),
          isTrue,
        );
        expect(client.lastFolderRef, 'base64-bookmark-data');

        final commit = await dest.commitStagedBookmark(
          expectedToken: setup.destinationUri,
        );
        expect(commit.committed, isTrue);
        expect(commit.previousBookmark, isNull);
        expect(
          storage.data[SecureStorageService.localBackupFolderBookmarkKey],
          'base64-bookmark-data',
        );

        await dest.disconnect();
        expect(
          storage.data[SecureStorageService.localBackupFolderBookmarkKey],
          isNull,
        );
      },
    );

    test(
      'Android uploadBackup throws folderAccessLost on platform error',
      () async {
        final storage = InMemoryFlutterSecureStorage();
        final secure = SecureStorageService(storage: storage);
        final client = _FailingLocalFolderClient();
        final dest = LocalFolderBackupDestination(
          client: client,
          secureStorageService: secure,
          isIos: false,
        );
        final staged = File(p.join(tempDir.path, 'test.emftbackup'));
        await staged.writeAsBytes([1, 2, 3]);

        await expectLater(
          () => dest.uploadBackup(
            stagedFile: staged,
            fileName: 'my_fitness_tale_backup_20261216_010000.emftbackup',
            encrypted: true,
            schemaVersion: 1,
            destinationUri: 'content://tree/abc',
          ),
          throwsA(
            isA<BackupDestinationException>().having(
              (e) => e.code,
              'code',
              BackupErrorCode.folderAccessLost,
            ),
          ),
        );
      },
    );
  });
}

class _FailingLocalFolderClient extends _FakeLocalFolderClient {
  @override
  Future<Map<String, dynamic>> writeFile({
    required String folderRef,
    required String sourcePath,
    required String fileName,
  }) async {
    throw PlatformException(
      code: 'FOLDER_ACCESS_LOST',
      message: 'Permission revoked',
    );
  }
}
