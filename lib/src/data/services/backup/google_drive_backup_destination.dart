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

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

import '../../repositories/backup/backup_binary_codec.dart';
import '../../repositories/backup/dtos/remote_backup_file_dto.dart';
import '../../utils/enums.dart';
import 'backup_destination.dart';

final class GoogleDriveAuthResult {
  final String? accessToken;
  final bool authRequired;
  final bool cancelled;

  const GoogleDriveAuthResult({
    this.accessToken,
    this.authRequired = false,
    this.cancelled = false,
  });
}

abstract interface class GoogleDriveAuthClient {
  Future<GoogleDriveAuthResult> authorize({required bool interactive});

  Future<void> clearToken();
}

final class MethodChannelGoogleDriveAuthClient
    implements GoogleDriveAuthClient {
  static const MethodChannel _channel = MethodChannel(
    'myfitnesstale/google_drive_auth',
  );

  const MethodChannelGoogleDriveAuthClient();

  @override
  Future<GoogleDriveAuthResult> authorize({required bool interactive}) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'authorize',
      <String, dynamic>{'interactive': interactive},
    );
    if (result == null) {
      return const GoogleDriveAuthResult(authRequired: true);
    }
    return GoogleDriveAuthResult(
      accessToken: result['accessToken'] as String?,
      authRequired: result['authRequired'] as bool? ?? false,
      cancelled: result['cancelled'] as bool? ?? false,
    );
  }

  @override
  Future<void> clearToken() async {
    await _channel.invokeMethod<void>('clearToken');
  }
}

final class GoogleDriveBackupDestination implements BackupDestination {
  static const String backupFolderName = 'My Fitness Tale Backups';
  static const String folderPropertyKey = 'mft_backup_folder';
  static const String filePropertyKey = 'mft_backup';
  static const String encryptedPropertyKey = 'mft_encrypted';
  static const String schemaVersionPropertyKey = 'mft_schema_version';
  static const String _driveFilesBase =
      'https://www.googleapis.com/drive/v3/files';
  static const String _driveUploadUrl =
      'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name,size,modifiedTime';
  static const Duration _requestTimeout = Duration(seconds: 60);

  static final Logger _logger = Logger('GoogleDriveBackupDestination');

  final GoogleDriveAuthClient _authClient;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  bool _disposed = false;

  GoogleDriveBackupDestination({
    GoogleDriveAuthClient? authClient,
    http.Client? httpClient,
  }) : _authClient = authClient ?? const MethodChannelGoogleDriveAuthClient(),
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null;

  @override
  BackupProvider get provider => BackupProvider.googleDrive;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }

  @override
  Future<BackupDestinationSetupResult> connect() async {
    final auth = await _authorize(interactive: true);
    if (auth == null) {
      return const BackupDestinationSetupResult(cancelled: true);
    }
    final folderId = await _resolveOrCreateFolder(
      token: auth,
      cachedFolderId: null,
    );
    return BackupDestinationSetupResult(
      destinationUri: folderId,
      destinationLabel: backupFolderName,
    );
  }

  @override
  Future<void> disconnect() async {
    try {
      await _authClient.clearToken();
    } catch (e, st) {
      _logger.warning(
        'Failed to clear Google Drive token on disconnect',
        e,
        st,
      );
    }
  }

  @override
  Future<bool> isAvailable({String? destinationUri}) async {
    try {
      final result = await _authClient.authorize(interactive: false);
      return !result.authRequired &&
          result.accessToken != null &&
          result.accessToken!.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<UploadedBackupFile> uploadBackup({
    required File stagedFile,
    required String fileName,
    required bool encrypted,
    required int schemaVersion,
    String? destinationUri,
  }) async {
    return _withAuthRetry<UploadedBackupFile>(
      interactiveAuth: false,
      action: (token) async {
        Future<UploadedBackupFile> uploadTo(String folderId) =>
            _multipartUpload(
              token: token,
              folderId: folderId,
              stagedFile: stagedFile,
              fileName: fileName,
              encrypted: encrypted,
              schemaVersion: schemaVersion,
            );

        final folderId = await _resolveOrCreateFolder(
          token: token,
          cachedFolderId: destinationUri,
        );
        try {
          return await uploadTo(folderId);
        } on _FolderNotFoundException {
          final recreatedFolderId = await _resolveOrCreateFolder(
            token: token,
            cachedFolderId: null,
          );
          return uploadTo(recreatedFolderId);
        }
      },
    );
  }

  @override
  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
    bool includeCloudDiscovery = true,
  }) {
    return _withAuthRetry<List<RemoteBackupFileDto>>(
      interactiveAuth: interactiveAuth,
      action: (token) async {
        final folderId = await _findBackupFolderId(
          token: token,
          cachedFolderId: destinationUri,
        );
        if (folderId == null) {
          return const <RemoteBackupFileDto>[];
        }

        final query =
            "'$folderId' in parents and trashed = false and appProperties has { key='$filePropertyKey' and value='true' }";
        final uri = Uri.parse(_driveFilesBase).replace(
          queryParameters: <String, String>{
            'q': query,
            'orderBy': 'createdTime desc',
            'pageSize': '50',
            'fields':
                'files(id,name,size,createdTime,modifiedTime,appProperties)',
          },
        );
        final response = await _send(
          () => _httpClient.get(uri, headers: _authHeaders(token)),
        );
        _throwIfHttpError(response);

        final decoded = _decodeJsonMap(response.body);
        final rawFiles = (decoded['files'] as List<dynamic>? ?? const []);
        final result = <RemoteBackupFileDto>[];
        for (final item in rawFiles) {
          if (item is! Map<String, dynamic>) continue;
          final id = item['id'] as String?;
          final name = item['name'] as String?;
          if (id == null || name == null || !isManagedBackupFileName(name)) {
            continue;
          }
          final sizeRaw = item['size'];
          final sizeBytes = sizeRaw is int
              ? sizeRaw
              : int.tryParse(sizeRaw?.toString() ?? '0') ?? 0;
          final timeRaw =
              (item['modifiedTime'] ?? item['createdTime']) as String?;
          final modifiedAt =
              DateTime.tryParse(timeRaw ?? '')?.toUtc() ??
              DateTime.now().toUtc();
          final appProps = item['appProperties'] as Map<String, dynamic>?;
          final isEncrypted =
              appProps?[encryptedPropertyKey] == 'true' ||
              name.endsWith('.emftbackup');
          result.add(
            RemoteBackupFileDto(
              id: id,
              fileName: name,
              sizeBytes: sizeBytes,
              modifiedAt: modifiedAt,
              isEncrypted: isEncrypted,
            ),
          );
        }
        return result;
      },
    );
  }

  @override
  Future<void> downloadBackup({
    required RemoteBackupFileDto file,
    required File destinationFile,
    String? destinationUri,
    bool interactiveAuth = false,
  }) {
    return _withAuthRetry<void>(
      interactiveAuth: interactiveAuth,
      action: (token) async {
        final uri = Uri.parse(
          '$_driveFilesBase/${Uri.encodeComponent(file.id)}',
        ).replace(queryParameters: const <String, String>{'alt': 'media'});
        final request = http.Request('GET', uri)
          ..headers.addAll(_authHeaders(token));
        final streamed = await _send(() => _httpClient.send(request));
        if (streamed.statusCode == 401) {
          await streamed.stream.drain<void>();
          throw const _UnauthorizedException();
        }
        if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
          final body = await streamed.stream.bytesToString();
          _throwHttpStatusError(streamed.statusCode, body);
        }

        final sink = destinationFile.openWrite();
        var totalBytes = 0;
        final boundedStream = streamed.stream
            .timeout(
              _requestTimeout,
              onTimeout: (eventSink) {
                eventSink.addError(
                  const BackupDestinationException(
                    BackupErrorCode.networkError,
                    'Google Drive download timed out.',
                  ),
                );
                eventSink.close();
              },
            )
            .transform(
              StreamTransformer<List<int>, List<int>>.fromHandlers(
                handleData: (chunk, eventSink) {
                  totalBytes += chunk.length;
                  if (totalBytes > BackupBinaryCodec.maxCompressedFileBytes) {
                    eventSink.addError(
                      const BackupDestinationException(
                        BackupErrorCode.unknown,
                        'Backup file exceeds maximum supported size.',
                      ),
                    );
                    return;
                  }
                  eventSink.add(chunk);
                },
              ),
            );

        try {
          await sink.addStream(boundedStream);
          await sink.flush();
          await sink.close();
        } catch (e) {
          try {
            await sink.close();
          } catch (_) {}
          if (await destinationFile.exists()) {
            await destinationFile.delete();
          }
          if (e is BackupDestinationException) {
            rethrow;
          }
          throw const BackupDestinationException(
            BackupErrorCode.networkError,
            'Network error while downloading backup from Google Drive.',
          );
        }
      },
    );
  }

  @override
  Future<void> deleteBackup({
    required String remoteFileId,
    String? destinationUri,
  }) {
    return _withAuthRetry<void>(
      interactiveAuth: false,
      action: (token) async {
        final uri = Uri.parse(
          '$_driveFilesBase/${Uri.encodeComponent(remoteFileId)}',
        );
        final response = await _send(
          () => _httpClient.delete(uri, headers: _authHeaders(token)),
        );
        if (response.statusCode == 404) {
          return;
        }
        _throwIfHttpError(response);
      },
    );
  }

  Future<String?> _authorize({required bool interactive}) async {
    try {
      final result = await _authClient.authorize(interactive: interactive);
      if (result.cancelled) {
        return null;
      }
      if (result.authRequired ||
          result.accessToken == null ||
          result.accessToken!.isEmpty) {
        throw const BackupDestinationException(
          BackupErrorCode.authRequired,
          'Google Drive authorization is required. Please reconnect.',
        );
      }
      return result.accessToken;
    } on BackupDestinationException {
      rethrow;
    } on PlatformException catch (e) {
      throw BackupDestinationException(
        BackupErrorCode.authRequired,
        e.message ?? 'Failed to authorize Google Drive access.',
      );
    }
  }

  Future<T> _withAuthRetry<T>({
    required bool interactiveAuth,
    required Future<T> Function(String token) action,
  }) async {
    final firstToken = await _authorize(interactive: interactiveAuth);
    if (firstToken == null) {
      throw const BackupDestinationException(
        BackupErrorCode.authRequired,
        'Google Drive sign-in was cancelled.',
      );
    }

    try {
      return await action(firstToken);
    } on _UnauthorizedException {
      await _authClient.clearToken();
      final refreshedToken = await _authorize(interactive: interactiveAuth);
      if (refreshedToken == null) {
        throw const BackupDestinationException(
          BackupErrorCode.authRequired,
          'Google Drive authorization expired. Please reconnect.',
        );
      }
      try {
        return await action(refreshedToken);
      } on _UnauthorizedException {
        throw const BackupDestinationException(
          BackupErrorCode.authRequired,
          'Google Drive authorization expired. Please reconnect.',
        );
      }
    }
  }

  Future<String?> _findBackupFolderId({
    required String token,
    String? cachedFolderId,
  }) async {
    if (cachedFolderId != null && cachedFolderId.isNotEmpty) {
      final verifyUri =
          Uri.parse('$_driveFilesBase/${Uri.encodeComponent(cachedFolderId)}')
              .replace(
                queryParameters: const <String, String>{'fields': 'id,trashed'},
              );
      final verifyResp = await _send(
        () => _httpClient.get(verifyUri, headers: _authHeaders(token)),
      );
      if (verifyResp.statusCode == 401) {
        throw const _UnauthorizedException();
      }
      if (verifyResp.statusCode == 200) {
        final decoded = _decodeJsonMap(verifyResp.body);
        if (decoded['trashed'] != true && decoded['id'] is String) {
          return decoded['id'] as String;
        }
      }
    }

    final propQuery =
        "mimeType = 'application/vnd.google-apps.folder' and trashed = false and appProperties has { key='$folderPropertyKey' and value='true' }";
    final byProp = await _searchSingleFolder(token: token, query: propQuery);
    if (byProp != null) return byProp;

    final nameQuery =
        "mimeType = 'application/vnd.google-apps.folder' and trashed = false and name = '$backupFolderName'";
    return _searchSingleFolder(token: token, query: nameQuery);
  }

  Future<String?> _searchSingleFolder({
    required String token,
    required String query,
  }) async {
    final uri = Uri.parse(_driveFilesBase).replace(
      queryParameters: <String, String>{
        'q': query,
        'pageSize': '1',
        'fields': 'files(id)',
      },
    );
    final response = await _send(
      () => _httpClient.get(uri, headers: _authHeaders(token)),
    );
    _throwIfHttpError(response);
    final decoded = _decodeJsonMap(response.body);
    final files = decoded['files'] as List<dynamic>?;
    if (files == null || files.isEmpty) return null;
    final first = files.first;
    return first is Map<String, dynamic> ? first['id'] as String? : null;
  }

  Future<String> _resolveOrCreateFolder({
    required String token,
    String? cachedFolderId,
  }) async {
    final existing = await _findBackupFolderId(
      token: token,
      cachedFolderId: cachedFolderId,
    );
    if (existing != null) return existing;

    final body = jsonEncode(<String, dynamic>{
      'name': backupFolderName,
      'mimeType': 'application/vnd.google-apps.folder',
      'appProperties': <String, String>{folderPropertyKey: 'true'},
    });
    final response = await _send(
      () => _httpClient.post(
        Uri.parse(_driveFilesBase),
        headers: {
          ..._authHeaders(token),
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: body,
      ),
    );
    _throwIfHttpError(response);
    final decoded = _decodeJsonMap(response.body);
    final id = decoded['id'] as String?;
    if (id == null || id.isEmpty) {
      throw const BackupDestinationException(
        BackupErrorCode.unknown,
        'Failed to create Google Drive backup folder.',
      );
    }
    return id;
  }

  Future<UploadedBackupFile> _multipartUpload({
    required String token,
    required String folderId,
    required File stagedFile,
    required String fileName,
    required bool encrypted,
    required int schemaVersion,
  }) async {
    final boundary =
        'mft_drive_backup_${DateTime.now().microsecondsSinceEpoch}';
    final metadata = jsonEncode(<String, dynamic>{
      'name': fileName,
      'parents': [folderId],
      'appProperties': <String, String>{
        filePropertyKey: 'true',
        encryptedPropertyKey: encrypted ? 'true' : 'false',
        schemaVersionPropertyKey: '$schemaVersion',
      },
    });

    final prefixBytes = utf8.encode(
      '--$boundary\r\n'
      'Content-Type: application/json; charset=UTF-8\r\n\r\n'
      '$metadata\r\n'
      '--$boundary\r\n'
      'Content-Type: application/octet-stream\r\n\r\n',
    );
    final suffixBytes = utf8.encode('\r\n--$boundary--\r\n');
    final fileLength = await stagedFile.length();

    final request = http.StreamedRequest('POST', Uri.parse(_driveUploadUrl))
      ..headers.addAll({
        ..._authHeaders(token),
        'Content-Type': 'multipart/related; boundary=$boundary',
      })
      ..contentLength = prefixBytes.length + fileLength + suffixBytes.length;

    final responseFuture = _send(() => _httpClient.send(request));
    try {
      request.sink.add(prefixBytes);
      await request.sink.addStream(stagedFile.openRead());
      request.sink.add(suffixBytes);
      await request.sink.close();
    } catch (e) {
      await request.sink.close();
      rethrow;
    }

    final streamed = await responseFuture;
    final body = await streamed.stream.bytesToString().timeout(_requestTimeout);
    if (streamed.statusCode == 404) {
      throw const _FolderNotFoundException();
    }
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      _throwHttpStatusError(streamed.statusCode, body);
    }

    final decoded = _decodeJsonMap(body);
    final remoteId = decoded['id'] as String?;
    if (remoteId == null || remoteId.isEmpty) {
      throw const BackupDestinationException(
        BackupErrorCode.unknown,
        'Google Drive upload did not return a file ID.',
      );
    }
    final remoteSize =
        int.tryParse(decoded['size']?.toString() ?? '') ?? fileLength;
    return UploadedBackupFile(
      remoteFileId: remoteId,
      fileName: (decoded['name'] as String?) ?? fileName,
      sizeBytes: remoteSize,
      destinationUri: folderId,
      destinationLabel: backupFolderName,
    );
  }

  Map<String, dynamic> _decodeJsonMap(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      throw const FormatException('Expected JSON object');
    } on FormatException {
      throw const BackupDestinationException(
        BackupErrorCode.networkError,
        'Unexpected response from Google Drive.',
      );
    } on TypeError {
      throw const BackupDestinationException(
        BackupErrorCode.networkError,
        'Unexpected response from Google Drive.',
      );
    }
  }

  Map<String, String> _authHeaders(String token) => <String, String>{
    'Authorization': 'Bearer $token',
  };

  Future<T> _send<T>(Future<T> Function() fn) async {
    try {
      return await fn().timeout(_requestTimeout);
    } on TimeoutException {
      throw const BackupDestinationException(
        BackupErrorCode.networkError,
        'Google Drive request timed out.',
      );
    } on SocketException {
      throw const BackupDestinationException(
        BackupErrorCode.networkError,
        'Network error while communicating with Google Drive.',
      );
    } on http.ClientException {
      throw const BackupDestinationException(
        BackupErrorCode.networkError,
        'Network error while communicating with Google Drive.',
      );
    }
  }

  void _throwIfHttpError(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    _throwHttpStatusError(response.statusCode, response.body);
  }

  Never _throwHttpStatusError(int statusCode, String body) {
    if (statusCode == 401) {
      throw const _UnauthorizedException();
    }
    if (statusCode == 403 && body.toLowerCase().contains('quota')) {
      throw const BackupDestinationException(
        BackupErrorCode.storageFull,
        'Google Drive storage quota exceeded.',
      );
    }
    if (statusCode == 429 || statusCode >= 500) {
      throw BackupDestinationException(
        BackupErrorCode.networkError,
        'Google Drive is temporarily unavailable ($statusCode).',
      );
    }
    throw BackupDestinationException(
      BackupErrorCode.unknown,
      'Google Drive request failed ($statusCode).',
    );
  }
}

final class _UnauthorizedException implements Exception {
  const _UnauthorizedException();
}

final class _FolderNotFoundException implements Exception {
  const _FolderNotFoundException();
}
