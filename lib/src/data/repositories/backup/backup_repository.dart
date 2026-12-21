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
import '../../models/sqlite/backup_passkeys_model.dart';
import '../../models/sqlite/migration_model.dart';
import '../../services/backup/backup_crypto.dart';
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
import 'dtos/db_snapshot_export_dto.dart';
import 'dtos/json_export_dto.dart';
import 'dtos/json_import_dto.dart';
import 'dtos/staged_import_dto.dart';

typedef _SavedEncodedExport = ({
  File file,
  int migrationVersion,
  int totalRows,
  Map<String, int> tableCounts,
});

typedef _PresentedExportFile = ({String fileName, String? filePath});

final class BackupRepository implements Repository {
  static const String _sqliteMimeType = 'application/vnd.sqlite3';
  static const String _binaryBackupMimeType = 'application/octet-stream';

  final DatabaseHelper _databaseHelper;
  final LocalFileStorageService _fileStorageService;
  final BackupCrypto _backupCrypto;
  final Dao<BackupPasskeys> _backupPasskeysDao;
  final Dao<Migration> _migrationDao;
  final BackupSnapshotStore _snapshotStore;

  final Logger _logger = Logger('Backup Repository');

  BackupRepository({
    required this._databaseHelper,
    required this._fileStorageService,
    required this._backupCrypto,
    required this._backupPasskeysDao,
    required this._migrationDao,
    required this._snapshotStore,
  });

  factory BackupRepository.create({
    DatabaseHelper? databaseHelper,
    LocalFileStorageService? fileStorageService,
    BackupCrypto? backupCrypto,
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
      snapshotStore: BackupSnapshotStore(),
    );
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
}
