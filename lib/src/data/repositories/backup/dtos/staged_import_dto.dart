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

import '../../core/dtos/dto.dart';
import '../backup_binary_codec.dart';

final class StagedImportDto extends Equatable implements Dto {
  final String filePath;
  final String originalFileName;
  final BackupFileFormat format;

  const StagedImportDto({
    required this.filePath,
    required this.originalFileName,
    required this.format,
  });

  bool get requiresPassword => format == BackupFileFormat.encryptedBackup;

  @override
  StagedImportDto copyWith({
    String? filePath,
    String? originalFileName,
    BackupFileFormat? format,
  }) {
    return StagedImportDto(
      filePath: filePath ?? this.filePath,
      originalFileName: originalFileName ?? this.originalFileName,
      format: format ?? this.format,
    );
  }

  @override
  List<Object?> get props => [filePath, originalFileName, format];
}
