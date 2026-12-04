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

import '../../../../data/repositories/backup/dtos/json_export_dto.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

final class BackupState extends Equatable {
  final bool isExporting;
  final JsonExportDto? lastExport;
  final ErrorState? error;
  final bool exportCancelled;

  const BackupState({
    required this.isExporting,
    this.lastExport,
    this.error,
    this.exportCancelled = false,
  });

  factory BackupState.initial() {
    return const BackupState(isExporting: false);
  }

  BackupState copyWith({
    bool? isExporting,
    Nullable<JsonExportDto?>? lastExport,
    Nullable<ErrorState?>? error,
    bool? exportCancelled,
  }) {
    return BackupState(
      isExporting: isExporting ?? this.isExporting,
      lastExport: lastExport != null ? lastExport.value : this.lastExport,
      error: error != null ? error.value : this.error,
      exportCancelled: exportCancelled ?? this.exportCancelled,
    );
  }

  @override
  List<Object?> get props => [isExporting, lastExport, error, exportCancelled];
}
