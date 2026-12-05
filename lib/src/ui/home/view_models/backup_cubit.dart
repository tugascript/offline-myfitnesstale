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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/backup/backup_repository.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/states/common_state.dart';
import 'states/backup_state.dart';

class BackupCubit extends Cubit<BackupState> {
  final BackupRepository _backupRepository;
  final Logger _logger = Logger('Backup Cubit');

  BackupCubit({required this._backupRepository}) : super(BackupState.initial());

  Future<void> exportDataToJson() async {
    if (state.isBusy) {
      _logger.info(
        'Backup operation already in progress, skipping JSON export',
      );
      return;
    }

    _logger.info('Exporting database data to JSON');
    emit(
      state.copyWith(
        isExporting: true,
        activeExportKind: const Nullable(BackupExportKind.json),
        error: const Nullable(null),
        exportCancelled: false,
      ),
    );

    final result = await _backupRepository.exportDataToJson();
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to export data to JSON', error);
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: const Nullable(BackupExportKind.json),
          exportCancelled: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    final exported = result.value;
    if (exported == null) {
      _logger.info('Data JSON export cancelled by user');
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: const Nullable(BackupExportKind.json),
          lastExport: const Nullable(null),
          exportCancelled: true,
          error: const Nullable(null),
        ),
      );
      return;
    }

    _logger.info('Exported data to JSON: ${exported.fileName}');
    emit(
      state.copyWith(
        isExporting: false,
        activeExportKind: const Nullable(null),
        lastCompletedExportKind: const Nullable(BackupExportKind.json),
        lastExport: Nullable(exported),
        exportCancelled: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> exportDatabaseSnapshot() async {
    if (state.isBusy) {
      _logger.info(
        'Backup operation already in progress, skipping database snapshot',
      );
      return;
    }

    _logger.info('Exporting SQLite database snapshot');
    emit(
      state.copyWith(
        isExporting: true,
        activeExportKind: const Nullable(BackupExportKind.snapshot),
        error: const Nullable(null),
        exportCancelled: false,
      ),
    );

    final result = await _backupRepository.exportDatabaseSnapshot();
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to export database snapshot', error);
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: const Nullable(BackupExportKind.snapshot),
          exportCancelled: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    final exported = result.value;
    if (exported == null) {
      _logger.info('Database snapshot export cancelled by user');
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: const Nullable(BackupExportKind.snapshot),
          lastSnapshotExport: const Nullable(null),
          exportCancelled: true,
          error: const Nullable(null),
        ),
      );
      return;
    }

    _logger.info('Exported database snapshot: ${exported.fileName}');
    emit(
      state.copyWith(
        isExporting: false,
        activeExportKind: const Nullable(null),
        lastCompletedExportKind: const Nullable(BackupExportKind.snapshot),
        lastSnapshotExport: Nullable(exported),
        exportCancelled: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> importDataFromJson() async {
    if (state.isBusy) {
      _logger.info(
        'Backup operation already in progress, skipping JSON import',
      );
      return;
    }

    _logger.info('Importing database data from JSON');
    emit(
      state.copyWith(
        isImporting: true,
        error: const Nullable(null),
        importCancelled: false,
      ),
    );

    final result = await _backupRepository.importDataFromJson();
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to import data from JSON', error);
      emit(
        state.copyWith(
          isImporting: false,
          importCancelled: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    final imported = result.value;
    if (imported == null) {
      _logger.info('Data JSON import cancelled by user');
      emit(
        state.copyWith(
          isImporting: false,
          lastImport: const Nullable(null),
          importCancelled: true,
          error: const Nullable(null),
        ),
      );
      return;
    }

    _logger.info(
      'Imported ${imported.totalRows} rows from JSON (v${imported.migrationVersion})',
    );
    emit(
      state.copyWith(
        isImporting: false,
        lastImport: Nullable(imported),
        importCancelled: false,
        error: const Nullable(null),
      ),
    );
  }
}
