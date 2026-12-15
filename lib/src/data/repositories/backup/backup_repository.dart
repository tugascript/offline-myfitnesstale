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
import '../../models/sqlite/migration_model.dart';
import '../../models/sqlite/profile_model.dart';
import '../../services/backup/backup_crypto.dart';
import '../../services/backup/backup_destination.dart';
export '../../services/backup/backup_destination.dart'
    show BackupDestinationSetupResult;
import '../../services/backup/backup_scheduler_service.dart';
import '../../services/backup/google_drive_backup_destination.dart';
import '../../services/backup/icloud_backup_destination.dart';
import '../../services/backup/local_folder_backup_destination.dart';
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
import 'backup_json_codec.dart';
import 'backup_snapshot_store.dart';
import 'dtos/backup_config_dto.dart';
import 'dtos/backup_record_dto.dart';
import 'dtos/db_snapshot_export_dto.dart';
import 'dtos/json_export_dto.dart';
import 'dtos/json_import_dto.dart';
import 'dtos/remote_backup_file_dto.dart';
import 'dtos/staged_import_dto.dart';
import 'inputs/backup_config_input.dart';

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

  String get workerOutcome => switch (outcome) {
    ScheduledBackupRunOutcome.completed ||
    ScheduledBackupRunOutcome.notDue ||
    ScheduledBackupRunOutcome.disabled ||
    ScheduledBackupRunOutcome.alreadyRunning ||
    ScheduledBackupRunOutcome.cooldownActive => 'success',
    ScheduledBackupRunOutcome.deferredWifi ||
    ScheduledBackupRunOutcome.deferredOffline => 'retry',
  };
}

final class BackupRepository implements Repository {
  static const String _sqliteMimeType = 'application/vnd.sqlite3';
  static const String _binaryBackupMimeType = 'application/octet-stream';
  static const int maxRetainedBackups = 7;
  static const Duration foregroundErrorRetryCooldown = Duration(minutes: 15);
  static const Duration staleInProgressThreshold = Duration(minutes: 10);

  final DatabaseHelper _databaseHelper;
  final LocalFileStorageService _fileStorageService;
  final BackupCrypto _backupCrypto;
  final Dao<BackupPasskeys> _backupPasskeysDao;
  final Dao<Migration> _migrationDao;
  final BackupSnapshotStore _snapshotStore;
  final Dao<BackupConfig> _backupConfigDao;
  final Dao<Backup> _backupDao;
  final Dao<Profile> _profileDao;
  final SecureStorageService _secureStorageService;
  final BackupSchedulerService _schedulerService;
  final NetworkConnectivityService _connectivityService;
  final Map<BackupProvider, BackupDestination> _destinations;
  final DateTime Function() _nowProvider;
  final bool _isIos;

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
  }) : _backupConfigDao =
           backupConfigDao ??
           Dao<BackupConfig>(
             databaseHelper: _databaseHelper,
             tableName: BackupConfig.table,
             fromMap: BackupConfig.fromMap,
           ),
       _backupDao =
           backupDao ??
           Dao<Backup>(
             databaseHelper: _databaseHelper,
             tableName: Backup.table,
             fromMap: Backup.fromMap,
           ),
       _profileDao =
           profileDao ??
           Dao<Profile>(
             databaseHelper: _databaseHelper,
             tableName: Profile.table,
             fromMap: Profile.fromMap,
           ),
       _secureStorageService =
           secureStorageService ?? SecureStorageService.create(),
       _schedulerService = schedulerService ?? BackupSchedulerService.create(),
       _connectivityService =
           connectivityService ?? NetworkConnectivityService.create(),
       _isIos = isIos ?? Platform.isIOS,
       _nowProvider = nowProvider ?? (() => DateTime.now().toUtc()),
       _destinations = Map<BackupProvider, BackupDestination>.of(
         destinations ?? const {},
       );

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
    final storage = fileStorageService ?? LocalFileStorageService.create();
    final crypto = backupCrypto ?? BackupCrypto.create();

    return BackupRepository(
      databaseHelper: helper,
      fileStorageService: storage,
      backupCrypto: crypto,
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

  void dispose() {
    for (final destination in _destinations.values) {
      destination.dispose();
    }
  }

  Future<Result<Migration, ServiceError<OperationErrorTypes>>>
  _selectLatestAppliedMigration({
    required String missingDescription,
    Transaction? trx,
  }) async {
    try {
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
    } catch (e, st) {
      _logger.severe('Failed to load latest applied migration', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to load applied migration metadata',
        ),
      );
    }
  }

  Future<Result<BackupExportSnapshot, ServiceError<OperationErrorTypes>>>
  _captureExportSnapshot({required String failureDescription}) async {
    try {
      return await _migrationDao.startTransaction<
        Result<BackupExportSnapshot, ServiceError<OperationErrorTypes>>
      >((txn) async {
        final migrationResult = await _selectLatestAppliedMigration(
          missingDescription: 'No applied migration metadata found for export',
          trx: txn,
        );
        if (migrationResult.isErr()) {
          return err(migrationResult.error);
        }
        return _snapshotStore.captureSnapshot(txn, migrationResult.value);
      });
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
      if (usesExternalFlow) {
        await _fileStorageService.cleanupExportFiles(
          directory: savedFile.parent,
        );
      } else {
        await _fileStorageService.cleanupExportFiles(
          keepFile: savedFile,
          directory: savedFile.parent,
        );
      }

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

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  _presentAndFinalizeExport({
    required File savedFile,
    required String mimeType,
    required int migrationVersion,
    required int totalRows,
    required Map<String, int> tableCounts,
    required String cancelLogMessage,
    required String failureDescription,
  }) async {
    final presentedResult = await _presentExportFileWithCleanup(
      savedFile: savedFile,
      mimeType: mimeType,
      cancelLogMessage: cancelLogMessage,
      failureDescription: failureDescription,
    );
    if (presentedResult.isErr()) {
      return err(presentedResult.error);
    }
    final presented = presentedResult.value;
    if (presented == null) {
      return ok(null);
    }

    _logger.info(
      'Exported $totalRows rows (migration v$migrationVersion) to ${presented.fileName}',
    );
    return ok(
      JsonExportDto(
        fileName: presented.fileName,
        filePath: presented.filePath,
        migrationVersion: migrationVersion,
        exportedAt: DateTime.now().toUtc(),
        totalRows: totalRows,
        tableCounts: Map<String, int>.unmodifiable(tableCounts),
      ),
    );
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
    required Future<_SavedEncodedExport> Function(BackupExportSnapshot snapshot)
    encodeAndSave,
  }) async {
    _logger.info(startLogMessage);
    try {
      final snapshotResult = await _captureExportSnapshot(
        failureDescription: failureDescription,
      );
      if (snapshotResult.isErr()) {
        _logger.warning(
          '$transactionFailedPrefix: ${snapshotResult.error.description}',
        );
        return err(snapshotResult.error);
      }

      final encoded = await encodeAndSave(snapshotResult.value);
      return await _presentAndFinalizeExport(
        savedFile: encoded.file,
        mimeType: mimeType,
        migrationVersion: encoded.migrationVersion,
        totalRows: encoded.totalRows,
        tableCounts: encoded.tableCounts,
        cancelLogMessage: cancelLogMessage,
        failureDescription: failureDescription,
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

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportDataToJson() => _runSnapshotExport(
    startLogMessage: 'Exporting local database data to JSON...',
    transactionFailedPrefix: 'Export transaction failed',
    mimeType: 'application/json',
    cancelLogMessage: 'Data JSON export cancelled before external save',
    validationFailedPrefix: 'JSON export validation failed',
    failureDescription: 'Failed to export data to JSON',
    encodeAndSave: (snapshot) async {
      final encoded = await BackupJsonCodec.encodeExportInIsolate(snapshot);
      final file = await _fileStorageService.saveExportJson(
        encoded.jsonContent,
      );
      return (
        file: file,
        migrationVersion: encoded.migrationVersion,
        totalRows: encoded.totalRows,
        tableCounts: encoded.tableCounts,
      );
    },
  );

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportEncryptedBackup(String password) async {
    final validationResult = _validateNewPasskey(
      password,
      label: 'Backup password',
    );
    if (validationResult.isErr()) {
      return err(validationResult.error);
    }
    return _runSnapshotExport(
      startLogMessage:
          'Exporting encrypted local database backup (.emftbackup)...',
      transactionFailedPrefix: 'Encrypted export transaction failed',
      mimeType: _binaryBackupMimeType,
      cancelLogMessage:
          'Encrypted backup export cancelled before external save',
      validationFailedPrefix: 'Encrypted backup export validation failed',
      failureDescription: 'Failed to export encrypted backup',
      encodeAndSave: (snapshot) async {
        final encoded = await BackupBinaryCodec.encodeEncryptedExportInIsolate(
          snapshot,
          password,
          cryptoParamsOverride: _backupCrypto.paramsOverride,
        );
        final file = await _fileStorageService.saveExportBytes(
          encoded.bytes,
          extension: BackupBinaryCodec.encryptedExtension,
        );
        return (
          file: file,
          migrationVersion: encoded.migrationVersion,
          totalRows: encoded.totalRows,
          tableCounts: encoded.tableCounts,
        );
      },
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
    encodeAndSave: (snapshot) async {
      final encoded = await BackupBinaryCodec.encodeUnencryptedExportInIsolate(
        snapshot,
      );
      final file = await _fileStorageService.saveExportBytes(
        encoded.bytes,
        extension: BackupBinaryCodec.unencryptedExtension,
      );
      return (
        file: file,
        migrationVersion: encoded.migrationVersion,
        totalRows: encoded.totalRows,
        tableCounts: encoded.tableCounts,
      );
    },
  );

  Future<Result<DbSnapshotExportDto?, ServiceError<OperationErrorTypes>>>
  exportDatabaseSnapshot() async {
    _logger.info('Exporting local SQLite database snapshot...');
    try {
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
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        );
        try {
          await snapshotDb.delete(BackupPasskeys.table);
          await snapshotDb.execute('VACUUM');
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
      if (presentedResult.isErr()) {
        return err(presentedResult.error);
      }
      final presented = presentedResult.value;
      if (presented == null) {
        return ok(null);
      }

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
    } catch (e, st) {
      _logger.severe('Failed to export database snapshot', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to export database snapshot',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<OperationErrorTypes>>> _restoreDecodedImport(
    BackupDecodedImport decoded, {
    String failureDescription = 'Failed to import backup data',
  }) async {
    try {
      await _migrationDao.startTransaction<void>((txn) async {
        final batch = txn.batch();
        batch.delete(Backup.table);
        batch.delete(BackupConfig.table);
        batch.delete(BackupPasskeys.table);
        for (final tableName in BackupJsonCodec.importTableNames.reversed) {
          batch.delete(tableName);
        }

        for (final tableRows in decoded.tables) {
          Dao.enqueueMultiRowInsert(
            batch,
            tableName: tableRows.tableName,
            rows: tableRows.rows,
            ignoreConflicts: false,
          );
        }
        await batch.commit(noResult: true);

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
      await _cleanupScheduledBackupStateAfterRestore();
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
    }
  }

  /// Picks and stages a backup file (`.emftbackup`, `.umftbackup`, or `.json`)
  /// and strictly validates both the original file extension and the file/GZIP
  /// headers. On validation failure, deletes the staged file immediately.
  Future<Result<StagedImportDto?, ServiceError<OperationErrorTypes>>>
  pickImportBackup() async {
    _logger.info('Picking backup file for import...');
    Directory? importsDir;
    var keepStagedFile = false;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) {
        return err(migrationResult.error);
      }

      final staged = await _fileStorageService.pickImportBackupFile();
      if (staged == null) {
        _logger.info('Backup import cancelled by user');
        return ok(null);
      }

      importsDir = staged.file.parent;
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
      if (!keepStagedFile && importsDir != null) {
        await _fileStorageService.cleanupImportFiles(directory: importsDir);
      }
    }
  }

  /// Authenticates (when encrypted), decompresses, validates, and restores a
  /// previously staged backup file inside a single SQLite transaction.
  ///
  /// The database is never modified until authentication, decryption,
  /// decompression, and JSON validation succeed.
  Future<Result<JsonImportDto, ServiceError<BackupImportErrorTypes>>>
  importBackupFromStagedFile({
    required StagedImportDto staged,
    String? password,
    bool cleanupOnDecryptionError = false,
  }) async {
    _logger.info(
      'Importing staged ${staged.format.name} backup (${staged.originalFileName})...',
    );
    final importsDir = File(staged.filePath).parent;
    var shouldCleanup = true;
    try {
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
      }

      final restoreResult = await _restoreDecodedImport(decoded);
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
      if (shouldCleanup) {
        await _fileStorageService.cleanupImportFiles(directory: importsDir);
      }
    }
  }

  Future<Result<void, ServiceError<OperationErrorTypes>>> cancelStagedImport(
    StagedImportDto staged,
  ) async {
    try {
      await _fileStorageService.cleanupImportFiles(
        directory: File(staged.filePath).parent,
      );
      return ok(null);
    } catch (e, st) {
      _logger.severe('Failed to cancel staged import', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to clean up staged backup import',
        ),
      );
    }
  }

  Future<Result<JsonImportDto?, ServiceError<OperationErrorTypes>>>
  importDataFromJson() async {
    _logger.info('Importing local database data from JSON...');
    Directory? importsDir;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) {
        _logger.warning(
          'JSON import failed: ${migrationResult.error.description}',
        );
        return err(migrationResult.error);
      }

      final currentMigrationVersion = migrationResult.value.version;
      final stagedFile = await _fileStorageService.pickImportJsonFile();
      if (stagedFile == null) {
        _logger.info('Data JSON import cancelled by user');
        return ok(null);
      }

      importsDir = stagedFile.parent;
      final decoded = await BackupJsonCodec.decodeImportFileInIsolate(
        stagedFile.path,
        currentMigrationVersion,
      );

      final restoreResult = await _restoreDecodedImport(
        decoded,
        failureDescription: 'Failed to import data from JSON',
      );
      if (restoreResult.isErr()) {
        return err(restoreResult.error);
      }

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
    final validationResult = _validateNewPasskey(
      password,
      label: 'Backup passkey',
    );
    if (validationResult.isErr()) {
      return err(validationResult.error);
    }

    try {
      final hash = await _backupCrypto.hashPasskey(password);
      final id = await _backupPasskeysDao.insert(
        BackupPasskeys.create(passkey: hash),
      );
      return ok(id);
    } catch (e, st) {
      _logger.severe('Failed to save backup passkey', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to save backup passkey',
        ),
      );
    }
  }

  /// Verifies [password] against stored `backup_passkeys` Argon2id hashes and
  /// updates `last_used_at` on a match.
  Future<Result<bool, ServiceError<OperationErrorTypes>>> verifyBackupPasskey(
    String password,
  ) async {
    if (password.isEmpty || isBackupPasskeyTooLong(password)) {
      return ok(false);
    }
    try {
      final passkeys = await _backupPasskeysDao.selectMany(
        orderBy: [BackupPasskeysColumns.id.orderDesc],
      );
      for (final record in passkeys) {
        if (await _backupCrypto.verifyPasskey(password, record.passkey)) {
          final now = DateUtilities.getNowUtcUnix();
          await _backupPasskeysDao.update(
            record.copyWith(lastUsedAt: Nullable(now), updatedAt: now),
          );
          return ok(true);
        }
      }
      return ok(false);
    } catch (e, st) {
      _logger.severe('Failed to verify backup passkey', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to verify backup passkey',
        ),
      );
    }
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  hasBackupPasskey() async {
    try {
      final count = await _backupPasskeysDao.count();
      return ok(count > 0);
    } catch (e, st) {
      _logger.severe('Failed to check backup passkeys', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to check backup passkeys',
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

  int _nowUnix() => _nowProvider().millisecondsSinceEpoch ~/ 1000;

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

  Future<BackupConfigDto> _buildConfigDto(BackupConfig? model) async {
    final provider = model?.provider ?? BackupProvider.defaultForIos(_isIos);
    final lastBackup = await _selectLatestCompletedBackupModel(
      provider: provider,
    );
    var hasPasskey = false;
    if (model != null && model.encrypted) {
      final storedPasskey = await _readStoredPasskeySafe();
      hasPasskey = storedPasskey != null && storedPasskey.isNotEmpty;
    }
    if (model == null) {
      return BackupConfigDto.initial(isIos: _isIos).copyWith(
        lastCompletedBackup: Nullable(
          lastBackup != null ? BackupRecordDto.fromModel(lastBackup) : null,
        ),
        hasStoredPasskey: hasPasskey,
      );
    }
    return BackupConfigDto.fromModel(
      model,
      lastCompletedBackup: lastBackup != null
          ? BackupRecordDto.fromModel(lastBackup)
          : null,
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

  Future<void> _cleanupScheduledBackupStateAfterRestore() async {
    try {
      await _secureStorageService.deleteScheduledBackupPasskey();
    } catch (e, st) {
      _logger.warning('Failed to delete passkey after restore', e, st);
    }
    try {
      await _secureStorageService.deleteLocalFolderBookmark();
    } catch (e, st) {
      _logger.warning('Failed to delete folder bookmark after restore', e, st);
    }
    try {
      await _schedulerService.cancelSchedule();
    } catch (e, st) {
      _logger.warning('Failed to cancel backup schedule after restore', e, st);
    }
  }

  Future<Result<BackupConfigDto, ServiceError<OperationErrorTypes>>>
  getBackupConfig() async {
    try {
      final model = await _selectConfigModel();
      final dto = await _buildConfigDto(model);
      return ok(dto);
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

  Future<
    Result<
      BackupDestinationSetupResult,
      ServiceError<BackupDestinationErrorTypes>
    >
  >
  connectBackupProvider(BackupProvider provider) async {
    try {
      final destination = _requireDestination(provider);
      final setup = await destination.connect();
      return ok(setup);
    } on BackupDestinationException catch (e) {
      return err(_mapDestinationException(e));
    } catch (e, st) {
      _logger.severe(
        'Failed to connect backup provider ${provider.value}',
        e,
        st,
      );
      return err(
        const ServiceError(
          type: BackupDestinationErrorTypes.operationFailure,
          description: 'Failed to connect backup provider',
        ),
      );
    }
  }

  Result<String?, ServiceError<BackupDestinationErrorTypes>>
  _resolvePasskeyForSave(BackupConfigInput input, String? previousPasskey) {
    if (!input.backupsOn || !input.encrypted) {
      return ok(null);
    }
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

      if (existing == null) {
        final created = BackupConfig(
          provider: input.provider,
          schedule: input.schedule,
          backupsOn: input.backupsOn,
          encrypted: input.encrypted,
          wifiOnly: input.wifiOnly,
          destinationUri: input.destinationUri,
          destinationLabel: input.destinationLabel,
          createdAt: now,
          updatedAt: now,
        );
        final id = await _backupConfigDao.insert(created, txn);
        savedModel = created.copyWith(id: id);
      } else {
        final updated = existing.copyWith(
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
        await _backupConfigDao.update(updated, txn);
        savedModel = updated;
      }
    });
    return (savedModel: savedModel, insertedPasskeyId: insertedPasskeyId);
  }

  Future<Result<BackupConfigDto, ServiceError<BackupDestinationErrorTypes>>>
  saveBackupConfig(BackupConfigInput input) async {
    try {
      final existing = await _selectConfigModel();
      final previousPasskey = await _readStoredPasskeySafe();

      final passkeyResult = _resolvePasskeyForSave(input, previousPasskey);
      if (passkeyResult.isErr()) {
        return err(passkeyResult.error);
      }
      final passkeyToPersist = passkeyResult.value;

      if (input.backupsOn) {
        final destination = _requireDestination(input.provider);
        final available = await destination.isAvailable(
          destinationUri: input.destinationUri,
        );
        if (!available) {
          return err(
            ServiceError(
              type: _destinationUnavailableType(input.provider),
              description: _destinationUnavailableMessage(input.provider),
            ),
          );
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
        await _schedulerService.syncSchedule(persisted.savedModel);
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
        try {
          await _requireDestination(existing.provider).disconnect();
        } catch (e, st) {
          _logger.warning(
            'Best-effort disconnect failed for ${existing.provider.value}',
            e,
            st,
          );
        }
      }

      return ok(await _buildConfigDto(persisted.savedModel));
    } on BackupDestinationException catch (e) {
      return err(_mapDestinationException(e));
    } catch (e, st) {
      _logger.severe('Failed to save backup configuration', e, st);
      return err(
        const ServiceError(
          type: BackupDestinationErrorTypes.operationFailure,
          description: 'Failed to save backup configuration',
        ),
      );
    }
  }

  Future<void> _rollbackConfigAndPasskey({
    required BackupConfig? existing,
    required BackupConfig savedModel,
    required int? insertedPasskeyId,
    required String? previousPasskey,
  }) async {
    try {
      if (insertedPasskeyId != null && insertedPasskeyId > 0) {
        await _backupPasskeysDao.deleteOne(insertedPasskeyId);
      }
      if (existing == null && savedModel.id != null) {
        await _backupConfigDao.deleteOne(savedModel.id!);
      } else if (existing != null) {
        await _backupConfigDao.update(existing);
      }
      if (previousPasskey != null && previousPasskey.isNotEmpty) {
        await _secureStorageService.writeScheduledBackupPasskey(
          previousPasskey,
        );
      } else {
        await _secureStorageService.deleteScheduledBackupPasskey();
      }
    } catch (e, st) {
      _logger.severe('Failed to roll back backup configuration', e, st);
    }
  }

  Future<Result<BackupConfigDto, ServiceError<OperationErrorTypes>>>
  updateScheduledBackupPasskey(String newPasskey) async {
    final validation = _validateNewPasskey(newPasskey, label: 'Backup passkey');
    if (validation.isErr()) {
      return err(validation.error);
    }
    try {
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
      await _backupPasskeysDao.insert(
        BackupPasskeys(passkey: hash, createdAt: now, updatedAt: now),
      );
      await _secureStorageService.writeScheduledBackupPasskey(newPasskey);
      return ok(await _buildConfigDto(existing));
    } catch (e, st) {
      _logger.severe('Failed to update scheduled backup passkey', e, st);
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
      final config = await _selectConfigModel();
      if (config == null || !config.backupsOn) {
        await _schedulerService.cancelSchedule();
      } else {
        await _schedulerService.syncSchedule(config);
      }
      return ok(null);
    } catch (e, st) {
      _logger.warning('Failed to reconcile backup schedule', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to reconcile backup schedule',
        ),
      );
    }
  }

  Future<Result<BackupRecordDto?, ServiceError<BackupDestinationErrorTypes>>>
  runBackupNow() async {
    final result = await _executeScheduledBackup(
      isBackground: false,
      forceImmediate: true,
      nativeLockAlreadyHeld: false,
    );
    if (result.isErr()) {
      return err(result.error);
    }
    return ok(result.value.record);
  }

  Future<
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>
  >
  runScheduledBackupIfDue({
    bool isBackground = false,
    bool nativeLockAlreadyHeld = false,
  }) {
    return _executeScheduledBackup(
      isBackground: isBackground,
      forceImmediate: false,
      nativeLockAlreadyHeld: nativeLockAlreadyHeld,
    );
  }

  Future<
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>
  >
  _executeScheduledBackup({
    required bool isBackground,
    required bool forceImmediate,
    required bool nativeLockAlreadyHeld,
  }) async {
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
      );
      if (eligibility.earlyResult != null) {
        return eligibility.earlyResult!;
      }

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

      final snapshotResult = await _captureExportSnapshot(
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
        await _fileStorageService.cleanupExportFiles(
          directory: staged.file.parent,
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
        await _rescheduleIosBackgroundBackupBestEffort();
      }
      if (acquiredLock) {
        await _schedulerService.releaseExecutionLock();
      }
    }
  }

  ({
    BackupConfig? config,
    int? now,
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>?
    earlyResult,
  })
  _earlyEligibilityOk(ScheduledBackupRunOutcome outcome) => (
    config: null,
    now: null,
    earlyResult: ok(ScheduledBackupRunResult(outcome: outcome)),
  );

  ({
    BackupConfig? config,
    int? now,
    Result<ScheduledBackupRunResult, ServiceError<BackupDestinationErrorTypes>>?
    earlyResult,
  })
  _earlyEligibilityErr(BackupDestinationErrorTypes type, String description) =>
      (
        config: null,
        now: null,
        earlyResult: err(ServiceError(type: type, description: description)),
      );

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
  }) async {
    final profileCount = await _profileDao.count();
    if (profileCount == 0) {
      return _earlyEligibilityOk(ScheduledBackupRunOutcome.disabled);
    }

    final config = await _selectConfigModel();
    if (config == null || !config.backupsOn) {
      return _earlyEligibilityOk(ScheduledBackupRunOutcome.disabled);
    }

    final now = _nowUnix();
    if (await _hasActiveInProgressRun(now)) {
      return _earlyEligibilityOk(ScheduledBackupRunOutcome.alreadyRunning);
    }

    if (!forceImmediate) {
      final lastCompleted = await _selectLatestCompletedBackupModel(
        provider: config.provider,
      );
      if (lastCompleted != null && lastCompleted.finishedAt != null) {
        final elapsed = now - lastCompleted.finishedAt!;
        if (elapsed >= 0 && elapsed < config.schedule.intervalSeconds) {
          return _earlyEligibilityOk(ScheduledBackupRunOutcome.notDue);
        }
      }
      if (!isBackground &&
          config.lastErrorAt != null &&
          now >= config.lastErrorAt! &&
          (now - config.lastErrorAt!) <
              foregroundErrorRetryCooldown.inSeconds) {
        return _earlyEligibilityOk(ScheduledBackupRunOutcome.cooldownActive);
      }
    }

    if (config.provider.isCloudProvider) {
      if (config.wifiOnly) {
        final onWifi = await _connectivityService.isOnWifi();
        if (!onWifi) {
          if (forceImmediate) {
            return _earlyEligibilityErr(
              BackupDestinationErrorTypes.wifiRequired,
              'Wi-Fi is required by your backup settings. Connect to Wi-Fi or turn off Wi-Fi only.',
            );
          }
          return _earlyEligibilityOk(ScheduledBackupRunOutcome.deferredWifi);
        }
      } else {
        final connected = await _connectivityService.isConnected();
        if (!connected) {
          if (forceImmediate) {
            return _earlyEligibilityErr(
              BackupDestinationErrorTypes.networkError,
              'No internet connection. Connect to a network and try again.',
            );
          }
          return _earlyEligibilityOk(ScheduledBackupRunOutcome.deferredOffline);
        }
      }
    }

    return (config: config, now: now, earlyResult: null);
  }

  Future<({File file, String fileName, int migrationVersion, int sizeBytes})>
  _stageScheduledBackup({
    required BackupExportSnapshot snapshot,
    required bool encrypted,
    required String? passkey,
  }) async {
    final encoded = encrypted
        ? await BackupBinaryCodec.encodeEncryptedExportInIsolate(
            snapshot,
            passkey!,
            cryptoParamsOverride: _backupCrypto.paramsOverride,
          )
        : await BackupBinaryCodec.encodeUnencryptedExportInIsolate(snapshot);

    final extension = encrypted
        ? BackupBinaryCodec.encryptedExtension
        : BackupBinaryCodec.unencryptedExtension;
    final filePrefix = _buildScheduledBackupPrefix(_nowProvider());
    final stagedFile = await _fileStorageService.saveExportBytes(
      encoded.bytes,
      extension: extension,
      prefix: filePrefix,
    );
    return (
      file: stagedFile,
      fileName: p.basename(stagedFile.path),
      migrationVersion: encoded.migrationVersion,
      sizeBytes: encoded.bytes.length,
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
      final runModel = Backup(
        provider: config.provider,
        status: BackupRunStatus.inProgress,
        startedAt: now,
        path: staged.fileName,
        encrypted: config.encrypted,
        schemaVersion: staged.migrationVersion,
        sizeBytes: staged.sizeBytes,
        backupConfigId: config.id,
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

      await _patchConfigAfterBackupSuccess(
        config: config,
        uploaded: uploaded,
        finishedAt: finishedAt,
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

  Future<void> _patchConfigAfterBackupSuccess({
    required BackupConfig config,
    required UploadedBackupFile uploaded,
    required int finishedAt,
  }) async {
    final latest = await _selectConfigModel();
    if (latest == null ||
        latest.id != config.id ||
        latest.provider != config.provider) {
      return;
    }
    await _backupConfigDao.update(
      latest.copyWith(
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
  }

  Future<void> _rescheduleIosBackgroundBackupBestEffort() async {
    try {
      final currentConfig = await _selectConfigModel();
      if (currentConfig != null && currentConfig.backupsOn) {
        await _schedulerService.syncSchedule(currentConfig);
      }
    } catch (e, st) {
      _logger.warning('Failed to reschedule next iOS background backup', e, st);
    }
  }

  Future<bool> _hasActiveInProgressRun(int now) async {
    final where = WhereBuilder()
      ..and(BackupColumns.status.equal, BackupRunStatus.inProgress.value);
    final active = await _backupDao.selectMany(
      where: where.where,
      whereArgs: where.args,
      orderBy: [BackupColumns.startedAt.orderDesc],
      limit: 1,
    );
    if (active.isEmpty) return false;
    final latest = active.first;
    if (now >= latest.startedAt &&
        (now - latest.startedAt) <= staleInProgressThreshold.inSeconds) {
      return true;
    }
    // Mark stale or clock-skewed in-progress row as failed so future backups are unblocked.
    await _backupDao.update(
      latest.copyWith(
        status: BackupRunStatus.failed,
        finishedAt: Nullable(now),
        errorMessage: const Nullable('Backup timed out before completion'),
        updatedAt: now,
      ),
    );
    return false;
  }

  Future<void> _recordConfigError({
    required BackupConfig config,
    required BackupErrorCode code,
    required String message,
    required int now,
  }) async {
    final latest = await _selectConfigModel();
    if (latest == null ||
        latest.id != config.id ||
        latest.provider != config.provider) {
      return;
    }
    await _backupConfigDao.update(
      latest.copyWith(
        lastError: Nullable(message),
        lastErrorCode: Nullable(code),
        lastErrorAt: Nullable(now),
        updatedAt: now,
      ),
    );
  }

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
      if (backups.length <= maxRetainedBackups) return;

      final sorted = List<RemoteBackupFileDto>.from(backups)
        ..sort((a, b) {
          final cmp = b.modifiedAt.compareTo(a.modifiedAt);
          if (cmp != 0) return cmp;
          return b.fileName.compareTo(a.fileName);
        });
      for (final stale in sorted.skip(maxRetainedBackups)) {
        if (newlyUploadedFileId != null && stale.id == newlyUploadedFileId) {
          continue;
        }
        try {
          await destination.deleteBackup(
            remoteFileId: stale.id,
            destinationUri: destinationUri,
          );
        } catch (e, st) {
          _logger.warning(
            'Failed to prune old backup ${stale.fileName}',
            e,
            st,
          );
        }
      }
    } catch (e, st) {
      _logger.warning('Failed to list backups for retention pruning', e, st);
    }
  }

  String _buildScheduledBackupPrefix(DateTime utcNow) {
    final y = utcNow.year.toString().padLeft(4, '0');
    final m = utcNow.month.toString().padLeft(2, '0');
    final d = utcNow.day.toString().padLeft(2, '0');
    final hh = utcNow.hour.toString().padLeft(2, '0');
    final mm = utcNow.minute.toString().padLeft(2, '0');
    final ss = utcNow.second.toString().padLeft(2, '0');
    return 'my_fitness_tale_backup_$y$m${d}_$hh$mm$ss';
  }

  Future<
    Result<List<RemoteBackupFileDto>, ServiceError<BackupDestinationErrorTypes>>
  >
  listCloudBackups(BackupProvider provider) async {
    try {
      final destination = _requireDestination(provider);
      final files = await destination.listBackups(interactiveAuth: true);
      files.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
      return ok(files);
    } on BackupDestinationException catch (e) {
      return err(_mapDestinationException(e));
    } catch (e, st) {
      _logger.severe(
        'Failed to list cloud backups for ${provider.value}',
        e,
        st,
      );
      return err(
        const ServiceError(
          type: BackupDestinationErrorTypes.operationFailure,
          description: 'Failed to list cloud backups',
        ),
      );
    }
  }

  Future<Result<StagedImportDto, ServiceError<BackupDestinationErrorTypes>>>
  downloadAndStageCloudBackup({
    required BackupProvider provider,
    required RemoteBackupFileDto file,
  }) async {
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
      final stagedPath = p.join(
        importsDir.path,
        'cloud_import_${DateTime.now().microsecondsSinceEpoch}_${p.basename(file.fileName)}',
      );
      final stagedFile = File(stagedPath);
      final destination = _requireDestination(provider);
      await destination.downloadBackup(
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
  ) {
    final type = switch (e.code) {
      BackupErrorCode.authRequired => BackupDestinationErrorTypes.authRequired,
      BackupErrorCode.folderAccessLost || BackupErrorCode.icloudUnavailable =>
        BackupDestinationErrorTypes.destinationUnavailable,
      BackupErrorCode.wifiRequired => BackupDestinationErrorTypes.wifiRequired,
      BackupErrorCode.passkeyMissing =>
        BackupDestinationErrorTypes.invalidInput,
      BackupErrorCode.networkError => BackupDestinationErrorTypes.networkError,
      BackupErrorCode.storageFull => BackupDestinationErrorTypes.storageFull,
      BackupErrorCode.unknown => BackupDestinationErrorTypes.operationFailure,
    };
    return ServiceError(type: type, description: e.message);
  }

  BackupDestinationErrorTypes _destinationUnavailableType(
    BackupProvider provider,
  ) => switch (provider) {
    BackupProvider.googleDrive => BackupDestinationErrorTypes.authRequired,
    BackupProvider.iCloud ||
    BackupProvider.localFile ||
    BackupProvider.oneDrive ||
    BackupProvider.myFitnessTale =>
      BackupDestinationErrorTypes.destinationUnavailable,
  };

  String _destinationUnavailableMessage(
    BackupProvider provider,
  ) => switch (provider) {
    BackupProvider.googleDrive =>
      'Google Drive authorization is required. Please connect your account.',
    BackupProvider.iCloud =>
      'iCloud Drive is unavailable. Sign in to iCloud in iOS Settings.',
    BackupProvider.localFile =>
      'Please choose a local folder for scheduled backups.',
    BackupProvider.oneDrive ||
    BackupProvider.myFitnessTale => 'Selected backup provider is unavailable.',
  };
}
