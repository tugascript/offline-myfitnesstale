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
import 'package:path/path.dart' as p;

import '../../repositories/backup/dtos/remote_backup_file_dto.dart';
import '../../utils/enums.dart';

export '../../repositories/backup/dtos/remote_backup_file_dto.dart';

const int maxBackupCompressedFileBytes = 50 * 1024 * 1024; // 50 MiB

final RegExp _scheduledBackupFileNamePattern = RegExp(
  r'^my_fitness_tale_backup_(\d{4})(\d{2})(\d{2})_(\d{2})(\d{2})(\d{2})(?:_\d+_[0-9a-f]{5})?\.(?:e|u)mftbackup$',
);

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

bool isScheduledBackupFileName(String fileName) =>
    isManagedBackupFileName(fileName) &&
    _scheduledBackupFileNamePattern.hasMatch(fileName);

DateTime parseManagedBackupTimestampOrEpoch(String fileName) {
  final match = _scheduledBackupFileNamePattern.firstMatch(fileName);
  if (match != null) {
    return DateTime.utc(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      int.parse(match.group(4)!),
      int.parse(match.group(5)!),
      int.parse(match.group(6)!),
    );
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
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
    final modifiedAtMs = (entry['modifiedAtMs'] as num?)?.toInt() ?? 0;
    files.add(
      RemoteBackupFileDto(
        id: id,
        fileName: fileName,
        sizeBytes: (entry['sizeBytes'] as num?)?.toInt() ?? 0,
        modifiedAt: modifiedAtMs > 0
            ? DateTime.fromMillisecondsSinceEpoch(modifiedAtMs, isUtc: true)
            : parseManagedBackupTimestampOrEpoch(fileName),
        isEncrypted: fileName.endsWith('.emftbackup'),
        isDownloaded: entry['isDownloaded'] as bool? ?? true,
      ),
    );
  }
  return files;
}

Future<List<Map<String, dynamic>>> invokeChannelMapList(
  MethodChannel channel,
  String method, [
  Map<String, dynamic>? arguments,
]) async {
  final rawList = await channel.invokeMethod<List<dynamic>>(method, arguments);
  if (rawList == null) return const [];
  return [
    for (final raw in rawList)
      if (raw is Map) raw.map((key, value) => MapEntry(key.toString(), value)),
  ];
}

final Logger _backupDestinationLogger = Logger('BackupDestination');

Future<T> guardPlatformCall<T>(
  Future<T> Function() action, {
  required BackupErrorCode Function(String? code) mapCode,
  required String fallbackMessage,
}) async {
  try {
    return await action();
  } on PlatformException catch (e, st) {
    final mapped = mapCode(e.code);
    _backupDestinationLogger.warning(
      'Platform backup call failed: platformCode=${e.code} mappedCode=${mapped.name}',
      e,
      st,
    );
    throw BackupDestinationException(mapped, e.message ?? fallbackMessage);
  }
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

  Future<void> disconnect({String? destinationUri});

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
  });

  Future<void> downloadBackup({
    required RemoteBackupFileDto file,
    required File destinationFile,
    String? destinationUri,
    bool interactiveAuth = false,
  });

  Future<void> deleteBackups({
    required List<String> remoteFileIds,
    String? destinationUri,
  });

  void dispose();
}
