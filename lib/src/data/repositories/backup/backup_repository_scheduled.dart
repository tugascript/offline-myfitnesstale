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

part of 'backup_repository.dart';

extension BackupRepositoryScheduled on BackupRepository {
  BackupDestination _requireDestination(BackupProvider provider) {
    final existing = _destinations[provider];
    if (existing != null) return existing;
    final created = switch (provider) {
      BackupProvider.googleDrive => GoogleDriveBackupDestination(),
      BackupProvider.iCloud => ICloudBackupDestination(),
      BackupProvider.localFile => LocalFolderBackupDestination(
        secureStorageService: _secureStorageService,
        isIos: _isIos,
      ),
      BackupProvider.oneDrive ||
      BackupProvider.myFitnessTale => throw BackupDestinationException(
        BackupErrorCode.unknown,
        'Unsupported backup provider: ${provider.value}',
      ),
    };
    _destinations[provider] = created;
    return created;
  }

  int _nowUnix() => DateUtilities.getDateUnix(_nowProvider());

  Future<BackupConfig?> _selectConfigModel() async {
    final configs = await _backupConfigDao.selectMany(
      orderBy: [BackupConfigColumns.id.orderAsc],
      limit: 1,
    );
    return configs.isEmpty ? null : configs.first;
  }

  Future<Backup?> _selectLatestCompletedBackupModel({
    BackupProvider? provider,
  }) async {
    final where = WhereBuilder()
      ..and(BackupColumns.status.equal, BackupRunStatus.completed.value);
    if (provider != null) {
      where.and(BackupColumns.provider.equal, provider.value);
    }
    final rows = await _backupDao.selectMany(
      where: where.where,
      whereArgs: where.args,
      orderBy: [BackupColumns.finishedAt.orderDesc, BackupColumns.id.orderDesc],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<int?> _selectLatestPasskeyId() async {
    final rows = await _backupPasskeysDao.selectMany(
      orderBy: [BackupPasskeysColumns.id.orderDesc],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first.id;
  }

  Future<BackupConfigDto> _buildConfigDto(
    BackupConfig? model, {
    BackupRecordDto? knownLastCompleted,
  }) async {
    final provider = model?.provider ?? BackupProvider.defaultForIos(_isIos);
    final lastBackupFuture = knownLastCompleted != null
        ? Future<Backup?>.value(null)
        : _selectLatestCompletedBackupModel(provider: provider);
    final passkeyFuture = (model != null && model.encrypted)
        ? _readStoredPasskeySafe()
        : Future<String?>.value(null);

    final results = await Future.wait([lastBackupFuture, passkeyFuture]);
    final lastBackup = results[0] as Backup?;
    final storedPasskey = results[1] as String?;
    final lastDto =
        knownLastCompleted ??
        (lastBackup != null ? BackupRecordDto.fromModel(lastBackup) : null);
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

  Future<String?> _readStoredPasskeySafe() async {
    try {
      return await _secureStorageService.readScheduledBackupPasskey();
    } catch (e, st) {
      _logger.warning('Failed to read scheduled backup passkey', e, st);
      return null;
    }
  }

  Future<void> _cleanupScheduledBackupStateAfterRestore() => Future.wait([
    _bestEffort(
      'Failed to delete passkey after restore',
      _secureStorageService.deleteScheduledBackupPasskey,
    ),
    _bestEffort(
      'Failed to delete folder bookmark after restore',
      _secureStorageService.deleteLocalFolderBookmark,
    ),
    _bestEffort(
      'Failed to cancel backup schedule after restore',
      _schedulerService.cancelSchedule,
    ),
  ]);

  Future<int?> _computeEarliestBeginSecondsOverride(BackupConfig config) async {
    if (!_isIos || !config.backupsOn) return null;
    final lastCompleted = await _selectLatestCompletedBackupModel(
      provider: config.provider,
    );
    if (lastCompleted?.finishedAt == null) return 60;
    final remaining =
        (lastCompleted!.finishedAt! + config.schedule.intervalSeconds) -
        _nowUnix();
    return remaining.clamp(60, config.schedule.intervalSeconds);
  }

  Future<void> _syncScheduleForConfig(BackupConfig config) async {
    if (!config.backupsOn) {
      await _schedulerService.cancelSchedule();
      return;
    }
    final earliestOverride = await _computeEarliestBeginSecondsOverride(config);
    await _schedulerService.syncSchedule(
      config,
      earliestBeginSecondsOverride: earliestOverride,
    );
  }

  Future<Result<BackupConfigDto, ServiceError<OperationErrorTypes>>>
  getBackupConfig() => _guardOp(
    'Failed to load backup configuration',
    () async => ok(await _buildConfigDto(await _selectConfigModel())),
  );

  Future<
    Result<
      BackupDestinationSetupResult,
      ServiceError<BackupDestinationErrorTypes>
    >
  >
  connectBackupProvider(BackupProvider provider) => _guardDestination(
    'Failed to connect backup provider',
    () async => ok(await _requireDestination(provider).connect()),
  );

  Result<String?, ServiceError<BackupDestinationErrorTypes>>
  _resolvePasskeyForSave(BackupConfigInput input, String? previousPasskey) {
    if (!input.backupsOn || !input.encrypted) return ok(null);
    if (input.passkey != null && input.passkey!.isNotEmpty) {
      final valid = _validateNewPasskey(
        input.passkey!,
        label: 'Backup passkey',
      );
      if (valid.isErr()) {
        return err(
          ServiceError(
            type: BackupDestinationErrorTypes.invalidInput,
            description: valid.error.description,
          ),
        );
      }
      return ok(input.passkey);
    }
    if (previousPasskey == null || previousPasskey.isEmpty) {
      return err(
        const ServiceError(
          type: BackupDestinationErrorTypes.invalidInput,
          description:
              'A backup passkey is required to enable encrypted backups',
        ),
      );
    }
    return ok(null);
  }

  Future<({BackupConfig savedModel, int? insertedPasskeyId})>
  _persistBackupConfigTransaction({
    required BackupConfig? existing,
    required BackupConfigInput input,
    required String? hashedPasskey,
    required int now,
  }) async {
    late BackupConfig savedModel;
    int? insertedPasskeyId;
    await _backupConfigDao.startTransaction<void>((txn) async {
      if (hashedPasskey != null) {
        insertedPasskeyId = await _backupPasskeysDao.insert(
          BackupPasskeys(
            passkey: hashedPasskey,
            createdAt: now,
            updatedAt: now,
          ),
          txn,
        );
      }
      final base =
          existing ??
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
        destinationUri: Nullable(input.destinationUri),
        destinationLabel: Nullable(input.destinationLabel),
        lastError: const Nullable(null),
        lastErrorCode: const Nullable(null),
        lastErrorAt: const Nullable(null),
        updatedAt: now,
      );
      if (existing == null) {
        final id = await _backupConfigDao.insert(target, txn);
        savedModel = target.copyWith(id: id);
      } else {
        await _backupConfigDao.update(target, txn);
        savedModel = target;
      }
    });
    return (savedModel: savedModel, insertedPasskeyId: insertedPasskeyId);
  }

  Future<Result<BackupConfigDto, ServiceError<BackupDestinationErrorTypes>>>
  saveBackupConfig(BackupConfigInput input) =>
      _guardDestination('Failed to save backup configuration', () async {
        final preflight = await Future.wait([
          _selectConfigModel(),
          _readStoredPasskeySafe(),
        ]);
        final existing = preflight[0] as BackupConfig?;
        final previousPasskey = preflight[1] as String?;

        final passkeyResult = _resolvePasskeyForSave(input, previousPasskey);
        if (passkeyResult.isErr()) return err(passkeyResult.error);
        final passkeyToPersist = passkeyResult.value;

        if (input.backupsOn) {
          final available = await _requireDestination(input.provider)
              .isAvailable(destinationUri: input.destinationUri);
          if (!available) {
            return err(_destinationUnavailableError(input.provider));
          }
        }

        final now = _nowUnix();
        final hashedPasskey = passkeyToPersist != null
            ? await _backupCrypto.hashPasskey(passkeyToPersist)
            : null;
        final persisted = await _persistBackupConfigTransaction(
          existing: existing,
          input: input,
          hashedPasskey: hashedPasskey,
          now: now,
        );

        try {
          if (!input.backupsOn || !input.encrypted) {
            await _secureStorageService.deleteScheduledBackupPasskey();
          } else if (passkeyToPersist != null) {
            await _secureStorageService.writeScheduledBackupPasskey(
              passkeyToPersist,
            );
          }
          await _syncScheduleForConfig(persisted.savedModel);
        } catch (postCommitError, st) {
          _logger.warning(
            'Post-commit backup setup failed; rolling back backup config',
            postCommitError,
            st,
          );
          await _rollbackConfigAndPasskey(
            existing: existing,
            savedModel: persisted.savedModel,
            insertedPasskeyId: persisted.insertedPasskeyId,
            previousPasskey: previousPasskey,
          );
          return err(
            const ServiceError(
              type: BackupDestinationErrorTypes.operationFailure,
              description: 'Failed to schedule background backups on device',
            ),
          );
        }

        if (existing != null &&
            (existing.provider != input.provider ||
                (existing.backupsOn && !input.backupsOn))) {
          await _bestEffort(
            'Best-effort disconnect failed for ${existing.provider.value}',
            () => _requireDestination(existing.provider).disconnect(),
          );
        }

        return ok(await _buildConfigDto(persisted.savedModel));
      });

  Future<void> _rollbackConfigAndPasskey({
    required BackupConfig? existing,
    required BackupConfig savedModel,
    required int? insertedPasskeyId,
    required String? previousPasskey,
  }) async {
    try {
      await _backupConfigDao.startTransaction<void>((txn) async {
        if (insertedPasskeyId != null && insertedPasskeyId > 0) {
          await _backupPasskeysDao.deleteOne(insertedPasskeyId, txn);
        }
        if (existing == null && savedModel.id != null) {
          await _backupConfigDao.deleteOne(savedModel.id!, txn);
        } else if (existing != null) {
          await _backupConfigDao.update(existing, txn);
        }
      });
      if (previousPasskey != null && previousPasskey.isNotEmpty) {
        await _secureStorageService.writeScheduledBackupPasskey(
          previousPasskey,
        );
      } else {
        await _secureStorageService.deleteScheduledBackupPasskey();
      }
      if (existing != null) {
        await _bestEffort(
          'Failed to restore previous backup schedule on rollback',
          () => _syncScheduleForConfig(existing),
        );
      }
    } catch (e, st) {
      _logger.severe('Failed to roll back backup configuration', e, st);
    }
  }

  Future<Result<BackupConfigDto, ServiceError<OperationErrorTypes>>>
  updateScheduledBackupPasskey(String newPasskey) async {
    final validation = _validateNewPasskey(newPasskey, label: 'Backup passkey');
    if (validation.isErr()) return err(validation.error);

    return _guardOp('Failed to update backup passkey', () async {
      final existing = await _selectConfigModel();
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
      final insertedId = await _backupPasskeysDao.insert(
        BackupPasskeys(passkey: hash, createdAt: now, updatedAt: now),
      );
      try {
        await _secureStorageService.writeScheduledBackupPasskey(newPasskey);
      } catch (e) {
        await _bestEffort(
          'Failed to roll back passkey row after secure storage error',
          () => _backupPasskeysDao.deleteOne(insertedId),
        );
        rethrow;
      }
      return ok(await _buildConfigDto(existing));
    });
  }

  Future<Result<void, ServiceError<OperationErrorTypes>>>
  reconcileBackupSchedule({BackupConfig? knownConfig}) =>
      _guardOp('Failed to reconcile backup schedule', () async {
        final config = knownConfig ?? await _selectConfigModel();
        await _syncScheduleForConfig(
          config ??
              BackupConfig.create(
                provider: BackupProvider.defaultForIos(_isIos),
                schedule: BackupSchedule.daily,
                encrypted: false,
                backupsOn: false,
              ),
        );
        return ok(null);
      });

  Future<Result<BackupRecordDto?, ServiceError<BackupDestinationErrorTypes>>>
  runBackupNow() async {
    final result = await runBackupNowWithOutcome();
    if (result.isErr()) return err(result.error);
    return ok(result.value.record);
  }

  Future<
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>
  >
  runBackupNowWithOutcome() => _executeScheduledBackup(
    isBackground: false,
    forceImmediate: true,
    nativeLockAlreadyHeld: false,
  );

  Future<
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>
  >
  runScheduledBackupIfDue({
    bool isBackground = false,
    bool nativeLockAlreadyHeld = false,
  }) => _executeScheduledBackup(
    isBackground: isBackground,
    forceImmediate: false,
    nativeLockAlreadyHeld: nativeLockAlreadyHeld,
  );

  Future<
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>
  >
  _executeScheduledBackup({
    required bool isBackground,
    required bool forceImmediate,
    required bool nativeLockAlreadyHeld,
  }) async {
    // Lock-free preflight for periodic/foreground checks so we avoid acquiring
    // native execution locks when backups are disabled, not due, or cooling down.
    if (!forceImmediate && !nativeLockAlreadyHeld) {
      final preCheck = await _checkScheduledBackupEligibility(
        isBackground: isBackground,
        forceImmediate: false,
        checkConnectivity: false,
      );
      if (preCheck.earlyResult != null) return preCheck.earlyResult!;
    }

    var acquiredLock = false;
    if (!nativeLockAlreadyHeld) {
      acquiredLock = await _schedulerService.tryAcquireExecutionLock();
      if (!acquiredLock) {
        return ok(
          const ScheduledBackupRunResult(
            outcome: ScheduledBackupRunOutcome.alreadyRunning,
          ),
        );
      }
    }

    try {
      final eligibility = await _checkScheduledBackupEligibility(
        isBackground: isBackground,
        forceImmediate: forceImmediate,
        checkConnectivity: true,
      );
      if (eligibility.earlyResult != null) return eligibility.earlyResult!;

      final config = eligibility.config!;
      final now = eligibility.now!;

      String? passkey;
      if (config.encrypted) {
        passkey = await _readStoredPasskeySafe();
        if (passkey == null || passkey.isEmpty) {
          const message =
              'Scheduled backup passkey is missing. Re-enable encryption in Backup Settings.';
          await _recordConfigError(
            config: config,
            code: BackupErrorCode.passkeyMissing,
            message: message,
            now: now,
          );
          return err(
            const ServiceError(
              type: BackupDestinationErrorTypes.invalidInput,
              description: message,
            ),
          );
        }
      }

      final snapshotResult = await _captureRawExportSnapshot(
        failureDescription: 'Failed to capture database snapshot for backup',
      );
      if (snapshotResult.isErr()) {
        final message = snapshotResult.error.description;
        await _recordConfigError(
          config: config,
          code: BackupErrorCode.unknown,
          message: message,
          now: now,
        );
        return err(
          ServiceError(
            type: BackupDestinationErrorTypes.operationFailure,
            description: message,
          ),
        );
      }

      final staged = await _stageScheduledBackup(
        snapshot: snapshotResult.value,
        encrypted: config.encrypted,
        passkey: passkey,
      );

      try {
        return await _uploadAndFinalizeScheduledBackup(
          config: config,
          staged: staged,
          now: now,
        );
      } finally {
        await _bestEffort(
          'Failed to clean up staged scheduled backup file',
          () async {
            if (await staged.file.exists()) {
              await staged.file.delete();
            }
          },
        );
      }
    } catch (e, st) {
      _logger.severe('Scheduled backup execution failed', e, st);
      return err(
        const ServiceError(
          type: BackupDestinationErrorTypes.operationFailure,
          description: 'Failed to execute scheduled backup',
        ),
      );
    } finally {
      if (isBackground && _isIos) {
        await _bestEffort(
          'Failed to reschedule next iOS background backup',
          () async {
            final current = await _selectConfigModel();
            if (current != null && current.backupsOn) {
              await _syncScheduleForConfig(current);
            }
          },
        );
      }
      if (acquiredLock) {
        await _schedulerService.releaseExecutionLock();
      }
    }
  }

  Future<
    ({
      BackupConfig? config,
      int? now,
      Result<
        ScheduledBackupRunResult,
        ServiceError<BackupDestinationErrorTypes>
      >?
      earlyResult,
    })
  >
  _checkScheduledBackupEligibility({
    required bool isBackground,
    required bool forceImmediate,
    required bool checkConnectivity,
  }) async {
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>
    earlyOk(ScheduledBackupRunOutcome outcome) =>
        ok(ScheduledBackupRunResult(outcome: outcome));

    if (await _profileDao.count() == 0) {
      return (
        config: null,
        now: null,
        earlyResult: earlyOk(ScheduledBackupRunOutcome.disabled),
      );
    }

    final config = await _selectConfigModel();
    if (config == null || !config.backupsOn) {
      return (
        config: null,
        now: null,
        earlyResult: earlyOk(ScheduledBackupRunOutcome.disabled),
      );
    }

    final now = _nowUnix();
    if (await _hasActiveInProgressRun(now)) {
      return (
        config: null,
        now: null,
        earlyResult: earlyOk(ScheduledBackupRunOutcome.alreadyRunning),
      );
    }

    if (!forceImmediate) {
      final lastCompleted = await _selectLatestCompletedBackupModel(
        provider: config.provider,
      );
      if (lastCompleted?.finishedAt != null) {
        final elapsed = now - lastCompleted!.finishedAt!;
        if (elapsed >= 0 && elapsed < config.schedule.intervalSeconds) {
          return (
            config: null,
            now: null,
            earlyResult: earlyOk(ScheduledBackupRunOutcome.notDue),
          );
        }
      }
      if (!isBackground &&
          config.lastErrorAt != null &&
          now >= config.lastErrorAt! &&
          (now - config.lastErrorAt!) <
              BackupRepository.foregroundErrorRetryCooldown.inSeconds) {
        return (
          config: null,
          now: null,
          earlyResult: earlyOk(ScheduledBackupRunOutcome.cooldownActive),
        );
      }
    }

    if (checkConnectivity && config.provider.isCloudProvider) {
      if (config.wifiOnly && !await _connectivityService.isOnWifi()) {
        return (
          config: null,
          now: null,
          earlyResult: forceImmediate
              ? err<
                  ScheduledBackupRunResult,
                  ServiceError<BackupDestinationErrorTypes>
                >(
                  const ServiceError(
                    type: BackupDestinationErrorTypes.wifiRequired,
                    description: 'Wi-Fi is required by your backup settings. Connect to Wi-Fi or turn off Wi-Fi only.',
                  ),
                )
              : earlyOk(ScheduledBackupRunOutcome.deferredWifi),
        );
      }
      if (!config.wifiOnly && !await _connectivityService.isConnected()) {
        return (
          config: null,
          now: null,
          earlyResult: forceImmediate
              ? err<
                  ScheduledBackupRunResult,
                  ServiceError<BackupDestinationErrorTypes>
                >(
                  const ServiceError(
                    type: BackupDestinationErrorTypes.networkError,
                    description: 'No internet connection. Connect to a network and try again.',
                  ),
                )
              : earlyOk(ScheduledBackupRunOutcome.deferredOffline),
        );
      }
    }

    return (config: config, now: now, earlyResult: null);
  }

  Future<({File file, String fileName, int migrationVersion, int sizeBytes})>
  _stageScheduledBackup({
    required BackupRawSnapshot snapshot,
    required bool encrypted,
    required String? passkey,
  }) async {
    final extension = encrypted
        ? BackupBinaryCodec.encryptedExtension
        : BackupBinaryCodec.unencryptedExtension;
    final prefix =
        'my_fitness_tale_backup_${BackupRepository._backupTimestampFormat.format(_nowProvider().toUtc())}';
    late int migrationVersion;
    final stagedFile = await _fileStorageService.stageExportFileWith(
      (path) async {
        final meta = encrypted
            ? await BackupBinaryCodec.encodeRawEncryptedToFileInIsolate(
                snapshot,
                passkey!,
                path,
                cryptoParamsOverride: _backupCrypto.paramsOverride,
              )
            : await BackupBinaryCodec.encodeRawUnencryptedToFileInIsolate(
                snapshot,
                path,
              );
        migrationVersion = meta.migrationVersion;
      },
      extension: extension,
      prefix: prefix,
    );
    return (
      file: stagedFile,
      fileName: p.basename(stagedFile.path),
      migrationVersion: migrationVersion,
      sizeBytes: await stagedFile.length(),
    );
  }

  Future<
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>
  >
  _uploadAndFinalizeScheduledBackup({
    required BackupConfig config,
    required ({File file, String fileName, int migrationVersion, int sizeBytes})
    staged,
    required int now,
  }) async {
    int? backupRowId;
    try {
      final passkeyId = config.encrypted
          ? await _selectLatestPasskeyId()
          : null;
      final runModel = Backup(
        provider: config.provider,
        status: BackupRunStatus.inProgress,
        startedAt: now,
        path: staged.fileName,
        encrypted: config.encrypted,
        schemaVersion: staged.migrationVersion,
        sizeBytes: staged.sizeBytes,
        backupConfigId: config.id,
        backupPasskeyId: passkeyId,
        createdAt: now,
        updatedAt: now,
      );
      backupRowId = await _backupDao.insert(runModel);

      final destination = _requireDestination(config.provider);
      final uploaded = await destination.uploadBackup(
        stagedFile: staged.file,
        fileName: staged.fileName,
        encrypted: config.encrypted,
        schemaVersion: staged.migrationVersion,
        destinationUri: config.destinationUri,
      );

      final finishedAt = _nowUnix();
      final completedModel = runModel.copyWith(
        id: backupRowId,
        status: BackupRunStatus.completed,
        finishedAt: Nullable(finishedAt),
        sizeBytes: Nullable(uploaded.sizeBytes),
        remoteFileId: Nullable(uploaded.remoteFileId),
        updatedAt: finishedAt,
      );
      await _backupDao.update(completedModel);

      await _updateConfigIfMatching(
        config,
        (latest) => latest.copyWith(
          destinationUri: Nullable(
            uploaded.destinationUri ?? latest.destinationUri,
          ),
          destinationLabel: Nullable(
            uploaded.destinationLabel ?? latest.destinationLabel,
          ),
          lastError: const Nullable(null),
          lastErrorCode: const Nullable(null),
          lastErrorAt: const Nullable(null),
          updatedAt: finishedAt,
        ),
      );

      await _pruneOldBackupsBestEffort(
        destination: destination,
        destinationUri: uploaded.destinationUri ?? config.destinationUri,
        newlyUploadedFileId: uploaded.remoteFileId,
      );

      return ok(
        ScheduledBackupRunResult(
          outcome: ScheduledBackupRunOutcome.completed,
          record: BackupRecordDto.fromModel(completedModel),
        ),
      );
    } on BackupDestinationException catch (e) {
      await _markBackupRunFailed(
        backupRowId: backupRowId,
        config: config,
        errorCode: e.code,
        errorMessage: e.message,
        now: _nowUnix(),
      );
      return err(_mapDestinationException(e));
    } catch (e, st) {
      _logger.severe('Scheduled backup upload failed', e, st);
      const msg = 'Failed to upload scheduled backup';
      await _markBackupRunFailed(
        backupRowId: backupRowId,
        config: config,
        errorCode: BackupErrorCode.unknown,
        errorMessage: msg,
        now: _nowUnix(),
      );
      return err(
        const ServiceError(
          type: BackupDestinationErrorTypes.operationFailure,
          description: msg,
        ),
      );
    }
  }

  Future<void> _updateConfigIfMatching(
    BackupConfig config,
    BackupConfig Function(BackupConfig latest) transform,
  ) async {
    final latest = await _selectConfigModel();
    if (latest == null ||
        latest.id != config.id ||
        latest.provider != config.provider) {
      return;
    }
    await _backupConfigDao.update(transform(latest));
  }

  Future<bool> _hasActiveInProgressRun(int now) async {
    final where = WhereBuilder()
      ..and(BackupColumns.status.equal, BackupRunStatus.inProgress.value);
    final activeRows = await _backupDao.selectMany(
      where: where.where,
      whereArgs: where.args,
      orderBy: [BackupColumns.startedAt.orderDesc],
    );
    if (activeRows.isEmpty) return false;

    var hasFresh = false;
    for (final row in activeRows) {
      if (now >= row.startedAt &&
          (now - row.startedAt) <=
              BackupRepository.staleInProgressThreshold.inSeconds) {
        hasFresh = true;
      } else {
        await _backupDao.update(
          row.copyWith(
            status: BackupRunStatus.failed,
            finishedAt: Nullable(now),
            errorMessage: const Nullable('Backup timed out before completion'),
            updatedAt: now,
          ),
        );
      }
    }
    return hasFresh;
  }

  Future<void> _recordConfigError({
    required BackupConfig config,
    required BackupErrorCode code,
    required String message,
    required int now,
  }) => _updateConfigIfMatching(
    config,
    (latest) => latest.copyWith(
      lastError: Nullable(message),
      lastErrorCode: Nullable(code),
      lastErrorAt: Nullable(now),
      updatedAt: now,
    ),
  );

  Future<void> _markBackupRunFailed({
    required int? backupRowId,
    required BackupConfig config,
    required BackupErrorCode errorCode,
    required String errorMessage,
    required int now,
  }) async {
    if (backupRowId != null) {
      final existingRow = await _backupDao.selectOne(backupRowId);
      if (existingRow != null) {
        await _backupDao.update(
          existingRow.copyWith(
            status: BackupRunStatus.failed,
            finishedAt: Nullable(now),
            errorMessage: Nullable(errorMessage),
            updatedAt: now,
          ),
        );
      }
    }
    await _recordConfigError(
      config: config,
      code: errorCode,
      message: errorMessage,
      now: now,
    );
  }

  Future<void> _pruneOldBackupsBestEffort({
    required BackupDestination destination,
    String? destinationUri,
    String? newlyUploadedFileId,
  }) async {
    try {
      final backups = await destination.listBackups(
        destinationUri: destinationUri,
        interactiveAuth: false,
        includeCloudDiscovery: false,
      );
      if (backups.length <= BackupRepository.maxRetainedBackups) return;

      final sorted = List<RemoteBackupFileDto>.of(backups)
        ..sort((a, b) {
          final cmp = b.modifiedAt.compareTo(a.modifiedAt);
          return cmp != 0 ? cmp : b.fileName.compareTo(a.fileName);
        });
      final staleIds = [
        for (final stale in sorted.skip(BackupRepository.maxRetainedBackups))
          if (newlyUploadedFileId == null || stale.id != newlyUploadedFileId)
            stale.id,
      ];
      await deleteBackupsFromDestination(
        destination,
        remoteFileIds: staleIds,
        destinationUri: destinationUri,
      );
    } catch (e, st) {
      _logger.warning('Failed to prune old backups', e, st);
    }
  }

  Future<
    Result<List<RemoteBackupFileDto>, ServiceError<BackupDestinationErrorTypes>>
  >
  listCloudBackups(BackupProvider provider) =>
      _guardDestination('Failed to list cloud backups', () async {
        final files = List<RemoteBackupFileDto>.of(
          await _requireDestination(provider)
              .listBackups(interactiveAuth: true),
        )..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
        return ok(files);
      });

  Future<Result<StagedImportDto, ServiceError<BackupDestinationErrorTypes>>>
  downloadAndStageCloudBackup({
    required BackupProvider provider,
    required RemoteBackupFileDto file,
  }) async {
    if (!isManagedBackupFileName(file.fileName)) {
      return err(
        const ServiceError(
          type: BackupDestinationErrorTypes.operationFailure,
          description: 'Invalid backup file name',
        ),
      );
    }
    Directory? importsDir;
    var keepStagedFile = false;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) {
        return err(
          ServiceError(
            type: BackupDestinationErrorTypes.operationFailure,
            description: migrationResult.error.description,
          ),
        );
      }

      importsDir = await _fileStorageService.getImportsDirectory();
      final safeBase = p.basename(file.fileName);
      final stagedPath = p.join(
        importsDir.path,
        'cloud_import_${DateTime.now().microsecondsSinceEpoch}_$safeBase',
      );
      if (!p.isWithin(importsDir.path, stagedPath)) {
        return err(
          const ServiceError(
            type: BackupDestinationErrorTypes.operationFailure,
            description: 'Invalid backup staging path',
          ),
        );
      }
      final stagedFile = File(stagedPath);
      await _requireDestination(provider).downloadBackup(
        file: file,
        destinationFile: stagedFile,
        interactiveAuth: true,
      );

      final format = await BackupBinaryCodec.inspectFileFormat(
        filePath: stagedFile.path,
        originalFileName: file.fileName,
      );
      keepStagedFile = true;
      return ok(
        StagedImportDto(
          filePath: stagedFile.path,
          originalFileName: file.fileName,
          format: format,
        ),
      );
    } on BackupDestinationException catch (e) {
      return err(_mapDestinationException(e));
    } on BackupImportValidationException catch (e) {
      return err(
        ServiceError(
          type: BackupDestinationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to download cloud backup ${file.fileName}', e, st);
      return err(
        const ServiceError(
          type: BackupDestinationErrorTypes.operationFailure,
          description: 'Failed to download backup file',
        ),
      );
    } finally {
      if (!keepStagedFile && importsDir != null) {
        await _fileStorageService.cleanupImportFiles(directory: importsDir);
      }
    }
  }

  ServiceError<BackupDestinationErrorTypes> _mapDestinationException(
    BackupDestinationException e,
  ) => ServiceError(type: e.code.destinationErrorType, description: e.message);

  ServiceError<BackupDestinationErrorTypes> _destinationUnavailableError(
    BackupProvider provider,
  ) => switch (provider) {
    BackupProvider.googleDrive => const ServiceError(
      type: BackupDestinationErrorTypes.authRequired,
      description: 'Google Drive authorization is required. Please connect your account.',
    ),
    BackupProvider.iCloud => const ServiceError(
      type: BackupDestinationErrorTypes.destinationUnavailable,
      description:
          'iCloud Drive is unavailable. Sign in to iCloud in iOS Settings.',
    ),
    BackupProvider.localFile => const ServiceError(
      type: BackupDestinationErrorTypes.destinationUnavailable,
      description: 'Please choose a local folder for scheduled backups.',
    ),
    BackupProvider.oneDrive ||
    BackupProvider.myFitnessTale => const ServiceError(
      type: BackupDestinationErrorTypes.destinationUnavailable,
      description: 'Selected backup provider is unavailable.',
    ),
  };
}
