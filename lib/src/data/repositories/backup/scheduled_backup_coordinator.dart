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

import 'package:intl/intl.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/backup_config_model.dart';
import '../../models/sqlite/backup_model.dart';
import '../../models/sqlite/backup_passkeys_model.dart';
import '../../models/sqlite/migration_model.dart';
import '../../models/sqlite/profile_model.dart';
import '../../services/backup/backup_crypto.dart';
import '../../services/backup/backup_destination.dart';
import '../../services/backup/backup_scheduler_service.dart';
import '../../services/backup/google_drive_backup_destination.dart';
import '../../services/backup/icloud_backup_destination.dart';
import '../../services/backup/local_folder_backup_destination.dart';
import '../../services/network/network_connectivity_service.dart';
import '../../services/secure_storage/secure_storage_service.dart';
import '../../services/sqlite/dao.dart';
import '../../services/storage/local_file_storage_service.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import 'backup_binary_codec.dart';
import 'backup_config_store.dart';
import 'backup_json_codec.dart';
import 'backup_repository.dart';
import 'dtos/backup_record_dto.dart';
import 'dtos/staged_import_dto.dart';

/// Coordinates scheduled backup execution, retention pruning, and cloud restore
/// staging. Delegates config persistence and schedule sync to [BackupConfigStore].
final class ScheduledBackupCoordinator {
  static const int maxRetainedBackups = 7;
  static const Duration foregroundErrorRetryCooldown = Duration(minutes: 15);
  static const Duration staleInProgressThreshold = Duration(minutes: 10);
  static final DateFormat _backupTimestampFormat = DateFormat(
    'yyyyMMdd_HHmmss',
  );

  final LocalFileStorageService _fileStorageService;
  final BackupCrypto _backupCrypto;
  final Dao<BackupPasskeys> _backupPasskeysDao;
  final Dao<Backup> _backupDao;
  final Dao<Profile> _profileDao;
  final SecureStorageService _secureStorageService;
  final BackupSchedulerService _schedulerService;
  final NetworkConnectivityService _connectivityService;
  final Map<BackupProvider, BackupDestination> _destinations;
  final DateTime Function() _nowProvider;
  final bool _isIos;
  final Future<Result<BackupRawSnapshot, ServiceError<OperationErrorTypes>>>
  Function({required String failureDescription})
  _captureRawExportSnapshot;
  final Future<Result<Migration, ServiceError<OperationErrorTypes>>> Function({
    required String missingDescription,
    Transaction? trx,
  })
  _selectLatestAppliedMigration;
  final BackupConfigStore _configStore;

  final Logger _logger = Logger('Scheduled Backup Coordinator');

  ScheduledBackupCoordinator({
    required this._fileStorageService,
    required this._backupCrypto,
    required this._backupPasskeysDao,
    required this._backupDao,
    required this._profileDao,
    required this._secureStorageService,
    required this._schedulerService,
    required this._connectivityService,
    required this._destinations,
    required this._configStore,
    required this._nowProvider,
    required this._isIos,
    required this._captureRawExportSnapshot,
    required this._selectLatestAppliedMigration,
  });

  void dispose() {
    for (final destination in _destinations.values) {
      destination.dispose();
    }
  }

  BackupDestination requireDestination(BackupProvider provider) =>
      _requireDestination(provider);

  void _logDestinationError(BackupDestinationException e, StackTrace st) {
    if (_logger.isLoggable(Level.WARNING)) {
      _logger.warning('Backup destination error: code=${e.code.name}', e, st);
    }
  }

  Future<Result<T, ServiceError<BackupErrorCode>>> _guardDestination<T>(
    String failureDescription,
    Future<Result<T, ServiceError<BackupErrorCode>>> Function() fn,
  ) async {
    try {
      return await fn();
    } on BackupDestinationException catch (e, st) {
      _logDestinationError(e, st);
      return err(ServiceError(type: e.code, description: e.message));
    } catch (e, st) {
      _logger.severe(failureDescription, e, st);
      return err(
        ServiceError(
          type: BackupErrorCode.unknown,
          description: failureDescription,
        ),
      );
    }
  }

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

  Future<int?> _selectLatestPasskeyId() async {
    final rows = await _backupPasskeysDao.selectMany(
      orderBy: [BackupPasskeysColumns.id.orderDesc],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first.id;
  }

  Future<Result<BackupDestinationSetupResult, ServiceError<BackupErrorCode>>>
  connectBackupProvider(BackupProvider provider) => _guardDestination(
    'Failed to connect backup provider',
    () async => ok(await _requireDestination(provider).connect()),
  );

  Future<Result<ScheduledBackupRunResult, ServiceError<BackupErrorCode>>>
  executeScheduledBackup({
    required bool isBackground,
    required bool forceImmediate,
    required bool nativeLockAlreadyHeld,
  }) async {
    var acquiredLock = false;
    BackupConfig? resolvedConfig;
    int? resolvedNow;
    final entryPoint = isBackground
        ? 'background'
        : (forceImmediate ? 'manual' : 'foreground');
    final Stopwatch? stopwatch = _logger.isLoggable(Level.INFO)
        ? (Stopwatch()..start())
        : null;
    _logger.info(() => 'Scheduled backup started: entryPoint=$entryPoint');

    Result<ScheduledBackupRunResult, ServiceError<BackupErrorCode>> skip(
      ScheduledBackupRunOutcome outcome,
    ) {
      _logger.info(
        () =>
            'Scheduled backup skipped: entryPoint=$entryPoint outcome=${outcome.name}',
      );
      return ok(ScheduledBackupRunResult(outcome: outcome));
    }

    try {
      if (!forceImmediate && !nativeLockAlreadyHeld) {
        final quickConfig = await _configStore.selectConfigModel();
        if (quickConfig == null || !quickConfig.backupsOn) {
          return skip(ScheduledBackupRunOutcome.disabled);
        }
      }

      if (!nativeLockAlreadyHeld) {
        acquiredLock = await _schedulerService.tryAcquireExecutionLock();
        if (!acquiredLock) {
          return skip(ScheduledBackupRunOutcome.alreadyRunning);
        }
      }

      // Sweep any orphaned scheduled staging files left behind by a killed run.
      await _configStore.bestEffort(
        'Failed to sweep orphaned scheduled staging files',
        () async {
          final scheduledDir = await _fileStorageService.getExportsDirectory(
            subDirectory: 'scheduled',
          );
          await _fileStorageService.cleanupExportFiles(directory: scheduledDir);
        },
      );

      final eligibility = await _checkEligibility(
        isBackground: isBackground,
        forceImmediate: forceImmediate,
      );
      final BackupConfig config;
      final int now;
      switch (eligibility) {
        case _EligibilityStop(:final result):
          if (result.isOk()) {
            return skip(result.value.outcome);
          }
          return result;
        case _EligibilityProceed(config: final c, now: final n):
          config = c;
          now = n;
      }
      resolvedConfig = config;
      resolvedNow = now;

      final passkeyResult = await _resolvePasskeyForBackup(
        config: config,
        now: now,
      );
      if (passkeyResult.isErr()) return err(passkeyResult.error);
      final (:passkey, :passkeyId) = passkeyResult.value;

      final snapshotResult = await _captureRawExportSnapshot(
        failureDescription: 'Failed to capture database snapshot for backup',
      );
      if (snapshotResult.isErr()) {
        return await _failWithConfigError(
          config: config,
          now: now,
          code: BackupErrorCode.unknown,
          message: snapshotResult.error.description,
          warningMessage: 'Failed to record snapshot error',
        );
      }

      final staged = await _stageScheduledBackup(
        snapshot: snapshotResult.value,
        encrypted: config.encrypted,
        passkey: passkey,
      );

      try {
        final uploadResult = await _uploadAndFinalizeScheduledBackup(
          config: config,
          staged: staged,
          now: now,
          passkeyId: passkeyId,
        );
        if (uploadResult.isOk() && stopwatch != null) {
          stopwatch.stop();
          _logger.info(
            'Scheduled backup completed: entryPoint=$entryPoint '
            'provider=${config.provider.value} encrypted=${config.encrypted} '
            'sizeBytes=${uploadResult.value.record?.sizeBytes} '
            'durationMs=${stopwatch.elapsedMilliseconds}',
          );
        }
        return uploadResult;
      } finally {
        await _fileStorageService.deleteFileQuietly(
          staged.file,
          'staged scheduled backup file',
        );
      }
    } on BackupImportValidationException catch (e, st) {
      _logger.warning('Scheduled backup staging validation failed', e, st);
      return _failWithConfigError(
        config: resolvedConfig,
        now: resolvedNow,
        code: BackupErrorCode.unknown,
        message: e.message,
        warningMessage: 'Failed to record staging validation error',
      );
    } catch (e, st) {
      _logger.severe('Scheduled backup execution failed', e, st);
      return _failWithConfigError(
        config: resolvedConfig,
        now: resolvedNow,
        code: BackupErrorCode.unknown,
        message: 'Failed to execute scheduled backup',
        warningMessage: 'Failed to record execution error',
      );
    } finally {
      if (isBackground && _isIos) {
        await _configStore.bestEffort(
          'Failed to reschedule next iOS background backup',
          () async {
            final res = await _configStore.reconcileBackupSchedule();
            if (res.isErr()) {
              _logger.warning(res.error.description);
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
    Result<({String? passkey, int? passkeyId}), ServiceError<BackupErrorCode>>
  >
  _resolvePasskeyForBackup({
    required BackupConfig config,
    required int now,
  }) async {
    if (!config.encrypted) return ok((passkey: null, passkeyId: null));
    final passkeyRead = await _configStore.readStoredPasskeySafe();
    if (passkeyRead.readFailed) {
      final failure = await _failWithConfigError(
        config: config,
        now: now,
        code: BackupErrorCode.unknown,
        message: 'Failed to read scheduled backup passkey from secure storage.',
        warningMessage: 'Failed to record passkey read error',
      );
      return err(failure.error);
    }
    final passkey = passkeyRead.passkey;
    if (passkey == null || passkey.isEmpty) {
      final failure = await _failWithConfigError(
        config: config,
        now: now,
        code: BackupErrorCode.passkeyMissing,
        message: 'Scheduled backup passkey is missing. Re-enable encryption in Backup Settings.',
        warningMessage: 'Failed to record missing passkey error',
      );
      return err(failure.error);
    }
    final passkeyId = await _selectLatestPasskeyId();
    return ok((passkey: passkey, passkeyId: passkeyId));
  }

  Future<Result<ScheduledBackupRunResult, ServiceError<BackupErrorCode>>>
  _failWithConfigError({
    required BackupConfig? config,
    required int? now,
    required BackupErrorCode code,
    required String message,
    required String warningMessage,
  }) async {
    if (config != null && now != null) {
      await _configStore.bestEffort(
        warningMessage,
        () => _configStore.recordConfigError(
          config: config,
          code: code,
          message: message,
          now: now,
        ),
      );
    }
    return err(ServiceError(type: code, description: message));
  }

  Future<_EligibilityCheck> _checkEligibility({
    required bool isBackground,
    required bool forceImmediate,
  }) async {
    _EligibilityStop stopOk(ScheduledBackupRunOutcome outcome) =>
        _EligibilityStop(ok(ScheduledBackupRunResult(outcome: outcome)));

    if (await _profileDao.count() == 0) {
      return stopOk(ScheduledBackupRunOutcome.disabled);
    }

    final loadedConfig = await _configStore.selectConfigModel();
    if (loadedConfig == null || !loadedConfig.backupsOn) {
      return stopOk(ScheduledBackupRunOutcome.disabled);
    }

    final now = _nowUnix();
    final priorLastErrorAt = loadedConfig.lastErrorAt;
    final activeCheck = await _hasActiveInProgressRun(now, loadedConfig);
    if (activeCheck.hasFresh) {
      return stopOk(ScheduledBackupRunOutcome.alreadyRunning);
    }
    final config = activeCheck.config;

    if (!forceImmediate) {
      final lastCompleted = await _configStore.selectLatestCompletedBackupModel(
        provider: config.provider,
        destinationUri: config.destinationUri,
        matchDestinationUri: true,
      );
      if (lastCompleted?.finishedAt != null) {
        final elapsed = now - lastCompleted!.finishedAt!;
        if (elapsed >= 0 && elapsed < config.schedule.intervalSeconds) {
          return stopOk(ScheduledBackupRunOutcome.notDue);
        }
      }
      if (!isBackground &&
          priorLastErrorAt != null &&
          now >= priorLastErrorAt &&
          (now - priorLastErrorAt) < foregroundErrorRetryCooldown.inSeconds) {
        return stopOk(ScheduledBackupRunOutcome.cooldownActive);
      }
    }

    if (config.provider.isCloudProvider) {
      if (config.wifiOnly && !await _connectivityService.isOnWifi()) {
        return forceImmediate
            ? _EligibilityStop(
                err(
                  const ServiceError(
                    type: BackupErrorCode.wifiRequired,
                    description: 'Wi-Fi is required by your backup settings. Connect to Wi-Fi or turn off Wi-Fi only.',
                  ),
                ),
              )
            : stopOk(ScheduledBackupRunOutcome.deferredWifi);
      }
      if (!config.wifiOnly && !await _connectivityService.isConnected()) {
        return forceImmediate
            ? _EligibilityStop(
                err(
                  const ServiceError(
                    type: BackupErrorCode.networkError,
                    description: 'No internet connection. Connect to a network and try again.',
                  ),
                ),
              )
            : stopOk(ScheduledBackupRunOutcome.deferredOffline);
      }
    }

    return _EligibilityProceed(config, now);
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
        'my_fitness_tale_backup_${_backupTimestampFormat.format(_nowProvider().toUtc())}';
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
      subDirectory: 'scheduled',
    );
    return (
      file: stagedFile,
      fileName: p.basename(stagedFile.path),
      migrationVersion: migrationVersion,
      sizeBytes: await stagedFile.length(),
    );
  }

  Future<Result<ScheduledBackupRunResult, ServiceError<BackupErrorCode>>>
  _uploadAndFinalizeScheduledBackup({
    required BackupConfig config,
    required ({File file, String fileName, int migrationVersion, int sizeBytes})
    staged,
    required int now,
    required int? passkeyId,
  }) async {
    Backup? insertedRun;
    var completedPersisted = false;
    try {
      final runModel = Backup(
        provider: config.provider,
        status: BackupRunStatus.inProgress,
        startedAt: now,
        path: staged.fileName,
        encrypted: config.encrypted,
        schemaVersion: staged.migrationVersion,
        sizeBytes: staged.sizeBytes,
        destinationUri: config.destinationUri,
        backupConfigId: config.id,
        backupPasskeyId: passkeyId,
        createdAt: now,
        updatedAt: now,
      );
      final backupRowId = await _backupDao.insert(runModel);
      insertedRun = runModel.copyWith(id: backupRowId);

      final destination = _requireDestination(config.provider);
      final uploaded = await destination.uploadBackup(
        stagedFile: staged.file,
        fileName: staged.fileName,
        encrypted: config.encrypted,
        schemaVersion: staged.migrationVersion,
        destinationUri: config.destinationUri,
      );

      final finishedAt = _nowUnix();
      final completedModel = insertedRun.copyWith(
        status: BackupRunStatus.completed,
        finishedAt: Nullable(finishedAt),
        sizeBytes: Nullable(uploaded.sizeBytes),
        remoteFileId: Nullable(uploaded.remoteFileId),
        destinationUri: Nullable(
          uploaded.destinationUri ?? config.destinationUri,
        ),
        updatedAt: finishedAt,
      );
      await _backupDao.update(completedModel);
      completedPersisted = true;

      final configMatched = await _configStore.updateConfigIfMatching(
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
        onUpdated: (_, updated) async {
          if (updated.backupsOn) {
            await _schedulerService.recordLastCompletedAt(finishedAt);
          }
        },
      );

      if (configMatched) {
        await _pruneOldBackupsBestEffort(
          destination: destination,
          destinationUri: uploaded.destinationUri ?? config.destinationUri,
          newlyUploadedFileId: uploaded.remoteFileId,
        );
      }

      return ok(
        ScheduledBackupRunResult(
          outcome: ScheduledBackupRunOutcome.completed,
          record: BackupRecordDto.fromModel(completedModel),
        ),
      );
    } on BackupDestinationException catch (e, st) {
      _logDestinationError(e, st);
      if (!completedPersisted) {
        await _markBackupRunFailed(
          runModel: insertedRun,
          config: config,
          errorCode: e.code,
          errorMessage: e.message,
          now: _nowUnix(),
        );
      }
      return err(ServiceError(type: e.code, description: e.message));
    } catch (e, st) {
      _logger.severe('Scheduled backup upload failed', e, st);
      const msg = 'Failed to upload scheduled backup';
      if (!completedPersisted) {
        await _markBackupRunFailed(
          runModel: insertedRun,
          config: config,
          errorCode: BackupErrorCode.unknown,
          errorMessage: msg,
          now: _nowUnix(),
        );
      }
      return err(
        const ServiceError(type: BackupErrorCode.unknown, description: msg),
      );
    }
  }

  Future<({bool hasFresh, BackupConfig config})> _hasActiveInProgressRun(
    int now,
    BackupConfig config,
  ) async {
    final where = WhereBuilder()
      ..and(BackupColumns.status.equal, BackupRunStatus.inProgress.value);
    final activeRows = await _backupDao.selectMany(
      where: where.where,
      whereArgs: where.args,
      orderBy: [BackupColumns.startedAt.orderDesc],
    );
    if (activeRows.isEmpty) return (hasFresh: false, config: config);

    var hasFresh = false;
    var reapedOrphanForCurrentProvider = false;
    for (final row in activeRows) {
      if (now >= row.startedAt &&
          (now - row.startedAt) <= staleInProgressThreshold.inSeconds) {
        hasFresh = true;
      } else {
        if (row.provider == config.provider) {
          reapedOrphanForCurrentProvider = true;
        }
        _logger.warning(
          () =>
              'Reaping stale in-progress backup run: id=${row.id} '
              'provider=${row.provider.value} ageSeconds=${now - row.startedAt}',
        );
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
    var updatedConfig = config;
    if (reapedOrphanForCurrentProvider && !hasFresh) {
      await _configStore.bestEffort(
        'Failed to record orphaned backup error',
        () => _configStore.recordConfigError(
          config: config,
          code: BackupErrorCode.unknown,
          message: 'Previous backup did not complete',
          now: now,
        ),
      );
      updatedConfig = await _configStore.selectConfigModel() ?? config;
    }
    return (hasFresh: hasFresh, config: updatedConfig);
  }

  Future<void> _markBackupRunFailed({
    required Backup? runModel,
    required BackupConfig config,
    required BackupErrorCode errorCode,
    required String errorMessage,
    required int now,
  }) async {
    if (runModel != null) {
      await _configStore.bestEffort(
        'Failed to mark backup run as failed',
        () => _backupDao.update(
          runModel.copyWith(
            status: BackupRunStatus.failed,
            finishedAt: Nullable(now),
            errorMessage: Nullable(errorMessage),
            updatedAt: now,
          ),
        ),
      );
    }
    await _configStore.bestEffort(
      'Failed to record backup config error',
      () => _configStore.recordConfigError(
        config: config,
        code: errorCode,
        message: errorMessage,
        now: now,
      ),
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
      );
      final scheduledBackups = backups
          .where((b) => isScheduledBackupFileName(b.fileName))
          .toList();
      if (scheduledBackups.length <= maxRetainedBackups) return;

      scheduledBackups.sort((a, b) {
        final tsCmp = parseManagedBackupTimestampOrEpoch(b.fileName)
            .compareTo(parseManagedBackupTimestampOrEpoch(a.fileName));
        if (tsCmp != 0) return tsCmp;
        final modCmp = b.modifiedAt.compareTo(a.modifiedAt);
        return modCmp != 0 ? modCmp : b.fileName.compareTo(a.fileName);
      });
      final staleIds = [
        for (final stale in scheduledBackups.skip(maxRetainedBackups))
          if (newlyUploadedFileId == null || stale.id != newlyUploadedFileId)
            stale.id,
      ];
      if (staleIds.isNotEmpty) {
        _logger.info(
          () =>
              'Pruning ${staleIds.length} old scheduled backup(s) for provider=${destination.provider.value}',
        );
      }
      await destination.deleteBackups(
        remoteFileIds: staleIds,
        destinationUri: destinationUri,
      );
    } catch (e, st) {
      _logger.warning('Failed to prune old backups', e, st);
    }
  }

  Future<Result<List<RemoteBackupFileDto>, ServiceError<BackupErrorCode>>>
  listCloudBackups(BackupProvider provider) =>
      _guardDestination('Failed to list cloud backups', () async {
        final files = List<RemoteBackupFileDto>.of(
          await _requireDestination(provider)
              .listBackups(interactiveAuth: true),
        )..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
        return ok(files);
      });

  Future<Result<StagedImportDto, ServiceError<BackupErrorCode>>>
  downloadAndStageCloudBackup({
    required BackupProvider provider,
    required RemoteBackupFileDto file,
  }) async {
    if (!isManagedBackupFileName(file.fileName)) {
      return err(
        const ServiceError(
          type: BackupErrorCode.unknown,
          description: 'Invalid backup file name',
        ),
      );
    }
    File? stagedFile;
    var keepStagedFile = false;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) {
        return err(
          ServiceError(
            type: BackupErrorCode.unknown,
            description: migrationResult.error.description,
          ),
        );
      }

      final importsDir = await _fileStorageService.getImportsDirectory();
      final safeBase = p.basename(file.fileName);
      final stagedPath = p.join(
        importsDir.path,
        'cloud_import_${DateTime.now().microsecondsSinceEpoch}_$safeBase',
      );
      if (!p.isWithin(importsDir.path, stagedPath)) {
        return err(
          const ServiceError(
            type: BackupErrorCode.unknown,
            description: 'Invalid backup staging path',
          ),
        );
      }
      final targetFile = File(stagedPath);
      stagedFile = targetFile;
      await _requireDestination(provider).downloadBackup(
        file: file,
        destinationFile: targetFile,
        interactiveAuth: true,
      );

      final format = await BackupBinaryCodec.inspectFileFormat(
        filePath: targetFile.path,
        originalFileName: file.fileName,
      );
      keepStagedFile = true;
      return ok(
        StagedImportDto(
          filePath: targetFile.path,
          originalFileName: file.fileName,
          format: format,
        ),
      );
    } on BackupDestinationException catch (e, st) {
      _logDestinationError(e, st);
      return err(ServiceError(type: e.code, description: e.message));
    } on BackupImportValidationException catch (e) {
      return err(
        ServiceError(type: BackupErrorCode.unknown, description: e.message),
      );
    } catch (e, st) {
      _logger.severe('Failed to download cloud backup ${file.fileName}', e, st);
      return err(
        const ServiceError(
          type: BackupErrorCode.unknown,
          description: 'Failed to download backup file',
        ),
      );
    } finally {
      if (!keepStagedFile && stagedFile != null) {
        await _fileStorageService.deleteFileQuietly(
          stagedFile,
          'failed download staging file',
        );
      }
    }
  }
}

sealed class _EligibilityCheck {
  const _EligibilityCheck();
}

final class _EligibilityProceed extends _EligibilityCheck {
  final BackupConfig config;
  final int now;

  const _EligibilityProceed(this.config, this.now);
}

final class _EligibilityStop extends _EligibilityCheck {
  final Result<ScheduledBackupRunResult, ServiceError<BackupErrorCode>> result;

  const _EligibilityStop(this.result);
}
