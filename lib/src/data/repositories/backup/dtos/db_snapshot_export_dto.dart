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

import '../../../../utils/nullable.dart';
import '../../core/dtos/dto.dart';

final class DbSnapshotExportDto extends Equatable implements Dto {
  final String fileName;
  final String? filePath;
  final int migrationVersion;
  final DateTime exportedAt;
  final int sizeBytes;

  const DbSnapshotExportDto({
    required this.fileName,
    this.filePath,
    required this.migrationVersion,
    required this.exportedAt,
    required this.sizeBytes,
  });

  @override
  DbSnapshotExportDto copyWith({
    String? fileName,
    Nullable<String?>? filePath,
    int? migrationVersion,
    DateTime? exportedAt,
    int? sizeBytes,
  }) {
    return DbSnapshotExportDto(
      fileName: fileName ?? this.fileName,
      filePath: filePath != null ? filePath.value : this.filePath,
      migrationVersion: migrationVersion ?? this.migrationVersion,
      exportedAt: exportedAt ?? this.exportedAt,
      sizeBytes: sizeBytes ?? this.sizeBytes,
    );
  }

  @override
  List<Object?> get props => [
    fileName,
    filePath,
    migrationVersion,
    exportedAt,
    sizeBytes,
  ];
}
