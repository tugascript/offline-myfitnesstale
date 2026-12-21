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

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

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

  Future<void> clearToken({String? token});
}

final class MethodChannelGoogleDriveAuthClient
    implements GoogleDriveAuthClient {
  static const _channel = MethodChannel('myfitnesstale/google_drive_auth');

  const MethodChannelGoogleDriveAuthClient();

  @override
  Future<GoogleDriveAuthResult> authorize({required bool interactive}) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'authorize',
      {'interactive': interactive},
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
  Future<void> clearToken({String? token}) => _channel.invokeMethod<void>(
    'clearToken',
    token == null ? null : {'accessToken': token},
  );
}

final class GoogleDriveBackupDestination implements BackupDestination {
  static const String backupFolderName = 'My Fitness Tale Backups';
  static const String folderPropertyKey = 'mft_backup_folder';
  static const String filePropertyKey = 'mft_backup';
  static const String encryptedPropertyKey = 'mft_encrypted';
  static const String schemaVersionPropertyKey = 'mft_schema_version';
  static const String _driveFilesBase =
      'https://www.googleapis.com/drive/v3/files';
  static const String _driveResumableUploadUrl =
      'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&fields=id,name,size,modifiedTime';
  static const int _defaultUploadChunkBytes = 8 * 1024 * 1024;
  static const Duration _defaultRequestTimeout = Duration(seconds: 60);
  static const Duration _tokenCacheTtl = Duration(minutes: 45);
  static const int _maxListPages = 20;
  static final RegExp _validDriveIdPattern = RegExp(r'^[A-Za-z0-9_-]+$');
  static final RegExp _rangeHeaderPattern = RegExp(r'bytes=0-(\d+)');
  static final Logger _logger = Logger('GoogleDriveBackupDestination');

  final GoogleDriveAuthClient _authClient;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final Duration _requestTimeout;
  final int _uploadChunkBytes;
  bool _disposed = false;

  String? _cachedToken;
  DateTime? _tokenCachedAt;

  GoogleDriveBackupDestination({
    GoogleDriveAuthClient? authClient,
    http.Client? httpClient,
    this._requestTimeout = _defaultRequestTimeout,
    this._uploadChunkBytes = _defaultUploadChunkBytes,
  }) : _authClient = authClient ?? const MethodChannelGoogleDriveAuthClient(),
       _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null;

  @override
  BackupProvider get provider => BackupProvider.googleDrive;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _invalidateTokenCache();
    if (_ownsHttpClient) _httpClient.close();
  }

  void _invalidateTokenCache() {
    _cachedToken = null;
    _tokenCachedAt = null;
  }

  static bool _isValidDriveId(String? id) =>
      id != null && id.isNotEmpty && _validDriveIdPattern.hasMatch(id);

  static String _requireValidDriveId(String id) {
    if (!_isValidDriveId(id)) {
      throw const BackupDestinationException(
        BackupErrorCode.unknown,
        'Invalid Google Drive file ID.',
      );
    }
    return id;
  }

  @override
  Future<BackupDestinationSetupResult> connect() => _withAuthRetry(
    interactiveAuth: true,
    onCancelled: () => const BackupDestinationSetupResult(cancelled: true),
    action: (token) async {
      final folderId = await _resolveOrCreateFolder(token: token);
      return BackupDestinationSetupResult(
        destinationUri: folderId,
        destinationLabel: backupFolderName,
      );
    },
  );

  @override
  Future<void> disconnect({String? destinationUri}) async {
    var token = _cachedToken;
    _invalidateTokenCache();
    try {
      if (token == null || token.isEmpty) {
        final silent = await _authClient.authorize(interactive: false);
        token = silent.accessToken;
      }
      if (token != null && token.isNotEmpty) {
        try {
          await _httpClient
              .post(
                Uri.parse('https://oauth2.googleapis.com/revoke'),
                headers: const {
                  'Content-Type': 'application/x-www-form-urlencoded',
                },
                body: 'token=${Uri.encodeQueryComponent(token)}',
              )
              .timeout(const Duration(seconds: 10));
        } catch (e, st) {
          _logger.warning('Failed to revoke Google Drive OAuth grant', e, st);
        }
      }
      await _authClient.clearToken(token: token);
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
      final token = await _authorize(interactive: false);
      return token != null && token.isNotEmpty;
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
  }) => _withAuthRetry(
    interactiveAuth: false,
    action: (token) async {
      // Upload directly to cached folder ID when valid; rely on 404 fallback
      // to resolve or recreate the folder without an extra RTT on every run.
      final folderId = _isValidDriveId(destinationUri)
          ? destinationUri!
          : await _resolveOrCreateFolder(token: token);
      try {
        return await _resumableUpload(
          token: token,
          folderId: folderId,
          stagedFile: stagedFile,
          fileName: fileName,
          encrypted: encrypted,
          schemaVersion: schemaVersion,
        );
      } on _FolderNotFoundException {
        final recreated = await _resolveOrCreateFolder(token: token);
        try {
          return await _resumableUpload(
            token: token,
            folderId: recreated,
            stagedFile: stagedFile,
            fileName: fileName,
            encrypted: encrypted,
            schemaVersion: schemaVersion,
          );
        } on _FolderNotFoundException {
          throw const BackupDestinationException(
            BackupErrorCode.networkError,
            'Google Drive backup folder was unavailable during upload.',
          );
        }
      }
    },
  );

  @override
  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
  }) => _withAuthRetry(
    interactiveAuth: interactiveAuth,
    action: (token) async {
      final folderId = _isValidDriveId(destinationUri)
          ? destinationUri!
          : await _findBackupFolderId(token: token);
      if (folderId == null) {
        return <RemoteBackupFileDto>[];
      }

      final query =
          "'$folderId' in parents and trashed = false and appProperties has { key='$filePropertyKey' and value='true' }";
      final result = <RemoteBackupFileDto>[];
      String? pageToken;

      for (var page = 0; page < _maxListPages; page++) {
        final uri = Uri.parse(_driveFilesBase).replace(
          queryParameters: {
            'q': query,
            'orderBy': 'createdTime desc',
            'pageSize': '50',
            'fields': 'nextPageToken,files(id,name,size,createdTime,modifiedTime,appProperties)',
            'pageToken': ?pageToken,
          },
        );
        final decoded = await _requestJson('GET', uri, token);
        final rawFiles = decoded['files'] as List<dynamic>? ?? const [];
        for (final item in rawFiles) {
          final parsed = _parseDriveFileEntry(item);
          if (parsed != null) result.add(parsed);
        }
        pageToken = decoded['nextPageToken'] as String?;
        if (pageToken == null || pageToken.isEmpty) break;
      }
      return result;
    },
  );

  static RemoteBackupFileDto? _parseDriveFileEntry(Object? item) {
    if (item is! Map<String, dynamic>) return null;
    final id = item['id'] as String?;
    final name = item['name'] as String?;
    if (!_isValidDriveId(id) ||
        name == null ||
        !isManagedBackupFileName(name)) {
      return null;
    }
    final sizeRaw = item['size'];
    final sizeBytes = sizeRaw is int
        ? sizeRaw
        : int.tryParse(sizeRaw?.toString() ?? '0') ?? 0;
    final timeRaw = (item['modifiedTime'] ?? item['createdTime']) as String?;
    final modifiedAt =
        DateTime.tryParse(timeRaw ?? '')?.toUtc() ??
        parseManagedBackupTimestampOrEpoch(name);
    final appProps = item['appProperties'] as Map<String, dynamic>?;
    return RemoteBackupFileDto(
      id: id!,
      fileName: name,
      sizeBytes: sizeBytes,
      modifiedAt: modifiedAt,
      isEncrypted:
          appProps?[encryptedPropertyKey] == 'true' ||
          name.endsWith('.emftbackup'),
    );
  }

  @override
  Future<void> downloadBackup({
    required RemoteBackupFileDto file,
    required File destinationFile,
    String? destinationUri,
    bool interactiveAuth = false,
  }) => _withAuthRetry(
    interactiveAuth: interactiveAuth,
    action: (token) async {
      final fileId = _requireValidDriveId(file.id);
      final uri = Uri.parse('$_driveFilesBase/${Uri.encodeComponent(fileId)}')
          .replace(queryParameters: const {'alt': 'media'});
      final request = http.Request('GET', uri)
        ..headers.addAll(_authHeaders(token));
      final streamed = await _send(() => _httpClient.send(request));
      if (!_is2xx(streamed.statusCode)) {
        _throwHttpStatusError(
          streamed.statusCode,
          await _send(() => _readBoundedErrorBody(streamed.stream)),
        );
      }

      final sink = destinationFile.openWrite();
      try {
        await sink.addStream(_boundedDownloadStream(streamed.stream));
        await sink.flush();
        await sink.close();
      } catch (e) {
        try {
          await sink.close();
        } catch (_) {}
        if (await destinationFile.exists()) {
          await destinationFile.delete();
        }
        if (e is BackupDestinationException) rethrow;
        throw const BackupDestinationException(
          BackupErrorCode.networkError,
          'Network error while downloading backup from Google Drive.',
        );
      }
    },
  );

  Stream<List<int>> _boundedDownloadStream(Stream<List<int>> source) async* {
    var totalBytes = 0;
    final timedSource = source.timeout(
      _requestTimeout,
      onTimeout: (sink) {
        sink.addError(
          const BackupDestinationException(
            BackupErrorCode.networkError,
            'Google Drive download timed out.',
          ),
        );
        sink.close();
      },
    );
    await for (final chunk in timedSource) {
      totalBytes += chunk.length;
      if (totalBytes > maxBackupCompressedFileBytes) {
        throw const BackupDestinationException(
          BackupErrorCode.unknown,
          'Backup file exceeds maximum supported size.',
        );
      }
      yield chunk;
    }
  }

  @override
  Future<void> deleteBackups({
    required List<String> remoteFileIds,
    String? destinationUri,
    int maxConcurrency = 6,
  }) async {
    if (remoteFileIds.isEmpty) return;
    await _withAuthRetry(
      interactiveAuth: false,
      action: (token) async {
        for (var i = 0; i < remoteFileIds.length; i += maxConcurrency) {
          final batch = remoteFileIds.sublist(
            i,
            (i + maxConcurrency).clamp(0, remoteFileIds.length),
          );
          await Future.wait([for (final id in batch) _deleteSingle(token, id)]);
        }
      },
    );
  }

  Future<void> _deleteSingle(String token, String remoteFileId) async {
    final fileId = _requireValidDriveId(remoteFileId);
    final uri = Uri.parse('$_driveFilesBase/${Uri.encodeComponent(fileId)}');
    final response = await _send(
      () => _httpClient.delete(uri, headers: _authHeaders(token)),
    );
    if (response.statusCode == 404) return;
    _throwIfHttpError(response);
  }

  Future<String?> _authorize({required bool interactive}) async {
    final now = DateTime.now();
    if (_cachedToken != null &&
        _tokenCachedAt != null &&
        now.difference(_tokenCachedAt!) < _tokenCacheTtl) {
      return _cachedToken;
    }
    try {
      final result = await _authClient.authorize(interactive: interactive);
      if (result.cancelled) return null;
      if (result.authRequired ||
          result.accessToken == null ||
          result.accessToken!.isEmpty) {
        throw const BackupDestinationException(
          BackupErrorCode.authRequired,
          'Google Drive authorization is required. Please reconnect.',
        );
      }
      _cachedToken = result.accessToken;
      _tokenCachedAt = now;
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
    T Function()? onCancelled,
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await _authorize(interactive: interactiveAuth);
      if (token == null) {
        if (onCancelled != null) return onCancelled();
        throw BackupDestinationException(
          BackupErrorCode.authRequired,
          attempt == 0
              ? 'Google Drive sign-in was cancelled.'
              : 'Google Drive authorization expired. Please reconnect.',
        );
      }
      try {
        return await action(token);
      } on _UnauthorizedException {
        _invalidateTokenCache();
        try {
          await _authClient.clearToken(token: token);
        } catch (e, st) {
          _logger.warning('Failed to clear expired Google Drive token', e, st);
        }
      }
    }
    throw const BackupDestinationException(
      BackupErrorCode.authRequired,
      'Google Drive authorization expired. Please reconnect.',
    );
  }

  Future<String?> _findBackupFolderId({required String token}) async {
    const query =
        "mimeType = 'application/vnd.google-apps.folder' and trashed = false "
        "and (appProperties has { key='$folderPropertyKey' and value='true' } "
        "or name = '$backupFolderName')";
    final uri = Uri.parse(_driveFilesBase).replace(
      queryParameters: const {
        'q': query,
        'pageSize': '10',
        'fields': 'files(id,appProperties)',
      },
    );
    final decoded = await _requestJson('GET', uri, token);
    final files = decoded['files'] as List<dynamic>?;
    if (files == null || files.isEmpty) return null;

    String? fallbackId;
    for (final item in files) {
      if (item is! Map<String, dynamic>) continue;
      final id = item['id'] as String?;
      if (!_isValidDriveId(id)) continue;
      final props = item['appProperties'] as Map<String, dynamic>?;
      if (props?[folderPropertyKey] == 'true') {
        return id;
      }
      fallbackId ??= id;
    }
    return fallbackId;
  }

  Future<String> _resolveOrCreateFolder({required String token}) async {
    final existing = await _findBackupFolderId(token: token);
    if (existing != null) return existing;

    final decoded = await _requestJson(
      'POST',
      Uri.parse(_driveFilesBase),
      token,
      body: {
        'name': backupFolderName,
        'mimeType': 'application/vnd.google-apps.folder',
        'appProperties': {folderPropertyKey: 'true'},
      },
    );
    final id = decoded['id'] as String?;
    if (!_isValidDriveId(id)) {
      throw const BackupDestinationException(
        BackupErrorCode.unknown,
        'Failed to create Google Drive backup folder.',
      );
    }
    return id!;
  }

  Future<UploadedBackupFile> _resumableUpload({
    required String token,
    required String folderId,
    required File stagedFile,
    required String fileName,
    required bool encrypted,
    required int schemaVersion,
  }) async {
    final fileLength = await stagedFile.length();
    final sessionUri = await _initiateResumableSession(
      token: token,
      folderId: folderId,
      fileName: fileName,
      fileLength: fileLength,
      encrypted: encrypted,
      schemaVersion: schemaVersion,
    );

    if (fileLength == 0) {
      final resp = await _send(
        () => _httpClient.put(
          sessionUri,
          headers: {
            ..._authHeaders(token),
            'Content-Type': 'application/octet-stream',
            'Content-Range': 'bytes */0',
          },
        ),
      );
      if (resp.statusCode == 404) throw const _FolderNotFoundException();
      _throwIfHttpError(resp);
      return _parseUploadedFile(resp.body, folderId, fileName, 0);
    }

    final raf = await stagedFile.open();
    try {
      const maxRecoveryRetries = 3;
      final maxIterations = (fileLength ~/ _uploadChunkBytes) + 16;
      var offset = 0;
      var retriedCurrentChunk = false;
      var noProgressRetries = 0;
      var recoveryRetries = 0;
      var iterations = 0;
      while (offset < fileLength) {
        if (++iterations > maxIterations) {
          throw const BackupDestinationException(
            BackupErrorCode.networkError,
            'Google Drive resumable upload exceeded retry limit.',
          );
        }
        final (:response, :networkError) = await _uploadChunk(
          raf: raf,
          sessionUri: sessionUri,
          token: token,
          offset: offset,
          fileLength: fileLength,
          retriedCurrentChunk: retriedCurrentChunk,
        );

        if (response == null ||
            (response.statusCode >= 500 && !retriedCurrentChunk)) {
          if (recoveryRetries >= maxRecoveryRetries) {
            if (networkError != null) throw networkError;
            _throwHttpStatusError(response!.statusCode, response.body);
          }
          recoveryRetries++;
          retriedCurrentChunk = true;
          final status = await _queryResumableOffset(
            sessionUri: sessionUri,
            token: token,
            folderId: folderId,
            fileName: fileName,
            totalLength: fileLength,
          );
          if (status.completed != null) return status.completed!;
          if (status.nextOffset != null) {
            if (status.nextOffset! > offset) {
              retriedCurrentChunk = false;
            }
            offset = status.nextOffset!;
          }
          continue;
        }

        if (response.statusCode == 308) {
          final nextOffset = _parseNextOffset(response.headers['range']) ?? 0;
          if (nextOffset > offset) {
            offset = nextOffset;
            retriedCurrentChunk = false;
            continue;
          }
          if (noProgressRetries >= 1) {
            throw const BackupDestinationException(
              BackupErrorCode.networkError,
              'Google Drive resumable upload made no progress.',
            );
          }
          noProgressRetries++;
          offset = nextOffset;
          retriedCurrentChunk = true;
          continue;
        }
        if (response.statusCode == 404) throw const _FolderNotFoundException();
        if (_is2xx(response.statusCode)) {
          return _parseUploadedFile(
            response.body,
            folderId,
            fileName,
            fileLength,
          );
        }
        _throwHttpStatusError(response.statusCode, response.body);
      }
      throw const BackupDestinationException(
        BackupErrorCode.networkError,
        'Google Drive resumable upload ended without completion response.',
      );
    } finally {
      await raf.close();
    }
  }

  Future<({http.Response? response, BackupDestinationException? networkError})>
  _uploadChunk({
    required RandomAccessFile raf,
    required Uri sessionUri,
    required String token,
    required int offset,
    required int fileLength,
    required bool retriedCurrentChunk,
  }) async {
    final remaining = fileLength - offset;
    final chunkSize = remaining < _uploadChunkBytes
        ? remaining
        : _uploadChunkBytes;
    await raf.setPosition(offset);
    final chunk = await raf.read(chunkSize);
    if (chunk.isEmpty) {
      throw const BackupDestinationException(
        BackupErrorCode.unknown,
        'Unexpected end of staged backup file while uploading.',
      );
    }
    final endByte = offset + chunk.length - 1;
    try {
      final response = await _send(
        () => _httpClient.put(
          sessionUri,
          headers: {
            ..._authHeaders(token),
            'Content-Type': 'application/octet-stream',
            'Content-Range': 'bytes $offset-$endByte/$fileLength',
          },
          body: chunk,
        ),
      );
      return (response: response, networkError: null);
    } on BackupDestinationException catch (e) {
      if (e.code != BackupErrorCode.networkError || retriedCurrentChunk) {
        rethrow;
      }
      return (response: null, networkError: e);
    }
  }

  Future<Uri> _initiateResumableSession({
    required String token,
    required String folderId,
    required String fileName,
    required int fileLength,
    required bool encrypted,
    required int schemaVersion,
  }) async {
    final metadata = jsonEncode({
      'name': fileName,
      'parents': [folderId],
      'appProperties': {
        filePropertyKey: 'true',
        encryptedPropertyKey: encrypted ? 'true' : 'false',
        schemaVersionPropertyKey: '$schemaVersion',
      },
    });
    final initResponse = await _send(
      () => _httpClient.post(
        Uri.parse(_driveResumableUploadUrl),
        headers: {
          ..._authHeaders(token),
          'Content-Type': 'application/json; charset=UTF-8',
          'X-Upload-Content-Type': 'application/octet-stream',
          'X-Upload-Content-Length': '$fileLength',
        },
        body: metadata,
      ),
    );
    if (initResponse.statusCode == 404) throw const _FolderNotFoundException();
    _throwIfHttpError(initResponse);

    final sessionUriRaw = initResponse.headers['location'];
    final sessionUri = sessionUriRaw == null
        ? null
        : Uri.tryParse(sessionUriRaw);
    if (sessionUri == null ||
        !sessionUri.isAbsolute ||
        sessionUri.scheme != 'https' ||
        !sessionUri.host.endsWith('.googleapis.com')) {
      throw const BackupDestinationException(
        BackupErrorCode.networkError,
        'Google Drive resumable upload did not return a valid session URI.',
      );
    }
    return sessionUri;
  }

  Future<({int? nextOffset, UploadedBackupFile? completed})>
  _queryResumableOffset({
    required Uri sessionUri,
    required String token,
    required String folderId,
    required String fileName,
    required int totalLength,
  }) async {
    final statusResp = await _send(
      () => _httpClient.put(
        sessionUri,
        headers: {
          ..._authHeaders(token),
          'Content-Range': 'bytes */$totalLength',
        },
      ),
    );
    if (statusResp.statusCode == 308) {
      return (
        nextOffset: _parseNextOffset(statusResp.headers['range']) ?? 0,
        completed: null,
      );
    }
    if (_is2xx(statusResp.statusCode)) {
      return (
        nextOffset: null,
        completed: _parseUploadedFile(
          statusResp.body,
          folderId,
          fileName,
          totalLength,
        ),
      );
    }
    if (statusResp.statusCode == 404) throw const _FolderNotFoundException();
    _throwHttpStatusError(statusResp.statusCode, statusResp.body);
  }

  int? _parseNextOffset(String? rangeHeader) {
    if (rangeHeader == null) return null;
    final match = _rangeHeaderPattern.firstMatch(rangeHeader);
    final lastByte = match == null ? null : int.tryParse(match.group(1)!);
    return lastByte == null ? null : lastByte + 1;
  }

  UploadedBackupFile _parseUploadedFile(
    String body,
    String folderId,
    String fileName,
    int fallbackSizeBytes,
  ) {
    final decoded = _decodeJsonMap(body);
    final remoteId = decoded['id'] as String?;
    if (remoteId == null || remoteId.isEmpty) {
      throw const BackupDestinationException(
        BackupErrorCode.unknown,
        'Google Drive upload did not return a file ID.',
      );
    }
    return UploadedBackupFile(
      remoteFileId: remoteId,
      fileName: (decoded['name'] as String?) ?? fileName,
      sizeBytes:
          int.tryParse(decoded['size']?.toString() ?? '') ?? fallbackSizeBytes,
      destinationUri: folderId,
      destinationLabel: backupFolderName,
    );
  }

  Future<Map<String, dynamic>> _requestJson(
    String method,
    Uri uri,
    String token, {
    Map<String, dynamic>? body,
  }) async {
    final headers = {
      ..._authHeaders(token),
      if (body != null) 'Content-Type': 'application/json; charset=UTF-8',
    };
    final response = await _send(
      () => method == 'POST'
          ? _httpClient.post(uri, headers: headers, body: jsonEncode(body))
          : _httpClient.get(uri, headers: headers),
    );
    _throwIfHttpError(response);
    return _decodeJsonMap(response.body);
  }

  Map<String, dynamic> _decodeJsonMap(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw const FormatException('Expected JSON object');
    } catch (_) {
      throw const BackupDestinationException(
        BackupErrorCode.networkError,
        'Unexpected response from Google Drive.',
      );
    }
  }

  Map<String, String> _authHeaders(String token) => {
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
    } catch (e) {
      if (e is SocketException || e is http.ClientException) {
        throw const BackupDestinationException(
          BackupErrorCode.networkError,
          'Network error while communicating with Google Drive.',
        );
      }
      rethrow;
    }
  }

  Future<String> _readBoundedErrorBody(
    http.ByteStream stream, {
    int maxBytes = 64 * 1024,
  }) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      final remaining = maxBytes - builder.length;
      if (remaining <= 0) break;
      if (chunk.length <= remaining) {
        builder.add(chunk);
      } else {
        builder.add(chunk.sublist(0, remaining));
        break;
      }
    }
    return utf8.decode(builder.takeBytes(), allowMalformed: true);
  }

  static bool _is2xx(int statusCode) => statusCode >= 200 && statusCode < 300;

  void _throwIfHttpError(http.Response response) {
    if (_is2xx(response.statusCode)) return;
    _throwHttpStatusError(response.statusCode, response.body);
  }

  Never _throwHttpStatusError(int statusCode, String body) {
    if (statusCode == 401) throw const _UnauthorizedException();
    if (statusCode == 403) {
      final lower = body.toLowerCase();
      if (lower.contains('storagequotaexceeded')) {
        throw const BackupDestinationException(
          BackupErrorCode.storageFull,
          'Google Drive storage quota exceeded.',
        );
      }
      if (lower.contains('ratelimitexceeded') ||
          lower.contains('userratelimitexceeded')) {
        throw const BackupDestinationException(
          BackupErrorCode.networkError,
          'Google Drive rate limit exceeded. Please try again later.',
        );
      }
      if (lower.contains('insufficientfilepermissions') ||
          lower.contains('insufficientpermissions') ||
          lower.contains('insufficientscopes') ||
          lower.contains('appnotauthorizedtofile') ||
          lower.contains('domainpolicy')) {
        throw const BackupDestinationException(
          BackupErrorCode.authRequired,
          'Google Drive permissions expired. Please reconnect.',
        );
      }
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
