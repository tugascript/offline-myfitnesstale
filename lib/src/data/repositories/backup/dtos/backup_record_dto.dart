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

import 'package:equatable/equatable.dart';

import '../../../models/sqlite/backup_model.dart';
import '../../../utils/enums.dart';

final class BackupRecordDto extends Equatable {
  final int id;
  final BackupProvider provider;
  final BackupRunStatus status;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final String path;
  final bool encrypted;
  final int schemaVersion;
  final int? sizeBytes;
  final String? remoteFileId;
  final String? errorMessage;

  const BackupRecordDto({
    required this.id,
    required this.provider,
    required this.status,
    required this.startedAt,
    this.finishedAt,
    required this.path,
    required this.encrypted,
    required this.schemaVersion,
    this.sizeBytes,
    this.remoteFileId,
    this.errorMessage,
  });

  factory BackupRecordDto.fromModel(Backup model) {
    return BackupRecordDto(
      id: model.id ?? 0,
      provider: model.provider,
      status: model.status,
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        model.startedAt * 1000,
        isUtc: true,
      ),
      finishedAt: model.finishedAt != null
          ? DateTime.fromMillisecondsSinceEpoch(
              model.finishedAt! * 1000,
              isUtc: true,
            )
          : null,
      path: model.path,
      encrypted: model.encrypted,
      schemaVersion: model.schemaVersion,
      sizeBytes: model.sizeBytes,
      remoteFileId: model.remoteFileId,
      errorMessage: model.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    id,
    provider,
    status,
    startedAt,
    finishedAt,
    path,
    encrypted,
    schemaVersion,
    sizeBytes,
    remoteFileId,
    errorMessage,
  ];
}
