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
import '../../../../data/repositories/backup/dtos/json_import_dto.dart';
import '../../../../data/repositories/backup/dtos/staged_import_dto.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

enum BackupExportKind { json, compressed, encrypted, snapshot }

final class BackupState extends Equatable {
  final bool isExporting;
  final bool isImporting;
  final BackupExportKind? activeExportKind;
  final BackupExportKind? lastCompletedExportKind;
  final JsonExportDto? lastExport;
  final DbSnapshotExportDto? lastSnapshotExport;
  final JsonImportDto? lastImport;
  final StagedImportDto? pendingEncryptedImport;
  final ErrorState? error;
  final bool exportCancelled;
  final bool importCancelled;

  const BackupState({
    required this.isExporting,
    this.isImporting = false,
    this.activeExportKind,
    this.lastCompletedExportKind,
    this.lastExport,
    this.lastSnapshotExport,
    this.lastImport,
    this.pendingEncryptedImport,
    this.error,
    this.exportCancelled = false,
    this.importCancelled = false,
  });

  factory BackupState.initial() {
    return const BackupState(isExporting: false);
  }

  bool get isOperationRunning => isExporting || isImporting;

  bool get isBusy => isOperationRunning || pendingEncryptedImport != null;

  bool get isExportingJson =>
      isExporting && activeExportKind != BackupExportKind.snapshot;

  bool get isExportingSnapshot =>
      isExporting && activeExportKind == BackupExportKind.snapshot;

  BackupState copyWith({
    bool? isExporting,
    bool? isImporting,
    Nullable<BackupExportKind?>? activeExportKind,
    Nullable<BackupExportKind?>? lastCompletedExportKind,
    Nullable<JsonExportDto?>? lastExport,
    Nullable<DbSnapshotExportDto?>? lastSnapshotExport,
    Nullable<JsonImportDto?>? lastImport,
    Nullable<StagedImportDto?>? pendingEncryptedImport,
    Nullable<ErrorState?>? error,
    bool? exportCancelled,
    bool? importCancelled,
  }) {
    return BackupState(
      isExporting: isExporting ?? this.isExporting,
      isImporting: isImporting ?? this.isImporting,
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
      lastImport: lastImport != null ? lastImport.value : this.lastImport,
      pendingEncryptedImport: pendingEncryptedImport != null
          ? pendingEncryptedImport.value
          : this.pendingEncryptedImport,
      error: error != null ? error.value : this.error,
      exportCancelled: exportCancelled ?? this.exportCancelled,
      importCancelled: importCancelled ?? this.importCancelled,
    );
  }

  @override
  List<Object?> get props => [
    isExporting,
    isImporting,
    activeExportKind,
    lastCompletedExportKind,
    lastExport,
    lastSnapshotExport,
    lastImport,
    pendingEncryptedImport,
    error,
    exportCancelled,
    importCancelled,
  ];
}
