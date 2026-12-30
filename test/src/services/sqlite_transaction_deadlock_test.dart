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

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:myfitnesstale/src/data/models/seeds/seed_asset_loader.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/picture_file_manager.dart';
import 'package:myfitnesstale/src/data/repositories/core/repository_helpers.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/inputs/onboarding_input.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/onboarding_repository.dart';
import 'package:myfitnesstale/src/data/repositories/seeds/seed_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/join_dao.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/result.dart';

import '../../support/test_database.dart';

final class _FailingSeedAssetLoader implements SeedAssetLoader {
  final bool fail;

  _FailingSeedAssetLoader({required this.fail});

  @override
  Future<int> getPackVersion(SeedPack pack) async {
    if (fail) throw StateError('Simulated asset loader failure');
    return 1;
  }

  @override
  void clearCache() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late TestDatabase testDb;
  late Dao<Equipment> equipmentDao;
  late Dao<Exercise> exerciseDao;
  late JoinDao<ExerciseEquipment, Equipment, Exercise> joinDao;
  late EditorDraftDao draftDao;

  setUp(() async {
    testDb = TestDatabase();
    await testDb.initialize();
    final helper = DatabaseHelper();
    equipmentDao = Dao<Equipment>(
      databaseHelper: helper,
      tableName: Equipment.table,
      fromMap: Equipment.fromMap,
    );
    exerciseDao = Dao<Exercise>(
      databaseHelper: helper,
      tableName: Exercise.table,
      fromMap: Exercise.fromMap,
    );
    joinDao = JoinDao<ExerciseEquipment, Equipment, Exercise>(
      databaseHelper: helper,
      tableName: ExerciseEquipment.table,
      primaryKeys: (
        ExerciseEquipmentColumns.exerciseId.value,
        ExerciseEquipmentColumns.equipmentId.value,
      ),
      fromMap: ExerciseEquipment.fromMap,
      joinTableName: Equipment.table,
      joinFromMap: Equipment.fromMap,
      reverseTableName: Exercise.table,
      reverseFromMap: Exercise.fromMap,
    );
    draftDao = EditorDraftDao(helper);
  });

  tearDown(() async {
    await testDb.destroy();
  });

  group('SQLite Active-Transaction Zone Guard', () {
    test('throws StateError immediately on Dao call without trx', () async {
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await equipmentDao.selectMany();
        }),
        throwsStateError,
      );
    });

    test('throws StateError immediately on JoinDao call without trx', () async {
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await joinDao.selectMany();
        }),
        throwsStateError,
      );
    });

    test('throws StateError on EditorDraftDao write/deleteReturningPayload without trx (upsert/returning on & off)', () async {
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await draftDao.write('s1', '{}');
        }),
        throwsStateError,
      );
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await draftDao.deleteReturningPayload('s1');
        }),
        throwsStateError,
      );

      DatabaseHelper().disableUpsertForTesting();
      DatabaseHelper().disableInsertReturningForTesting();

      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await draftDao.write('s2', '{}');
        }),
        throwsStateError,
      );
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await draftDao.deleteReturningPayload('s2');
        }),
        throwsStateError,
      );
    });

    test(
      'empty-list no-ops succeed inside a transaction without trx',
      () async {
        await equipmentDao.startTransaction((txn) async {
          await equipmentDao.insertMany(const []);
          final ids = await equipmentDao.insertManyReturningIds(const []);
          expect(ids, isEmpty);
          await joinDao.insertMany(const []);
          final drafts = await draftDao.readUnpublished(const []);
          expect(drafts, isEmpty);
        });
      },
    );

    test('nested startTransaction throws StateError immediately', () async {
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await exerciseDao.startTransaction((inner) async {});
        }),
        throwsStateError,
      );
    });

    test('DatabaseHelper.db, getMigrations, and exportSnapshotTo throw inside active tx', () async {
      final tempDir = await Directory.systemTemp.createTemp('mft_snap_guard_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final snapPath = p.join(tempDir.path, 'snap.db');

      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await DatabaseHelper().db;
        }),
        throwsStateError,
      );
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await DatabaseHelper().getMigrations();
        }),
        throwsStateError,
      );
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await DatabaseHelper().exportSnapshotTo(snapPath);
        }),
        throwsStateError,
      );
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await DatabaseHelper().exportSnapshotWithCheckpointFallbackForTesting(
            snapPath,
          );
        }),
        throwsStateError,
      );
    });

    test('runInTransactionOrSavepoint protects raw db.transaction callers and rolls back inner err', () async {
      final rawDb = await testDb.db;
      await expectLater(
        () => rawDb.transaction((txn) async {
          return runInTransactionOrSavepoint<void, OperationErrorTypes>(
            dao: equipmentDao,
            savepoint: 'sp_raw_guard',
            transaction: txn,
            action: (spTxn) async {
              await equipmentDao.selectMany();
              return ok(null);
            },
          );
        }),
        throwsStateError,
      );

      final result = await equipmentDao.startTransaction((txn) async {
        await equipmentDao.insert(
          Equipment.create(name: 'Outer Bar', rarity: EquipmentRarity.common),
          txn,
        );
        final inner =
            await runInTransactionOrSavepoint<void, OperationErrorTypes>(
              dao: equipmentDao,
              savepoint: 'sp_inner_err',
              transaction: txn,
              action: (spTxn) async {
                await equipmentDao.insert(
                  Equipment.create(
                    name: 'Inner Rolled Back',
                    rarity: EquipmentRarity.rare,
                  ),
                  spTxn,
                );
                return err(
                  const ServiceError(
                    type: OperationErrorTypes.operationFailure,
                    description: 'boom',
                  ),
                );
              },
            );
        expect(inner.isErr(), isTrue);
        return ok(null);
      });
      expect(result.isOk(), isTrue);
      final rows = await equipmentDao.selectMany();
      expect(rows.map((e) => e.name), ['Outer Bar']);
    });

    test(
      'post-transaction spawned Timer does not false-positive after commit',
      () async {
        late Future<List<Equipment>> timerFuture;
        await equipmentDao.startTransaction((txn) async {
          final completer = Completer<List<Equipment>>();
          Timer(const Duration(milliseconds: 20), () async {
            completer.complete(await equipmentDao.selectMany());
          });
          timerFuture = completer.future;
        });
        final rows = await timerFuture;
        expect(rows, isEmpty);
      },
    );

    test('resetForTesting throws inside active tx and clears tokens when _db is null', () async {
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await DatabaseHelper().resetForTesting();
        }),
        throwsStateError,
      );
      await DatabaseHelper().resetForTesting();
      await DatabaseHelper().resetForTesting();
    });

    test('PictureFileManager guards db==null inside tx, allows db:txn and foreign DB, and fails safe on transient root error', () async {
      final tempDir = await Directory.systemTemp.createTemp('mft_pic_guard_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final storage = LocalFileStorageService(
        directoryProvider: () async => tempDir,
      );
      final manager = PictureFileManager(storageService: storage);

      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await manager.countLocalPictureReferences('photo.jpg');
        }),
        throwsStateError,
      );
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await manager.deleteIfUnreferencedResult('photo.jpg');
        }),
        throwsStateError,
      );
      await expectLater(
        () => equipmentDao.startTransaction((txn) async {
          await manager.deleteIfUnreferenced('photo.jpg');
        }),
        throwsStateError,
      );

      await equipmentDao.startTransaction((txn) async {
        final count = await manager.countLocalPictureReferences(
          'photo.jpg',
          db: txn,
        );
        expect(count, 0);
      });

      final foreignDb = await openDatabase(
        p.join(tempDir.path, 'foreign.db'),
        version: 1,
        onCreate: (db, _) async {
          for (final table in [
            Equipment.table,
            Exercise.table,
            'exercise_records',
            'workouts',
            'workout_plans',
          ]) {
            await db.execute(
              'CREATE TABLE $table (id INTEGER PRIMARY KEY, picture TEXT)',
            );
          }
          await db.execute(
            'CREATE TABLE editor_drafts (id INTEGER PRIMARY KEY, payload TEXT)',
          );
        },
        singleInstance: false,
      );
      addTearDown(() async => foreignDb.close());
      await equipmentDao.startTransaction((txn) async {
        final count = await manager.countLocalPictureReferences(
          'photo.jpg',
          db: foreignDb,
        );
        expect(count, 0);
      });

      // Succeed -> fail -> succeed directory provider must NOT delete a referenced file.
      final picFile = File(p.join(tempDir.path, 'pictures', 'kept.jpg'));
      await picFile.parent.create(recursive: true);
      await picFile.writeAsBytes([1, 2, 3, 4]);
      await equipmentDao.insert(
        Equipment.create(
          name: 'Ref Eq',
          rarity: EquipmentRarity.common,
          picture: PictureData(
            storage: PictureStorage.files,
            uri: picFile.path,
          ),
        ),
      );
      var callCount = 0;
      final flakyStorage = LocalFileStorageService(
        directoryProvider: () async {
          callCount++;
          if (callCount == 2) {
            throw const FileSystemException('transient root error');
          }
          return tempDir;
        },
      );
      final flakyManager = PictureFileManager(storageService: flakyStorage);
      final delRes = await flakyManager.deleteIfUnreferencedResult(
        picFile.path,
      );
      // Succeed on first check, then root already pre-resolved so reference is found!
      expect(delRes.isOk(), isTrue);
      expect(delRes.value, isFalse);
      expect(await picFile.exists(), isTrue);

      // Direct failure on absolute URI target returns err (not ok(false)).
      final alwaysFailStorage = LocalFileStorageService(
        directoryProvider: () async =>
            throw const FileSystemException('no dir'),
      );
      final failManager = PictureFileManager(storageService: alwaysFailStorage);
      final failRes = await failManager.deleteIfUnreferencedResult(
        picFile.path,
      );
      expect(failRes.isErr(), isTrue);
      expect(failRes.error.type, OperationErrorTypes.operationFailure);
      expect(await picFile.exists(), isTrue);
    });

    test('OnboardingRepository completed retry succeeds with failing SeedAssetLoader', () async {
      final goodRepo = OnboardingRepository.create(
        seedRepository: SeedRepository.create(
          assetLoader: _FailingSeedAssetLoader(fail: false),
        ),
      );
      final initial = await goodRepo.onboard(
        OnboardingInput(
          name: 'Tester',
          height: 180,
          gender: Gender.male,
          birthday: DateTime(1995, 1, 1),
          units: Units.metric,
          theme: ThemeType.light,
          notificationsOn: false,
          seedPacks: const {},
        ),
      );
      expect(initial.isOk(), isTrue);

      final retryRepo = OnboardingRepository.create(
        seedRepository: SeedRepository.create(
          assetLoader: _FailingSeedAssetLoader(fail: true),
        ),
      );
      final retry = await retryRepo.onboard(
        OnboardingInput(
          name: 'Tester',
          height: 180,
          gender: Gender.male,
          birthday: DateTime(1995, 1, 1),
          units: Units.metric,
          theme: ThemeType.light,
          notificationsOn: false,
          seedPacks: const {},
        ),
      );
      expect(retry.isOk(), isTrue);
      expect(retry.value.seedPackStatuses, isEmpty);
    });

    test(
      'concurrent reads and write transactions complete without deadlock',
      () async {
        final futures = <Future<void>>[];
        for (var i = 0; i < 10; i++) {
          futures.add(
            equipmentDao.startTransaction((txn) async {
              await equipmentDao.insert(
                Equipment.create(
                  name: 'Concurrent Eq $i',
                  rarity: EquipmentRarity.common,
                ),
                txn,
              );
            }),
          );
          futures.add(equipmentDao.selectMany().then((_) {}));
        }
        await Future.wait(futures);
        final rows = await equipmentDao.selectMany();
        expect(rows.length, 10);
      },
    );
  });
}
