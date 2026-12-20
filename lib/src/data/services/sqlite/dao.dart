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

  Future<List<T>> selectPaginated({
    required int limit,
    required int offset,
    String? where,
    List<Object?>? whereArgs,
    List<String>? orderBy,
  }) async {
    _logger.info(
      () => "selectPaginated: $limit, $offset, $where, $whereArgs, $orderBy",
    );
    final db = await _databaseHelper.db;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      limit: limit,
      offset: offset,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy?.join(", "),
    );

    _logger.info(() => "selectPaginated: ${maps.length}");
    return maps.map((map) => _fromMap(map)).toList();
  }

  Future<List<T>> selectMany({
    String? where,
    List<Object?>? whereArgs,
    List<String>? orderBy,
    int? limit,
    int? offset,
    Transaction? trx,
  }) async {
    _logger.info(() => "selectAll: $where, $whereArgs, $orderBy");
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy?.join(", "),
      limit: limit,
      offset: offset,
    );

    _logger.info(() => "selectMany: ${maps.length}");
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
    required String column,
    String? where,
    List<Object?>? whereArgs,
    Transaction? trx,
  }) async {
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final rows = await db.query(
      _tableName,
      columns: [column],
      where: where,
      whereArgs: whereArgs,
    );
    return rows.map((row) => row[column] as String).toList(growable: false);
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

  static List<({String sql, List<Object?> args})> _buildMultiRowInsertChunks({
    required String tableName,
    required List<Map<String, Object?>> rows,
    required bool ignoreConflicts,
  }) {
    if (rows.isEmpty) return const [];
    final columns = rows.first.keys.toList(growable: false);
    if (columns.isEmpty) return const [];
    assert(
      rows.every(
        (row) => row.length == columns.length && columns.every(row.containsKey),
      ),
      'All rows in a multi-row insert into $tableName must have identical keys',
    );
    final colList = columns.join(', ');
    final rowPlaceholder = '(${List.filled(columns.length, '?').join(', ')})';
    final maxRowsPerInsert = math.min(
      500,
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
        sql: '$verb INTO $tableName ($colList) VALUES $placeholders',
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

  Future<void> insertMany(List<T> models, [Transaction? trx]) async {
    if (models.isEmpty) return;
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    _logger.info(() => "insertMany: ${models.length}");

    final rows = [for (final model in models) model.toMap()];
    final chunks = _buildMultiRowInsertChunks(
      tableName: _tableName,
      rows: rows,
      ignoreConflicts: true,
    );
    if (chunks.isEmpty) return;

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

  Future<List<int>> insertManyReturningIds(
    List<T> models, [
    Transaction? trx,
  ]) async {
    if (models.isEmpty) return const [];
    final DatabaseExecutor db = trx ?? await _databaseHelper.db;
    final Batch batch = db.batch();
    _logger.info(() => "insertManyReturningIds: ${models.length}");

    final firstMap = models.first.toMap();
    final columns = firstMap.keys.toList(growable: false);
    final sql =
        'INSERT OR IGNORE INTO $_tableName (${columns.join(', ')}) '
        'VALUES (${List.filled(columns.length, '?').join(', ')})';

    for (int i = 0; i < models.length; i++) {
      final map = i == 0 ? firstMap : models[i].toMap();
      assert(
        map.length == columns.length && columns.every(map.containsKey),
        'insertManyReturningIds requires uniform keys across all $_tableName models',
      );
      batch.rawInsert(sql, [for (final col in columns) map[col]]);
    }

    final results = await batch.commit(noResult: false);
    final ids = results.map((r) => r is int ? r : 0).toList(growable: false);
    if (ids.length != models.length || ids.any((id) => id <= 0)) {
      throw StateError(
        'Failed to insert all ${models.length} rows into $_tableName',
      );
    }
    return ids;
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
    final list = values.toList(growable: false);
    if (list.isEmpty) return;
    for (int offset = 0; offset < list.length; offset += chunkSize) {
      final end = math.min(offset + chunkSize, list.length);
      final chunk = list.sublist(offset, end);
      final placeholders = List.filled(chunk.length, '?').join(', ');
      batch.delete(
        tableName,
        where: '${column.value} IN ($placeholders)',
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
    _logger.info(() => "startTransaction");
    final db = await _databaseHelper.db;
    // Keep the connection and callback in their owning isolate. Sqflite
    // dispatches database work to its background executor.
    try {
      return await db.transaction<R>((txn) async {
        final result = await action(txn);
        if (result is Result && result.isErr()) {
          throw _TransactionRollbackException(result);
        }
        return result;
      }, exclusive: exclusive);
    } on _TransactionRollbackException catch (e) {
      return e.result as R;
    }
  }
}

final class _TransactionRollbackException implements Exception {
  final Result<dynamic, dynamic> result;

  _TransactionRollbackException(this.result);
}
