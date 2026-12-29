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

import 'package:sqflite/sqflite.dart';

import '../../models/sqlite/editor_draft_model.dart';
import '../../utils/dates.dart';
import '../../utils/where_builder.dart';
import 'dao.dart';
import 'database_helper.dart';

class EditorDraftDao {
  final DatabaseHelper _databaseHelper;
  final Dao<EditorDraft> _dao;

  EditorDraftDao([DatabaseHelper? databaseHelper])
    : this._(databaseHelper ?? DatabaseHelper());

  EditorDraftDao._(this._databaseHelper)
    : _dao = Dao<EditorDraft>(
        databaseHelper: _databaseHelper,
        tableName: EditorDraft.table,
        fromMap: EditorDraft.fromMap,
      );

  DatabaseHelper get databaseHelper => _databaseHelper;

  Future<String?> read(String scope, [Transaction? trx]) async {
    final where = WhereBuilder()..and(EditorDraftColumns.scope.equal, scope);
    final rows = await _dao.selectMany(
      where: where.where,
      whereArgs: where.args,
      limit: 1,
      trx: trx,
    );
    return rows.firstOrNull?.payload;
  }

  Future<List<({String scope, String payload})>> readUnpublished(
    List<String> prefixes, [
    Transaction? trx,
  ]) async {
    final uniquePrefixes = prefixes.toSet();
    if (uniquePrefixes.isEmpty) return const [];
    final where = WhereBuilder();
    for (final prefix in uniquePrefixes) {
      where.orGroup(
        WhereBuilder()
          ..and(EditorDraftColumns.scope.greaterThanOrEqual, '$prefix:new:')
          ..and(EditorDraftColumns.scope.lessThan, '$prefix:new;'),
      );
    }
    final rows = await _dao.selectMany(
      where: where.where,
      whereArgs: where.args,
      orderBy: [EditorDraftColumns.updatedAt.orderDesc],
      trx: trx,
    );
    return [for (final row in rows) (scope: row.scope, payload: row.payload)];
  }

  Future<void> delete(String scope, [Transaction? trx]) async {
    final where = WhereBuilder()..and(EditorDraftColumns.scope.equal, scope);
    await _dao.deleteMany(
      where: where.where!,
      whereArgs: where.args!,
      trx: trx,
    );
  }

  Future<String?> deleteReturningPayload(
    String scope, [
    Transaction? trx,
  ]) async {
    if (_databaseHelper.supportsInsertReturning) {
      final DatabaseExecutor executor = trx ?? await _databaseHelper.db;
      final rows = await executor.rawQuery(
        'DELETE FROM ${EditorDraft.table} '
        'WHERE ${EditorDraftColumns.scope.value} = ? '
        'RETURNING ${EditorDraftColumns.payload.value}',
        [scope],
      );
      return rows.firstOrNull?[EditorDraftColumns.payload.value] as String?;
    }
    if (trx != null) {
      final existing = await read(scope, trx);
      await delete(scope, trx);
      return existing;
    }
    return _dao.startTransaction((txn) async {
      final existing = await read(scope, txn);
      await delete(scope, txn);
      return existing;
    });
  }

  Future<void> _writeInExecutor(
    DatabaseExecutor executor,
    String scope,
    String payload,
  ) async {
    final where = WhereBuilder()..and(EditorDraftColumns.scope.equal, scope);
    final now = DateUtilities.getNowUtcUnix();
    final updated = await executor.update(
      EditorDraft.table,
      {
        EditorDraftColumns.payload.value: payload,
        EditorDraftColumns.updatedAt.value: now,
      },
      where: where.where,
      whereArgs: where.args,
    );
    if (updated == 0) {
      await executor.insert(
        EditorDraft.table,
        EditorDraft(
          scope: scope,
          payload: payload,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
    }
  }

  Future<void> write(String scope, String payload, [Transaction? trx]) async {
    final DatabaseExecutor executor = trx ?? await _databaseHelper.db;
    if (_databaseHelper.supportsUpsert) {
      final now = DateUtilities.getNowUtcUnix();
      await executor.rawInsert(
        'INSERT INTO ${EditorDraft.table} ('
        '${EditorDraftColumns.scope.value}, '
        '${EditorDraftColumns.payload.value}, '
        '${EditorDraftColumns.createdAt.value}, '
        '${EditorDraftColumns.updatedAt.value}'
        ') VALUES (?, ?, ?, ?) '
        'ON CONFLICT(${EditorDraftColumns.scope.value}) DO UPDATE SET '
        '${EditorDraftColumns.payload.value} = excluded.${EditorDraftColumns.payload.value}, '
        '${EditorDraftColumns.updatedAt.value} = excluded.${EditorDraftColumns.updatedAt.value}',
        [scope, payload, now, now],
      );
      return;
    }
    if (trx != null) {
      await _writeInExecutor(trx, scope, payload);
      return;
    }
    await _dao.startTransaction((txn) => _writeInExecutor(txn, scope, payload));
  }
}
