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

import '../../utils/enums.dart';
import 'backup_destination.dart';

abstract interface class ICloudBackupClient {
  Future<bool> isAvailable();

  Future<Map<String, dynamic>> uploadFile({
    required String sourcePath,
    required String fileName,
  });

  Future<List<Map<String, dynamic>>> listFiles({
    bool includeCloudDiscovery = true,
  });

  Future<void> downloadFile({
    required String remoteId,
    required String destinationPath,
  });

  Future<void> deleteFile({required String remoteId});
}

final class MethodChannelICloudBackupClient implements ICloudBackupClient {
  static const _channel = MethodChannel('myfitnesstale/icloud_backup');

  const MethodChannelICloudBackupClient();

  @override
  Future<bool> isAvailable() async =>
      await _channel.invokeMethod<bool>('isAvailable') ?? false;

  @override
  Future<Map<String, dynamic>> uploadFile({
    required String sourcePath,
    required String fileName,
  }) async =>
      await _channel.invokeMapMethod<String, dynamic>('uploadFile', {
        'sourcePath': sourcePath,
        'fileName': fileName,
      }) ??
      const <String, dynamic>{};

  @override
  Future<List<Map<String, dynamic>>> listFiles({
    bool includeCloudDiscovery = true,
  }) => invokeChannelMapList(_channel, 'listFiles', {
    'includeCloudDiscovery': includeCloudDiscovery,
  });

  @override
  Future<void> downloadFile({
    required String remoteId,
    required String destinationPath,
  }) => _channel.invokeMethod<void>('downloadFile', {
    'remoteId': remoteId,
    'destinationPath': destinationPath,
  });

  @override
  Future<void> deleteFile({required String remoteId}) =>
      _channel.invokeMethod<void>('deleteFile', {'remoteId': remoteId});

  Future<void> deleteFiles({required List<String> remoteIds}) =>
      _channel.invokeMethod<void>('deleteFiles', {'remoteIds': remoteIds});
}

final class ICloudBackupDestination implements BatchDeletableBackupDestination {
  static const String iCloudFolderLabel = 'iCloud Drive • My Fitness Tale';

  final ICloudBackupClient _client;

  ICloudBackupDestination({ICloudBackupClient? client})
    : _client = client ?? const MethodChannelICloudBackupClient();

  @override
  BackupProvider get provider => BackupProvider.iCloud;

  @override
  void dispose() {}

  static BackupErrorCode _mapErrorCode(String? code) =>
      code == 'ICLOUD_UNAVAILABLE'
      ? BackupErrorCode.icloudUnavailable
      : BackupErrorCode.unknown;

  @override
  Future<BackupDestinationSetupResult> connect() async {
    if (!await isAvailable()) {
      throw const BackupDestinationException(
        BackupErrorCode.icloudUnavailable,
        'iCloud Drive is unavailable. Sign in to iCloud in iOS Settings.',
      );
    }
    return const BackupDestinationSetupResult(
      destinationUri: 'icloud_documents',
      destinationLabel: iCloudFolderLabel,
    );
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<bool> isAvailable({String? destinationUri}) async {
    try {
      return await _client.isAvailable();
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
  }) => guardPlatformCall(
    () async {
      final result = await _client.uploadFile(
        sourcePath: stagedFile.path,
        fileName: fileName,
      );
      return UploadedBackupFile(
        remoteFileId: (result['id'] as String?) ?? fileName,
        fileName: fileName,
        sizeBytes:
            (result['sizeBytes'] as num?)?.toInt() ?? await stagedFile.length(),
        destinationUri: 'icloud_documents',
        destinationLabel: iCloudFolderLabel,
      );
    },
    mapCode: _mapErrorCode,
    fallbackMessage: 'Failed to upload to iCloud.',
  );

  @override
  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
    bool includeCloudDiscovery = true,
  }) => guardPlatformCall(
    () async => parseManagedBackupFileEntries(
      await _client.listFiles(includeCloudDiscovery: includeCloudDiscovery),
    ),
    mapCode: _mapErrorCode,
    fallbackMessage: 'Failed to list iCloud backups.',
  );

  @override
  Future<void> downloadBackup({
    required RemoteBackupFileDto file,
    required File destinationFile,
    String? destinationUri,
    bool interactiveAuth = false,
  }) => guardPlatformCall(
    () => _client.downloadFile(
      remoteId: file.id,
      destinationPath: destinationFile.path,
    ),
    mapCode: _mapErrorCode,
    fallbackMessage: 'Failed to download backup from iCloud.',
  );

  @override
  Future<void> deleteBackup({
    required String remoteFileId,
    String? destinationUri,
  }) => guardPlatformCall(
    () => _client.deleteFile(remoteId: remoteFileId),
    mapCode: _mapErrorCode,
    fallbackMessage: 'Failed to delete old iCloud backup.',
  );

  @override
  Future<void> deleteBackups({
    required List<String> remoteFileIds,
    String? destinationUri,
  }) async {
    if (remoteFileIds.isEmpty) return;
    if (_client case final MethodChannelICloudBackupClient mc) {
      await guardPlatformCall(
        () => mc.deleteFiles(remoteIds: remoteFileIds),
        mapCode: _mapErrorCode,
        fallbackMessage: 'Failed to delete old iCloud backups.',
      );
      return;
    }
    await Future.wait([
      for (final id in remoteFileIds)
        deleteBackup(remoteFileId: id, destinationUri: destinationUri),
    ]);
  }
}
