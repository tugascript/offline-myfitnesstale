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
import '../../../data/repositories/backup/dtos/backup_config_dto.dart';
import '../../../data/repositories/backup/dtos/db_snapshot_export_dto.dart';
import '../../../data/repositories/backup/dtos/json_export_dto.dart';
import '../../../data/repositories/backup/dtos/json_import_dto.dart';
import '../../../data/repositories/backup/dtos/remote_backup_file_dto.dart';
import '../../../data/repositories/backup/dtos/staged_import_dto.dart';
import '../../../data/repositories/backup/inputs/backup_config_input.dart';
import '../../../data/utils/enums.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../core/view_models/states/common_state.dart';
import 'states/backup_state.dart';

class BackupCubit extends Cubit<BackupState> {
  static const Duration _dueCheckThrottle = Duration(minutes: 5);

  final BackupRepository _backupRepository;
  final Logger _logger = Logger('Backup Cubit');
  DateTime? _lastDueCheckAt;

  BackupCubit({required this._backupRepository}) : super(BackupState.initial());

  Future<void> _runExport<T>({
    required BackupExportKind kind,
    required Future<Result<T?, ServiceError<OperationErrorTypes>>> Function()
    runExport,
    required String Function(T exported) fileNameOf,
    required BackupState Function(BackupState current, T? exported)
    applyExportResult,
  }) async {
    if (state.isBusy) {
      _logger.info(
        'Backup operation already in progress, skipping ${kind.name} export',
      );
      return;
    }

    _logger.info('Exporting database (${kind.name})');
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
      _logger.warning('Failed to export (${kind.name})', error);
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
      _logger.info('Export (${kind.name}) cancelled by user');
      emit(
        applyExportResult(
          state.copyWith(
            isExporting: false,
            activeExportKind: const Nullable(null),
            lastCompletedExportKind: Nullable(kind),
            exportCancelled: true,
            error: const Nullable(null),
          ),
          null,
        ),
      );
      return;
    }

    _logger.info('Exported (${kind.name}): ${fileNameOf(exported)}');
    emit(
      applyExportResult(
        state.copyWith(
          isExporting: false,
          activeExportKind: const Nullable(null),
          lastCompletedExportKind: Nullable(kind),
          exportCancelled: false,
          error: const Nullable(null),
        ),
        exported,
      ),
    );
  }

  Future<void> _runDataExport({
    required BackupExportKind kind,
    required Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
    Function()
    runExport,
  }) => _runExport<JsonExportDto>(
    kind: kind,
    runExport: runExport,
    fileNameOf: (exported) => exported.fileName,
    applyExportResult: (current, exported) =>
        current.copyWith(lastExport: Nullable(exported)),
  );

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

  Future<void> exportDatabaseSnapshot() => _runExport<DbSnapshotExportDto>(
    kind: BackupExportKind.snapshot,
    runExport: _backupRepository.exportDatabaseSnapshot,
    fileNameOf: (exported) => exported.fileName,
    applyExportResult: (current, exported) =>
        current.copyWith(lastSnapshotExport: Nullable(exported)),
  );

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
        final cancelResult = await _backupRepository.cancelStagedImport(
          pickResult.value!,
        );
        if (cancelResult.isErr()) {
          _logger.warning(
            'Failed to clean up staged import after cubit closed',
            cancelResult.error,
          );
        }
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

    await _continueFromStagedImport(
      staged,
      failureLogMessage: 'Failed to import backup file',
      successLogSuffix: '',
    );
  }

  Future<void> _continueFromStagedImport(
    StagedImportDto staged, {
    required String failureLogMessage,
    required String successLogSuffix,
  }) async {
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

    _applyStagedImportResult(
      result: importResult,
      staged: staged,
      allowPasswordRetry: false,
      failureLogMessage: failureLogMessage,
      successLogSuffix: successLogSuffix,
    );
  }

  Future<void> submitImportPassword(String password) async {
    final staged = state.pendingEncryptedImport;
    if (state.isOperationRunning || staged == null) {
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

    _applyStagedImportResult(
      result: result,
      staged: staged,
      allowPasswordRetry: true,
      failureLogMessage: 'Encrypted backup import failed',
      successLogSuffix: ' from encrypted backup',
    );
  }

  void _applyStagedImportResult({
    required Result<JsonImportDto, ServiceError<BackupImportErrorTypes>> result,
    required StagedImportDto staged,
    required bool allowPasswordRetry,
    required String failureLogMessage,
    required String successLogSuffix,
  }) {
    if (result.isErr()) {
      final error = result.error;
      final canRetryPassword =
          allowPasswordRetry &&
          (error.type == BackupImportErrorTypes.incorrectPassword ||
              error.type == BackupImportErrorTypes.invalidInput);
      _logger.warning(failureLogMessage, error);
      emit(
        state.copyWith(
          isImporting: false,
          importCancelled: false,
          pendingEncryptedImport: canRetryPassword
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
      'Imported ${imported.totalRows} rows$successLogSuffix (v${imported.migrationVersion})',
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
    if (state.isOperationRunning || staged == null) {
      return;
    }
    emit(
      state.copyWith(
        isImporting: true,
        pendingEncryptedImport: const Nullable(null),
        error: const Nullable(null),
      ),
    );
    final cancelResult = await _backupRepository.cancelStagedImport(staged);
    if (isClosed) return;
    if (cancelResult.isErr()) {
      final error = cancelResult.error;
      _logger.warning('Failed to cancel pending import', error);
      emit(
        state.copyWith(
          isImporting: false,
          pendingEncryptedImport: const Nullable(null),
          importCancelled: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }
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
      final cancelResult = await _backupRepository.cancelStagedImport(staged);
      if (cancelResult.isErr()) {
        _logger.warning(
          'Failed to clean up staged import on close',
          cancelResult.error,
        );
      }
    }
    _backupRepository.dispose();
    return super.close();
  }

  Future<void> loadBackupConfig() async {
    if (state.isLoadingConfig || state.isSavingConfig) return;
    emit(state.copyWith(isLoadingConfig: true));
    final result = await _backupRepository.getBackupConfig();
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      emit(
        state.copyWith(
          isLoadingConfig: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(isLoadingConfig: false, config: Nullable(result.value)),
    );
  }

  Future<void> reconcileAndCheckDueBackup() async {
    if (state.isBusy) return;
    await _backupRepository.reconcileBackupSchedule();
    if (isClosed || state.isBusy) return;
    await checkDueBackupIfNeeded(force: true);
  }

  Future<void> checkDueBackupIfNeeded({bool force = false}) async {
    if (isClosed || state.isBusy) return;
    final now = DateTime.now();
    if (!force &&
        _lastDueCheckAt != null &&
        now.difference(_lastDueCheckAt!) < _dueCheckThrottle) {
      return;
    }
    _lastDueCheckAt = now;
    final runResult = await _backupRepository.runScheduledBackupIfDue(
      isBackground: false,
    );
    if (isClosed) return;
    if ((runResult.isOk() &&
            runResult.value.outcome == ScheduledBackupRunOutcome.completed) ||
        runResult.isErr()) {
      await loadBackupConfig();
    }
  }

  Future<BackupConfigDto?> _ensureConfigLoaded() async {
    if (state.config != null) return state.config;
    await loadBackupConfig();
    return state.config;
  }

  BackupConfigInput _configInputFrom(
    BackupConfigDto current, {
    BackupProvider? provider,
    BackupSchedule? schedule,
    bool? backupsOn,
    bool? encrypted,
    bool? wifiOnly,
    String? destinationUri,
    String? destinationLabel,
    bool clearDestination = false,
    String? passkey,
  }) => BackupConfigInput(
    provider: provider ?? current.provider,
    schedule: schedule ?? current.schedule,
    backupsOn: backupsOn ?? current.backupsOn,
    encrypted: encrypted ?? current.encrypted,
    wifiOnly: wifiOnly ?? current.wifiOnly,
    destinationUri: clearDestination
        ? null
        : (destinationUri ?? current.destinationUri),
    destinationLabel: clearDestination
        ? null
        : (destinationLabel ?? current.destinationLabel),
    passkey: passkey,
  );

  Future<BackupDestinationSetupResult?> _connectProvider(
    BackupProvider provider,
  ) async {
    emit(state.copyWith(isSavingConfig: true, error: const Nullable(null)));
    final connectResult = await _backupRepository.connectBackupProvider(
      provider,
    );
    if (isClosed) return null;

    if (connectResult.isErr()) {
      final error = connectResult.error;
      emit(
        state.copyWith(
          isSavingConfig: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return null;
    }

    final setup = connectResult.value;
    if (setup.cancelled) {
      emit(state.copyWith(isSavingConfig: false));
      return null;
    }
    return setup;
  }

  Future<void> _saveConfig(BackupConfigInput input) async {
    emit(state.copyWith(isSavingConfig: true, error: const Nullable(null)));
    final result = await _backupRepository.saveBackupConfig(input);
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      emit(
        state.copyWith(
          isSavingConfig: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isSavingConfig: false,
        config: Nullable(result.value),
        error: const Nullable(null),
      ),
    );
  }

  Future<void> _runConfigMutation(
    Future<void> Function(BackupConfigDto current) mutate,
  ) async {
    if (state.isBusy) return;
    final current = await _ensureConfigLoaded();
    if (isClosed || current == null) return;
    await mutate(current);
  }

  Future<void> toggleBackupsOn(bool enabled) =>
      _runConfigMutation((current) async {
        if (!enabled) {
          await _saveConfig(
            _configInputFrom(current, backupsOn: false, encrypted: false),
          );
          return;
        }

        final setup = await _connectProvider(current.provider);
        if (isClosed || setup == null) return;

        await _saveConfig(
          _configInputFrom(
            current,
            backupsOn: true,
            encrypted: current.encrypted && current.hasStoredPasskey,
            destinationUri: setup.destinationUri,
            destinationLabel: setup.destinationLabel,
          ),
        );
      });

  Future<void> updateBackupSchedule(BackupSchedule schedule) =>
      _runConfigMutation((current) async {
        if (current.schedule == schedule) return;
        await _saveConfig(_configInputFrom(current, schedule: schedule));
      });

  Future<void> updateBackupProvider(BackupProvider provider) =>
      _runConfigMutation((current) async {
        if (current.provider == provider) return;

        if (!current.backupsOn) {
          await _saveConfig(
            _configInputFrom(
              current,
              provider: provider,
              backupsOn: false,
              clearDestination: true,
            ),
          );
          return;
        }

        final setup = await _connectProvider(provider);
        if (isClosed || setup == null) return;

        await _saveConfig(
          _configInputFrom(
            current,
            provider: provider,
            backupsOn: true,
            destinationUri: setup.destinationUri,
            destinationLabel: setup.destinationLabel,
            clearDestination:
                setup.destinationUri == null && setup.destinationLabel == null,
          ),
        );
      });

  Future<void> toggleBackupEncryption({
    required bool encrypted,
    String? passkey,
  }) => _runConfigMutation((current) async {
    await _saveConfig(
      _configInputFrom(
        current,
        encrypted: encrypted,
        passkey: encrypted ? passkey : null,
      ),
    );
  });

  Future<bool> changeBackupPasskey(String passkey) async {
    if (state.isBusy) return false;
    emit(state.copyWith(isSavingConfig: true, error: const Nullable(null)));
    final result = await _backupRepository.updateScheduledBackupPasskey(
      passkey,
    );
    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      emit(
        state.copyWith(
          isSavingConfig: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return false;
    }

    emit(
      state.copyWith(
        isSavingConfig: false,
        config: Nullable(result.value),
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<void> toggleWifiOnly(bool wifiOnly) =>
      _runConfigMutation((current) async {
        if (current.wifiOnly == wifiOnly) return;
        await _saveConfig(_configInputFrom(current, wifiOnly: wifiOnly));
      });

  Future<void> pickLocalBackupFolder() => _runConfigMutation((current) async {
    final setup = await _connectProvider(BackupProvider.localFile);
    if (isClosed || setup == null) return;

    await _saveConfig(
      _configInputFrom(
        current,
        provider: BackupProvider.localFile,
        destinationUri: setup.destinationUri,
        destinationLabel: setup.destinationLabel,
        clearDestination:
            setup.destinationUri == null && setup.destinationLabel == null,
      ),
    );
  });

  Future<void> reconnectBackupProvider() => _runConfigMutation((current) async {
    final setup = await _connectProvider(current.provider);
    if (isClosed || setup == null) return;

    await _saveConfig(
      _configInputFrom(
        current,
        destinationUri: setup.destinationUri,
        destinationLabel: setup.destinationLabel,
      ),
    );
  });

  Future<void> runBackupNow() async {
    if (state.isBusy) return;
    emit(
      state.copyWith(
        isRunningScheduledBackup: true,
        error: const Nullable(null),
      ),
    );

    final result = await _backupRepository.runBackupNow();
    if (isClosed) return;

    final configResult = await _backupRepository.getBackupConfig();
    if (isClosed) return;
    final refreshedConfig = configResult.isOk()
        ? configResult.value
        : state.config;

    if (result.isErr()) {
      final error = result.error;
      emit(
        state.copyWith(
          isRunningScheduledBackup: false,
          config: Nullable(refreshedConfig),
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isRunningScheduledBackup: false,
        config: Nullable(refreshedConfig),
        lastScheduledBackup: Nullable(result.value),
        error: const Nullable(null),
      ),
    );
  }

  Future<void> loadCloudBackupsForRestore(BackupProvider provider) async {
    if (state.isListingCloudBackups) return;
    emit(
      state.copyWith(
        isListingCloudBackups: true,
        cloudBackups: const [],
        cloudBackupsError: const Nullable(null),
      ),
    );

    final result = await _backupRepository.listCloudBackups(provider);
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      emit(
        state.copyWith(
          isListingCloudBackups: false,
          cloudBackups: const [],
          cloudBackupsError: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isListingCloudBackups: false,
        cloudBackups: result.value,
        cloudBackupsError: const Nullable(null),
      ),
    );
  }

  Future<void> restoreFromCloudBackup({
    required BackupProvider provider,
    required RemoteBackupFileDto file,
  }) async {
    if (state.isBusy) return;
    emit(
      state.copyWith(
        isImporting: true,
        pendingEncryptedImport: const Nullable(null),
        importCancelled: false,
        error: const Nullable(null),
      ),
    );

    final downloadResult = await _backupRepository.downloadAndStageCloudBackup(
      provider: provider,
      file: file,
    );
    if (isClosed) {
      if (downloadResult.isOk()) {
        await _backupRepository.cancelStagedImport(downloadResult.value);
      }
      return;
    }

    if (downloadResult.isErr()) {
      final error = downloadResult.error;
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

    await _continueFromStagedImport(
      downloadResult.value,
      failureLogMessage: 'Failed to restore cloud backup',
      successLogSuffix: ' from cloud backup',
    );
  }
}
