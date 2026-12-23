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

import 'package:sqflite/sqflite.dart';

import '../../models/sqlite/migration_model.dart';
import '../../utils/enums.dart';
import 'backup_json_codec.dart';

/// Reads and strictly validates a staged SQLite `.db` snapshot read-only
/// without modifying the live application database or round-tripping through
/// JSON.
abstract final class BackupDbSnapshotReader {
  static const int maxSnapshotFileBytes = 100 * 1024 * 1024; // 100 MiB
  static const int headerProbeBytes = 20;
  static const List<int> sqliteMagicHeader = <int>[
    0x53, 0x51, 0x4C, 0x69, 0x74, 0x65, 0x20, 0x66, // "SQLite f"
    0x6F, 0x72, 0x6D, 0x61, 0x74, 0x20, 0x33, 0x00, // "ormat 3\0"
  ];

  static bool hasSqliteMagic(List<int> bytes) {
    if (bytes.length < sqliteMagicHeader.length) return false;
    for (var i = 0; i < sqliteMagicHeader.length; i++) {
      if (bytes[i] != sqliteMagicHeader[i]) return false;
    }
    return true;
  }

  /// SQLite header bytes 18 (write version) and 19 (read version) equal `2`
  /// when the database file uses WAL journal mode.
  static bool isWalModeHeader(List<int> headerBytes) {
    if (headerBytes.length < headerProbeBytes) return false;
    return headerBytes[18] == 2 || headerBytes[19] == 2;
  }

  static Future<bool> _hasForeignKeyViolations(Database snapshotDb) async {
    try {
      // Guard against a crafted database defining a real table or view named
      // `pragma_foreign_key_check`, which SQLite resolves before the pragma TVF.
      final shadow = await snapshotDb.rawQuery(
        "SELECT 1 FROM sqlite_master WHERE type IN ('table', 'view') "
        "AND name = 'pragma_foreign_key_check' COLLATE NOCASE LIMIT 1",
      );
      if (shadow.isNotEmpty) {
        final rows = await snapshotDb.rawQuery('PRAGMA foreign_key_check');
        return rows.isNotEmpty;
      }
      final rows = await snapshotDb.rawQuery(
        'SELECT 1 FROM pragma_foreign_key_check LIMIT 1',
      );
      return rows.isNotEmpty;
    } on DatabaseException catch (e) {
      if (!e.toString().toLowerCase().contains('pragma_foreign_key_check')) {
        rethrow;
      }
      final rows = await snapshotDb.rawQuery('PRAGMA foreign_key_check');
      return rows.isNotEmpty;
    }
  }

  /// Validates the staged `.db` file read-only on `sqflite`'s native
  /// background executor (mobile `sqflite` relies on platform channels) and
  /// decodes/validates all 44 domain tables into a [BackupDecodedImport] via
  /// [BackupJsonCodec.decodeRawSnapshotInIsolate].
  ///
  /// Throws [BackupImportValidationException] if the file is missing, too large,
  /// corrupt, WAL-mode, fails integrity/FK/column checks, has an incompatible
  /// schema version, or contains malformed rows.
  static Future<BackupDecodedImport> readAndValidate({
    required String filePath,
    required int expectedMigrationVersion,
  }) async {
    Database? snapshotDb;
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        throw const BackupImportValidationException(
          'Selected database snapshot does not exist',
        );
      }

      final fileLength = await file.length();
      if (fileLength < 100) {
        throw const BackupImportValidationException(
          'Selected database snapshot is empty or truncated',
        );
      }
      if (fileLength > maxSnapshotFileBytes) {
        throw const BackupImportValidationException(
          'Database snapshot exceeds maximum supported size (100 MiB)',
        );
      }

      final raf = await file.open();
      final List<int> headerBytes;
      try {
        headerBytes = await raf.read(headerProbeBytes);
      } finally {
        await raf.close();
      }
      if (!hasSqliteMagic(headerBytes)) {
        throw const BackupImportValidationException(
          'Selected file is not a valid SQLite database',
        );
      }
      if (isWalModeHeader(headerBytes)) {
        throw const BackupImportValidationException(
          'Database snapshot uses WAL journal mode and may be incomplete. '
          'Export a snapshot from My Fitness Tale instead.',
        );
      }

      snapshotDb = await openDatabase(
        filePath,
        readOnly: true,
        singleInstance: false,
      );

      // 0. Reject views, triggers, and virtual tables before running pragmas.
      final schemaRows = await snapshotDb.rawQuery(
        'SELECT type, name, sql FROM sqlite_master',
      );
      final presentTables = <String>{};
      for (final row in schemaRows) {
        final type = row['type'];
        final name = row['name'];
        final sql = row['sql'];
        if (type == 'view' ||
            type == 'trigger' ||
            (sql is String && sql.toUpperCase().contains('VIRTUAL TABLE'))) {
          throw const BackupImportValidationException(
            'Database snapshot contains unsupported SQLite objects',
          );
        }
        if (type == 'table' && name is String) {
          presentTables.add(name);
        }
      }

      // 1. Structural integrity check (stop at first error).
      final integrityRows = await snapshotDb.rawQuery(
        'PRAGMA integrity_check(1)',
      );
      final integrityValue = integrityRows.isNotEmpty
          ? integrityRows.first.values.first?.toString()
          : null;
      if (integrityRows.length != 1 || integrityValue != 'ok') {
        throw const BackupImportValidationException(
          'Database snapshot failed SQLite integrity check',
        );
      }

      // 2. Foreign-key consistency check (fail fast at first violation).
      if (await _hasForeignKeyViolations(snapshotDb)) {
        throw const BackupImportValidationException(
          'Database snapshot contains foreign-key violations',
        );
      }

      // 3. Schema user_version compatibility check.
      final userVersion = await snapshotDb.getVersion();
      if (userVersion != expectedMigrationVersion) {
        throw BackupImportValidationException(
          'Database snapshot schema version ($userVersion) is incompatible '
          'with app version ($expectedMigrationVersion)',
        );
      }

      // 4. Verify all required tables and columns exist.
      if (!presentTables.contains(Migration.table)) {
        throw const BackupImportValidationException(
          'Database snapshot is missing migrations metadata',
        );
      }
      final expectedTables = BackupJsonCodec.importTableNames;
      final missingTables = expectedTables
          .where((table) => !presentTables.contains(table))
          .toList();
      if (missingTables.isNotEmpty) {
        throw BackupImportValidationException(
          'Database snapshot is missing required table(s): '
          '${missingTables.take(5).join(', ')}',
        );
      }

      final requiredColumnsByTable = BackupJsonCodec.requiredColumnsByTable;
      final infoBatch = snapshotDb.batch();
      final checkedTables = <String>[];
      for (final table in expectedTables) {
        final requiredCols = requiredColumnsByTable[table];
        if (requiredCols == null || requiredCols.isEmpty) continue;
        checkedTables.add(table);
        infoBatch.rawQuery('PRAGMA table_info("$table")');
      }
      final infoResults = await infoBatch.commit();
      for (var i = 0; i < checkedTables.length; i++) {
        final table = checkedTables[i];
        final requiredCols = requiredColumnsByTable[table]!;
        final rawInfo = infoResults[i];
        final infoRows = rawInfo is List ? rawInfo : const [];
        final presentCols = <String>{
          for (final row in infoRows)
            if (row is Map && row['name'] is String) row['name'] as String,
        };
        final missingCols = requiredCols
            .where((col) => !presentCols.contains(col))
            .toList();
        if (missingCols.isNotEmpty) {
          throw BackupImportValidationException(
            'Database snapshot table "$table" is missing required column(s): '
            '${missingCols.take(5).join(', ')}',
          );
        }
      }

      // 5. Verify latest applied migration row matches expected version.
      final latestMigrationRows = await snapshotDb.query(
        Migration.table,
        where:
            '${MigrationColumns.status.value} = ? AND '
            '${MigrationColumns.direction.value} = ?',
        whereArgs: [MigrationStatus.applied.value, MigrationDirection.up.value],
        orderBy:
            '${MigrationColumns.version.value} DESC, '
            '${MigrationColumns.id.value} DESC',
        limit: 1,
      );
      if (latestMigrationRows.isEmpty) {
        throw const BackupImportValidationException(
          'Database snapshot has no applied migration metadata',
        );
      }
      final Migration latestMigration;
      try {
        latestMigration = Migration.fromMap(latestMigrationRows.first);
      } catch (_) {
        throw const BackupImportValidationException(
          'Database snapshot has malformed migration metadata',
        );
      }
      if (latestMigration.version != expectedMigrationVersion) {
        throw BackupImportValidationException(
          'Database snapshot migration version (${latestMigration.version}) '
          'does not match app version ($expectedMigrationVersion)',
        );
      }

      // 6. Read all 44 domain tables in a single batch using explicit required
      // column lists so unexpected extra BLOB columns cannot amplify memory.
      final specs = BackupJsonCodec.exportTableSpecs;
      final readBatch = snapshotDb.batch();
      for (final spec in specs) {
        readBatch.query(
          spec.$1,
          columns: requiredColumnsByTable[spec.$1],
          orderBy: spec.$2,
        );
      }
      final readResults = await readBatch.commit();
      final rawTablesByName = <String, List<Map<String, Object?>>>{};
      for (var i = 0; i < specs.length; i++) {
        final rows = readResults[i];
        rawTablesByName[specs[i].$1] = rows is List
            ? rows.cast<Map<String, Object?>>()
            : const <Map<String, Object?>>[];
      }

      // Close DB before CPU-heavy worker isolate parsing.
      final dbToClose = snapshotDb;
      snapshotDb = null;
      try {
        await dbToClose.close();
      } catch (_) {}

      return await BackupJsonCodec.decodeRawSnapshotInIsolate(
        migrationVersion: latestMigration.version,
        expectedMigrationVersion: expectedMigrationVersion,
        tableRows: rawTablesByName,
      );
    } on BackupImportValidationException {
      rethrow;
    } on DatabaseException {
      throw const BackupImportValidationException(
        'Database snapshot could not be read',
      );
    } on FileSystemException {
      throw const BackupImportValidationException(
        'Database snapshot file could not be read',
      );
    } on FormatException catch (e) {
      throw BackupImportValidationException(
        'Invalid database snapshot: ${e.message}',
      );
    } on TypeError {
      throw const BackupImportValidationException(
        'Invalid database snapshot: unexpected value type',
      );
    } on ArgumentError {
      throw const BackupImportValidationException(
        'Invalid database snapshot: invalid value',
      );
    } finally {
      if (snapshotDb != null) {
        try {
          await snapshotDb.close();
        } catch (_) {}
      }
    }
  }
}
