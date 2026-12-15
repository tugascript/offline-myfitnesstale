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
  static const MethodChannel _channel = MethodChannel(
    'myfitnesstale/icloud_backup',
  );

  const MethodChannelICloudBackupClient();

  @override
  Future<bool> isAvailable() async {
    return await _channel.invokeMethod<bool>('isAvailable') ?? false;
  }

  @override
  Future<Map<String, dynamic>> uploadFile({
    required String sourcePath,
    required String fileName,
  }) async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'uploadFile',
      <String, dynamic>{'sourcePath': sourcePath, 'fileName': fileName},
    );
    return result ?? const <String, dynamic>{};
  }

  @override
  Future<List<Map<String, dynamic>>> listFiles({
    bool includeCloudDiscovery = true,
  }) async {
    final rawList = await _channel.invokeListMethod<dynamic>(
      'listFiles',
      <String, dynamic>{'includeCloudDiscovery': includeCloudDiscovery},
    );
    if (rawList == null) return const [];
    return rawList
        .whereType<Map<Object?, Object?>>()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }

  @override
  Future<void> downloadFile({
    required String remoteId,
    required String destinationPath,
  }) async {
    await _channel.invokeMethod<void>('downloadFile', <String, dynamic>{
      'remoteId': remoteId,
      'destinationPath': destinationPath,
    });
  }

  @override
  Future<void> deleteFile({required String remoteId}) async {
    await _channel.invokeMethod<void>('deleteFile', <String, dynamic>{
      'remoteId': remoteId,
    });
  }
}

final class ICloudBackupDestination implements BackupDestination {
  static const String iCloudFolderLabel = 'iCloud Drive • My Fitness Tale';

  final ICloudBackupClient _client;

  ICloudBackupDestination({ICloudBackupClient? client})
    : _client = client ?? const MethodChannelICloudBackupClient();

  @override
  BackupProvider get provider => BackupProvider.iCloud;

  @override
  void dispose() {}

  @override
  Future<BackupDestinationSetupResult> connect() async {
    final available = await isAvailable();
    if (!available) {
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
  }) async {
    try {
      final result = await _client.uploadFile(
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
        destinationUri: 'icloud_documents',
        destinationLabel: iCloudFolderLabel,
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e, fallback: 'Failed to upload to iCloud.');
    }
  }

  @override
  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
    bool includeCloudDiscovery = true,
  }) async {
    try {
      final entries = await _client.listFiles(
        includeCloudDiscovery: includeCloudDiscovery,
      );
      return parseManagedBackupFileEntries(entries);
    } on PlatformException catch (e) {
      throw _mapPlatformException(
        e,
        fallback: 'Failed to list iCloud backups.',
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
    try {
      await _client.downloadFile(
        remoteId: file.id,
        destinationPath: destinationFile.path,
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(
        e,
        fallback: 'Failed to download backup from iCloud.',
      );
    }
  }

  @override
  Future<void> deleteBackup({
    required String remoteFileId,
    String? destinationUri,
  }) async {
    try {
      await _client.deleteFile(remoteId: remoteFileId);
    } on PlatformException catch (e) {
      throw _mapPlatformException(
        e,
        fallback: 'Failed to delete old iCloud backup.',
      );
    }
  }

  BackupDestinationException _mapPlatformException(
    PlatformException e, {
    required String fallback,
  }) {
    if (e.code == 'ICLOUD_UNAVAILABLE') {
      return BackupDestinationException(
        BackupErrorCode.icloudUnavailable,
        e.message ?? 'iCloud Drive is unavailable on this device.',
      );
    }
    return BackupDestinationException(
      BackupErrorCode.unknown,
      e.message ?? fallback,
    );
  }
}
