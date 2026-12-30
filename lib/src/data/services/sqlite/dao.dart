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

import 'dart:math' as math;

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/result.dart';
import '../../models/sqlite/model.dart';
import '../../utils/isolate_mapper.dart';
import '../common.dart';
import './database_helper.dart';

final class Dao<T extends Model> {
  final DatabaseHelper _databaseHelper;
  final String _tableName;
  final FromMap<T> _fromMap;
  final Logger _logger;

  static const String _baseCountQuery = "SELECT COUNT(*) as count FROM";

  Dao({
    required this._databaseHelper,
    required String tableName,
    required this._fromMap,
  }) : _tableName = tableName,
       _logger = Logger("$tableName DAO");

  DatabaseHelper get databaseHelper => _databaseHelper;

  /// Queries rows matching the optional filters.
  ///
  /// When [isolateDecodeThreshold] is provided, this DAO's `fromMap` callback
  /// must be a top-level or static non-capturing function safe to send to
  /// `Isolate.run`.
  Future<List<T>> selectMany({
    String? where,
    List<Object?>? whereArgs,
    List<String>? orderBy,
    int? limit,
    int? offset,
    Transaction? trx,
    int? isolateDecodeThreshold,
  }) async {
    _logger.info(() => "selectMany: $where, $whereArgs, $orderBy");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final List<Map<String, Object?>> maps = await db.query(
      _tableName,
      where: where,
      whereArgs: whereArgs,
      orderBy: (orderBy != null && orderBy.isNotEmpty)
          ? orderBy.join(", ")
          : null,
      limit: limit,
      offset: offset,
    );

    _logger.info(() => "selectMany: ${maps.length}");
    if (isolateDecodeThreshold != null) {
      return decodeRowsInIsolate(
        maps,
        _fromMap,
        threshold: isolateDecodeThreshold,
      );
    }
    return maps.map((map) => _fromMap(map)).toList();
  }

  Future<T?> selectOne(int id, [Transaction? trx]) async {
    _logger.info(() => "selectOne: $id");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      where: 'id = ?',
      limit: 1,
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      _logger.info(() => "selectOne: ${maps.first}");
      return _fromMap(maps.first);
    }
    return null;
  }

  Future<int> count({
    String? where,
    List<Object?>? whereArgs,
    Transaction? trx,
  }) async {
    _logger.info(() => "count: $where, $whereArgs");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final String countQuery = where != null
        ? "$_baseCountQuery $_tableName WHERE $where"
        : "$_baseCountQuery $_tableName";
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      countQuery,
      whereArgs,
    );
    return Sqflite.firstIntValue(maps) ?? 0;
  }

  /// Executes an integer aggregate query such as a joined `COUNT(*)` against
  /// this DAO's configured database helper or active transaction.
  Future<int> rawCount(
    String query, [
    List<Object?>? arguments,
    Transaction? trx,
  ]) async {
    _logger.info(() => "rawCount: $query, $arguments");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final List<Map<String, dynamic>> maps = await db.rawQuery(query, arguments);
    return Sqflite.firstIntValue(maps) ?? 0;
  }

  Future<List<String>> selectStringColumn({
    required Columns column,
    String? where,
    List<Object?>? whereArgs,
    Transaction? trx,
  }) async {
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final rows = await db.query(
      _tableName,
      columns: [column.value],
      where: where,
      whereArgs: whereArgs,
    );
    return rows
        .map((row) => row[column.value])
        .whereType<String>()
        .toList(growable: false);
  }

  Future<List<Map<String, Object?>>> rawQuery(
    String query, {
    List<Object?>? arguments,
    Transaction? trx,
  }) async {
    _logger.info(() => "rawQuery: $query, $arguments");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    return await db.rawQuery(query, arguments);
  }

  Future<List<T>> rawSelect(
    String query, {
    List<Object?>? arguments,
    Transaction? trx,
  }) async {
    _logger.info(() => "rawSelect: $query, $arguments");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final List<Map<String, dynamic>> maps = await db.rawQuery(query, arguments);
    return maps.map((map) => _fromMap(map)).toList();
  }

  Future<int> insert(T model, [Transaction? trx]) async {
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final modelMap = model.toMap();
    _logger.info(() => "insert: $modelMap");
    return await db.insert(
      _tableName,
      modelMap,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  static const int maxSqlVariables = 900;
  static const int maxRowsPerChunk = 500;

  static String _quoteIdentifier(String identifier) {
    if (identifier.isEmpty || identifier.contains('\u0000')) {
      throw ArgumentError(
        'SQL identifier must be non-empty and contain no NUL',
      );
    }
    return '"${identifier.replaceAll('"', '""')}"';
  }

  static void _validateUniformRows(
    String tableName,
    List<String> columns,
    List<Map<String, Object?>> rows,
  ) {
    if (columns.isEmpty) {
      throw ArgumentError(
        'Multi-row insert into $tableName must define at least one column',
      );
    }
    for (final row in rows) {
      if (row.length != columns.length || !columns.every(row.containsKey)) {
        throw ArgumentError(
          'All rows in a multi-row insert into $tableName must have identical keys',
        );
      }
    }
  }

  static List<({String sql, List<Object?> args})> _buildMultiRowInsertChunks({
    required String tableName,
    required List<Map<String, Object?>> rows,
    required bool ignoreConflicts,
  }) {
    if (rows.isEmpty) return const [];
    final columns = rows.first.keys.toList(growable: false);
    _validateUniformRows(tableName, columns, rows);

    final quotedTable = _quoteIdentifier(tableName);
    final colList = columns.map(_quoteIdentifier).join(', ');
    final rowPlaceholder = '(${List.filled(columns.length, '?').join(', ')})';
    if (columns.length > maxSqlVariables) {
      throw ArgumentError(
        'Multi-row insert into $tableName has ${columns.length} columns, '
        'exceeding maxSqlVariables ($maxSqlVariables)',
      );
    }
    final maxRowsPerInsert = math.min(
      maxRowsPerChunk,
      math.max(1, maxSqlVariables ~/ columns.length),
    );
    final verb = ignoreConflicts ? 'INSERT OR IGNORE' : 'INSERT';

    final chunks = <({String sql, List<Object?> args})>[];
    for (int offset = 0; offset < rows.length; offset += maxRowsPerInsert) {
      final end = math.min(offset + maxRowsPerInsert, rows.length);
      final chunkCount = end - offset;
      final placeholders = List.filled(chunkCount, rowPlaceholder).join(', ');
      final args = <Object?>[
        for (int i = offset; i < end; i++)
          for (final col in columns) rows[i][col],
      ];
      chunks.add((
        sql: '$verb INTO $quotedTable ($colList) VALUES $placeholders',
        args: args,
      ));
    }
    return chunks;
  }

  static void enqueueMultiRowInsert(
    Batch batch, {
    required String tableName,
    required List<Map<String, Object?>> rows,
    bool ignoreConflicts = false,
  }) {
    final chunks = _buildMultiRowInsertChunks(
      tableName: tableName,
      rows: rows,
      ignoreConflicts: ignoreConflicts,
    );
    for (final chunk in chunks) {
      batch.rawInsert(chunk.sql, chunk.args);
    }
  }

  static Future<void> executeMultiRowInsert(
    DatabaseExecutor db, {
    required String tableName,
    required List<Map<String, Object?>> rows,
    bool ignoreConflicts = false,
  }) async {
    final chunks = _buildMultiRowInsertChunks(
      tableName: tableName,
      rows: rows,
      ignoreConflicts: ignoreConflicts,
    );
    if (chunks.length == 1) {
      await db.rawInsert(chunks.single.sql, chunks.single.args);
      return;
    }
    final Batch batch = db.batch();
    for (final chunk in chunks) {
      batch.rawInsert(chunk.sql, chunk.args);
    }
    await batch.commit(noResult: true);
  }

  Future<void> insertMany(List<T> models, [Transaction? trx]) async {
    if (models.isEmpty) return;
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    _logger.info(() => "insertMany: ${models.length}");

    final rows = [for (final model in models) model.toMap()];
    await executeMultiRowInsert(
      db,
      tableName: _tableName,
      rows: rows,
      ignoreConflicts: true,
    );
  }

  Future<List<int>?> _tryInsertManyReturningIds(
    DatabaseExecutor db,
    List<({String sql, List<Object?> args})> chunks,
  ) async {
    final ids = <int>[];
    try {
      for (final chunk in chunks) {
        final returned = await db.rawQuery(
          '${chunk.sql} RETURNING id',
          chunk.args,
        );
        for (final row in returned) {
          ids.add((row['id'] as num?)?.toInt() ?? 0);
        }
      }
      return ids;
    } on DatabaseException catch (e) {
      final lower = e.toString().toLowerCase();
      if (ids.isEmpty &&
          lower.contains('returning') &&
          lower.contains('syntax error')) {
        _databaseHelper.disableInsertReturning();
        return null;
      }
      rethrow;
    }
  }

  Future<List<int>> _insertManyReturningIdsBatch(
    DatabaseExecutor db,
    List<Map<String, Object?>> rows,
  ) async {
    final columns = rows.first.keys.toList(growable: false);
    _validateUniformRows(_tableName, columns, rows);
    final quotedTable = _quoteIdentifier(_tableName);
    final colList = columns.map(_quoteIdentifier).join(', ');
    final sql =
        'INSERT OR IGNORE INTO $quotedTable ($colList) '
        'VALUES (${List.filled(columns.length, '?').join(', ')})';

    final Batch batch = db.batch();
    for (final map in rows) {
      batch.rawInsert(sql, [for (final col in columns) map[col]]);
    }
    final results = await batch.commit(noResult: false);
    return results.map((r) => r is int ? r : 0).toList(growable: false);
  }

  Future<List<int>> insertManyReturningIds(
    List<T> models, [
    Transaction? trx,
  ]) async {
    if (models.isEmpty) return const [];
    _logger.info(() => "insertManyReturningIds: ${models.length}");

    final rows = [for (final model in models) model.toMap()];

    Future<List<int>> execute(DatabaseExecutor executor) async {
      // Check capability flags only after the DB is guaranteed open.
      // Multi-row VALUES ... RETURNING id relies on SQLite emitting rows in
      // VALUES order; callers map ids[i] positionally to models[i].
      final chunks = _databaseHelper.supportsInsertReturning
          ? _buildMultiRowInsertChunks(
              tableName: _tableName,
              rows: rows,
              ignoreConflicts: true,
            )
          : null;
      final ids =
          (chunks != null
              ? await _tryInsertManyReturningIds(executor, chunks)
              : null) ??
          await _insertManyReturningIdsBatch(executor, rows);
      if (ids.length != models.length || ids.any((id) => id <= 0)) {
        throw StateError(
          'Failed to insert all ${models.length} rows into $_tableName',
        );
      }
      return ids;
    }

    if (trx != null) {
      return execute(trx);
    }
    return startTransaction((innerTxn) => execute(innerTxn));
  }

  Future<bool> update(T model, [Transaction? trx]) async {
    if (model.id == null) {
      _logger.info(() => "update: model.id is null");
      return false;
    }

    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final modelMap = model.toMap();
    _logger.info(() => "update: $modelMap");
    final int rowsAffected = await db.update(
      _tableName,
      modelMap,
      where: 'id = ?',
      whereArgs: [model.id],
    );
    return rowsAffected > 0;
  }

  Future<bool> deleteOne(int id, [Transaction? trx]) async {
    _logger.info(() => "deleteOne: $id");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final int rowsAffected = await db.delete(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
    _logger.info(() => "deleteOne: $rowsAffected");
    return rowsAffected > 0;
  }

  Future<int> deleteMany({
    required String where,
    required List<Object?> whereArgs,
    Transaction? trx,
  }) async {
    _logger.info(() => "deleteMany: $where, $whereArgs");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final int rowsAffected = await db.delete(
      _tableName,
      where: where,
      whereArgs: whereArgs,
    );
    _logger.info(() => "deleteMany: $rowsAffected");
    return rowsAffected;
  }

  Future<T?> selectLatest([Transaction? trx]) async {
    _logger.info(() => "selectLatest");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      orderBy: 'id DESC',
      limit: 1,
    );
    if (maps.isNotEmpty) {
      _logger.info(() => "selectLatest: ${maps.first}");
      return _fromMap(maps.first);
    }
    return null;
  }

  Future<T?> selectFirst([Transaction? trx]) async {
    _logger.info(() => "selectFirst");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      orderBy: 'id ASC',
      limit: 1,
    );
    if (maps.isNotEmpty) {
      _logger.info(() => "selectFirst: ${maps.first}");
      return _fromMap(maps.first);
    }

    _logger.info(() => "selectFirst: null");
    return null;
  }

  static void enqueueDeleteManyInChunks(
    Batch batch, {
    required String tableName,
    required Columns column,
    required Iterable<Object> values,
    int chunkSize = maxSqlVariables,
  }) {
    if (chunkSize <= 0 || chunkSize > maxSqlVariables) {
      throw ArgumentError.value(
        chunkSize,
        'chunkSize',
        'Must be in 1..$maxSqlVariables',
      );
    }
    final list = values.toList(growable: false);
    if (list.isEmpty) return;
    final quotedColumn = _quoteIdentifier(column.value);
    for (int offset = 0; offset < list.length; offset += chunkSize) {
      final end = math.min(offset + chunkSize, list.length);
      final chunk = list.sublist(offset, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      batch.delete(
        tableName,
        where: '$quotedColumn IN ($placeholders)',
        whereArgs: chunk,
      );
    }
  }

  Future<void> executeRaw(
    String sql, [
    List<Object?>? arguments,
    Transaction? trx,
  ]) async {
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    await db.execute(sql, arguments);
  }

  Future<R> startTransaction<R>(
    Future<R> Function(Transaction txn) action, {
    bool? exclusive,
  }) async {
    final Stopwatch? stopwatch = _logger.isLoggable(Level.SEVERE)
        ? (Stopwatch()..start())
        : null;
    if (_logger.isLoggable(Level.INFO)) {
      _logger.info('startTransaction (exclusive=${exclusive ?? false})');
    }
    _databaseHelper.assertNotInActiveTransaction();
    final db = await _databaseHelper.db;
    // Keep the connection and callback in their owning isolate. Sqflite
    // dispatches database work to its background executor.
    try {
      final result = await db.transaction<R>(
        (txn) => _databaseHelper.runWithActiveTransactionZone(() async {
          final result = await action(txn);
          if (result is Result && result.isErr()) {
            throw _TransactionRollbackException(result);
          }
          return result;
        }),
        exclusive: exclusive,
      );
      if (stopwatch != null && _logger.isLoggable(Level.FINE)) {
        stopwatch.stop();
        _logger.fine(
          'startTransaction committed in ${stopwatch.elapsedMilliseconds}ms',
        );
      }
      return result;
    } on _TransactionRollbackException catch (e) {
      if (stopwatch != null && _logger.isLoggable(Level.WARNING)) {
        stopwatch.stop();
        _logger.warning(
          'startTransaction rolled back on Err in ${stopwatch.elapsedMilliseconds}ms',
        );
      }
      return e.result as R;
    } catch (e, st) {
      if (stopwatch != null && _logger.isLoggable(Level.SEVERE)) {
        stopwatch.stop();
        _logger.severe(
          'startTransaction failed after ${stopwatch.elapsedMilliseconds}ms',
          e,
          st,
        );
      }
      rethrow;
    }
  }
}

final class _TransactionRollbackException implements Exception {
  final Result<dynamic, dynamic> result;

  _TransactionRollbackException(this.result);
}
