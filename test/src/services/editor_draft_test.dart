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
import 'package:myfitnesstale/src/data/utils/where_builder.dart';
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

      Future<Map<String, Object?>> rowForScope(String scope) async =>
          (await db.query(
            EditorDraft.table,
            where: EditorDraftColumns.scope.equal,
            whereArgs: [scope],
          )).single;

      await dao.write('basic:new:Push', '{"a":1}');
      final first = await rowForScope('basic:new:Push');

      await dao.write('basic:new:Push', '{"a":2}');
      final second = await rowForScope('basic:new:Push');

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

      // Seed an older row and verify write() preserves id and created_at while advancing updated_at.
      final olderId = await db.insert(EditorDraft.table, {
        EditorDraftColumns.scope.value: 'basic:new:Older',
        EditorDraftColumns.payload.value: '{"v":1}',
        EditorDraftColumns.createdAt.value: 100,
        EditorDraftColumns.updatedAt.value: 100,
      });
      await dao.write('basic:new:Older', '{"v":2}');
      final updatedOlder = await rowForScope('basic:new:Older');
      expect(updatedOlder[EditorDraftColumns.id.value], olderId);
      expect(updatedOlder[EditorDraftColumns.createdAt.value], 100);
      expect(updatedOlder[EditorDraftColumns.payload.value], '{"v":2}');
      expect(
        updatedOlder[EditorDraftColumns.updatedAt.value] as int,
        greaterThan(100),
      );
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

      final cubit = EditorDraftCubit(repository);
      addTearDown(cubit.close);
      final drafts = await cubit.unpublishedEntries(['basic']);
      expect(drafts, hasLength(1));
      expect(drafts.single.details['name'], 'Good');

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

    final cubit = EditorDraftCubit(repository);
    addTearDown(cubit.close);
    await cubit.deleteScope('workout:new:2');

    final afterDelete = await cubit.unpublishedEntries(const [
      'workout',
      'basic',
    ]);
    expect(afterDelete.map((e) => e.scope).toList(), ['basic:new:1']);
  });

  test('EditorDraftCubit recovers from repository write error and serializes queued writes before readScope', () async {
    final db = await testDatabase.db;
    await db.execute('''
        CREATE TRIGGER block_flaky_draft_insert
        BEFORE INSERT ON ${EditorDraft.table}
        WHEN NEW.${EditorDraftColumns.scope.value} = 'workout:flaky'
        BEGIN
          SELECT RAISE(ABORT, 'Simulated SQLite failure');
        END;
      ''');

    final cubit = EditorDraftCubit(repository);
    addTearDown(cubit.close);

    final firstWrite = cubit.writeScope('workout:flaky', '{"step":1}');
    expect(await firstWrite, isFalse);
    expect(cubit.state, 'Could not access local draft.');

    await db.execute('DROP TRIGGER IF EXISTS block_flaky_draft_insert');
    final secondWrite = cubit.writeScope('workout:flaky', '{"step":2}');
    final readAfter = await cubit.readScope('workout:flaky');
    expect(await secondWrite, isTrue);
    expect(readAfter, '{"step":2}');
    expect(cubit.state, isNull);
  });

  test(
    'EditorDraftCubit.close awaits in-flight queued writes before returning',
    () async {
      final cubit = EditorDraftCubit(repository);
      final writeFuture = cubit.writeScope('workout:close:1', '{"v":42}');
      await cubit.close();
      expect(await writeFuture, isTrue);

      final reader = EditorDraftCubit(repository);
      addTearDown(reader.close);
      expect(await reader.readScope('workout:close:1'), '{"v":42}');
    },
  );

  test('WhereBuilder grouped and multi-arg helpers and Columns.notInList', () {
    expect(EditorDraftColumns.id.notInList(3), 'id NOT IN (?, ?, ?)');

    final grouped = WhereBuilder()
      ..orArgs(EditorDraftColumns.id.notInList(2), [10, 20])
      ..or(EditorDraftColumns.updatedAt.greaterThan, 100);
    final outer = WhereBuilder()
      ..and(EditorDraftColumns.scope.equal, 'workout:1')
      ..andGroup(grouped);

    expect(
      outer.where,
      '(scope = ?) AND ((id NOT IN (?, ?)) OR (updated_at > ?))',
    );
    expect(outer.args, ['workout:1', 10, 20, 100]);

    final orGrouped = WhereBuilder()
      ..orGroup(
        WhereBuilder()
          ..and(EditorDraftColumns.scope.greaterThanOrEqual, 'a:new:')
          ..and(EditorDraftColumns.scope.lessThan, 'a:new;'),
      )
      ..orGroup(
        WhereBuilder()
          ..and(EditorDraftColumns.scope.greaterThanOrEqual, 'b:new:')
          ..and(EditorDraftColumns.scope.lessThan, 'b:new;'),
      );
    expect(
      orGrouped.where,
      '((scope >= ?) AND (scope < ?)) OR ((scope >= ?) AND (scope < ?))',
    );
    expect(orGrouped.args, ['a:new:', 'a:new;', 'b:new:', 'b:new;']);
  });

  test('EditorDraftCubit.revision notifies only for unpublished (:new:) scopes with matching kind', () async {
    final cubit = EditorDraftCubit(repository);
    addTearDown(cubit.close);

    final events = <({int seq, String? kind})>[];
    void listener() => events.add(cubit.revision.value);
    cubit.revision.addListener(listener);
    addTearDown(() => cubit.revision.removeListener(listener));

    expect(await cubit.writeScope('exercise:edit:1', '{"v":1}'), isTrue);
    expect(events, isEmpty);

    expect(await cubit.writeScope('food:new:abc', '{"v":1}'), isTrue);
    expect(events, [(seq: 1, kind: 'food')]);

    expect(await cubit.deleteScope('food:new:abc'), isTrue);
    expect(events, [(seq: 1, kind: 'food'), (seq: 2, kind: 'food')]);

    expect(await cubit.deleteScope('exercise:edit:1'), isTrue);
    expect(events, hasLength(2));
  });
}
