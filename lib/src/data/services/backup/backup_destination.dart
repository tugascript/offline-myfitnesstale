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

import 'package:path/path.dart' as p;

import '../../repositories/backup/dtos/remote_backup_file_dto.dart';
import '../../utils/enums.dart';

bool isManagedBackupFileName(String fileName) {
  if (fileName.isEmpty ||
      fileName.contains('/') ||
      fileName.contains(r'\') ||
      fileName.contains('..') ||
      p.basename(fileName) != fileName) {
    return false;
  }
  return fileName.startsWith('my_fitness_tale_backup_') &&
      (fileName.endsWith('.emftbackup') || fileName.endsWith('.umftbackup'));
}

List<RemoteBackupFileDto> parseManagedBackupFileEntries(
  List<Map<String, dynamic>> entries,
) {
  final files = <RemoteBackupFileDto>[];
  for (final entry in entries) {
    final id = entry['id'] as String?;
    final fileName = entry['fileName'] as String?;
    if (id == null || fileName == null || !isManagedBackupFileName(fileName)) {
      continue;
    }
    final sizeBytes = (entry['sizeBytes'] as num?)?.toInt() ?? 0;
    final modifiedAtMs = (entry['modifiedAtMs'] as num?)?.toInt() ?? 0;
    final isDownloaded = entry['isDownloaded'] as bool? ?? true;
    files.add(
      RemoteBackupFileDto(
        id: id,
        fileName: fileName,
        sizeBytes: sizeBytes,
        modifiedAt: DateTime.fromMillisecondsSinceEpoch(
          modifiedAtMs,
          isUtc: true,
        ),
        isEncrypted: fileName.endsWith('.emftbackup'),
        isDownloaded: isDownloaded,
      ),
    );
  }
  return files;
}

final class UploadedBackupFile {
  final String remoteFileId;
  final String fileName;
  final int sizeBytes;
  final String? destinationUri;
  final String? destinationLabel;

  const UploadedBackupFile({
    required this.remoteFileId,
    required this.fileName,
    required this.sizeBytes,
    this.destinationUri,
    this.destinationLabel,
  });
}

final class BackupDestinationSetupResult {
  final String? destinationUri;
  final String? destinationLabel;
  final bool cancelled;

  const BackupDestinationSetupResult({
    this.destinationUri,
    this.destinationLabel,
    this.cancelled = false,
  });
}

final class BackupDestinationException implements Exception {
  final BackupErrorCode code;
  final String message;

  const BackupDestinationException(this.code, this.message);

  @override
  String toString() => 'BackupDestinationException($code): $message';
}

abstract interface class BackupDestination {
  BackupProvider get provider;

  Future<BackupDestinationSetupResult> connect();

  Future<void> disconnect();

  Future<bool> isAvailable({String? destinationUri});

  Future<UploadedBackupFile> uploadBackup({
    required File stagedFile,
    required String fileName,
    required bool encrypted,
    required int schemaVersion,
    String? destinationUri,
  });

  Future<List<RemoteBackupFileDto>> listBackups({
    String? destinationUri,
    bool interactiveAuth = false,
    bool includeCloudDiscovery = true,
  });

  Future<void> downloadBackup({
    required RemoteBackupFileDto file,
    required File destinationFile,
    String? destinationUri,
    bool interactiveAuth = false,
  });

  Future<void> deleteBackup({
    required String remoteFileId,
    String? destinationUri,
  });

  void dispose();
}
