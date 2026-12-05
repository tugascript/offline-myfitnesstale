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

final class JsonImportDto extends Equatable implements Dto {
  final int migrationVersion;
  final DateTime importedAt;
  final int totalRows;
  final Map<String, int> tableCounts;

  const JsonImportDto({
    required this.migrationVersion,
    required this.importedAt,
    required this.totalRows,
    required this.tableCounts,
  });

  @override
  JsonImportDto copyWith({
    int? migrationVersion,
    DateTime? importedAt,
    int? totalRows,
    Map<String, int>? tableCounts,
  }) {
    return JsonImportDto(
      migrationVersion: migrationVersion ?? this.migrationVersion,
      importedAt: importedAt ?? this.importedAt,
      totalRows: totalRows ?? this.totalRows,
      tableCounts: tableCounts ?? this.tableCounts,
    );
  }

  @override
  List<Object?> get props => [
    migrationVersion,
    importedAt,
    totalRows,
    tableCounts,
  ];
}
