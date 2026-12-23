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

import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/backup_config_model.dart';
import '../../models/sqlite/backup_model.dart';
import '../../models/sqlite/backup_passkeys_model.dart';
import '../../models/sqlite/editor_draft_model.dart';
import '../../models/sqlite/migration_model.dart';
import '../../models/sqlite/profile_model.dart';
import '../../services/backup/backup_crypto.dart';
import '../../services/backup/backup_destination.dart';
export '../../services/backup/backup_destination.dart'
    show BackupDestinationSetupResult;
import '../../services/backup/backup_scheduler_service.dart';
import '../../services/network/network_connectivity_service.dart';
import '../../services/secure_storage/secure_storage_service.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../services/storage/local_file_storage_service.dart';
import '../../utils/backup_passkey.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/repository.dart';
import 'backup_binary_codec.dart';
import 'backup_config_store.dart';
import 'backup_db_snapshot_reader.dart';
import 'backup_json_codec.dart';
import 'backup_snapshot_store.dart';
import 'dtos/backup_config_dto.dart';
import 'dtos/backup_record_dto.dart';
import 'dtos/db_snapshot_export_dto.dart';
import 'dtos/json_export_dto.dart';
import 'dtos/json_import_dto.dart';
import 'dtos/staged_import_dto.dart';
import 'inputs/backup_config_input.dart';
import 'scheduled_backup_coordinator.dart';

typedef _SavedEncodedExport = ({
  File file,
  int migrationVersion,
  int totalRows,
  Map<String, int> tableCounts,
});

typedef _PresentedExportFile = ({String fileName, String? filePath});

enum ScheduledBackupRunOutcome {
  completed,
  notDue,
  disabled,
  alreadyRunning,
  deferredWifi,
  deferredOffline,
  cooldownActive,
}

final class ScheduledBackupRunResult {
  final ScheduledBackupRunOutcome outcome;
  final BackupRecordDto? record;

  const ScheduledBackupRunResult({required this.outcome, this.record});
}

final class BackupRepository implements Repository {
  static const String _sqliteMimeType = 'application/vnd.sqlite3';
  static const String _binaryBackupMimeType = 'application/octet-stream';
  static const int maxRetainedBackups =
      ScheduledBackupCoordinator.maxRetainedBackups;
  static const Duration foregroundErrorRetryCooldown =
      ScheduledBackupCoordinator.foregroundErrorRetryCooldown;
  static const Duration staleInProgressThreshold =
      ScheduledBackupCoordinator.staleInProgressThreshold;

  final DatabaseHelper _databaseHelper;
  final LocalFileStorageService _fileStorageService;
  final BackupCrypto _backupCrypto;
  final Dao<BackupPasskeys> _backupPasskeysDao;
  final Dao<Migration> _migrationDao;
  final BackupSnapshotStore _snapshotStore;
  final BackupSchedulerService _schedulerService;
  final DateTime Function() _nowProvider;
  late final BackupConfigStore _configStore;
  late final ScheduledBackupCoordinator _scheduledCoordinator;

  final Logger _logger = Logger('Backup Repository');

  BackupRepository({
    required this._databaseHelper,
    required this._fileStorageService,
    required this._backupCrypto,
    required this._backupPasskeysDao,
    required this._migrationDao,
    required this._snapshotStore,
    Dao<BackupConfig>? backupConfigDao,
    Dao<Backup>? backupDao,
    Dao<Profile>? profileDao,
    SecureStorageService? secureStorageService,
    BackupSchedulerService? schedulerService,
    NetworkConnectivityService? connectivityService,
    Map<BackupProvider, BackupDestination>? destinations,
    DateTime Function()? nowProvider,
    bool? isIos,
  }) : _schedulerService = schedulerService ?? BackupSchedulerService.create(),
       _nowProvider = nowProvider ?? (() => DateTime.now().toUtc()) {
    final resolvedBackupDao =
        backupDao ??
        Dao<Backup>(
          databaseHelper: _databaseHelper,
          tableName: Backup.table,
          fromMap: Backup.fromMap,
        );
    final resolvedSecureStorage =
        secureStorageService ?? SecureStorageService.create();
    final resolvedIsIos = isIos ?? Platform.isIOS;
    final resolvedDestinations = Map<BackupProvider, BackupDestination>.of(
      destinations ?? const {},
    );

    _configStore = BackupConfigStore(
      backupCrypto: _backupCrypto,
      backupPasskeysDao: _backupPasskeysDao,
      backupConfigDao:
          backupConfigDao ??
          Dao<BackupConfig>(
            databaseHelper: _databaseHelper,
            tableName: BackupConfig.table,
            fromMap: BackupConfig.fromMap,
          ),
      backupDao: resolvedBackupDao,
      secureStorageService: resolvedSecureStorage,
      schedulerService: _schedulerService,
      requireDestination: (provider) =>
          _scheduledCoordinator.requireDestination(provider),
      nowProvider: _nowProvider,
      isIos: resolvedIsIos,
      validateNewPasskey: _validateNewPasskey,
    );

    _scheduledCoordinator = ScheduledBackupCoordinator(
      fileStorageService: _fileStorageService,
      backupCrypto: _backupCrypto,
      backupPasskeysDao: _backupPasskeysDao,
      backupDao: resolvedBackupDao,
      profileDao:
          profileDao ??
          Dao<Profile>(
            databaseHelper: _databaseHelper,
            tableName: Profile.table,
            fromMap: Profile.fromMap,
          ),
      secureStorageService: resolvedSecureStorage,
      schedulerService: _schedulerService,
      connectivityService:
          connectivityService ?? NetworkConnectivityService.create(),
      destinations: resolvedDestinations,
      configStore: _configStore,
      nowProvider: _nowProvider,
      isIos: resolvedIsIos,
      captureRawExportSnapshot: _captureRawExportSnapshot,
      selectLatestAppliedMigration: _selectLatestAppliedMigration,
    );
  }

  factory BackupRepository.create({
    DatabaseHelper? databaseHelper,
    LocalFileStorageService? fileStorageService,
    BackupCrypto? backupCrypto,
    SecureStorageService? secureStorageService,
    BackupSchedulerService? schedulerService,
    NetworkConnectivityService? connectivityService,
    Map<BackupProvider, BackupDestination>? destinations,
    DateTime Function()? nowProvider,
    bool? isIos,
  }) {
    final helper = databaseHelper ?? DatabaseHelper();
    return BackupRepository(
      databaseHelper: helper,
      fileStorageService:
          fileStorageService ?? LocalFileStorageService.create(),
      backupCrypto: backupCrypto ?? BackupCrypto.create(),
      backupPasskeysDao: Dao<BackupPasskeys>(
        databaseHelper: helper,
        tableName: BackupPasskeys.table,
        fromMap: BackupPasskeys.fromMap,
      ),
      migrationDao: Dao<Migration>(
        databaseHelper: helper,
        tableName: Migration.table,
        fromMap: Migration.fromMap,
      ),
      snapshotStore: BackupSnapshotStore.create(databaseHelper: helper),
      secureStorageService: secureStorageService,
      schedulerService: schedulerService,
      connectivityService: connectivityService,
      destinations: destinations,
      nowProvider: nowProvider,
      isIos: isIos,
    );
  }

  DateTime nowUtc() => _nowProvider();

  void dispose() => _scheduledCoordinator.dispose();

  Future<void> discardConnectedDestination(
    BackupProvider provider,
    BackupDestinationSetupResult setup,
  ) => _configStore.discardConnectedDestination(provider, setup);

  Future<Result<BackupConfigDto, ServiceError<OperationErrorTypes>>>
  getBackupConfig() => _configStore.getBackupConfig();

  Future<Result<BackupDestinationSetupResult, ServiceError<BackupErrorCode>>>
  connectBackupProvider(BackupProvider provider) =>
      _scheduledCoordinator.connectBackupProvider(provider);

  Future<Result<BackupConfigDto, ServiceError<BackupErrorCode>>>
  saveBackupConfig(BackupConfigInput input) =>
      _configStore.saveBackupConfig(input);

  Future<Result<BackupConfigDto, ServiceError<OperationErrorTypes>>>
  updateScheduledBackupPasskey(String newPasskey) =>
      _configStore.updateScheduledBackupPasskey(newPasskey);

  Future<Result<void, ServiceError<OperationErrorTypes>>>
  reconcileBackupSchedule() => _configStore.reconcileBackupSchedule();

  Future<Result<BackupRecordDto?, ServiceError<BackupErrorCode>>>
  runBackupNow() async {
    final result = await runBackupNowWithOutcome();
    if (result.isErr()) return err(result.error);
    return ok(result.value.record);
  }

  Future<Result<ScheduledBackupRunResult, ServiceError<BackupErrorCode>>>
  runBackupNowWithOutcome() => _scheduledCoordinator.executeScheduledBackup(
    isBackground: false,
    forceImmediate: true,
    nativeLockAlreadyHeld: false,
  );

  Future<Result<ScheduledBackupRunResult, ServiceError<BackupErrorCode>>>
  runScheduledBackupIfDue({
    bool isBackground = false,
    bool nativeLockAlreadyHeld = false,
  }) => _scheduledCoordinator.executeScheduledBackup(
    isBackground: isBackground,
    forceImmediate: false,
    nativeLockAlreadyHeld: nativeLockAlreadyHeld,
  );

  Future<Result<List<RemoteBackupFileDto>, ServiceError<BackupErrorCode>>>
  listCloudBackups(BackupProvider provider) =>
      _scheduledCoordinator.listCloudBackups(provider);

  Future<Result<StagedImportDto, ServiceError<BackupErrorCode>>>
  downloadAndStageCloudBackup({
    required BackupProvider provider,
    required RemoteBackupFileDto file,
  }) => _scheduledCoordinator.downloadAndStageCloudBackup(
    provider: provider,
    file: file,
  );

  Future<Result<T, ServiceError<OperationErrorTypes>>> _guardOp<T>(
    String failureDescription,
    Future<Result<T, ServiceError<OperationErrorTypes>>> Function() fn,
  ) async {
    try {
      return await fn();
    } catch (e, st) {
      _logger.severe(failureDescription, e, st);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: failureDescription,
        ),
      );
    }
  }

  Future<Result<Migration, ServiceError<OperationErrorTypes>>>
  _selectLatestAppliedMigration({
    required String missingDescription,
    Transaction? trx,
  }) => _guardOp('Failed to load applied migration metadata', () async {
    final where = WhereBuilder()
      ..and(MigrationColumns.status.equal, MigrationStatus.applied.value)
      ..and(MigrationColumns.direction.equal, MigrationDirection.up.value);
    final migrations = await _migrationDao.selectMany(
      where: where.where,
      whereArgs: where.args,
      orderBy: [
        MigrationColumns.version.orderDesc,
        MigrationColumns.id.orderDesc,
      ],
      limit: 1,
      trx: trx,
    );
    if (migrations.isEmpty) {
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: missingDescription,
        ),
      );
    }
    return ok(migrations.first);
  });

  Future<Result<BackupRawSnapshot, ServiceError<OperationErrorTypes>>>
  _captureRawExportSnapshot({required String failureDescription}) => _guardOp(
    failureDescription,
    () async {
      return _migrationDao.startTransaction((txn) async {
        final migrationResult = await _selectLatestAppliedMigration(
          missingDescription: 'No applied migration metadata found for export',
          trx: txn,
        );
        if (migrationResult.isErr()) return err(migrationResult.error);
        return _snapshotStore.captureRawSnapshot(txn, migrationResult.value);
      });
    },
  );

  Future<Result<_PresentedExportFile?, ServiceError<OperationErrorTypes>>>
  _presentExportFileWithCleanup({
    required File savedFile,
    required String mimeType,
    required String cancelLogMessage,
    required String failureDescription,
  }) async {
    try {
      final delivered = await _fileStorageService.presentExportFile(
        savedFile,
        mimeType: mimeType,
      );
      if (!delivered) {
        await _fileStorageService.cleanupExportFiles(
          directory: savedFile.parent,
        );
        _logger.info(cancelLogMessage);
        return ok(null);
      }

      final fileName = p.basename(savedFile.path);
      final usesExternalFlow = _fileStorageService.usesExternalExportFlow;
      await _fileStorageService.cleanupExportFiles(
        keepFile: usesExternalFlow ? null : savedFile,
        directory: savedFile.parent,
      );

      return ok((
        fileName: fileName,
        filePath: usesExternalFlow ? null : savedFile.path,
      ));
    } catch (e, st) {
      await _fileStorageService.cleanupExportFiles(directory: savedFile.parent);
      _logger.severe(failureDescription, e, st);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: failureDescription,
        ),
      );
    }
  }

  Result<void, ServiceError<OperationErrorTypes>> _validateNewPasskey(
    String password, {
    required String label,
  }) {
    if (password.isEmpty || isBackupPasskeyTooShort(password)) {
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description:
              '$label must be at least $backupPasskeyMinLength characters',
        ),
      );
    }
    if (isBackupPasskeyTooLong(password)) {
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: '$label must be at most $backupPasskeyMaxBytes bytes',
        ),
      );
    }
    return ok(null);
  }

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  _runSnapshotExport({
    required String startLogMessage,
    required String transactionFailedPrefix,
    required String mimeType,
    required String cancelLogMessage,
    required String validationFailedPrefix,
    required String failureDescription,
    required Future<_SavedEncodedExport> Function(BackupRawSnapshot snapshot)
    encodeAndSave,
  }) async {
    _logger.info(startLogMessage);
    try {
      final snapshotResult = await _captureRawExportSnapshot(
        failureDescription: failureDescription,
      );
      if (snapshotResult.isErr()) {
        _logger.warning(
          '$transactionFailedPrefix: ${snapshotResult.error.description}',
        );
        return err(snapshotResult.error);
      }

      final encoded = await encodeAndSave(snapshotResult.value);
      final presentedResult = await _presentExportFileWithCleanup(
        savedFile: encoded.file,
        mimeType: mimeType,
        cancelLogMessage: cancelLogMessage,
        failureDescription: failureDescription,
      );
      if (presentedResult.isErr()) return err(presentedResult.error);
      final presented = presentedResult.value;
      if (presented == null) return ok(null);

      _logger.info(
        'Exported ${encoded.totalRows} rows (migration v${encoded.migrationVersion}) to ${presented.fileName}',
      );
      return ok(
        JsonExportDto(
          fileName: presented.fileName,
          filePath: presented.filePath,
          migrationVersion: encoded.migrationVersion,
          exportedAt: DateTime.now().toUtc(),
          totalRows: encoded.totalRows,
          tableCounts: Map<String, int>.unmodifiable(encoded.tableCounts),
        ),
      );
    } on BackupImportValidationException catch (e) {
      _logger.warning('$validationFailedPrefix: ${e.message}');
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe(failureDescription, e, st);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: failureDescription,
        ),
      );
    }
  }

  Future<_SavedEncodedExport> _stageExport({
    required String extension,
    String prefix = 'my_fitness_tale_backup',
    required Future<
      ({int migrationVersion, int totalRows, Map<String, int> tableCounts})
    >
    Function(String path)
    encodeToPath,
  }) async {
    late ({int migrationVersion, int totalRows, Map<String, int> tableCounts})
    meta;
    final file = await _fileStorageService.stageExportFileWith(
      (path) async => meta = await encodeToPath(path),
      extension: extension,
      prefix: prefix,
    );
    return (
      file: file,
      migrationVersion: meta.migrationVersion,
      totalRows: meta.totalRows,
      tableCounts: meta.tableCounts,
    );
  }

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportDataToJson() => _runSnapshotExport(
    startLogMessage: 'Exporting local database data to JSON...',
    transactionFailedPrefix: 'Export transaction failed',
    mimeType: 'application/json',
    cancelLogMessage: 'Data JSON export cancelled before external save',
    validationFailedPrefix: 'JSON export validation failed',
    failureDescription: 'Failed to export data to JSON',
    encodeAndSave: (snapshot) => _stageExport(
      extension: 'json',
      prefix: 'my_fitness_tale_export',
      encodeToPath: (path) =>
          BackupJsonCodec.encodeRawExportToFileInIsolate(snapshot, path),
    ),
  );

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportEncryptedBackup(String password) async {
    final validation = _validateNewPasskey(password, label: 'Backup password');
    if (validation.isErr()) return err(validation.error);

    return _runSnapshotExport(
      startLogMessage:
          'Exporting encrypted local database backup (.emftbackup)...',
      transactionFailedPrefix: 'Encrypted export transaction failed',
      mimeType: _binaryBackupMimeType,
      cancelLogMessage:
          'Encrypted backup export cancelled before external save',
      validationFailedPrefix: 'Encrypted backup export validation failed',
      failureDescription: 'Failed to export encrypted backup',
      encodeAndSave: (snapshot) => _stageExport(
        extension: BackupBinaryCodec.encryptedExtension,
        encodeToPath: (path) =>
            BackupBinaryCodec.encodeRawEncryptedToFileInIsolate(
              snapshot,
              password,
              path,
              cryptoParamsOverride: _backupCrypto.paramsOverride,
            ),
      ),
    );
  }

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportCompressedBackup() => _runSnapshotExport(
    startLogMessage:
        'Exporting compressed local database backup (.umftbackup)...',
    transactionFailedPrefix: 'Compressed export transaction failed',
    mimeType: _binaryBackupMimeType,
    cancelLogMessage: 'Compressed backup export cancelled before external save',
    validationFailedPrefix: 'Compressed backup export validation failed',
    failureDescription: 'Failed to export compressed backup',
    encodeAndSave: (snapshot) => _stageExport(
      extension: BackupBinaryCodec.unencryptedExtension,
      encodeToPath: (path) =>
          BackupBinaryCodec.encodeRawUnencryptedToFileInIsolate(snapshot, path),
    ),
  );

  Future<Result<DbSnapshotExportDto?, ServiceError<OperationErrorTypes>>>
  exportDatabaseSnapshot() => _guardOp('Failed to export database snapshot', () async {
    _logger.info('Exporting local SQLite database snapshot...');
    final migrationResult = await _selectLatestAppliedMigration(
      missingDescription: 'No applied migration metadata found for export',
    );
    if (migrationResult.isErr()) {
      _logger.warning(
        'Database snapshot export failed: ${migrationResult.error.description}',
      );
      return err(migrationResult.error);
    }
    final latestMigration = migrationResult.value;

    final savedFile = await _fileStorageService.saveExportSnapshot((
      destinationPath,
    ) async {
      await _databaseHelper.exportSnapshotTo(destinationPath);
      final snapshotDb = await openDatabase(
        destinationPath,
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      );
      try {
        await snapshotDb.execute('PRAGMA journal_mode = DELETE');
        await snapshotDb.execute('PRAGMA secure_delete = ON');
        await snapshotDb.delete(BackupPasskeys.table);
      } finally {
        await snapshotDb.close();
      }
    });

    final sizeBytes = await savedFile.length();
    final presentedResult = await _presentExportFileWithCleanup(
      savedFile: savedFile,
      mimeType: _sqliteMimeType,
      cancelLogMessage:
          'Database snapshot export cancelled before external save',
      failureDescription: 'Failed to export database snapshot',
    );
    if (presentedResult.isErr()) return err(presentedResult.error);
    final presented = presentedResult.value;
    if (presented == null) return ok(null);

    _logger.info(
      'Exported database snapshot ($sizeBytes bytes, migration v${latestMigration.version}) to ${presented.fileName}',
    );
    return ok(
      DbSnapshotExportDto(
        fileName: presented.fileName,
        filePath: presented.filePath,
        migrationVersion: latestMigration.version,
        exportedAt: DateTime.now().toUtc(),
        sizeBytes: sizeBytes,
      ),
    );
  });

  Future<Result<void, ServiceError<OperationErrorTypes>>> _restoreDecodedImport(
    BackupDecodedImport decoded, {
    String failureDescription = 'Failed to import backup data',
    bool lockAlreadyHeld = false,
  }) async {
    var acquiredLock = false;
    if (!lockAlreadyHeld) {
      acquiredLock = await _schedulerService.tryAcquireExecutionLock();
      if (!acquiredLock) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.operationFailure,
            description: 'A backup is currently in progress. Please try again in a moment.',
          ),
        );
      }
    }
    try {
      String? previousLocalFolderUri;
      await _migrationDao.startTransaction<void>((txn) async {
        final existingConfigs = await txn.query(
          BackupConfig.table,
          columns: [
            BackupConfigColumns.provider.value,
            BackupConfigColumns.destinationUri.value,
          ],
          orderBy: BackupConfigColumns.id.orderAsc,
          limit: 1,
        );
        if (existingConfigs.isNotEmpty &&
            existingConfigs.first[BackupConfigColumns.provider.value] ==
                BackupProvider.localFile.value) {
          previousLocalFolderUri =
              existingConfigs.first[BackupConfigColumns.destinationUri.value]
                  as String?;
        }
        await txn.rawQuery('PRAGMA defer_foreign_keys = ON');
        final deleteBatch = txn.batch();
        deleteBatch.delete(Backup.table);
        deleteBatch.delete(BackupConfig.table);
        deleteBatch.delete(BackupPasskeys.table);
        deleteBatch.delete(EditorDraft.table);
        for (final tableName in BackupJsonCodec.importTableNames.reversed) {
          deleteBatch.delete(tableName);
        }
        await deleteBatch.commit(noResult: true);

        for (final tableRows in decoded.tables) {
          if (tableRows.rows.isEmpty) continue;
          final tableBatch = txn.batch();
          Dao.enqueueMultiRowInsert(
            tableBatch,
            tableName: tableRows.tableName,
            rows: tableRows.rows,
            ignoreConflicts: false,
          );
          await tableBatch.commit(noResult: true);
        }

        final fkViolations = await txn.rawQuery('PRAGMA foreign_key_check');
        if (fkViolations.isNotEmpty) {
          throw const BackupImportValidationException(
            'Imported JSON contains invalid foreign key references',
          );
        }

        final integrityResult = await _snapshotStore
            .validateImportedExerciseIntegrity(txn, decoded.tableCounts);
        if (integrityResult.isErr()) {
          throw BackupImportValidationException(
            integrityResult.error.description,
          );
        }
      });
      await _configStore.cleanupScheduledBackupStateAfterRestore(
        previousLocalFolderUri: previousLocalFolderUri,
      );
      return ok(null);
    } on BackupImportValidationException catch (e) {
      _logger.warning('Invalid backup import payload: ${e.message}');
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe(failureDescription, e, st);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: failureDescription,
        ),
      );
    } finally {
      if (acquiredLock) {
        await _schedulerService.releaseExecutionLock();
      }
    }
  }

  /// Picks and stages a backup file (`.emftbackup`, `.umftbackup`, `.json`, or
  /// `.db`) and strictly validates both the original file extension and the
  /// file/GZIP/SQLite headers. On validation failure, deletes the staged file
  /// immediately.
  Future<Result<StagedImportDto?, ServiceError<OperationErrorTypes>>>
  pickImportBackup() async {
    _logger.info('Picking backup file for import...');
    File? stagedFile;
    var keepStagedFile = false;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) return err(migrationResult.error);

      final staged = await _fileStorageService.pickImportBackupFile();
      if (staged == null) {
        _logger.info('Backup import cancelled by user');
        return ok(null);
      }

      stagedFile = staged.file;
      final format = await BackupBinaryCodec.inspectFileFormat(
        filePath: staged.file.path,
        originalFileName: staged.originalFileName,
      );
      keepStagedFile = true;
      return ok(
        StagedImportDto(
          filePath: staged.file.path,
          originalFileName: staged.originalFileName,
          format: format,
        ),
      );
    } on BackupImportValidationException catch (e) {
      _logger.warning('Invalid backup file selected: ${e.message}');
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } on ImportFileStorageException catch (e) {
      _logger.warning('Invalid backup file selected: ${e.message}');
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to pick backup file', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to select backup file',
        ),
      );
    } finally {
      if (!keepStagedFile && stagedFile != null) {
        await _fileStorageService.deleteFileQuietly(
          stagedFile,
          'invalid staged import file',
        );
      }
    }
  }

  /// Authenticates (when encrypted), decompresses, validates, and restores a
  /// previously staged backup file inside a single SQLite transaction.
  Future<Result<JsonImportDto, ServiceError<BackupImportErrorTypes>>>
  importBackupFromStagedFile({
    required StagedImportDto staged,
    String? password,
    bool cleanupOnDecryptionError = false,
  }) async {
    _logger.info(
      'Importing staged ${staged.format.name} backup (${staged.originalFileName})...',
    );
    final stagedFile = File(staged.filePath);
    var shouldCleanup = true;
    var acquiredLock = false;
    try {
      acquiredLock = await _schedulerService.tryAcquireExecutionLock();
      if (!acquiredLock) {
        shouldCleanup = false;
        final keepForPasswordRetry =
            staged.format == BackupFileFormat.encryptedBackup &&
            !cleanupOnDecryptionError;
        if (!keepForPasswordRetry) {
          await _deleteContainedStagedImport(stagedFile);
        }
        return err(
          const ServiceError(
            type: BackupImportErrorTypes.backupInProgress,
            description: 'A backup is currently in progress. Please try again in a moment.',
          ),
        );
      }
      final containedPath = await _resolveContainedStagedImport(stagedFile);
      if (containedPath == null) {
        shouldCleanup = false;
        throw const BackupImportValidationException(
          'Selected backup file path is outside the imports directory',
        );
      }
      final inspectedFormat = await BackupBinaryCodec.inspectFileFormat(
        filePath: containedPath,
        originalFileName: staged.originalFileName,
      );
      if (inspectedFormat != staged.format) {
        throw const BackupImportValidationException(
          'Selected backup file format does not match file contents',
        );
      }
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) {
        return err(
          ServiceError(
            type: BackupImportErrorTypes.operationFailure,
            description: migrationResult.error.description,
          ),
        );
      }
      final currentMigrationVersion = migrationResult.value.version;

      final BackupDecodedImport decoded;
      switch (staged.format) {
        case BackupFileFormat.encryptedBackup:
          if (password == null || password.isEmpty) {
            shouldCleanup = cleanupOnDecryptionError;
            return err(
              const ServiceError(
                type: BackupImportErrorTypes.invalidInput,
                description: 'Backup password is required',
              ),
            );
          }
          if (isBackupPasskeyTooLong(password)) {
            shouldCleanup = cleanupOnDecryptionError;
            return err(
              const ServiceError(
                type: BackupImportErrorTypes.invalidInput,
                description:
                    'Backup password must be at most $backupPasskeyMaxBytes bytes',
              ),
            );
          }
          decoded = await BackupBinaryCodec.decodeEncryptedImportFileInIsolate(
            filePath: staged.filePath,
            originalFileName: staged.originalFileName,
            password: password,
            expectedMigrationVersion: currentMigrationVersion,
            cryptoParamsOverride: _backupCrypto.paramsOverride,
          );
        case BackupFileFormat.unencryptedBackup:
          decoded =
              await BackupBinaryCodec.decodeUnencryptedImportFileInIsolate(
                filePath: staged.filePath,
                originalFileName: staged.originalFileName,
                expectedMigrationVersion: currentMigrationVersion,
              );
        case BackupFileFormat.plainJson:
          decoded = await BackupJsonCodec.decodeImportFileInIsolate(
            staged.filePath,
            currentMigrationVersion,
          );
        case BackupFileFormat.sqliteSnapshot:
          decoded = await BackupDbSnapshotReader.readAndValidate(
            filePath: staged.filePath,
            expectedMigrationVersion: currentMigrationVersion,
          );
      }

      final restoreResult = await _restoreDecodedImport(
        decoded,
        lockAlreadyHeld: true,
      );
      if (restoreResult.isErr()) {
        return err(
          ServiceError(
            type: BackupImportErrorTypes.operationFailure,
            description: restoreResult.error.description,
          ),
        );
      }

      _logger.info(
        'Imported ${decoded.totalRows} rows (migration v${decoded.migrationVersion}) from ${staged.format.name}',
      );
      return ok(
        JsonImportDto(
          migrationVersion: decoded.migrationVersion,
          importedAt: DateTime.now().toUtc(),
          totalRows: decoded.totalRows,
          tableCounts: Map<String, int>.unmodifiable(decoded.tableCounts),
        ),
      );
    } on BackupDecryptionException catch (e) {
      shouldCleanup = cleanupOnDecryptionError;
      _logger.warning('Encrypted backup decryption failed: ${e.message}');
      return err(
        ServiceError(
          type: BackupImportErrorTypes.incorrectPassword,
          description: e.message,
        ),
      );
    } on BackupImportValidationException catch (e) {
      _logger.warning('Invalid backup import payload: ${e.message}');
      return err(
        ServiceError(
          type: BackupImportErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to import backup data', e, st);
      return err(
        const ServiceError(
          type: BackupImportErrorTypes.operationFailure,
          description: 'Failed to import backup data',
        ),
      );
    } finally {
      if (acquiredLock) {
        await _schedulerService.releaseExecutionLock();
      }
      if (shouldCleanup) {
        await _deleteContainedStagedImport(stagedFile);
      }
    }
  }

  Future<String?> _resolveContainedStagedImport(File stagedFile) async {
    final importsDir = await _fileStorageService.getImportsDirectory();
    final canonicalImports = p.canonicalize(importsDir.path);
    final realImports = await Directory(canonicalImports).exists()
        ? await Directory(canonicalImports).resolveSymbolicLinks()
        : canonicalImports;
    final canonicalTarget = p.canonicalize(stagedFile.path);
    if (!p.isWithin(canonicalImports, canonicalTarget)) {
      _logger.warning('Refused staged import path outside imports directory');
      return null;
    }
    if (await FileSystemEntity.isLink(canonicalTarget)) {
      _logger.warning('Refused symlink staged import path');
      return null;
    }
    final parentDir = File(canonicalTarget).parent;
    final realParent = await parentDir.exists()
        ? await parentDir.resolveSymbolicLinks()
        : p.canonicalize(parentDir.path);
    final realTarget = p.join(realParent, p.basename(canonicalTarget));
    if (!p.isWithin(realImports, realTarget)) {
      _logger.warning(
        'Refused staged import path resolving outside imports directory',
      );
      return null;
    }
    return realTarget;
  }

  Future<bool> _deleteContainedStagedImport(File stagedFile) async {
    try {
      final containedPath = await _resolveContainedStagedImport(stagedFile);
      if (containedPath == null) {
        return false;
      }
      await _fileStorageService.deleteFileQuietly(
        File(containedPath),
        'staged import file',
      );
      return !await File(containedPath).exists();
    } catch (e, st) {
      _logger.warning('Failed to delete staged import file', e, st);
      return false;
    }
  }

  Future<Result<void, ServiceError<OperationErrorTypes>>> cancelStagedImport(
    StagedImportDto staged,
  ) => _guardOp('Failed to clean up staged backup import', () async {
    final deleted = await _deleteContainedStagedImport(File(staged.filePath));
    if (!deleted) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to clean up staged backup import',
        ),
      );
    }
    return ok(null);
  });

  Future<Result<JsonImportDto?, ServiceError<OperationErrorTypes>>>
  importDataFromJson() async {
    _logger.info('Importing local database data from JSON...');
    Directory? importsDir;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) return err(migrationResult.error);

      final stagedFile = await _fileStorageService.pickImportJsonFile();
      if (stagedFile == null) {
        _logger.info('Data JSON import cancelled by user');
        return ok(null);
      }

      importsDir = stagedFile.parent;
      final decoded = await BackupJsonCodec.decodeImportFileInIsolate(
        stagedFile.path,
        migrationResult.value.version,
      );

      final restoreResult = await _restoreDecodedImport(
        decoded,
        failureDescription: 'Failed to import data from JSON',
      );
      if (restoreResult.isErr()) return err(restoreResult.error);

      _logger.info(
        'Imported ${decoded.totalRows} rows (migration v${decoded.migrationVersion}) from JSON',
      );
      return ok(
        JsonImportDto(
          migrationVersion: decoded.migrationVersion,
          importedAt: DateTime.now().toUtc(),
          totalRows: decoded.totalRows,
          tableCounts: Map<String, int>.unmodifiable(decoded.tableCounts),
        ),
      );
    } on BackupImportValidationException catch (e) {
      _logger.warning('Invalid JSON import payload: ${e.message}');
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } on ImportFileStorageException catch (e) {
      _logger.warning('Invalid JSON import file: ${e.message}');
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to import data from JSON', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to import data from JSON',
        ),
      );
    } finally {
      if (importsDir != null) {
        await _fileStorageService.cleanupImportFiles(directory: importsDir);
      }
    }
  }

  /// Hashes [password] with Argon2id (never persisting plaintext or encryption
  /// keys) and stores the verification hash in `backup_passkeys`.
  Future<Result<int, ServiceError<OperationErrorTypes>>> saveBackupPasskey(
    String password,
  ) async {
    final validation = _validateNewPasskey(password, label: 'Backup passkey');
    if (validation.isErr()) return err(validation.error);

    return _guardOp('Failed to save backup passkey', () async {
      final hash = await _backupCrypto.hashPasskey(password);
      return ok(
        await _backupPasskeysDao.insert(BackupPasskeys.create(passkey: hash)),
      );
    });
  }

  /// Verifies [password] against stored `backup_passkeys` Argon2id hashes in a
  /// single worker isolate and updates `last_used_at` on a match.
  Future<Result<bool, ServiceError<OperationErrorTypes>>> verifyBackupPasskey(
    String password,
  ) async {
    if (password.isEmpty || isBackupPasskeyTooLong(password)) {
      return ok(false);
    }
    return _guardOp('Failed to verify backup passkey', () async {
      final passkeys = await _backupPasskeysDao.selectMany(
        orderBy: [BackupPasskeysColumns.id.orderDesc],
      );
      final matchIndex = await _backupCrypto.verifyAnyPasskey(password, [
        for (final r in passkeys) r.passkey,
      ]);
      if (matchIndex == null) return ok(false);

      final now = DateUtilities.getNowUtcUnix();
      await _backupPasskeysDao.update(
        passkeys[matchIndex].copyWith(
          lastUsedAt: Nullable(now),
          updatedAt: now,
        ),
      );
      return ok(true);
    });
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>> hasBackupPasskey() =>
      _guardOp(
        'Failed to check backup passkeys',
        () async => ok(await _backupPasskeysDao.count() > 0),
      );
}
