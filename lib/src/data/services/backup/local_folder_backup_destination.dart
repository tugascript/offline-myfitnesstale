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

import '../../repositories/backup/dtos/remote_backup_file_dto.dart';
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

  Future<void> deleteFile({required String folderRef, required String fileRef});
}

final class MethodChannelLocalFolderBackupClient
    implements LocalFolderBackupClient {
  static const MethodChannel _channel = MethodChannel(
    'myfitnesstale/local_folder_backup',
  );

  final bool isIos;

  const MethodChannelLocalFolderBackupClient({required this.isIos});

  String get _folderRefKey => isIos ? 'bookmark' : 'treeUri';

  @override
  Future<Map<String, dynamic>?> pickFolder() {
    return _channel.invokeMapMethod<String, dynamic>('pickFolder');
  }

  @override
  Future<bool> isFolderAccessible({required String folderRef}) async {
    return await _channel.invokeMethod<bool>(
          'isFolderAccessible',
          <String, dynamic>{_folderRefKey: folderRef},
        ) ??
        false;
  }

  @override
  Future<Map<String, dynamic>> writeFile({
    required String folderRef,
    required String sourcePath,
    required String fileName,
  }) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'writeFile',
      <String, dynamic>{
        _folderRefKey: folderRef,
        'sourcePath': sourcePath,
        'fileName': fileName,
      },
    );
    return result ?? const <String, dynamic>{};
  }

  @override
  Future<List<Map<String, dynamic>>> listFiles({
    required String folderRef,
  }) async {
    final rawList = await _channel.invokeListMethod<dynamic>(
      'listFiles',
      <String, dynamic>{_folderRefKey: folderRef},
    );
    if (rawList == null) return const [];
    return rawList
        .whereType<Map<Object?, Object?>>()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  @override
  Future<void> deleteFile({
    required String folderRef,
    required String fileRef,
  }) async {
    await _channel.invokeMethod<void>(
      'deleteFile',
      isIos
          ? <String, dynamic>{'bookmark': folderRef, 'fileName': fileRef}
          : <String, dynamic>{'fileUri': fileRef},
    );
  }
}

final class LocalFolderBackupDestination implements BackupDestination {
  final LocalFolderBackupClient _client;
  final SecureStorageService secureStorageService;
  final bool _isIos;

  LocalFolderBackupDestination({
    LocalFolderBackupClient? client,
    required this.secureStorageService,
    bool? isIos,
  }) : _isIos = isIos ?? Platform.isIOS,
       _client =
           client ??
           MethodChannelLocalFolderBackupClient(isIos: isIos ?? Platform.isIOS);

  @override
  BackupProvider get provider => BackupProvider.localFile;

  @override
  void dispose() {}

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
      await secureStorageService.writeLocalFolderBookmark(bookmark);
      return BackupDestinationSetupResult(
        destinationUri: 'ios_bookmark',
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
  Future<void> disconnect() async {
    if (_isIos) {
      await secureStorageService.deleteLocalFolderBookmark();
    }
  }

  Future<String?> _resolveFolderRef(String? destinationUri) async {
    if (_isIos) {
      return secureStorageService.readLocalFolderBookmark();
    }
    return destinationUri;
  }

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
    final ref = await _resolveFolderRef(destinationUri);
    if (ref == null || ref.isEmpty) return false;
    try {
      return await _client.isFolderAccessible(folderRef: ref);
    } on PlatformException {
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
    try {
      final result = await _client.writeFile(
        folderRef: folderRef,
        sourcePath: stagedFile.path,
        fileName: fileName,
      );
      final remoteId = (result['id'] as String?) ?? fileName;
      final sizeBytes =
          (result['sizeBytes'] as num?)?.toInt() ?? await stagedFile.length();
      return UploadedBackupFile(
        remoteFileId: remoteId,
        fileName: fileName,
        sizeBytes: sizeBytes,
        destinationUri: destinationUri,
      );
    } on PlatformException catch (e) {
      throw BackupDestinationException(
        e.code == 'FOLDER_ACCESS_LOST'
            ? BackupErrorCode.folderAccessLost
            : BackupErrorCode.unknown,
        e.message ?? 'Failed to write backup to local folder.',
      );
    }
  }

  @override
  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
    bool includeCloudDiscovery = true,
  }) async {
    final folderRef = await _requireFolderRef(destinationUri);
    try {
      final entries = await _client.listFiles(folderRef: folderRef);
      return parseManagedBackupFileEntries(entries);
    } on PlatformException catch (e) {
      throw BackupDestinationException(
        BackupErrorCode.folderAccessLost,
        e.message ?? 'Selected backup folder is no longer accessible.',
      );
    }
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
  Future<void> deleteBackup({
    required String remoteFileId,
    String? destinationUri,
  }) async {
    final folderRef = await _resolveFolderRef(destinationUri);
    if (folderRef == null || folderRef.isEmpty) return;
    try {
      await _client.deleteFile(folderRef: folderRef, fileRef: remoteFileId);
    } on PlatformException {
      // Retention cleanup failure should not fail an already-succeeded backup.
    }
  }
}
