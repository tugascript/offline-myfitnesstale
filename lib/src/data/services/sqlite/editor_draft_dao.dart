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
import 'database_helper.dart';

final class EditorDraftDao {
  static Database? _ensuredDb;

  final DatabaseHelper _databaseHelper;

  EditorDraftDao([DatabaseHelper? databaseHelper])
    : _databaseHelper = databaseHelper ?? DatabaseHelper();

  Future<Database> _open() async {
    final db = await _databaseHelper.db;
    if (!identical(_ensuredDb, db)) {
      // Also support existing pre-release version 1 databases.
      await db.execute(EditorDraft.tableCreate);
      _ensuredDb = db;
    }
    return db;
  }

  Future<String?> read(String scope) async {
    final db = await _open();
    final rows = await db.query(
      EditorDraft.table,
      columns: [EditorDraftColumns.payload.value],
      where: EditorDraftColumns.scope.equal,
      whereArgs: [scope],
      limit: 1,
    );
    return rows.isEmpty
        ? null
        : rows.single[EditorDraftColumns.payload.value] as String;
  }

  Future<List<({String scope, String payload})>> readUnpublished(
    List<String> prefixes,
  ) async {
    final uniquePrefixes = prefixes.toSet();
    if (uniquePrefixes.isEmpty) return const [];
    final db = await _open();
    final predicate =
        '(${EditorDraftColumns.scope.greaterThanOrEqual} AND ${EditorDraftColumns.scope.lessThan})';
    final where = List.filled(uniquePrefixes.length, predicate).join(' OR ');
    final args = [
      for (final prefix in uniquePrefixes) ...['$prefix:new:', '$prefix:new;'],
    ];
    final rows = await db.query(
      EditorDraft.table,
      columns: [
        EditorDraftColumns.scope.value,
        EditorDraftColumns.payload.value,
      ],
      where: where,
      whereArgs: args,
      orderBy: EditorDraftColumns.updatedAt.orderDesc,
    );
    return [
      for (final row in rows)
        (
          scope: row[EditorDraftColumns.scope.value] as String,
          payload: row[EditorDraftColumns.payload.value] as String,
        ),
    ];
  }

  Future<void> write(String scope, String? payload) async {
    final db = await _open();
    if (payload == null) {
      await db.delete(
        EditorDraft.table,
        where: EditorDraftColumns.scope.equal,
        whereArgs: [scope],
      );
      return;
    }
    final draft = EditorDraft.create(scope, payload);
    await db.rawInsert(
      'INSERT INTO ${EditorDraft.table} '
      '(${EditorDraftColumns.scope.value}, ${EditorDraftColumns.payload.value}, '
      '${EditorDraftColumns.createdAt.value}, ${EditorDraftColumns.updatedAt.value}) '
      'VALUES (?, ?, ?, ?) '
      'ON CONFLICT(${EditorDraftColumns.scope.value}) DO UPDATE SET '
      '${EditorDraftColumns.payload.value} = excluded.${EditorDraftColumns.payload.value}, '
      '${EditorDraftColumns.updatedAt.value} = excluded.${EditorDraftColumns.updatedAt.value}',
      [draft.scope, draft.payload, draft.createdAt, draft.updatedAt],
    );
  }
}
