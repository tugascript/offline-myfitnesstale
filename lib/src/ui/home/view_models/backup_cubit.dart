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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/backup/backup_repository.dart';
import '../../../data/repositories/backup/dtos/json_export_dto.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../core/view_models/states/common_state.dart';
import 'states/backup_state.dart';

class BackupCubit extends Cubit<BackupState> {
  final BackupRepository _backupRepository;
  final Logger _logger = Logger('Backup Cubit');

  BackupCubit({required this._backupRepository}) : super(BackupState.initial());

  Future<void> _runDataExport({
    required BackupExportKind kind,
    required Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
    Function()
    runExport,
  }) async {
    if (state.isBusy) {
      _logger.info(
        'Backup operation already in progress, skipping ${kind.name} export',
      );
      return;
    }

    _logger.info('Exporting database data (${kind.name})');
    emit(
      state.copyWith(
        isExporting: true,
        activeExportKind: Nullable(kind),
        error: const Nullable(null),
        exportCancelled: false,
      ),
    );

    final result = await runExport();
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to export data (${kind.name})', error);
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: Nullable(kind),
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
      _logger.info('Data export (${kind.name}) cancelled by user');
      emit(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: Nullable(kind),
          lastExport: const Nullable(null),
          exportCancelled: true,
          error: const Nullable(null),
        ),
      );
      return;
    }

    _logger.info('Exported data (${kind.name}): ${exported.fileName}');
    emit(
      state.copyWith(
        isExporting: false,
        activeExportKind: const Nullable(null),
        lastCompletedExportKind: Nullable(kind),
        lastExport: Nullable(exported),
        exportCancelled: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> exportDataToJson() => _runDataExport(
    kind: BackupExportKind.json,
    runExport: _backupRepository.exportDataToJson,
  );

  Future<void> exportCompressedBackup() => _runDataExport(
    kind: BackupExportKind.compressed,
    runExport: _backupRepository.exportCompressedBackup,
  );

  Future<void> exportEncryptedBackup(String password) => _runDataExport(
    kind: BackupExportKind.encrypted,
    runExport: () => _backupRepository.exportEncryptedBackup(password),
  );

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

  /// Picks a `.emftbackup`, `.umftbackup`, or `.json` file, validates its
  /// extension and headers, and either imports immediately or pauses in
  /// `pendingEncryptedImport` so the UI can prompt for the backup password.
  Future<void> importBackupFromFile() async {
    if (state.isBusy) {
      _logger.info(
        'Backup operation already in progress, skipping backup import',
      );
      return;
    }

    final previousPending = state.pendingEncryptedImport;
    if (previousPending != null) {
      await _backupRepository.cancelStagedImport(previousPending);
    }

    _logger.info('Picking backup file for import');
    emit(
      state.copyWith(
        isImporting: true,
        pendingEncryptedImport: const Nullable(null),
        error: const Nullable(null),
        importCancelled: false,
      ),
    );

    final pickResult = await _backupRepository.pickImportBackup();
    if (isClosed) {
      if (pickResult.isOk() && pickResult.value != null) {
        await _backupRepository.cancelStagedImport(pickResult.value!);
      }
      return;
    }

    if (pickResult.isErr()) {
      final error = pickResult.error;
      _logger.warning('Failed to pick backup file', error);
      emit(
        state.copyWith(
          isImporting: false,
          importCancelled: false,
          pendingEncryptedImport: const Nullable(null),
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    final staged = pickResult.value;
    if (staged == null) {
      _logger.info('Backup import cancelled by user');
      emit(
        state.copyWith(
          isImporting: false,
          lastImport: const Nullable(null),
          pendingEncryptedImport: const Nullable(null),
          importCancelled: true,
          error: const Nullable(null),
        ),
      );
      return;
    }

    if (staged.requiresPassword) {
      _logger.info('Encrypted backup staged; awaiting password');
      emit(
        state.copyWith(
          isImporting: false,
          pendingEncryptedImport: Nullable(staged),
          importCancelled: false,
          error: const Nullable(null),
        ),
      );
      return;
    }

    final importResult = await _backupRepository.importBackupFromStagedFile(
      staged: staged,
    );
    if (isClosed) return;

    if (importResult.isErr()) {
      final error = importResult.error;
      _logger.warning('Failed to import backup file', error);
      emit(
        state.copyWith(
          isImporting: false,
          importCancelled: false,
          pendingEncryptedImport: const Nullable(null),
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    final imported = importResult.value;
    _logger.info(
      'Imported ${imported.totalRows} rows (v${imported.migrationVersion})',
    );
    emit(
      state.copyWith(
        isImporting: false,
        lastImport: Nullable(imported),
        pendingEncryptedImport: const Nullable(null),
        importCancelled: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> submitImportPassword(String password) async {
    final staged = state.pendingEncryptedImport;
    if (state.isBusy || staged == null) {
      return;
    }

    _logger.info('Decrypting and importing staged encrypted backup');
    emit(
      state.copyWith(
        isImporting: true,
        error: const Nullable(null),
        importCancelled: false,
      ),
    );

    final result = await _backupRepository.importBackupFromStagedFile(
      staged: staged,
      password: password,
    );
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      final stillStaged = await File(staged.filePath).exists();
      _logger.warning('Encrypted backup import failed', error);
      emit(
        state.copyWith(
          isImporting: false,
          importCancelled: false,
          pendingEncryptedImport: stillStaged
              ? Nullable(staged)
              : const Nullable(null),
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    final imported = result.value;
    _logger.info(
      'Imported ${imported.totalRows} rows from encrypted backup (v${imported.migrationVersion})',
    );
    emit(
      state.copyWith(
        isImporting: false,
        lastImport: Nullable(imported),
        pendingEncryptedImport: const Nullable(null),
        importCancelled: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> cancelPendingImport() async {
    final staged = state.pendingEncryptedImport;
    if (staged != null) {
      await _backupRepository.cancelStagedImport(staged);
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        isImporting: false,
        pendingEncryptedImport: const Nullable(null),
        importCancelled: true,
        error: const Nullable(null),
      ),
    );
  }

  @override
  Future<void> close() async {
    final staged = state.pendingEncryptedImport;
    if (staged != null) {
      await _backupRepository.cancelStagedImport(staged);
    }
    return super.close();
  }
}
