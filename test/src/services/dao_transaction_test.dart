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

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/utils/result.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/test_database.dart';

void main() {
  final database = TestDatabase();
  late Dao<Equipment> dao;

  setUp(() async {
    await database.initialize();
    dao = Dao<Equipment>(
      databaseHelper: DatabaseHelper(),
      tableName: Equipment.table,
      fromMap: Equipment.fromMap,
    );
  });
  tearDown(database.destroy);

  test('commits writes and preserves callback state on the caller', () async {
    final insertedIds = <int>[];
    final result = await dao.startTransaction((txn) async {
      final id = await dao.insert(Equipment.create(name: 'Barbell'), txn);
      insertedIds.add(id);
      expect(await dao.selectOne(id, txn), isNotNull);
      return ok<int, String>(id);
    }, exclusive: true);

    expect(result.isOk(), isTrue);
    expect(insertedIds, [result.value]);
    expect((await dao.selectOne(result.value))?.name, 'Barbell');
  });

  test(
    'rolls back writes on Err and allows a subsequent transaction',
    () async {
      final failure = err<int, String>('Rejected after writes');
      final result = await dao.startTransaction((txn) async {
        await dao.insert(Equipment.create(name: 'Barbell'), txn);
        await dao.insert(Equipment.create(name: 'Dumbbell'), txn);
        return failure;
      });

      expect(result, same(failure));
      expect(await dao.count(), 0);
      final id = await dao.startTransaction(
        (txn) => dao.insert(Equipment.create(name: 'Retry'), txn),
      );
      expect((await dao.selectOne(id))?.name, 'Retry');
    },
  );

  test('rolls back writes and propagates callback exceptions', () async {
    final failure = StateError('Transaction failed');
    await expectLater(
      dao.startTransaction<int>((txn) async {
        await dao.insert(Equipment.create(name: 'Barbell'), txn);
        throw failure;
      }),
      throwsA(same(failure)),
    );
    expect(await dao.count(), 0);
  });

  test('insertManyReturningIds throws StateError and rolls back transaction on ignored insert', () async {
    await expectLater(
      dao.startTransaction<List<int>>((txn) async {
        return await dao.insertManyReturningIds([
          Equipment.create(name: 'Barbell'),
          Equipment.create(name: 'Barbell'),
        ], txn);
      }),
      throwsA(isA<StateError>()),
    );
    expect(await dao.count(), 0);
  });

  test(
    'insertManyReturningIds returns exact IDs across multiple chunks',
    () async {
      final models = [
        for (int i = 0; i < 250; i++) Equipment.create(name: 'Eq $i'),
      ];
      final ids = await dao.startTransaction(
        (txn) => dao.insertManyReturningIds(models, txn),
      );
      expect(ids, hasLength(250));
      expect(ids.toSet(), hasLength(250));
      expect(ids.every((id) => id > 0), isTrue);
      expect(await dao.count(), 250);
      for (int i = 0; i < ids.length; i++) {
        expect((await dao.selectOne(ids[i]))?.name, 'Eq $i');
      }
    },
  );

  test(
    'insertManyReturningIds rolls back atomically when trx is null on conflict',
    () async {
      await expectLater(
        dao.insertManyReturningIds([
          Equipment.create(name: 'UniqueBeforeDup'),
          Equipment.create(name: 'UniqueBeforeDup'),
        ]),
        throwsA(isA<StateError>()),
      );
      expect(await dao.count(), 0);
    },
  );

  test(
    'insertManyReturningIds cold start opens DB and uses RETURNING',
    () async {
      final originalDatabasesPath = await databaseFactory.getDatabasesPath();
      final tempDir = await Directory.systemTemp.createTemp(
        'myfitnesstale_cold_start_db_',
      );
      addTearDown(() async {
        await DatabaseHelper().resetForTesting();
        await databaseFactory.setDatabasesPath(originalDatabasesPath);
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      await DatabaseHelper().resetForTesting();
      await databaseFactory.setDatabasesPath(tempDir.path);
      final ids = await dao.insertManyReturningIds([
        Equipment.create(name: 'Cold 0'),
        Equipment.create(name: 'Cold 1'),
      ]);
      expect(ids, hasLength(2));
      expect(DatabaseHelper().supportsInsertReturning, isTrue);
      expect((await dao.selectOne(ids[0]))?.name, 'Cold 0');
      expect((await dao.selectOne(ids[1]))?.name, 'Cold 1');
    },
  );

  test(
    'enqueueMultiRowInsert rejects heterogeneous row keys at runtime',
    () async {
      final db = await database.db;
      expect(
        () => Dao.enqueueMultiRowInsert(
          db.batch(),
          tableName: Equipment.table,
          rows: [
            {'name': 'A'},
            {'name': 'B', 'rarity': 'common'},
          ],
        ),
        throwsA(isA<ArgumentError>()),
      );
    },
  );

  test(
    'insertManyReturningIds fallback works when RETURNING is disabled',
    () async {
      DatabaseHelper().disableInsertReturningForTesting();
      final models = [
        for (int i = 0; i < 5; i++) Equipment.create(name: 'Fallback $i'),
      ];
      final ids = await dao.startTransaction(
        (txn) => dao.insertManyReturningIds(models, txn),
      );
      expect(ids, hasLength(5));
      expect(ids.toSet(), hasLength(5));
      expect((await dao.selectOne(ids.first))?.name, 'Fallback 0');
      expect((await dao.selectOne(ids.last))?.name, 'Fallback 4');

      await expectLater(
        dao.startTransaction<List<int>>((txn) async {
          return await dao.insertManyReturningIds([
            Equipment.create(name: 'DupFallback'),
            Equipment.create(name: 'DupFallback'),
          ], txn);
        }),
        throwsA(isA<StateError>()),
      );
      expect(await dao.count(), 5);
    },
  );

  test(
    'startTransaction logs commit, Err rollback, and exception failure',
    () async {
      final previousLevel = Logger.root.level;
      Logger.root.level = Level.ALL;
      final records = <LogRecord>[];
      final sub = Logger('${Equipment.table} DAO').onRecord.listen(records.add);
      addTearDown(() async {
        await sub.cancel();
        Logger.root.level = previousLevel;
      });

      await dao.startTransaction((txn) async {
        return dao.insert(Equipment.create(name: 'Logged Commit'), txn);
      }, exclusive: true);
      expect(
        records.any(
          (r) =>
              r.level == Level.INFO &&
              r.message == 'startTransaction (exclusive=true)',
        ),
        isTrue,
      );
      expect(
        records.any(
          (r) =>
              r.level == Level.FINE &&
              r.message.startsWith('startTransaction committed in '),
        ),
        isTrue,
      );

      records.clear();
      await dao.startTransaction((txn) async {
        return err<int, String>('nope');
      });
      expect(
        records.any(
          (r) =>
              r.level == Level.WARNING &&
              r.message.startsWith('startTransaction rolled back on Err in '),
        ),
        isTrue,
      );

      records.clear();
      await expectLater(
        dao.startTransaction<int>((txn) async {
          throw StateError('tx boom');
        }),
        throwsA(isA<StateError>()),
      );
      final severe = records.firstWhere(
        (r) =>
            r.level == Level.SEVERE &&
            r.message.startsWith('startTransaction failed after '),
      );
      expect(severe.error, isA<StateError>());
      expect(severe.stackTrace, isNotNull);
    },
  );
}
