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
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_destination.dart';
import 'package:myfitnesstale/src/data/services/backup/google_drive_backup_destination.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';

class _FakeGoogleDriveAuthClient implements GoogleDriveAuthClient {
  int authorizeCalls = 0;
  int clearTokenCalls = 0;
  List<GoogleDriveAuthResult> responses;

  _FakeGoogleDriveAuthClient(this.responses);

  @override
  Future<GoogleDriveAuthResult> authorize({required bool interactive}) async {
    authorizeCalls++;
    if (responses.length == 1) {
      return responses.first;
    }
    return responses.removeAt(0);
  }

  @override
  Future<void> clearToken({String? token}) async {
    clearTokenCalls++;
  }
}

Matcher _throwsDriveError(BackupErrorCode code) => throwsA(
  isA<BackupDestinationException>().having((e) => e.code, 'code', code),
);

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('gdrive_dest_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('connect creates backup folder when none exists', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    var createdFolder = false;
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
        return http.Response(jsonEncode({'files': []}), 200);
      }
      if (request.method == 'POST' && request.url.path == '/drive/v3/files') {
        createdFolder = true;
        return http.Response(jsonEncode({'id': 'folder-abc'}), 200);
      }
      return http.Response('Not Found', 404);
    });

    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );
    final setup = await dest.connect();

    expect(createdFolder, isTrue);
    expect(setup.cancelled, isFalse);
    expect(setup.destinationUri, 'folder-abc');
    expect(
      setup.destinationLabel,
      GoogleDriveBackupDestination.backupFolderName,
    );
  });

  test(
    'uploadBackup recreates folder on 404 and retries once on 401',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'expired-token'),
        const GoogleDriveAuthResult(accessToken: 'fresh-token'),
      ]);

      var uploadAttempts = 0;
      final client = MockClient((request) async {
        if (request.headers['Authorization'] == 'Bearer expired-token') {
          return http.Response('Unauthorized', 401);
        }
        if (request.method == 'GET' &&
            request.url.path == '/drive/v3/files/stale-folder') {
          return http.Response(
            jsonEncode({'id': 'stale-folder', 'trashed': false}),
            200,
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          uploadAttempts++;
          if (uploadAttempts == 1) {
            return http.Response('Folder missing', 404);
          }
          return http.Response(
            '',
            200,
            headers: const {
              'location': 'https://www.googleapis.com/upload/session/1',
            },
          );
        }
        if (request.method == 'PUT' &&
            request.url.path == '/upload/session/1') {
          return http.Response(
            jsonEncode({
              'id': 'file-99',
              'name': 'my_fitness_tale_backup_20261216_010000.emftbackup',
              'size': '128',
            }),
            200,
          );
        }
        if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
          return http.Response(jsonEncode({'files': []}), 200);
        }
        if (request.method == 'POST' && request.url.path == '/drive/v3/files') {
          return http.Response(jsonEncode({'id': 'recreated-folder'}), 200);
        }
        return http.Response(
          'Unexpected ${request.method} ${request.url}',
          500,
        );
      });

      final staged = File(p.join(tempDir.path, 'backup.emftbackup'));
      await staged.writeAsBytes(Uint8List.fromList([1, 2, 3, 4]));

      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
      );
      final uploaded = await dest.uploadBackup(
        stagedFile: staged,
        fileName: 'my_fitness_tale_backup_20261216_010000.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        destinationUri: 'stale-folder',
      );

      expect(auth.clearTokenCalls, 1);
      expect(uploadAttempts, 2);
      expect(uploaded.remoteFileId, 'file-99');
      expect(uploaded.destinationUri, 'recreated-folder');
      expect(uploaded.sizeBytes, 128);
    },
  );

  test(
    'listBackups filters managed backup files and parses metadata',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      final client = MockClient((request) async {
        if (request.url.queryParameters['q']?.contains('mft_backup_folder') ==
            true) {
          return http.Response(
            jsonEncode({
              'files': [
                {'id': 'folder-1'},
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'files': [
              {
                'id': 'f-1',
                'name': 'my_fitness_tale_backup_20261216_020000.emftbackup',
                'size': '1024',
                'modifiedTime': '2026-12-16T02:00:00Z',
                'appProperties': {'mft_encrypted': 'true'},
              },
              {
                'id': 'f-ignored',
                'name': 'unrelated.txt',
                'size': '10',
                'modifiedTime': '2026-12-16T01:00:00Z',
              },
            ],
          }),
          200,
        );
      });

      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
      );
      final list = await dest.listBackups(interactiveAuth: true);
      expect(list, hasLength(1));
      expect(list.first.id, 'f-1');
      expect(list.first.isEncrypted, isTrue);
      expect(list.first.sizeBytes, 1024);
    },
  );

  test('downloadBackup enforces maxCompressedFileBytes limit', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    final client = MockClient.streaming((request, bodyStream) async {
      final oversized = Uint8List(BackupBinaryCodec.maxCompressedFileBytes + 1);
      return http.StreamedResponse(Stream.value(oversized), 200);
    });

    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );
    final target = File(p.join(tempDir.path, 'oversized.emftbackup'));
    final file = RemoteBackupFileDto(
      id: 'f-big',
      fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
      sizeBytes: BackupBinaryCodec.maxCompressedFileBytes + 1,
      modifiedAt: DateTime.utc(2026, 12, 16),
      isEncrypted: true,
    );

    await expectLater(
      () => dest.downloadBackup(file: file, destinationFile: target),
      _throwsDriveError(BackupErrorCode.unknown),
    );
    expect(await target.exists(), isFalse);
  });

  test(
    'isManagedBackupFileName rejects path traversal and non-backup names',
    () {
      expect(
        isManagedBackupFileName(
          'my_fitness_tale_backup_20261216_010000.emftbackup',
        ),
        isTrue,
      );
      expect(
        isManagedBackupFileName(
          'my_fitness_tale_backup_20261216_010000.umftbackup',
        ),
        isTrue,
      );
      expect(isManagedBackupFileName('../secret.emftbackup'), isFalse);
      expect(isManagedBackupFileName('dir/file.emftbackup'), isFalse);
      expect(isManagedBackupFileName(r'dir\file.emftbackup'), isFalse);
      expect(isManagedBackupFileName('notes.txt'), isFalse);
    },
  );

  test(
    'uploadBackup initiates resumable session and handles non-JSON 200 error',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      final staged = File(
        p.join(
          tempDir.path,
          'my_fitness_tale_backup_20261216_030000.umftbackup',
        ),
      );
      await staged.writeAsBytes([1, 2, 3, 4, 5], flush: true);

      String? uploadedBody;
      var returnInvalidJsonOnUpload = true;
      final client = MockClient((request) async {
        if (request.url.path == '/drive/v3/files' && request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'files': [
                {'id': 'folder-1', 'name': 'My Fitness Tale Backups'},
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/upload/drive/v3/files' &&
            request.method == 'POST') {
          uploadedBody = request.body;
          return http.Response(
            '',
            200,
            headers: const {
              'location': 'https://www.googleapis.com/upload/session/abc',
            },
          );
        }
        if (request.url.path == '/upload/session/abc' &&
            request.method == 'PUT') {
          if (returnInvalidJsonOnUpload) {
            return http.Response('<html>Bad Gateway</html>', 200);
          }
          return http.Response(
            jsonEncode({
              'id': 'uploaded-1',
              'name': 'my_fitness_tale_backup_20261216_030000.umftbackup',
              'size': '5',
            }),
            200,
          );
        }
        return http.Response('unexpected', 500);
      });

      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
      );

      await expectLater(
        () => dest.uploadBackup(
          stagedFile: staged,
          fileName: 'my_fitness_tale_backup_20261216_030000.umftbackup',
          encrypted: false,
          schemaVersion: 1,
        ),
        throwsA(isA<BackupDestinationException>()),
      );

      returnInvalidJsonOnUpload = false;
      final uploaded = await dest.uploadBackup(
        stagedFile: staged,
        fileName: 'my_fitness_tale_backup_20261216_030000.umftbackup',
        encrypted: false,
        schemaVersion: 1,
      );
      expect(uploaded.remoteFileId, 'uploaded-1');
      expect(uploadedBody, contains('folder-1'));
      expect(
        uploadedBody,
        contains('my_fitness_tale_backup_20261216_030000.umftbackup'),
      );
    },
  );

  test('listBackups returns mutable empty list when folder does not exist and rejects unsafe folderId', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
        return http.Response(jsonEncode({'files': []}), 200);
      }
      return http.Response('unexpected', 500);
    });
    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );

    final emptyFiles = await dest.listBackups();
    expect(emptyFiles, isEmpty);
    expect(
      () => emptyFiles.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt)),
      returnsNormally,
    );

    final safeFiles = await dest.listBackups(destinationUri: "bad'folder");
    expect(safeFiles, isEmpty);
  });

  test('disconnect revokes OAuth token and deleteBackups prunes concurrently with single auth', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-abc'),
    ]);
    var revoked = false;
    final deletedIds = <String>[];
    final client = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.host == 'oauth2.googleapis.com' &&
          request.url.path == '/revoke') {
        revoked = request.body.contains('token=token-abc');
        return http.Response('', 200);
      }
      if (request.method == 'DELETE' &&
          request.url.path.startsWith('/drive/v3/files/')) {
        deletedIds.add(request.url.pathSegments.last);
        return http.Response('', 204);
      }
      return http.Response('unexpected', 500);
    });
    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );

    await dest.deleteBackups(remoteFileIds: ['f1', 'f2', 'f3']);
    expect(deletedIds, unorderedEquals(['f1', 'f2', 'f3']));
    expect(auth.authorizeCalls, 1);

    await dest.disconnect();
    expect(revoked, isTrue);
    expect(auth.clearTokenCalls, 1);
  });

  test('rejects invalid remoteFileId containing path traversal', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    final client = MockClient((_) async => http.Response('unexpected', 500));
    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );

    await expectLater(
      () => dest.deleteBackups(remoteFileIds: const ['..']),
      _throwsDriveError(BackupErrorCode.unknown),
    );
    await expectLater(
      () => dest.downloadBackup(
        file: RemoteBackupFileDto(
          id: '../secret',
          fileName: 'my_fitness_tale_backup_20261216_010000.umftbackup',
          sizeBytes: 10,
          modifiedAt: DateTime.utc(2026, 12, 16),
          isEncrypted: false,
        ),
        destinationFile: File(p.join(tempDir.path, 'out.umftbackup')),
      ),
      _throwsDriveError(BackupErrorCode.unknown),
    );
  });

  test(
    'distinguishes 403 rateLimitExceeded from storageQuotaExceeded',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      var call = 0;
      final client = MockClient((request) async {
        call++;
        if (call == 1) {
          return http.Response(
            '{"error":{"message":"Quota exceeded for quota metric"}}',
            403,
          );
        }
        if (call == 2) {
          return http.Response(
            '{"error":{"errors":[{"reason":"rateLimitExceeded"}]}}',
            403,
          );
        }
        return http.Response(
          '{"error":{"errors":[{"reason":"storageQuotaExceeded"}]}}',
          403,
        );
      });
      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
      );

      await expectLater(
        () => dest.deleteBackups(remoteFileIds: const ['file1']),
        _throwsDriveError(BackupErrorCode.unknown),
      );
      await expectLater(
        () => dest.deleteBackups(remoteFileIds: const ['file2']),
        _throwsDriveError(BackupErrorCode.networkError),
      );
      await expectLater(
        () => dest.deleteBackups(remoteFileIds: const ['file3']),
        _throwsDriveError(BackupErrorCode.storageFull),
      );
    },
  );

  test('uploadBackup uploads directly to valid destinationUri without GET folder verification', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    var getCalls = 0;
    var postUploadCalls = 0;
    final client = MockClient((request) async {
      if (request.method == 'GET') {
        getCalls++;
        return http.Response('unexpected GET', 500);
      }
      if (request.method == 'POST' &&
          request.url.path == '/upload/drive/v3/files') {
        postUploadCalls++;
        return http.Response(
          '',
          200,
          headers: const {
            'location': 'https://www.googleapis.com/upload/session/direct',
          },
        );
      }
      if (request.method == 'PUT' &&
          request.url.path == '/upload/session/direct') {
        return http.Response(
          jsonEncode({
            'id': 'uploaded-1',
            'name': 'my_fitness_tale_backup_20261216_010000.umftbackup',
            'size': '3',
          }),
          200,
        );
      }
      return http.Response('unexpected', 500);
    });
    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );
    final staged = File(p.join(tempDir.path, 'direct.umftbackup'));
    await staged.writeAsBytes([1, 2, 3]);

    final uploaded = await dest.uploadBackup(
      stagedFile: staged,
      fileName: 'my_fitness_tale_backup_20261216_010000.umftbackup',
      encrypted: false,
      schemaVersion: 1,
      destinationUri: 'folder-direct-123',
    );
    expect(uploaded.remoteFileId, 'uploaded-1');
    expect(getCalls, 0);
    expect(postUploadCalls, 1);
  });

  test(
    'downloadBackup times out when response stream stalls after headers',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      var cancelled = false;
      final controller = StreamController<List<int>>(
        onCancel: () {
          cancelled = true;
        },
      );
      final client = MockClient.streaming((request, bodyStream) async {
        return http.StreamedResponse(controller.stream, 200);
      });

      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
        requestTimeout: const Duration(milliseconds: 50),
      );
      final target = File(p.join(tempDir.path, 'stalled_headers.emftbackup'));
      final file = RemoteBackupFileDto(
        id: 'f-stall-headers',
        fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
        sizeBytes: 128,
        modifiedAt: DateTime.utc(2026, 12, 16),
        isEncrypted: true,
      );

      await expectLater(
        () => dest.downloadBackup(file: file, destinationFile: target),
        _throwsDriveError(BackupErrorCode.networkError),
      );
      expect(await target.exists(), isFalse);
      expect(cancelled, isTrue);
    },
  );

  test('downloadBackup times out when response stream stalls mid-body and deletes partial file', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    var cancelled = false;
    final controller = StreamController<List<int>>(
      onCancel: () {
        cancelled = true;
      },
    );
    final client = MockClient.streaming((request, bodyStream) async {
      scheduleMicrotask(() {
        controller.add([1, 2, 3, 4]);
      });
      return http.StreamedResponse(controller.stream, 200);
    });

    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
      requestTimeout: const Duration(milliseconds: 50),
    );
    final target = File(p.join(tempDir.path, 'stalled_body.emftbackup'));
    final file = RemoteBackupFileDto(
      id: 'f-stall-body',
      fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
      sizeBytes: 128,
      modifiedAt: DateTime.utc(2026, 12, 16),
      isEncrypted: true,
    );

    await expectLater(
      () => dest.downloadBackup(file: file, destinationFile: target),
      _throwsDriveError(BackupErrorCode.networkError),
    );
    expect(await target.exists(), isFalse);
    expect(cancelled, isTrue);
  });

  test(
    'downloadBackup succeeds across multiple chunks within per-chunk timeout',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      final controller = StreamController<List<int>>();
      final client = MockClient.streaming((request, bodyStream) async {
        unawaited(() async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          controller.add([1, 2]);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          controller.add([3, 4]);
          await Future<void>.delayed(const Duration(milliseconds: 20));
          controller.add([5, 6]);
          await controller.close();
        }());
        return http.StreamedResponse(controller.stream, 200);
      });

      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
        requestTimeout: const Duration(milliseconds: 50),
      );
      final target = File(p.join(tempDir.path, 'chunked.emftbackup'));
      final file = RemoteBackupFileDto(
        id: 'f-chunked',
        fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
        sizeBytes: 6,
        modifiedAt: DateTime.utc(2026, 12, 16),
        isEncrypted: true,
      );

      await dest.downloadBackup(file: file, destinationFile: target);
      expect(await target.readAsBytes(), [1, 2, 3, 4, 5, 6]);
    },
  );

  test('uploadBackup uploads in resumable chunks with Content-Range and resumes after 308', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    final receivedRanges = <String>[];
    final receivedBytes = <int>[];
    final client = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path == '/upload/drive/v3/files') {
        expect(request.url.queryParameters['uploadType'], 'resumable');
        expect(request.headers['X-Upload-Content-Length'], '10');
        return http.Response(
          '',
          200,
          headers: const {
            'location': 'https://www.googleapis.com/upload/session/chunked',
          },
        );
      }
      if (request.method == 'PUT' &&
          request.url.path == '/upload/session/chunked') {
        final range = request.headers['Content-Range']!;
        receivedRanges.add(range);
        receivedBytes.addAll(request.bodyBytes);
        if (receivedBytes.length < 10) {
          return http.Response(
            '',
            308,
            headers: {'range': 'bytes=0-${receivedBytes.length - 1}'},
          );
        }
        return http.Response(
          jsonEncode({
            'id': 'chunked-1',
            'name': 'my_fitness_tale_backup_20261216_020000.emftbackup',
            'size': '10',
          }),
          200,
        );
      }
      return http.Response('unexpected', 500);
    });

    final staged = File(p.join(tempDir.path, 'chunked_upload.emftbackup'));
    await staged.writeAsBytes([0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);

    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
      uploadChunkBytes: 4,
    );
    final uploaded = await dest.uploadBackup(
      stagedFile: staged,
      fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
      encrypted: true,
      schemaVersion: 1,
      destinationUri: 'folder-1',
    );
    expect(uploaded.remoteFileId, 'chunked-1');
    expect(receivedRanges, ['bytes 0-3/10', 'bytes 4-7/10', 'bytes 8-9/10']);
    expect(receivedBytes, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
  });

  test('uploadBackup times out cleanly when resumable chunk stalls', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    final client = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path == '/upload/drive/v3/files') {
        return http.Response(
          '',
          200,
          headers: const {
            'location': 'https://www.googleapis.com/upload/session/stall',
          },
        );
      }
      return Completer<http.Response>().future;
    });
    final staged = File(p.join(tempDir.path, 'stall_chunk.emftbackup'));
    await staged.writeAsBytes(Uint8List.fromList([1, 2, 3, 4]));

    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
      requestTimeout: const Duration(milliseconds: 50),
    );

    await expectLater(
      () => dest.uploadBackup(
        stagedFile: staged,
        fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        destinationUri: 'folder-1',
      ),
      _throwsDriveError(BackupErrorCode.networkError),
    );
  });

  test('maps 403 insufficientFilePermissions to authRequired', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    final client = MockClient(
      (_) async => http.Response(
        '{"error":{"errors":[{"reason":"insufficientFilePermissions"}]}}',
        403,
      ),
    );
    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );

    await expectLater(
      () => dest.deleteBackups(remoteFileIds: const ['file1']),
      _throwsDriveError(BackupErrorCode.authRequired),
    );
  });

  test(
    'uploadBackup resumes from offset 0 when 308 omits Range header',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      final receivedRanges = <String>[];
      var putCalls = 0;
      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          return http.Response(
            '',
            200,
            headers: const {
              'location': 'https://www.googleapis.com/upload/session/no-range',
            },
          );
        }
        if (request.method == 'PUT' &&
            request.url.path == '/upload/session/no-range') {
          putCalls++;
          receivedRanges.add(request.headers['Content-Range']!);
          if (putCalls == 1) {
            return http.Response('', 308);
          }
          if (putCalls == 2) {
            return http.Response(
              '',
              308,
              headers: const {'range': 'bytes=0-3'},
            );
          }
          return http.Response(
            jsonEncode({
              'id': 'resumed-zero-1',
              'name': 'my_fitness_tale_backup_20261216_020000.emftbackup',
              'size': '6',
            }),
            200,
          );
        }
        return http.Response('unexpected', 500);
      });

      final staged = File(p.join(tempDir.path, 'no_range_upload.emftbackup'));
      await staged.writeAsBytes([0, 1, 2, 3, 4, 5]);

      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
        uploadChunkBytes: 4,
      );
      final uploaded = await dest.uploadBackup(
        stagedFile: staged,
        fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        destinationUri: 'folder-1',
      );
      expect(uploaded.remoteFileId, 'resumed-zero-1');
      expect(receivedRanges, ['bytes 0-3/6', 'bytes 0-3/6', 'bytes 4-5/6']);
    },
  );

  test('uploadBackup fails with networkError when 308 repeatedly omits Range header', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    var putCalls = 0;
    final client = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path == '/upload/drive/v3/files') {
        return http.Response(
          '',
          200,
          headers: const {
            'location': 'https://www.googleapis.com/upload/session/stuck-308',
          },
        );
      }
      if (request.method == 'PUT' &&
          request.url.path == '/upload/session/stuck-308') {
        putCalls++;
        return http.Response('', 308);
      }
      return http.Response('unexpected', 500);
    });

    final staged = File(p.join(tempDir.path, 'stuck_308.emftbackup'));
    await staged.writeAsBytes([0, 1, 2, 3]);

    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
      uploadChunkBytes: 4,
    );

    await expectLater(
      () => dest.uploadBackup(
        stagedFile: staged,
        fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        destinationUri: 'folder-1',
      ),
      _throwsDriveError(BackupErrorCode.networkError),
    );
    expect(putCalls, 2);
  });

  test('uploadBackup finalizes without extra PUT when recovery status query returns 200 or 201', () async {
    Future<void> verifyStatusCode({
      required int statusCode,
      required bool throwClientError,
      required String expectedId,
    }) async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      var putCalls = 0;
      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          return http.Response(
            '',
            200,
            headers: {
              'location':
                  'https://www.googleapis.com/upload/session/$expectedId',
            },
          );
        }
        if (request.method == 'PUT' &&
            request.url.path == '/upload/session/$expectedId') {
          putCalls++;
          if (putCalls == 1) {
            if (throwClientError) {
              throw http.ClientException('lost final chunk response');
            }
            return http.Response('upstream error', 503);
          }
          expect(request.headers['Content-Range'], 'bytes */4');
          return http.Response(
            jsonEncode({
              'id': expectedId,
              'name': 'my_fitness_tale_backup_20261216_020000.emftbackup',
              'size': '4',
            }),
            statusCode,
          );
        }
        return http.Response('unexpected', 500);
      });

      final staged = File(p.join(tempDir.path, '$expectedId.emftbackup'));
      await staged.writeAsBytes([1, 2, 3, 4]);

      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
        uploadChunkBytes: 4,
      );
      final uploaded = await dest.uploadBackup(
        stagedFile: staged,
        fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        destinationUri: 'folder-1',
      );
      expect(uploaded.remoteFileId, expectedId);
      expect(uploaded.sizeBytes, 4);
      expect(putCalls, 2);
    }

    await verifyStatusCode(
      statusCode: 200,
      throwClientError: false,
      expectedId: 'recovered-200',
    );
    await verifyStatusCode(
      statusCode: 201,
      throwClientError: true,
      expectedId: 'recovered-201',
    );
  });

  test('connect recovers from 401 on cached token and retries with replacement token', () async {
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'expired-token'),
      const GoogleDriveAuthResult(accessToken: 'fresh-token'),
    ]);
    final client = MockClient((request) async {
      if (request.headers['Authorization'] == 'Bearer expired-token') {
        return http.Response('{"error":{"code":401}}', 401);
      }
      if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
        return http.Response(
          jsonEncode({
            'files': [
              {
                'id': 'folder-fresh',
                'appProperties': {'mft_backup_folder': 'true'},
              },
            ],
          }),
          200,
        );
      }
      return http.Response('unexpected', 500);
    });
    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );

    final setup = await dest.connect();
    expect(setup.cancelled, isFalse);
    expect(setup.destinationUri, 'folder-fresh');
    expect(auth.clearTokenCalls, 1);
    expect(auth.authorizeCalls, 2);

    // Cancelled replacement returns cancelled setup result.
    final cancelAuth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'expired-token-2'),
      const GoogleDriveAuthResult(cancelled: true),
    ]);
    final cancelDest = GoogleDriveBackupDestination(
      authClient: cancelAuth,
      httpClient: MockClient(
        (_) async => http.Response('{"error":{"code":401}}', 401),
      ),
    );
    final cancelledSetup = await cancelDest.connect();
    expect(cancelledSetup.cancelled, isTrue);
    expect(cancelAuth.clearTokenCalls, 1);
  });

  test(
    'uploadBackup terminates instead of looping on repeated 500 + 308 rewind',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      var putCalls = 0;
      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          return http.Response(
            '',
            200,
            headers: const {
              'location':
                  'https://www.googleapis.com/upload/session/rewind-loop',
            },
          );
        }
        if (request.method == 'PUT' &&
            request.url.path == '/upload/session/rewind-loop') {
          putCalls++;
          final range = request.headers['Content-Range']!;
          if (range == 'bytes */8') {
            return http.Response('', 308);
          }
          if (range == 'bytes 0-3/8') {
            return http.Response(
              '',
              308,
              headers: const {'range': 'bytes=0-3'},
            );
          }
          return http.Response('server error', 500);
        }
        return http.Response('unexpected', 500);
      });

      final staged = File(p.join(tempDir.path, 'rewind_loop.emftbackup'));
      await staged.writeAsBytes([0, 1, 2, 3, 4, 5, 6, 7]);
      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
        uploadChunkBytes: 4,
      );

      await expectLater(
        () => dest.uploadBackup(
          stagedFile: staged,
          fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
          encrypted: true,
          schemaVersion: 1,
          destinationUri: 'folder-1',
        ),
        _throwsDriveError(BackupErrorCode.networkError),
      );
      expect(putCalls, lessThan(20));
    },
  );

  test(
    '_queryResumableOffset 401 triggers token clear and auth retry',
    () async {
      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'stale-token'),
        const GoogleDriveAuthResult(accessToken: 'new-token'),
      ]);
      var statusCalls = 0;
      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          return http.Response(
            '',
            200,
            headers: const {
              'location': 'https://www.googleapis.com/upload/session/auth-401',
            },
          );
        }
        if (request.method == 'PUT' &&
            request.url.path == '/upload/session/auth-401') {
          if (request.headers['Authorization'] == 'Bearer stale-token') {
            if (request.headers['Content-Range'] == 'bytes */4') {
              statusCalls++;
              return http.Response('unauthorized', 401);
            }
            return http.Response('upstream error', 503);
          }
          return http.Response(
            jsonEncode({
              'id': 'after-401-id',
              'name': 'my_fitness_tale_backup_20261216_020000.emftbackup',
              'size': '4',
            }),
            200,
          );
        }
        return http.Response('unexpected', 500);
      });

      final staged = File(p.join(tempDir.path, 'auth_401.emftbackup'));
      await staged.writeAsBytes([1, 2, 3, 4]);
      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
        uploadChunkBytes: 4,
      );

      final uploaded = await dest.uploadBackup(
        stagedFile: staged,
        fileName: 'my_fitness_tale_backup_20261216_020000.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        destinationUri: 'folder-1',
      );
      expect(uploaded.remoteFileId, 'after-401-id');
      expect(statusCalls, 1);
      expect(auth.clearTokenCalls, 1);
    },
  );

  test(
    'uploadBackup translates second 404 to BackupDestinationException',
    () async {
      final staged = File(p.join(tempDir.path, 'second_404.emftbackup'));
      await staged.writeAsBytes(const [1, 2, 3, 4], flush: true);

      final auth = _FakeGoogleDriveAuthClient([
        const GoogleDriveAuthResult(accessToken: 'token-1'),
      ]);
      var initAttempts = 0;
      final client = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/upload/drive/v3/files') {
          initAttempts++;
          return http.Response('Folder not found', 404);
        }
        if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
          return http.Response(jsonEncode({'files': []}), 200);
        }
        if (request.method == 'POST' && request.url.path == '/drive/v3/files') {
          return http.Response(jsonEncode({'id': 'folder-recreated'}), 200);
        }
        return http.Response('Not Found', 404);
      });

      final dest = GoogleDriveBackupDestination(
        authClient: auth,
        httpClient: client,
      );

      await expectLater(
        () => dest.uploadBackup(
          stagedFile: staged,
          fileName: 'my_fitness_tale_backup_20261216_030000.emftbackup',
          encrypted: true,
          schemaVersion: 1,
          destinationUri: 'folder-1',
        ),
        _throwsDriveError(BackupErrorCode.networkError),
      );
      expect(initAttempts, 2);
    },
  );

  test('uploadBackup resets chunk retry budget after status recovery advances offset', () async {
    final staged = File(p.join(tempDir.path, 'multi_chunk_recover.emftbackup'));
    await staged.writeAsBytes(List<int>.filled(8, 7), flush: true);

    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    final sessionUrl =
        'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&upload_id=multi-1';
    var chunk0Calls = 0;
    var chunk1Calls = 0;
    var statusCalls = 0;
    final client = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path == '/upload/drive/v3/files') {
        return http.Response('', 200, headers: {'location': sessionUrl});
      }
      if (request.method == 'PUT') {
        final contentRange = request.headers['Content-Range'];
        if (contentRange == 'bytes */8') {
          statusCalls++;
          if (statusCalls == 1) {
            return http.Response('', 308, headers: {'range': 'bytes=0-3'});
          }
          return http.Response(jsonEncode({'id': 'recovered-multi-id'}), 200);
        }
        if (contentRange == 'bytes 0-3/8') {
          chunk0Calls++;
          return http.Response('Transient 503', 503);
        }
        if (contentRange == 'bytes 4-7/8') {
          chunk1Calls++;
          return http.Response('Transient 503', 503);
        }
      }
      return http.Response('Unexpected', 500);
    });

    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
      uploadChunkBytes: 4,
    );

    final uploaded = await dest.uploadBackup(
      stagedFile: staged,
      fileName: 'my_fitness_tale_backup_20261216_040000.emftbackup',
      encrypted: true,
      schemaVersion: 1,
      destinationUri: 'folder-1',
    );
    expect(uploaded.remoteFileId, 'recovered-multi-id');
    expect(chunk0Calls, 1);
    expect(chunk1Calls, 1);
    expect(statusCalls, 2);
  });

  test('downloadBackup bounds oversized non-2xx error response body', () async {
    final out = File(p.join(tempDir.path, 'err_download.emftbackup'));
    final auth = _FakeGoogleDriveAuthClient([
      const GoogleDriveAuthResult(accessToken: 'token-1'),
    ]);
    final client = MockClient.streaming((request, bodyStream) async {
      final largeError = List<int>.filled(256 * 1024, 65);
      return http.StreamedResponse(Stream<List<int>>.value(largeError), 500);
    });

    final dest = GoogleDriveBackupDestination(
      authClient: auth,
      httpClient: client,
    );

    await expectLater(
      () => dest.downloadBackup(
        file: RemoteBackupFileDto(
          id: 'file-1',
          fileName: 'my_fitness_tale_backup_20261216_050000.emftbackup',
          sizeBytes: 10,
          modifiedAt: DateTime.utc(2026, 12, 16),
          isEncrypted: true,
        ),
        destinationFile: out,
      ),
      _throwsDriveError(BackupErrorCode.networkError),
    );
  });
}
