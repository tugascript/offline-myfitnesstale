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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final dao = EditorDraftDao();
  final repository = EditorDraftRepository(dao);

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.delete(EditorDraft.table);
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  test(
    'table is created on fresh DB and upsert preserves id and created_at',
    () async {
      final db = await testDatabase.db;
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
        [EditorDraft.table],
      );
      expect(tables, hasLength(1));

      await dao.write('basic:new:Push', '{"a":1}');
      final first = (await db.query(
        EditorDraft.table,
        where: EditorDraftColumns.scope.equal,
        whereArgs: ['basic:new:Push'],
      )).single;

      await dao.write('basic:new:Push', '{"a":2}');
      final second = (await db.query(
        EditorDraft.table,
        where: EditorDraftColumns.scope.equal,
        whereArgs: ['basic:new:Push'],
      )).single;

      expect(second['id'], first['id']);
      expect(second['created_at'], first['created_at']);
      expect(second['payload'], '{"a":2}');

      final tableInfo = await db.rawQuery(
        'PRAGMA table_info(${EditorDraft.table})',
      );
      final columnNames = tableInfo.map((row) => row['name'] as String).toSet();
      expect(
        columnNames,
        equals({for (final col in EditorDraftColumns.values) col.value}),
      );

      final draft = EditorDraft.fromMap(second);
      expect(draft.toMap(), {
        EditorDraftColumns.id.value: first[EditorDraftColumns.id.value],
        EditorDraftColumns.scope.value: 'basic:new:Push',
        EditorDraftColumns.payload.value: '{"a":2}',
        EditorDraftColumns.createdAt.value:
            first[EditorDraftColumns.createdAt.value],
        EditorDraftColumns.updatedAt.value:
            second[EditorDraftColumns.updatedAt.value],
      });
    },
  );

  test(
    'unpublished returns matching new drafts and skips corrupt JSON',
    () async {
      await repository.write(
        'basic:new:Good',
        '{"base":"x","items":{"details":{"name":"Good"}}}',
      );
      await repository.write('basic:new:Bad', '{not-json');
      await repository.write(
        'basic:10',
        '{"base":"x","items":{"details":{"name":"Existing"}}}',
      );

      final cubit = EditorDraftCubit('unused', repository);
      addTearDown(cubit.close);
      final drafts = await cubit.unpublished(['basic']);
      expect(drafts, hasLength(1));
      expect(drafts.single['name'], 'Good');

      expect(await repository.write('basic:new:Good', null), isA<Object>());
      expect((await repository.read('basic:new:Good')).value, isNull);
    },
  );

  test('listUnpublishedDrafts orders by updated_at DESC across prefixes and deleteScope removes entry', () async {
    final db = await testDatabase.db;
    await db.insert(EditorDraft.table, {
      EditorDraftColumns.scope.value: 'basic:new:1',
      EditorDraftColumns.payload.value:
          '{"base":"a","items":{"details":{"name":"Older Basic"}}}',
      EditorDraftColumns.createdAt.value: 100,
      EditorDraftColumns.updatedAt.value: 100,
    });
    await db.insert(EditorDraft.table, {
      EditorDraftColumns.scope.value: 'workout:new:2',
      EditorDraftColumns.payload.value:
          '{"base":"b","items":{"details":{"name":"Newer Workout"}}}',
      EditorDraftColumns.createdAt.value: 200,
      EditorDraftColumns.updatedAt.value: 200,
    });

    final result = await repository.listUnpublishedDrafts(const [
      'workout',
      'basic',
    ]);
    expect(result.isOk(), isTrue);
    expect(result.value.map((e) => e.scope).toList(), [
      'workout:new:2',
      'basic:new:1',
    ]);
    expect(result.value.map((e) => e.details['name']).toList(), [
      'Newer Workout',
      'Older Basic',
    ]);

    final cubit = EditorDraftCubit('unused', repository);
    addTearDown(cubit.close);
    await cubit.deleteScope('workout:new:2');

    final afterDelete = await cubit.unpublishedEntries(const [
      'workout',
      'basic',
    ]);
    expect(afterDelete.map((e) => e.scope).toList(), ['basic:new:1']);
  });

  test('EditorDraftDao.write update preserves id and created_at', () async {
    const scope = 'workout:99';
    await dao.write(scope, '{"base":"1","items":{"rows":[]}}');
    final db = await testDatabase.db;
    final initialRows = await db.query(
      EditorDraft.table,
      where: EditorDraftColumns.scope.equal,
      whereArgs: [scope],
    );
    expect(initialRows, hasLength(1));
    final initialId = initialRows.single[EditorDraftColumns.id.value];
    final initialCreatedAt =
        initialRows.single[EditorDraftColumns.createdAt.value];

    await dao.write(scope, '{"base":"1","items":{"rows":[1]}}');
    final updatedRows = await db.query(
      EditorDraft.table,
      where: EditorDraftColumns.scope.equal,
      whereArgs: [scope],
    );
    expect(updatedRows, hasLength(1));
    expect(updatedRows.single[EditorDraftColumns.id.value], initialId);
    expect(
      updatedRows.single[EditorDraftColumns.createdAt.value],
      initialCreatedAt,
    );
    expect(
      updatedRows.single[EditorDraftColumns.payload.value],
      '{"base":"1","items":{"rows":[1]}}',
    );
  });
}
