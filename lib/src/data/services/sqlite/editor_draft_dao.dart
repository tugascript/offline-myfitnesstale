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
  Future<Database> _open() async {
    final db = await DatabaseHelper().db;
    // Also support existing pre-release version 1 databases.
    await db.execute(EditorDraft.tableCreate);
    return db;
  }

  Future<String?> read(String scope) async {
    final rows = await (await _open()).query(
      EditorDraft.table,
      where: EditorDraftColumns.scope.equal,
      whereArgs: [scope],
    );
    return rows.isEmpty ? null : EditorDraft.fromMap(rows.single).payload;
  }

  Future<List<String>> unpublished(String prefix) async {
    final rows = await (await _open()).query(
      EditorDraft.table,
      columns: [EditorDraftColumns.scope.value],
      where: 'scope LIKE ?',
      whereArgs: ['$prefix:new:%'],
      orderBy: EditorDraftColumns.updatedAt.orderDesc,
    );
    return rows.map((row) => row['scope'] as String).toList();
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
    await db.insert(
      EditorDraft.table,
      draft.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
