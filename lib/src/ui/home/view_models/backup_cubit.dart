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
  final DateTime Function() _nowProvider;
  final Logger _logger = Logger('Backup Cubit');
  DateTime? _lastDueCheckAt;
  bool _resumeInFlight = false;

  BackupCubit({
    required this._backupRepository,
    DateTime Function()? nowProvider,
  }) : _nowProvider = nowProvider ?? _backupRepository.nowUtc,
       super(BackupState.initial());

  ErrorState _toErrorState(ServiceError<ErrorTypes> error) =>
      ErrorState(type: error.type.name, description: error.description);

  Future<void> _runExport<T>({
    required BackupExportKind kind,
    required Future<Result<T?, ServiceError<OperationErrorTypes>>> Function()
    runExport,
    required String Function(T exported) fileNameOf,
    required BackupState Function(BackupState current, T? exported)
    applyExportResult,
  }) async {
    if (isClosed || state.isBusy) {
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
          error: Nullable(_toErrorState(error)),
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
    if (isClosed || state.isBusy) {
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
          error: Nullable(_toErrorState(error)),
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
        config: const Nullable(null),
        lastScheduledBackup: const Nullable(null),
        importCancelled: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> importBackupFromFile() => _runStagedImport<OperationErrorTypes>(
    startLogMessage: 'Picking backup file for import',
    failureLogMessage: 'Failed to import backup file',
    successLogSuffix: '',
    stage: _backupRepository.pickImportBackup,
  );

  Future<void> _runStagedImport<E extends ErrorTypes>({
    required String startLogMessage,
    required String failureLogMessage,
    required String successLogSuffix,
    required Future<Result<StagedImportDto?, ServiceError<E>>> Function() stage,
  }) async {
    if (isClosed || state.isBusy) return;
    _logger.info(startLogMessage);
    emit(
      state.copyWith(
        isImporting: true,
        pendingEncryptedImport: const Nullable(null),
        error: const Nullable(null),
        importCancelled: false,
      ),
    );

    final stageResult = await stage();
    if (isClosed) {
      if (stageResult.isOk() && stageResult.value != null) {
        final cleanupRes = await _backupRepository.cancelStagedImport(
          stageResult.value!,
        );
        if (cleanupRes.isErr()) {
          _logger.warning(
            'Failed to clean up staged import after cubit closed',
            cleanupRes.error,
          );
        }
      }
      return;
    }

    if (stageResult.isErr()) {
      final error = stageResult.error;
      _logger.warning(failureLogMessage, error);
      emit(
        state.copyWith(
          isImporting: false,
          importCancelled: false,
          pendingEncryptedImport: const Nullable(null),
          error: Nullable(_toErrorState(error)),
        ),
      );
      return;
    }

    final staged = stageResult.value;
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
      failureLogMessage: failureLogMessage,
      successLogSuffix: successLogSuffix,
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
    if (isClosed || state.isOperationRunning || staged == null) {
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
    if (isClosed) {
      final cleanupRes = await _backupRepository.cancelStagedImport(staged);
      if (cleanupRes.isErr()) {
        _logger.warning(
          'Failed to clean up staged import after cubit closed',
          cleanupRes.error,
        );
      }
      return;
    }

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
              error.type == BackupImportErrorTypes.invalidInput ||
              error.type == BackupImportErrorTypes.backupInProgress);
      _logger.warning(failureLogMessage, error);
      emit(
        state.copyWith(
          isImporting: false,
          importCancelled: false,
          pendingEncryptedImport: canRetryPassword
              ? Nullable(staged)
              : const Nullable(null),
          error: Nullable(_toErrorState(error)),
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
        config: const Nullable(null),
        lastScheduledBackup: const Nullable(null),
        pendingEncryptedImport: const Nullable(null),
        importCancelled: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> cancelPendingImport() async {
    final staged = state.pendingEncryptedImport;
    if (isClosed || state.isOperationRunning || staged == null) {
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
          error: Nullable(_toErrorState(error)),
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
    final wasImporting = state.isImporting;
    await super.close();
    if (staged != null && !wasImporting) {
      final cancelResult = await _backupRepository.cancelStagedImport(staged);
      if (cancelResult.isErr()) {
        _logger.warning(
          'Failed to clean up staged import on close',
          cancelResult.error,
        );
      }
    }
    _backupRepository.dispose();
  }

  Future<void> loadBackupConfig() async {
    if (isClosed || state.isLoadingConfig || state.isBusy) return;
    emit(state.copyWith(isLoadingConfig: true));
    try {
      final result = await _backupRepository.getBackupConfig();
      if (isClosed) return;
      if (state.isBusy) {
        emit(state.copyWith(isLoadingConfig: false));
        return;
      }

      if (result.isErr()) {
        emit(
          state.copyWith(
            isLoadingConfig: false,
            error: Nullable(_toErrorState(result.error)),
          ),
        );
        return;
      }

      emit(
        state.copyWith(isLoadingConfig: false, config: Nullable(result.value)),
      );
    } catch (_) {
      if (!isClosed) emit(state.copyWith(isLoadingConfig: false));
      rethrow;
    }
  }

  Future<void> refreshBackupConfigIfIdle() async {
    if (isClosed || state.isBusy || state.isLoadingConfig) return;
    final result = await _backupRepository.getBackupConfig();
    if (isClosed || state.isBusy || state.isLoadingConfig || result.isErr()) {
      return;
    }
    if (state.config != result.value) {
      emit(state.copyWith(config: Nullable(result.value)));
    }
  }

  Future<void> handleAppResumed() async {
    if (isClosed || _resumeInFlight || state.isBusy) return;
    if (state.config != null && !state.config!.backupsOn) return;
    _resumeInFlight = true;
    try {
      await refreshBackupConfigIfIdle();
      if (isClosed || state.isBusy) return;
      await checkDueBackupIfNeeded();
    } finally {
      _resumeInFlight = false;
    }
  }

  Future<void> initializeAndCheckDueBackup() async {
    if (state.isBusy) return;
    if (state.config == null && !state.isLoadingConfig) {
      await loadBackupConfig();
    }
    if (isClosed || state.isBusy) return;
    await _backupRepository.reconcileBackupSchedule();
    if (isClosed || state.isBusy || state.config?.backupsOn != true) return;
    await checkDueBackupIfNeeded(force: true);
  }

  static bool _isWithinDuration(
    DateTime? since,
    Duration window,
    DateTime nowUtc,
  ) {
    if (since == null) return false;
    final elapsed = nowUtc.difference(since);
    return !elapsed.isNegative && elapsed < window;
  }

  Future<BackupConfigDto?> _reloadConfigOr(BackupConfigDto? fallback) async {
    final configResult = await _backupRepository.getBackupConfig();
    return configResult.isOk() ? configResult.value : fallback;
  }

  Future<void> checkDueBackupIfNeeded({bool force = false}) async {
    if (isClosed || state.isBusy) return;
    final currentConfig = state.config;
    final nowUtc = _nowProvider().toUtc();
    if (currentConfig != null) {
      if (!currentConfig.backupsOn) return;
      if (_isWithinDuration(
            currentConfig.lastCompletedBackup?.finishedAt,
            currentConfig.schedule.interval,
            nowUtc,
          ) ||
          _isWithinDuration(
            currentConfig.lastErrorAt,
            BackupRepository.foregroundErrorRetryCooldown,
            nowUtc,
          )) {
        return;
      }
    }
    if (!force &&
        _lastDueCheckAt != null &&
        nowUtc.difference(_lastDueCheckAt!) < _dueCheckThrottle) {
      return;
    }
    _lastDueCheckAt = nowUtc;
    emit(
      state.copyWith(
        isRunningScheduledBackup: true,
        lastScheduledBackup: const Nullable(null),
        error: const Nullable(null),
      ),
    );
    try {
      final runResult = await _backupRepository.runScheduledBackupIfDue(
        isBackground: false,
      );
      if (isClosed) return;
      final shouldReloadConfig =
          runResult.isErr() ||
          runResult.value.outcome == ScheduledBackupRunOutcome.completed ||
          runResult.value.outcome == ScheduledBackupRunOutcome.notDue ||
          runResult.value.outcome == ScheduledBackupRunOutcome.cooldownActive;
      final nextConfig = shouldReloadConfig
          ? await _reloadConfigOr(state.config)
          : state.config;
      if (isClosed) return;
      emit(
        state.copyWith(
          isRunningScheduledBackup: false,
          config: shouldReloadConfig ? Nullable(nextConfig) : null,
          lastScheduledBackup: const Nullable(null),
        ),
      );
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isRunningScheduledBackup: false,
            lastScheduledBackup: const Nullable(null),
          ),
        );
      }
      rethrow;
    }
  }

  Future<BackupConfigDto?> _ensureConfigLoaded() async {
    if (state.config != null) return state.config;
    await loadBackupConfig();
    return state.config;
  }

  bool _applyConfigResult(
    Result<BackupConfigDto, ServiceError<ErrorTypes>> result,
  ) {
    if (result.isErr()) {
      emit(
        state.copyWith(
          isSavingConfig: false,
          error: Nullable(_toErrorState(result.error)),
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

  Future<void> _connectAndSave({
    required BackupProvider provider,
    required BackupConfigInput Function(BackupDestinationSetupResult setup)
    buildInput,
  }) async {
    if (isClosed) return;
    emit(state.copyWith(isSavingConfig: true, error: const Nullable(null)));
    final connectResult = await _backupRepository.connectBackupProvider(
      provider,
    );
    if (isClosed) {
      if (connectResult.isOk() && !connectResult.value.cancelled) {
        await _backupRepository.discardConnectedDestination(
          provider,
          connectResult.value,
        );
      }
      return;
    }
    if (connectResult.isErr()) {
      emit(
        state.copyWith(
          isSavingConfig: false,
          error: Nullable(_toErrorState(connectResult.error)),
        ),
      );
      return;
    }
    final setup = connectResult.value;
    if (setup.cancelled) {
      emit(state.copyWith(isSavingConfig: false));
      return;
    }
    await _saveConfig(buildInput(setup), emitLoading: false);
  }

  Future<void> _saveConfig(
    BackupConfigInput input, {
    bool emitLoading = true,
  }) async {
    if (isClosed) return;
    if (emitLoading) {
      emit(state.copyWith(isSavingConfig: true, error: const Nullable(null)));
    }
    final result = await _backupRepository.saveBackupConfig(input);
    if (isClosed) return;
    _applyConfigResult(result);
  }

  Future<void> _runConfigMutation(
    Future<void> Function(BackupConfigDto current) mutate,
  ) async {
    if (state.isBusy) return;
    final current = await _ensureConfigLoaded();
    if (isClosed || current == null || state.isBusy) return;
    await mutate(current);
  }

  Future<void> toggleBackupsOn(bool enabled) => _runConfigMutation((
    current,
  ) async {
    if (!enabled) {
      await _saveConfig(current.toInput(backupsOn: false, encrypted: false));
      return;
    }
    await _connectAndSave(
      provider: current.provider,
      buildInput: (setup) => current.toInput(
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
        await _saveConfig(current.toInput(schedule: schedule));
      });

  Future<void> updateBackupProvider(BackupProvider provider) =>
      _runConfigMutation((current) async {
        if (current.provider == provider) return;
        if (!current.backupsOn) {
          await _saveConfig(
            current.toInput(
              provider: provider,
              backupsOn: false,
              clearDestination: true,
            ),
          );
          return;
        }
        await _connectAndSave(
          provider: provider,
          buildInput: (setup) => current.toInput(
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
  }) => _runConfigMutation(
    (current) => _saveConfig(
      current.toInput(
        encrypted: encrypted,
        passkey: encrypted ? passkey : null,
      ),
    ),
  );

  Future<bool> changeBackupPasskey(String passkey) async {
    if (isClosed || state.isBusy) return false;
    emit(state.copyWith(isSavingConfig: true, error: const Nullable(null)));
    final result = await _backupRepository.updateScheduledBackupPasskey(
      passkey,
    );
    if (isClosed) return false;
    return _applyConfigResult(result);
  }

  Future<void> toggleWifiOnly(bool wifiOnly) =>
      _runConfigMutation((current) async {
        if (current.wifiOnly == wifiOnly) return;
        await _saveConfig(current.toInput(wifiOnly: wifiOnly));
      });

  Future<void> pickLocalBackupFolder() => _runConfigMutation(
    (current) => _connectAndSave(
      provider: BackupProvider.localFile,
      buildInput: (setup) => current.toInput(
        provider: BackupProvider.localFile,
        destinationUri: setup.destinationUri,
        destinationLabel: setup.destinationLabel,
        clearDestination:
            setup.destinationUri == null && setup.destinationLabel == null,
      ),
    ),
  );

  Future<void> reconnectBackupProvider() => _runConfigMutation(
    (current) => _connectAndSave(
      provider: current.provider,
      buildInput: (setup) => current.toInput(
        destinationUri: setup.destinationUri,
        destinationLabel: setup.destinationLabel,
      ),
    ),
  );

  Future<void> runBackupNow() async {
    if (isClosed || state.isBusy) return;
    emit(
      state.copyWith(
        isRunningScheduledBackup: true,
        error: const Nullable(null),
      ),
    );

    final result = await _backupRepository.runBackupNowWithOutcome();
    if (isClosed) return;

    if (result.isErr()) {
      final nextConfig = await _reloadConfigOr(state.config);
      if (isClosed) return;
      emit(
        state.copyWith(
          isRunningScheduledBackup: false,
          config: Nullable(nextConfig),
          error: Nullable(_toErrorState(result.error)),
        ),
      );
      return;
    }

    if (result.value.outcome == ScheduledBackupRunOutcome.alreadyRunning) {
      emit(
        state.copyWith(
          isRunningScheduledBackup: false,
          lastScheduledBackup: const Nullable(null),
          error: Nullable(
            ErrorState(
              type: OperationErrorTypes.operationFailure.name,
              description: 'A backup is already in progress',
            ),
          ),
        ),
      );
      return;
    }

    final completedRecord = result.value.record;
    // Reload from SQLite so any self-healed destinationUri/destinationLabel
    // written during upload is reflected in state.
    final updatedConfig = await _reloadConfigOr(
      state.config?.copyWith(
        lastCompletedBackup: completedRecord != null
            ? Nullable(completedRecord)
            : null,
        lastError: const Nullable(null),
        lastErrorCode: const Nullable(null),
        lastErrorAt: const Nullable(null),
      ),
    );
    if (isClosed) return;

    emit(
      state.copyWith(
        isRunningScheduledBackup: false,
        config: Nullable(updatedConfig),
        lastScheduledBackup: Nullable(completedRecord),
        error: const Nullable(null),
      ),
    );
  }

  Future<void> loadCloudBackupsForRestore(BackupProvider provider) async {
    if (isClosed || state.isListingCloudBackups || state.isBusy) return;
    emit(
      state.copyWith(
        isListingCloudBackups: true,
        cloudBackups: const [],
        cloudBackupsError: const Nullable(null),
      ),
    );

    try {
      final result = await _backupRepository.listCloudBackups(provider);
      if (isClosed) return;

      if (result.isErr()) {
        emit(
          state.copyWith(
            isListingCloudBackups: false,
            cloudBackups: const [],
            cloudBackupsError: Nullable(_toErrorState(result.error)),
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
    } catch (_) {
      if (!isClosed) emit(state.copyWith(isListingCloudBackups: false));
      rethrow;
    }
  }

  Future<void> restoreFromCloudBackup({
    required BackupProvider provider,
    required RemoteBackupFileDto file,
  }) => _runStagedImport<BackupErrorCode>(
    startLogMessage: 'Downloading cloud backup ${file.fileName}',
    failureLogMessage: 'Failed to restore cloud backup',
    successLogSuffix: ' from cloud backup',
    stage: () => _backupRepository.downloadAndStageCloudBackup(
      provider: provider,
      file: file,
    ),
  );
}
