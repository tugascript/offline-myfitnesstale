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

import '../../../../data/repositories/backup/dtos/db_snapshot_export_dto.dart';
import '../../../../data/repositories/backup/dtos/json_export_dto.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

enum BackupExportKind { json, snapshot }

final class BackupState extends Equatable {
  final bool isExporting;
  final BackupExportKind? activeExportKind;
  final BackupExportKind? lastCompletedExportKind;
  final JsonExportDto? lastExport;
  final DbSnapshotExportDto? lastSnapshotExport;
  final ErrorState? error;
  final bool exportCancelled;

  const BackupState({
    required this.isExporting,
    this.activeExportKind,
    this.lastCompletedExportKind,
    this.lastExport,
    this.lastSnapshotExport,
    this.error,
    this.exportCancelled = false,
  });

  factory BackupState.initial() {
    return const BackupState(isExporting: false);
  }

  bool get isExportingJson =>
      isExporting && activeExportKind != BackupExportKind.snapshot;

  bool get isExportingSnapshot =>
      isExporting && activeExportKind == BackupExportKind.snapshot;

  BackupState copyWith({
    bool? isExporting,
    Nullable<BackupExportKind?>? activeExportKind,
    Nullable<BackupExportKind?>? lastCompletedExportKind,
    Nullable<JsonExportDto?>? lastExport,
    Nullable<DbSnapshotExportDto?>? lastSnapshotExport,
    Nullable<ErrorState?>? error,
    bool? exportCancelled,
  }) {
    return BackupState(
      isExporting: isExporting ?? this.isExporting,
      activeExportKind: activeExportKind != null
          ? activeExportKind.value
          : this.activeExportKind,
      lastCompletedExportKind: lastCompletedExportKind != null
          ? lastCompletedExportKind.value
          : this.lastCompletedExportKind,
      lastExport: lastExport != null ? lastExport.value : this.lastExport,
      lastSnapshotExport: lastSnapshotExport != null
          ? lastSnapshotExport.value
          : this.lastSnapshotExport,
      error: error != null ? error.value : this.error,
      exportCancelled: exportCancelled ?? this.exportCancelled,
    );
  }

  @override
  List<Object?> get props => [
    isExporting,
    activeExportKind,
    lastCompletedExportKind,
    lastExport,
    lastSnapshotExport,
    error,
    exportCancelled,
  ];
}
