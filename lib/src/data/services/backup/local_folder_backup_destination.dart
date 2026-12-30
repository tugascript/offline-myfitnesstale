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
import 'package:logging/logging.dart';

import '../../utils/enums.dart';
import '../secure_storage/secure_storage_service.dart';
import 'backup_destination.dart';

abstract interface class LocalFolderBackupClient {
  Future<Map<String, dynamic>?> pickFolder();

  Future<bool> isFolderAccessible({required String folderRef});

  Future<Map<String, dynamic>> writeFile({
    required String folderRef,
    required String sourcePath,
    required String fileName,
  });

  Future<List<Map<String, dynamic>>> listFiles({required String folderRef});

  Future<void> deleteFiles({
    required String folderRef,
    required List<String> fileRefs,
  });

  Future<void> releaseFolder({required String folderRef});
}

final class MethodChannelLocalFolderBackupClient
    implements LocalFolderBackupClient {
  static const _channel = MethodChannel('myfitnesstale/local_folder_backup');

  final bool isIos;

  const MethodChannelLocalFolderBackupClient({required this.isIos});

  String get _folderRefKey => isIos ? 'bookmark' : 'treeUri';

  @override
  Future<Map<String, dynamic>?> pickFolder() =>
      _channel.invokeMapMethod<String, dynamic>('pickFolder');

  @override
  Future<bool> isFolderAccessible({required String folderRef}) async =>
      await _channel.invokeMethod<bool>('isFolderAccessible', {
        _folderRefKey: folderRef,
      }) ??
      false;

  @override
  Future<Map<String, dynamic>> writeFile({
    required String folderRef,
    required String sourcePath,
    required String fileName,
  }) async =>
      await _channel.invokeMapMethod<String, dynamic>('writeFile', {
        _folderRefKey: folderRef,
        'sourcePath': sourcePath,
        'fileName': fileName,
      }) ??
      const <String, dynamic>{};

  @override
  Future<List<Map<String, dynamic>>> listFiles({required String folderRef}) =>
      invokeChannelMapList(_channel, 'listFiles', {_folderRefKey: folderRef});

  @override
  Future<void> deleteFiles({
    required String folderRef,
    required List<String> fileRefs,
  }) => _channel.invokeMethod<void>(
    'deleteFiles',
    isIos
        ? {'bookmark': folderRef, 'fileNames': fileRefs}
        : {'treeUri': folderRef, 'fileUris': fileRefs},
  );

  @override
  Future<void> releaseFolder({required String folderRef}) => isIos
      ? Future<void>.value()
      : _channel.invokeMethod<void>('releaseFolder', {'treeUri': folderRef});
}

final class LocalFolderBackupDestination implements BackupDestination {
  static final Logger _logger = Logger('LocalFolderBackupDestination');
  static const String iosBookmarkUri = 'ios_bookmark';
  static const String _stagedIosBookmarkPrefix = 'ios_bookmark_staged:';

  static bool isStagedIosBookmarkUri(String? uri) =>
      uri != null && uri.startsWith(_stagedIosBookmarkPrefix);

  final LocalFolderBackupClient _client;
  final SecureStorageService secureStorageService;
  final bool _isIos;
  String? _stagedIosBookmark;
  String? _stagedIosBookmarkToken;
  int _stagedCounter = 0;

  LocalFolderBackupDestination({
    LocalFolderBackupClient? client,
    required this.secureStorageService,
    bool? isIos,
  }) : _isIos = isIos ?? Platform.isIOS,
       _client =
           client ??
           MethodChannelLocalFolderBackupClient(isIos: isIos ?? Platform.isIOS);

  static String committedIosBookmarkUri(String stagedUri) {
    final suffix = stagedUri.startsWith(_stagedIosBookmarkPrefix)
        ? stagedUri.substring(_stagedIosBookmarkPrefix.length)
        : stagedUri;
    return '$iosBookmarkUri:${DateTime.now().microsecondsSinceEpoch}_$suffix';
  }

  bool get hasStagedBookmark => _isIos && _stagedIosBookmark != null;

  void discardStagedBookmark() {
    _stagedIosBookmark = null;
    _stagedIosBookmarkToken = null;
  }

  Future<({bool committed, String? previousBookmark})> commitStagedBookmark({
    String? expectedToken,
  }) async {
    if (!hasStagedBookmark ||
        (expectedToken != null && expectedToken != _stagedIosBookmarkToken)) {
      return (committed: false, previousBookmark: null);
    }
    final previous = await secureStorageService.readLocalFolderBookmark();
    await secureStorageService.writeLocalFolderBookmark(_stagedIosBookmark!);
    _stagedIosBookmark = null;
    _stagedIosBookmarkToken = null;
    return (committed: true, previousBookmark: previous);
  }

  Future<void> restoreBookmark(String? previousBookmark) async {
    if (previousBookmark != null && previousBookmark.isNotEmpty) {
      await secureStorageService.writeLocalFolderBookmark(previousBookmark);
    } else {
      await secureStorageService.deleteLocalFolderBookmark();
    }
  }

  @override
  BackupProvider get provider => BackupProvider.localFile;

  @override
  void dispose() {}

  static BackupErrorCode _mapWriteError(String? code) =>
      code == 'FOLDER_ACCESS_LOST'
      ? BackupErrorCode.folderAccessLost
      : BackupErrorCode.unknown;

  @override
  Future<BackupDestinationSetupResult> connect() async {
    final Map<String, dynamic>? picked;
    try {
      picked = await _client.pickFolder();
    } on PlatformException catch (e) {
      throw BackupDestinationException(
        BackupErrorCode.folderAccessLost,
        e.message ?? 'Unable to open folder picker.',
      );
    } on MissingPluginException {
      throw const BackupDestinationException(
        BackupErrorCode.folderAccessLost,
        'Folder picker is unavailable on this platform.',
      );
    }
    if (picked == null) {
      return const BackupDestinationSetupResult(cancelled: true);
    }
    final displayName = (picked['displayName'] as String?) ?? 'Selected folder';
    if (_isIos) {
      final bookmark = picked['bookmark'] as String?;
      if (bookmark == null || bookmark.isEmpty) {
        throw const BackupDestinationException(
          BackupErrorCode.folderAccessLost,
          'Could not save access to the selected folder.',
        );
      }
      _stagedIosBookmark = bookmark;
      _stagedIosBookmarkToken = '$_stagedIosBookmarkPrefix${++_stagedCounter}';
      return BackupDestinationSetupResult(
        destinationUri: _stagedIosBookmarkToken,
        destinationLabel: displayName,
      );
    }
    final uri = picked['uri'] as String?;
    if (uri == null || uri.isEmpty) {
      return const BackupDestinationSetupResult(cancelled: true);
    }
    return BackupDestinationSetupResult(
      destinationUri: uri,
      destinationLabel: displayName,
    );
  }

  @override
  Future<void> disconnect({String? destinationUri}) async {
    _stagedIosBookmark = null;
    _stagedIosBookmarkToken = null;
    if (_isIos) {
      await secureStorageService.deleteLocalFolderBookmark();
      return;
    }
    if (destinationUri != null && destinationUri.isNotEmpty) {
      try {
        await _client.releaseFolder(folderRef: destinationUri);
      } catch (e, st) {
        // Best-effort SAF grant release.
        _logger.warning('Failed to release local backup folder grant', e, st);
      }
    }
  }

  Future<String?> _resolveFolderRef(String? destinationUri) => _isIos
      ? secureStorageService.readLocalFolderBookmark()
      : Future.value(destinationUri);

  Future<String> _requireFolderRef(String? destinationUri) async {
    final ref = await _resolveFolderRef(destinationUri);
    if (ref == null || ref.isEmpty) {
      throw const BackupDestinationException(
        BackupErrorCode.folderAccessLost,
        'Selected backup folder is no longer accessible. Please choose a folder.',
      );
    }
    return ref;
  }

  @override
  Future<bool> isAvailable({String? destinationUri}) async {
    final String? ref;
    if (_isIos && isStagedIosBookmarkUri(destinationUri)) {
      if (_stagedIosBookmark == null ||
          destinationUri != _stagedIosBookmarkToken) {
        return false;
      }
      ref = _stagedIosBookmark;
    } else {
      ref = await _resolveFolderRef(destinationUri);
    }
    if (ref == null || ref.isEmpty) return false;
    try {
      return await _client.isFolderAccessible(folderRef: ref);
    } on PlatformException catch (e, st) {
      _logger.warning(
        'Failed to check local backup folder accessibility',
        e,
        st,
      );
      return false;
    } on MissingPluginException {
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
    final folderRef = await _requireFolderRef(destinationUri);
    return guardPlatformCall(
      () async {
        final result = await _client.writeFile(
          folderRef: folderRef,
          sourcePath: stagedFile.path,
          fileName: fileName,
        );
        await _persistRefreshedBookmarkIfPresent(
          result['refreshedBookmark'],
          expectedBookmark: folderRef,
        );
        return UploadedBackupFile(
          remoteFileId: (result['id'] as String?) ?? fileName,
          fileName: (result['fileName'] as String?) ?? fileName,
          sizeBytes:
              (result['sizeBytes'] as num?)?.toInt() ??
              await stagedFile.length(),
          destinationUri: destinationUri,
        );
      },
      mapCode: _mapWriteError,
      fallbackMessage: 'Failed to write backup to local folder.',
    );
  }

  @override
  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
  }) async {
    final folderRef = await _requireFolderRef(destinationUri);
    return guardPlatformCall(
      () async => parseManagedBackupFileEntries(
        await _client.listFiles(folderRef: folderRef),
      ),
      mapCode: (_) => BackupErrorCode.folderAccessLost,
      fallbackMessage: 'Selected backup folder is no longer accessible.',
    );
  }

  @override
  Future<void> downloadBackup({
    required RemoteBackupFileDto file,
    required File destinationFile,
    String? destinationUri,
    bool interactiveAuth = false,
  }) async {
    throw const BackupDestinationException(
      BackupErrorCode.unknown,
      'Local folder backups can be imported using From Files.',
    );
  }

  @override
  Future<void> deleteBackups({
    required List<String> remoteFileIds,
    String? destinationUri,
  }) async {
    if (remoteFileIds.isEmpty) return;
    final folderRef = await _resolveFolderRef(destinationUri);
    if (folderRef == null || folderRef.isEmpty) return;
    try {
      await _client.deleteFiles(folderRef: folderRef, fileRefs: remoteFileIds);
    } on PlatformException catch (e, st) {
      // Retention cleanup failure should not fail an already-succeeded backup.
      _logger.warning(
        'Failed to delete ${remoteFileIds.length} old local backup(s)',
        e,
        st,
      );
    }
  }

  Future<void> _persistRefreshedBookmarkIfPresent(
    Object? rawBookmark, {
    required String expectedBookmark,
  }) async {
    if (_isIos && rawBookmark is String && rawBookmark.isNotEmpty) {
      try {
        final current = await secureStorageService.readLocalFolderBookmark();
        if (current != expectedBookmark) return;
        await secureStorageService.writeLocalFolderBookmark(rawBookmark);
      } catch (e, st) {
        // Bookmark refresh is best-effort and must not fail a completed write.
        _logger.warning('Failed to persist refreshed folder bookmark', e, st);
      }
    }
  }
}
