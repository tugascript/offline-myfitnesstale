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

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/backup_config_model.dart';
import '../../models/sqlite/backup_model.dart';
import '../../models/sqlite/backup_passkeys_model.dart';
import '../../services/backup/backup_crypto.dart';
import '../../services/backup/backup_destination.dart';
import '../../services/backup/backup_scheduler_service.dart';
import '../../services/backup/local_folder_backup_destination.dart';
import '../../services/secure_storage/secure_storage_service.dart';
import '../../services/sqlite/dao.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import 'dtos/backup_config_dto.dart';
import 'dtos/backup_record_dto.dart';
import 'inputs/backup_config_input.dart';

/// Persists scheduled backup configuration, passkey hashes/secure storage
/// entries, and synchronizes native background task schedules atomically.
final class BackupConfigStore {
  final BackupCrypto _backupCrypto;
  final Dao<BackupPasskeys> _backupPasskeysDao;
  final Dao<BackupConfig> _backupConfigDao;
  final Dao<Backup> _backupDao;
  final SecureStorageService _secureStorageService;
  final BackupSchedulerService _schedulerService;
  final BackupDestination Function(BackupProvider provider) _requireDestination;
  final DateTime Function() _nowProvider;
  final bool _isIos;
  final Result<void, ServiceError<OperationErrorTypes>> Function(
    String password, {
    required String label,
  })
  _validateNewPasskey;

  final Logger _logger = Logger('Backup Config Store');

  BackupConfigStore({
    required this._backupCrypto,
    required this._backupPasskeysDao,
    required this._backupConfigDao,
    required this._backupDao,
    required this._secureStorageService,
    required this._schedulerService,
    required this._requireDestination,
    required this._nowProvider,
    required this._isIos,
    required this._validateNewPasskey,
  });

  int _nowUnix() => DateUtilities.getDateUnix(_nowProvider());

  Future<void> bestEffort(
    String warningMessage,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (e, st) {
      _logger.warning(warningMessage, e, st);
    }
  }

  Future<BackupConfig?> selectConfigModel({Transaction? trx}) async {
    final configs = await _backupConfigDao.selectMany(
      orderBy: [BackupConfigColumns.id.orderAsc],
      limit: 1,
      trx: trx,
    );
    return configs.isEmpty ? null : configs.first;
  }

  Future<Backup?> selectLatestCompletedBackupModel({
    BackupProvider? provider,
    String? destinationUri,
    bool matchDestinationUri = false,
    Transaction? trx,
  }) async {
    final where = WhereBuilder()
      ..and(BackupColumns.status.equal, BackupRunStatus.completed.value);
    if (provider != null) {
      where.and(BackupColumns.provider.equal, provider.value);
    }
    if (matchDestinationUri) {
      if (destinationUri != null && destinationUri.isNotEmpty) {
        where.and(BackupColumns.destinationUri.equal, destinationUri);
      } else {
        where.and('${BackupColumns.destinationUri.value} IS NULL');
      }
    }
    final rows = await _backupDao.selectMany(
      where: where.where,
      whereArgs: where.args,
      orderBy: [BackupColumns.finishedAt.orderDesc, BackupColumns.id.orderDesc],
      limit: 1,
      trx: trx,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<({String? passkey, bool readFailed})> readStoredPasskeySafe() async {
    try {
      final passkey = await _secureStorageService.readScheduledBackupPasskey();
      return (passkey: passkey, readFailed: false);
    } catch (e, st) {
      _logger.warning('Failed to read scheduled backup passkey', e, st);
      return (passkey: null, readFailed: true);
    }
  }

  Future<bool> updateConfigIfMatching(
    BackupConfig config,
    BackupConfig Function(BackupConfig latest) transform, {
    Future<void> Function(Transaction txn, BackupConfig updated)? onUpdated,
  }) => _backupConfigDao.startTransaction<bool>((txn) async {
    final latest = await selectConfigModel(trx: txn);
    if (latest == null ||
        latest.id != config.id ||
        latest.provider != config.provider ||
        latest.schedule != config.schedule ||
        latest.backupsOn != config.backupsOn ||
        latest.encrypted != config.encrypted ||
        latest.wifiOnly != config.wifiOnly ||
        latest.destinationUri != config.destinationUri ||
        latest.updatedAt != config.updatedAt) {
      return false;
    }
    final updated = transform(latest);
    await _backupConfigDao.update(updated, txn);
    if (onUpdated != null) {
      await onUpdated(txn, updated);
    }
    return true;
  });

  Future<void> recordConfigError({
    required BackupConfig config,
    required BackupErrorCode code,
    required String message,
    required int now,
  }) => updateConfigIfMatching(
    config,
    (latest) => latest.copyWith(
      lastError: Nullable(message),
      lastErrorCode: Nullable(code),
      lastErrorAt: Nullable(now),
      updatedAt: now,
    ),
  );

  Future<void> discardConnectedDestination(
    BackupProvider provider,
    BackupDestinationSetupResult setup,
  ) async {
    if (provider != BackupProvider.localFile) return;
    if (LocalFolderBackupDestination.isStagedIosBookmarkUri(
      setup.destinationUri,
    )) {
      _tryGetLocalFolderDestination()?.discardStagedBookmark();
      return;
    }
    if (!_isIos &&
        setup.destinationUri != null &&
        setup.destinationUri!.isNotEmpty) {
      await bestEffort(
        'Failed to release uncommitted Android SAF folder grant',
        () =>
            _requireDestination(provider)
                .disconnect(destinationUri: setup.destinationUri),
      );
    }
  }

  Future<void> cleanupScheduledBackupStateAfterRestore({
    String? previousLocalFolderUri,
  }) {
    final localDest = _tryGetLocalFolderDestination();
    localDest?.discardStagedBookmark();
    return Future.wait([
      bestEffort(
        'Failed to delete passkey after restore',
        _secureStorageService.deleteScheduledBackupPasskey,
      ),
      bestEffort(
        'Failed to delete folder bookmark after restore',
        _secureStorageService.deleteLocalFolderBookmark,
      ),
      bestEffort(
        'Failed to cancel backup schedule after restore',
        _schedulerService.cancelSchedule,
      ),
      if (!_isIos &&
          localDest != null &&
          previousLocalFolderUri != null &&
          previousLocalFolderUri.isNotEmpty)
        bestEffort(
          'Failed to release Android SAF folder grant after restore',
          () => localDest.disconnect(destinationUri: previousLocalFolderUri),
        ),
    ]);
  }

  Future<void> syncScheduleForConfig(
    BackupConfig config, {
    Transaction? trx,
  }) async {
    if (!config.backupsOn) {
      await _schedulerService.cancelSchedule();
      return;
    }
    final lastCompleted = await selectLatestCompletedBackupModel(
      provider: config.provider,
      destinationUri: config.destinationUri,
      matchDestinationUri: true,
      trx: trx,
    );
    final effectiveLastCompletedAt = lastCompleted?.finishedAt;
    int? earliestOverride;
    if (_isIos) {
      if (effectiveLastCompletedAt == null) {
        earliestOverride = 60;
      } else {
        final remaining =
            (effectiveLastCompletedAt + config.schedule.intervalSeconds) -
            _nowUnix();
        earliestOverride = remaining.clamp(60, config.schedule.intervalSeconds);
      }
    }
    await _schedulerService.syncSchedule(
      config,
      earliestBeginSecondsOverride: earliestOverride,
      lastCompletedAt: effectiveLastCompletedAt,
    );
  }

  Future<BackupConfigDto> _buildConfigDto(BackupConfig? model) async {
    final provider = model?.provider ?? BackupProvider.defaultForIos(_isIos);
    final (lastBackup, passkeyRead) = await (
      selectLatestCompletedBackupModel(
        provider: provider,
        destinationUri: model?.destinationUri,
        matchDestinationUri: model != null,
      ),
      (model != null && model.encrypted)
          ? readStoredPasskeySafe()
          : Future<({String? passkey, bool readFailed})>.value((
              passkey: null,
              readFailed: false,
            )),
    ).wait;
    final lastDto = lastBackup != null
        ? BackupRecordDto.fromModel(lastBackup)
        : null;
    final storedPasskey = passkeyRead.passkey;
    final hasPasskey = storedPasskey != null && storedPasskey.isNotEmpty;

    if (model == null) {
      return BackupConfigDto.initial(isIos: _isIos).copyWith(
        lastCompletedBackup: Nullable(lastDto),
        hasStoredPasskey: hasPasskey,
      );
    }
    return BackupConfigDto.fromModel(
      model,
      lastCompletedBackup: lastDto,
      hasStoredPasskey: hasPasskey,
    );
  }

  Future<Result<BackupConfigDto, ServiceError<OperationErrorTypes>>>
  getBackupConfig() async {
    try {
      return ok(await _buildConfigDto(await selectConfigModel()));
    } catch (e, st) {
      _logger.severe('Failed to load backup configuration', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to load backup configuration',
        ),
      );
    }
  }

  Result<String?, ServiceError<BackupErrorCode>> _resolvePasskeyForSave(
    BackupConfigInput input,
    String? previousPasskey,
  ) {
    if (!input.backupsOn || !input.encrypted) return ok(null);
    if (input.passkey != null && input.passkey!.isNotEmpty) {
      final valid = _validateNewPasskey(
        input.passkey!,
        label: 'Backup passkey',
      );
      if (valid.isErr()) {
        return err(
          ServiceError(
            type: BackupErrorCode.invalidInput,
            description: valid.error.description,
          ),
        );
      }
      return ok(input.passkey);
    }
    if (previousPasskey == null || previousPasskey.isEmpty) {
      return err(
        const ServiceError(
          type: BackupErrorCode.invalidInput,
          description:
              'A backup passkey is required to enable encrypted backups',
        ),
      );
    }
    return ok(null);
  }

  LocalFolderBackupDestination? _tryGetLocalFolderDestination() {
    try {
      final dest = _requireDestination(BackupProvider.localFile);
      return dest is LocalFolderBackupDestination ? dest : null;
    } on BackupDestinationException {
      return null;
    }
  }

  Future<Result<BackupConfigDto, ServiceError<BackupErrorCode>>>
  saveBackupConfig(BackupConfigInput input) async {
    final localDest = _tryGetLocalFolderDestination();
    final hasStagedIosUri = LocalFolderBackupDestination.isStagedIosBookmarkUri(
      input.destinationUri,
    );
    var discardStagedInFinally = hasStagedIosUri;
    var saveCommitted = false;
    String? previousLocalUri;
    try {
      final existingBeforeSave = await selectConfigModel();
      previousLocalUri = existingBeforeSave?.destinationUri;

      final passkeyRead = await readStoredPasskeySafe();
      final previousPasskey = passkeyRead.passkey;
      final canRestorePasskey = !passkeyRead.readFailed;
      final willMutatePasskey =
          !input.backupsOn ||
          !input.encrypted ||
          (input.passkey != null && input.passkey!.isNotEmpty);

      if (passkeyRead.readFailed &&
          (willMutatePasskey || (input.backupsOn && input.encrypted))) {
        return err(
          const ServiceError(
            type: BackupErrorCode.unknown,
            description:
                'Failed to read scheduled backup passkey from secure storage.',
          ),
        );
      }

      final passkeyResult = _resolvePasskeyForSave(input, previousPasskey);
      if (passkeyResult.isErr()) return err(passkeyResult.error);
      final passkeyToPersist = passkeyResult.value;

      if (input.backupsOn) {
        final available = await _requireDestination(input.provider)
            .isAvailable(destinationUri: input.destinationUri);
        if (!available) {
          discardStagedInFinally = true;
          return err(_destinationUnavailableError(input.provider));
        }
      }

      final normalizedDestinationUri = hasStagedIosUri
          ? LocalFolderBackupDestination.committedIosBookmarkUri(
              input.destinationUri!,
            )
          : input.destinationUri;

      final now = _nowUnix();
      final hashedPasskey = passkeyToPersist != null
          ? await _backupCrypto.hashPasskey(passkeyToPersist)
          : null;

      late BackupConfig savedModel;
      BackupConfig? txExisting;
      var externalStateMutated = false;
      var passkeyMutated = false;
      ({bool committed, String? previousBookmark}) bookmarkCommit = (
        committed: false,
        previousBookmark: null,
      );
      discardStagedInFinally = true;
      try {
        await _backupConfigDao.startTransaction<void>((txn) async {
          txExisting = await selectConfigModel(trx: txn);
          previousLocalUri = txExisting?.destinationUri ?? previousLocalUri;
          if (hashedPasskey != null) {
            await _backupPasskeysDao.insert(
              BackupPasskeys(
                passkey: hashedPasskey,
                createdAt: now,
                updatedAt: now,
              ),
              txn,
            );
          }
          final base =
              txExisting ??
              BackupConfig(
                provider: input.provider,
                schedule: input.schedule,
                backupsOn: input.backupsOn,
                encrypted: input.encrypted,
                createdAt: now,
                updatedAt: now,
              );
          final target = base.copyWith(
            provider: input.provider,
            schedule: input.schedule,
            backupsOn: input.backupsOn,
            encrypted: input.encrypted,
            wifiOnly: input.wifiOnly,
            destinationUri: Nullable(normalizedDestinationUri),
            destinationLabel: Nullable(input.destinationLabel),
            lastError: const Nullable(null),
            lastErrorCode: const Nullable(null),
            lastErrorAt: const Nullable(null),
            updatedAt: now,
          );
          if (txExisting == null) {
            final id = await _backupConfigDao.insert(target, txn);
            savedModel = target.copyWith(id: id);
          } else {
            await _backupConfigDao.update(target, txn);
            savedModel = target;
          }

          // Intentional in-process transaction + best-effort compensating
          // rollback on thrown error (not power-loss crash atomicity): keeps
          // SQLite writes serialized with secure storage, bookmark commit, and
          // scheduler sync so a thrown failure reverts external state in the
          // outer catch block.
          externalStateMutated = true;
          if (!input.backupsOn || !input.encrypted) {
            passkeyMutated = true;
            await _secureStorageService.deleteScheduledBackupPasskey();
          } else if (passkeyToPersist != null) {
            passkeyMutated = true;
            await _secureStorageService.writeScheduledBackupPasskey(
              passkeyToPersist,
            );
          }
          if (input.backupsOn &&
              input.provider == BackupProvider.localFile &&
              localDest != null) {
            bookmarkCommit = await localDest.commitStagedBookmark(
              expectedToken: input.destinationUri,
            );
            if (hasStagedIosUri && !bookmarkCommit.committed) {
              throw StateError(
                'Staged iOS folder bookmark could not be committed',
              );
            }
          }
          await syncScheduleForConfig(savedModel, trx: txn);
        });
        saveCommitted = true;
      } catch (postCommitError, st) {
        if (externalStateMutated) {
          await _rollbackExternalState(
            passkeyMutated: passkeyMutated,
            canRestorePasskey: canRestorePasskey,
            previousPasskey: previousPasskey,
            bookmarkCommit: bookmarkCommit,
            localDest: localDest,
            previousConfig: txExisting,
          );
        }
        _logger.warning(
          'Backup config save or schedule sync failed; rolled back',
          postCommitError,
          st,
        );
        return err(
          const ServiceError(
            type: BackupErrorCode.unknown,
            description: 'Failed to schedule background backups on device',
          ),
        );
      }

      if (txExisting != null) {
        await _disconnectPreviousDestinationIfNeeded(
          previous: txExisting!,
          input: input,
          normalizedDestinationUri: normalizedDestinationUri,
        );
      }

      return ok(await _buildConfigDto(savedModel));
    } on BackupDestinationException catch (e) {
      return err(ServiceError(type: e.code, description: e.message));
    } catch (e, st) {
      _logger.severe('Failed to save backup configuration', e, st);
      return err(
        const ServiceError(
          type: BackupErrorCode.unknown,
          description: 'Failed to save backup configuration',
        ),
      );
    } finally {
      if (discardStagedInFinally) {
        localDest?.discardStagedBookmark();
      }
      if (!saveCommitted &&
          !_isIos &&
          input.provider == BackupProvider.localFile &&
          input.destinationUri != null &&
          input.destinationUri!.isNotEmpty &&
          input.destinationUri != previousLocalUri) {
        await bestEffort(
          'Failed to release uncommitted Android SAF folder grant',
          () =>
              _requireDestination(input.provider)
                  .disconnect(destinationUri: input.destinationUri),
        );
      }
    }
  }

  Future<void> _rollbackExternalState({
    required bool passkeyMutated,
    required bool canRestorePasskey,
    required String? previousPasskey,
    required ({bool committed, String? previousBookmark}) bookmarkCommit,
    required LocalFolderBackupDestination? localDest,
    required BackupConfig? previousConfig,
  }) async {
    if (passkeyMutated && canRestorePasskey) {
      await _restorePreviousPasskeyBestEffort(previousPasskey);
    }
    if (bookmarkCommit.committed && localDest != null) {
      await bestEffort(
        'Failed to restore previous folder bookmark on rollback',
        () => localDest.restoreBookmark(bookmarkCommit.previousBookmark),
      );
    }
    if (previousConfig != null) {
      await bestEffort(
        'Failed to restore previous backup schedule on rollback',
        () => syncScheduleForConfig(previousConfig),
      );
    } else {
      await bestEffort(
        'Failed to cancel partial backup schedule on rollback',
        _schedulerService.cancelSchedule,
      );
    }
  }

  Future<void> _disconnectPreviousDestinationIfNeeded({
    required BackupConfig previous,
    required BackupConfigInput input,
    required String? normalizedDestinationUri,
  }) async {
    if (!previous.backupsOn) return;
    final switchedProvider = previous.provider != input.provider;
    final disabledBackups = !input.backupsOn;
    final switchedLocalFolder =
        !_isIos &&
        previous.provider == BackupProvider.localFile &&
        input.provider == BackupProvider.localFile &&
        previous.destinationUri != normalizedDestinationUri &&
        previous.destinationUri != null &&
        previous.destinationUri!.isNotEmpty;
    if (!switchedProvider && !disabledBackups && !switchedLocalFolder) return;
    await bestEffort(
      'Best-effort disconnect failed for ${previous.provider.value}',
      () =>
          _requireDestination(previous.provider)
              .disconnect(destinationUri: previous.destinationUri),
    );
  }

  Future<void> _restorePreviousPasskeyBestEffort(String? previousPasskey) =>
      bestEffort('Failed to restore previous backup passkey on rollback', () {
        if (previousPasskey != null && previousPasskey.isNotEmpty) {
          return _secureStorageService.writeScheduledBackupPasskey(
            previousPasskey,
          );
        }
        return _secureStorageService.deleteScheduledBackupPasskey();
      });

  Future<Result<BackupConfigDto, ServiceError<OperationErrorTypes>>>
  updateScheduledBackupPasskey(String newPasskey) async {
    final validation = _validateNewPasskey(newPasskey, label: 'Backup passkey');
    if (validation.isErr()) return err(validation.error);

    try {
      final (existing, passkeyRead) = await (
        selectConfigModel(),
        readStoredPasskeySafe(),
      ).wait;
      if (passkeyRead.readFailed) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.operationFailure,
            description:
                'Failed to read scheduled backup passkey from secure storage.',
          ),
        );
      }
      if (existing == null || !existing.backupsOn || !existing.encrypted) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.operationFailure,
            description: 'Scheduled encrypted backups are not active',
          ),
        );
      }
      final hash = await _backupCrypto.hashPasskey(newPasskey);
      final now = _nowUnix();
      BackupConfig? updatedConfig;
      var wrotePasskey = false;
      try {
        await _backupPasskeysDao.startTransaction<void>((txn) async {
          final latest = await selectConfigModel(trx: txn);
          if (latest == null || !latest.backupsOn || !latest.encrypted) {
            throw StateError(
              'Scheduled encrypted backups are no longer active',
            );
          }
          await _backupPasskeysDao.insert(
            BackupPasskeys(passkey: hash, createdAt: now, updatedAt: now),
            txn,
          );
          if (latest.lastErrorCode == BackupErrorCode.passkeyMissing) {
            final cleared = latest.copyWith(
              lastError: const Nullable(null),
              lastErrorCode: const Nullable(null),
              lastErrorAt: const Nullable(null),
              updatedAt: now,
            );
            await _backupConfigDao.update(cleared, txn);
            updatedConfig = cleared;
          } else {
            updatedConfig = latest;
          }
          wrotePasskey = true;
          await _secureStorageService.writeScheduledBackupPasskey(newPasskey);
        });
      } catch (_) {
        if (wrotePasskey && !passkeyRead.readFailed) {
          await _restorePreviousPasskeyBestEffort(passkeyRead.passkey);
        }
        rethrow;
      }
      return ok(await _buildConfigDto(updatedConfig));
    } catch (e, st) {
      _logger.severe('Failed to update backup passkey', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to update backup passkey',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<OperationErrorTypes>>>
  reconcileBackupSchedule() async {
    try {
      final config = await selectConfigModel();
      if (config == null || !config.backupsOn) {
        await _schedulerService.cancelSchedule();
        return ok(null);
      }
      await syncScheduleForConfig(config);
      return ok(null);
    } catch (e, st) {
      _logger.severe('Failed to reconcile backup schedule', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to reconcile backup schedule',
        ),
      );
    }
  }

  ServiceError<BackupErrorCode> _destinationUnavailableError(
    BackupProvider provider,
  ) => switch (provider) {
    BackupProvider.googleDrive => const ServiceError(
      type: BackupErrorCode.authRequired,
      description: 'Google Drive authorization is required. Please connect your account.',
    ),
    BackupProvider.iCloud => const ServiceError(
      type: BackupErrorCode.icloudUnavailable,
      description:
          'iCloud Drive is unavailable. Sign in to iCloud in iOS Settings.',
    ),
    BackupProvider.localFile => const ServiceError(
      type: BackupErrorCode.folderAccessLost,
      description: 'Please choose a local folder for scheduled backups.',
    ),
    BackupProvider.oneDrive ||
    BackupProvider.myFitnessTale => const ServiceError(
      type: BackupErrorCode.unknown,
      description: 'Selected backup provider is unavailable.',
    ),
  };
}
