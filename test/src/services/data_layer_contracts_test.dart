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
import 'package:logging/logging.dart';
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/paginated_dto.dart';
import 'package:myfitnesstale/src/data/repositories/core/editor_draft_repository.dart';
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/repositories/core/repository_helpers.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/quick_food_log_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_item_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/weight_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/common.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/join_dao.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/max_strength_calculator.dart';
import 'package:myfitnesstale/src/data/utils/where_builder.dart';
import 'package:myfitnesstale/src/ui/weight/view_models/weight_record_cubit.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/utils/result.dart';

import '../../support/test_database.dart';

void main() {
  final testDb = TestDatabase();
  final helper = DatabaseHelper();

  setUpAll(testDb.initialize);
  tearDown(() async {
    final db = await testDb.db;
    await db.transaction((txn) async {
      await txn.delete(EditorDraft.table);
      await txn.delete(MealLogItem.table);
      await txn.delete(MealLog.table);
      await txn.delete(DailyNutritionLog.table);
      await txn.delete(WeightRecord.table);
    });
    await testDb.clearOnboardingTables();
  });
  tearDownAll(testDb.destroy);

  group('Result sealed contract', () {
    test(
      'supports exhaustive switch and throws StateError on wrong accessor',
      () {
        final Result<int, String> success = ok(42);
        final Result<int, String> failure = err('boom');

        final successLabel = switch (success) {
          Ok(:final value) => 'ok:$value',
          Err(:final error) => 'err:$error',
        };
        final failureLabel = switch (failure) {
          Ok(:final value) => 'ok:$value',
          Err(:final error) => 'err:$error',
        };

        expect(successLabel, 'ok:42');
        expect(failureLabel, 'err:boom');
        expect(() => success.error, throwsA(isA<StateError>()));
        expect(() => failure.value, throwsA(isA<StateError>()));
      },
    );
  });

  group('PageRequest and PaginatedDto<T>', () {
    test('defaults, copyWith, and value equality work', () {
      const defaults = PageRequest();
      expect(defaults.limit, kDefaultLimit);
      expect(defaults.offset, kDefaultOffset);
      expect(defaults.copyWith(offset: 20), const PageRequest(offset: 20));
      expect(defaults, const PageRequest());
      expect(() => PageRequest(limit: 0), throwsA(isA<AssertionError>()));
      expect(() => PageRequest(offset: -1), throwsA(isA<AssertionError>()));
    });

    test(
      'validatePageRequest guards invalid repository pagination inputs',
      () async {
        final exerciseRepo = ExerciseRepository.create(helper);
        final workoutRepo = WorkoutRepository.create(helper);
        expect(
          (await exerciseRepo.getExercises(limit: 0)).error.type,
          OperationErrorTypes.invalidInput,
        );
        expect(
          (await workoutRepo.getWorkouts(offset: -1)).error.type,
          OperationErrorTypes.invalidInput,
        );
      },
    );

    test('PaginatedDto.mapData maps models without exposing model type', () {
      final PaginatedDto<String> mapped = PaginatedDto.mapData<String, int>(
        data: const [1, 2, 3],
        mapper: (v) => 'item-$v',
        total: 10,
        limit: 3,
        offset: 0,
      );
      expect(mapped.data, const ['item-1', 'item-2', 'item-3']);
      expect(mapped.total, 10);
      expect(mapped.limit, 3);
      expect(mapped.offset, 0);
    });
  });

  group('WhereBuilder', () {
    test('binds explicit null args, omits unset args, and returns unmodifiable list', () {
      final wb = WhereBuilder()
        ..and('a IS NOT NULL')
        ..and('b = ?', null)
        ..or('c = ?', 7);

      expect(wb.where, '(a IS NOT NULL) AND (b = ?) OR (c = ?)');
      expect(wb.args, const [null, 7]);
      expect(() => wb.args!.add(9), throwsUnsupportedError);

      final grouped = WhereBuilder()
        ..andGroup(WhereBuilder()..and('x = ?', null))
        ..orGroup(WhereBuilder()..and('y = ?', null));
      expect(grouped.where, '((x = ?)) OR ((y = ?))');
      expect(grouped.args, const [null, null]);
    });
  });

  group('Dao, JoinDao, fetchPaginatedWithTotal, and EditorDraftDao', () {
    final equipmentDao = Dao<Equipment>(
      databaseHelper: helper,
      tableName: Equipment.table,
      fromMap: Equipment.fromMap,
    );

    test('Dao.selectMany handles empty orderBy and startTransaction rolls back on Err', () async {
      final rollbackResult = await equipmentDao
          .startTransaction<Result<int, ServiceError<SingleErrorTypes>>>((
            txn,
          ) async {
            final id = await equipmentDao.insert(
              Equipment.create(
                name: 'Rollback Bar',
                rarity: EquipmentRarity.common,
              ),
              txn,
            );
            expect(id, greaterThan(0));
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description: 'force rollback',
              ),
            );
          });
      expect(rollbackResult.isErr(), isTrue);
      expect(await equipmentDao.selectMany(orderBy: const []), isEmpty);

      final commitResult = await equipmentDao
          .startTransaction<Result<int, ServiceError<SingleErrorTypes>>>((
            txn,
          ) async {
            final id = await equipmentDao.insert(
              Equipment.create(
                name: 'Committed Bar',
                rarity: EquipmentRarity.common,
              ),
              txn,
            );
            return ok(id);
          });
      expect(commitResult.isOk(), isTrue);
      final rows = await equipmentDao.selectMany(orderBy: const []);
      expect(rows.map((e) => e.name), const ['Committed Bar']);
    });

    test('runResultTransaction commits Ok, rolls back Err, and maps thrown exceptions', () async {
      final logger = Logger('DataLayerContractsTest');
      final errResult = await runResultTransaction<int, SingleErrorTypes>(
        dao: equipmentDao,
        logger: logger,
        failureType: SingleErrorTypes.operationFailure,
        failureDescription: 'tx failed',
        action: (txn) async {
          await equipmentDao.insert(
            Equipment.create(name: 'Err Bar', rarity: EquipmentRarity.common),
            txn,
          );
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'nope',
            ),
          );
        },
      );
      expect(errResult.isErr(), isTrue);
      expect(errResult.error.type, SingleErrorTypes.invalidInput);
      expect(await equipmentDao.selectMany(), isEmpty);

      final thrownResult = await runResultTransaction<int, SingleErrorTypes>(
        dao: equipmentDao,
        logger: logger,
        failureType: SingleErrorTypes.operationFailure,
        failureDescription: 'tx failed',
        action: (txn) async {
          await equipmentDao.insert(
            Equipment.create(name: 'Throw Bar', rarity: EquipmentRarity.common),
            txn,
          );
          throw StateError('boom');
        },
      );
      expect(thrownResult.isErr(), isTrue);
      expect(thrownResult.error.type, SingleErrorTypes.operationFailure);
      expect(thrownResult.error.description, 'tx failed');
      expect(await equipmentDao.selectMany(), isEmpty);

      final okResult = await runResultTransaction<int, SingleErrorTypes>(
        dao: equipmentDao,
        logger: logger,
        failureType: SingleErrorTypes.operationFailure,
        failureDescription: 'tx failed',
        action: (txn) async => ok(
          await equipmentDao.insert(
            Equipment.create(name: 'Ok Bar', rarity: EquipmentRarity.common),
            txn,
          ),
        ),
      );
      expect(okResult.isOk(), isTrue);
      expect((await equipmentDao.selectMany()).map((e) => e.name), const [
        'Ok Bar',
      ]);
    });

    test('runInTransactionOrSavepoint commits Ok, rolls back Err/throw, and validates name', () async {
      await expectLater(
        () => runInTransactionOrSavepoint<void, OperationErrorTypes>(
          dao: equipmentDao,
          savepoint: 'bad-name; DROP',
          action: (_) async => ok(null),
        ),
        throwsArgumentError,
      );

      final txResult = await equipmentDao
          .startTransaction<Result<void, ServiceError<OperationErrorTypes>>>((
            txn,
          ) async {
            await equipmentDao.insert(
              Equipment.create(name: 'Outer', rarity: EquipmentRarity.common),
              txn,
            );

            final spErr =
                await runInTransactionOrSavepoint<void, OperationErrorTypes>(
                  dao: equipmentDao,
                  savepoint: 'sp_err',
                  transaction: txn,
                  action: (innerTxn) async {
                    await equipmentDao.insert(
                      Equipment.create(
                        name: 'RolledBackErr',
                        rarity: EquipmentRarity.common,
                      ),
                      innerTxn,
                    );
                    return err(
                      const ServiceError(
                        type: OperationErrorTypes.invalidInput,
                        description: 'rollback inner',
                      ),
                    );
                  },
                );
            expect(spErr.isErr(), isTrue);

            await expectLater(
              () => runInTransactionOrSavepoint<void, OperationErrorTypes>(
                dao: equipmentDao,
                savepoint: 'sp_throw',
                transaction: txn,
                action: (innerTxn) async {
                  await equipmentDao.insert(
                    Equipment.create(
                      name: 'RolledBackThrow',
                      rarity: EquipmentRarity.common,
                    ),
                    innerTxn,
                  );
                  throw StateError('inner boom');
                },
              ),
              throwsStateError,
            );

            final spOk =
                await runInTransactionOrSavepoint<void, OperationErrorTypes>(
                  dao: equipmentDao,
                  savepoint: 'sp_ok',
                  transaction: txn,
                  action: (innerTxn) async {
                    await equipmentDao.insert(
                      Equipment.create(
                        name: 'InnerOk',
                        rarity: EquipmentRarity.common,
                      ),
                      innerTxn,
                    );
                    return ok(null);
                  },
                );
            expect(spOk.isOk(), isTrue);
            return ok(null);
          });
      expect(txResult.isOk(), isTrue);
      final names = (await equipmentDao.selectMany(
        orderBy: [EquipmentColumns.name.orderAsc],
      )).map((e) => e.name);
      expect(names, const ['InnerOk', 'Outer']);
    });

    test('Dao.enqueueDeleteManyInChunks rejects invalid chunk sizes and deletes across chunks', () async {
      final db = await helper.db;
      final batch = db.batch();
      expect(
        () => Dao.enqueueDeleteManyInChunks(
          batch,
          tableName: Equipment.table,
          column: EquipmentColumns.id,
          values: const [1],
          chunkSize: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => Dao.enqueueDeleteManyInChunks(
          batch,
          tableName: Equipment.table,
          column: EquipmentColumns.id,
          values: const [1],
          chunkSize: Dao.maxSqlVariables + 1,
        ),
        throwsArgumentError,
      );

      final ids = <int>[];
      for (var i = 1; i <= 3; i++) {
        ids.add(
          await equipmentDao.insert(
            Equipment.create(name: 'Chunk $i', rarity: EquipmentRarity.common),
          ),
        );
      }
      final deleteBatch = db.batch();
      Dao.enqueueDeleteManyInChunks(
        deleteBatch,
        tableName: Equipment.table,
        column: EquipmentColumns.id,
        values: ids,
        chunkSize: 2,
      );
      await deleteBatch.commit(noResult: true);
      expect(await equipmentDao.selectMany(), isEmpty);
    });

    test('fetchPaginatedWithTotal supports pagination: null, paging, final-page short-circuit, and trx visibility', () async {
      final result = await equipmentDao
          .startTransaction<Result<void, ServiceError<OperationErrorTypes>>>((
            txn,
          ) async {
            for (var i = 1; i <= 3; i++) {
              await equipmentDao.insert(
                Equipment.create(
                  name: 'Item $i',
                  rarity: EquipmentRarity.common,
                ),
                txn,
              );
            }

            final allRows = await fetchPaginatedWithTotal(
              failureType: OperationErrorTypes.operationFailure,
              dao: equipmentDao,
              pagination: null,
              orderBy: [EquipmentColumns.name.orderAsc],
              trx: txn,
            );
            expect(allRows.isOk(), isTrue);
            expect(allRows.value.$1, hasLength(3));
            expect(allRows.value.$2, 3);

            final firstPage = await fetchPaginatedWithTotal(
              failureType: OperationErrorTypes.operationFailure,
              dao: equipmentDao,
              pagination: const PageRequest(limit: 2, offset: 0),
              orderBy: [EquipmentColumns.name.orderAsc],
              trx: txn,
            );
            expect(firstPage.isOk(), isTrue);
            expect(firstPage.value.$1.map((e) => e.name), const [
              'Item 1',
              'Item 2',
            ]);
            expect(firstPage.value.$2, 3);

            // Offset > 0 partial final page: total is exact (offset + rows.length).
            final finalPage = await fetchPaginatedWithTotal(
              failureType: OperationErrorTypes.operationFailure,
              dao: equipmentDao,
              pagination: const PageRequest(limit: 2, offset: 2),
              orderBy: [EquipmentColumns.name.orderAsc],
              trx: txn,
            );
            expect(finalPage.isOk(), isTrue);
            expect(finalPage.value.$1.map((e) => e.name), const ['Item 3']);
            expect(finalPage.value.$2, 3);

            // Offset > 0 past-end empty page: falls back to COUNT(*).
            final emptyPage = await fetchPaginatedWithTotal(
              failureType: OperationErrorTypes.operationFailure,
              dao: equipmentDao,
              pagination: const PageRequest(limit: 2, offset: 10),
              orderBy: [EquipmentColumns.name.orderAsc],
              trx: txn,
            );
            expect(emptyPage.isOk(), isTrue);
            expect(emptyPage.value.$1, isEmpty);
            expect(emptyPage.value.$2, 3);

            // First page shorter than limit.
            final shortFirstPage = await fetchPaginatedWithTotal(
              failureType: OperationErrorTypes.operationFailure,
              dao: equipmentDao,
              pagination: const PageRequest(limit: 10, offset: 0),
              orderBy: [EquipmentColumns.name.orderAsc],
              trx: txn,
            );
            expect(shortFirstPage.isOk(), isTrue);
            expect(shortFirstPage.value.$1, hasLength(3));
            expect(shortFirstPage.value.$2, 3);

            return ok(null);
          });
      expect(result.isOk(), isTrue);
    });

    test('JoinDao reads participate in trx and guard empty orderBy', () async {
      final exerciseDao = Dao<Exercise>(
        databaseHelper: helper,
        tableName: Exercise.table,
        fromMap: Exercise.fromMap,
      );
      final joinDao = JoinDao<ExerciseEquipment, Equipment, Exercise>(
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

      final txResult = await exerciseDao
          .startTransaction<Result<void, ServiceError<OperationErrorTypes>>>((
            txn,
          ) async {
            final exId = await exerciseDao.insert(
              Exercise.create(name: 'Bench', type: ExerciseType.strength),
              txn,
            );
            final eqId = await equipmentDao.insert(
              Equipment.create(name: 'Barbell', rarity: EquipmentRarity.common),
              txn,
            );
            await joinDao.insert(
              ExerciseEquipment.create(exerciseId: exId, equipmentId: eqId),
              txn,
            );

            expect(await joinDao.selectOne(exId, eqId, txn), isNotNull);
            expect(await joinDao.selectAllByPk1(exId, txn), hasLength(1));
            expect(
              await joinDao.selectJoined(exId, const [], txn),
              hasLength(1),
            );
            expect(
              await joinDao.selectJoined(exId, [
                EquipmentColumns.name.orderAsc,
              ], txn),
              hasLength(1),
            );
            expect(
              await joinDao.selectReverseJoined(eqId, const [], txn),
              hasLength(1),
            );
            expect(
              await joinDao.selectReverseJoined(eqId, [
                ExerciseColumns.name.orderAsc,
              ], txn),
              hasLength(1),
            );
            return ok(null);
          });
      expect(txResult.isOk(), isTrue);
    });

    test('EditorDraftDao writes inside active trx without deadlocking and repository delete works', () async {
      final draftDao = EditorDraftDao(helper);
      final repo = EditorDraftRepository(draftDao);

      await equipmentDao.startTransaction((txn) async {
        await draftDao.write('exercise:new:1', '{"v":1}', txn);
        expect(await draftDao.read('exercise:new:1', txn), '{"v":1}');
        final unpublished = await draftDao.readUnpublished(const [
          'exercise',
        ], txn);
        expect(unpublished.map((e) => e.scope), const ['exercise:new:1']);
      });

      expect((await repo.read('exercise:new:1')).value, '{"v":1}');
      expect((await repo.delete('exercise:new:1')).isOk(), isTrue);
      expect((await repo.read('exercise:new:1')).value, isNull);
    });
  });

  group('Model and utility bug fixes', () {
    test('Profile equality and toString include birthdate', () {
      const a = Profile(
        id: 1,
        name: 'Alex',
        height: 180,
        gender: Gender.male,
        birthdate: 19950101,
        createdAt: 100,
        updatedAt: 100,
      );
      const b = Profile(
        id: 1,
        name: 'Alex',
        height: 180,
        gender: Gender.male,
        birthdate: 19960101,
        createdAt: 100,
        updatedAt: 100,
      );
      expect(a, isNot(equals(b)));
      expect(a.toString(), contains('birthdate: 19950101'));
    });

    test('MaxStrengthCalculator returns 0 for negative reps or weight', () {
      expect(MaxStrengthCalculator.calculateMaxStrength(-5, 100000), 0);
      expect(MaxStrengthCalculator.calculateMaxStrength(5, -100000), 0);
      expect(MaxStrengthCalculator.calculateMaxStrength(0, 100000), 0);
      expect(MaxStrengthCalculator.calculateMaxStrength(11, 100000), 0);
      expect(MaxStrengthCalculator.calculateMaxStrength(1, 100000), 100000);
      expect(
        MaxStrengthCalculator.calculateMaxStrength(5, 100000),
        greaterThan(100000),
      );
    });

    test('BackupProvider.isCloudProvider classifies all non-local providers as cloud', () {
      expect(BackupProvider.localFile.isCloudProvider, isFalse);
      expect(BackupProvider.googleDrive.isCloudProvider, isTrue);
      expect(BackupProvider.iCloud.isCloudProvider, isTrue);
      expect(BackupProvider.oneDrive.isCloudProvider, isTrue);
      expect(BackupProvider.myFitnessTale.isCloudProvider, isTrue);
    });

    test('Micronutrients scale and divide drop fields that round to zero', () {
      const micros = Micronutrients(ironMg: 1, potassiumMg: 100);
      expect(const Micronutrients(ironMg: 1).scale(0.1), isNull);
      expect(const Micronutrients(ironMg: 1).divide(10), isNull);

      final scaled = micros.scale(0.1);
      expect(scaled?.ironMg, isNull);
      expect(scaled?.potassiumMg, 10);

      final divided = micros.divide(10);
      expect(divided?.ironMg, isNull);
      expect(divided?.potassiumMg, 10);
    });

    test(
      'SQLite model fromJson accepts Map<String, Object?> nested payloads',
      () {
        final exercise = Exercise.fromJson({
          ExerciseColumns.name.value: 'Squat',
          ExerciseColumns.picture.value: const PictureData(
            storage: PictureStorage.network,
            uri: 'https://example.com/a.png',
          ).toMap(),
          ExerciseColumns.video.value: const VideoData(
            platform: VideoPlatform.youtube,
            uri: 'https://example.com/v.mp4',
          ).toMap(),
          ExerciseColumns.type.value: ExerciseType.strength.value,
          ExerciseColumns.isFavorite.value: false,
          ExerciseColumns.createdBy.value: CreatedBy.user.value,
          ExerciseColumns.createdAt.value: 1,
          ExerciseColumns.updatedAt.value: 1,
        });
        expect(exercise.picture?.uri, 'https://example.com/a.png');
        expect(exercise.video?.uri, 'https://example.com/v.mp4');

        final food = Food.fromJson({
          FoodColumns.name.value: 'Oats',
          FoodColumns.category.value: FoodCategory.grainsAndCereals.value,
          FoodColumns.servingSizeBaseGrams.value: 100,
          FoodColumns.caloriesBase.value: 389,
          FoodColumns.proteinBase.value: 17,
          FoodColumns.carbsBase.value: 66,
          FoodColumns.fatBase.value: 7,
          FoodColumns.micros.value: const Micronutrients(ironMg: 5).toMap(),
          FoodColumns.isFavorite.value: false,
          FoodColumns.createdBy.value: CreatedBy.user.value,
          FoodColumns.createdAt.value: 1,
          FoodColumns.updatedAt.value: 1,
        });
        expect(food.micros?.ironMg, 5);

        final strength = StrengthExercise.fromJson({
          StrengthExerciseColumns.exerciseId.value: 1,
          StrengthExerciseColumns.muscleGroup.value: MuscleGroup.legs.value,
          StrengthExerciseColumns.muscles.value: const TargetMuscles(
            primary: {Muscle.quadriceps},
            secondary: {Muscle.glutes},
          ).toMap(),
          StrengthExerciseColumns.weightProgress.value:
              ExerciseWeightProgress.positive.value,
          StrengthExerciseColumns.createdAt.value: 1,
          StrengthExerciseColumns.updatedAt.value: 1,
        });
        expect(strength.muscles.primary, const {Muscle.quadriceps});

        final setExercise = WorkoutSetExercise.fromJson({
          WorkoutSetExerciseColumns.workoutId.value: 1,
          WorkoutSetExerciseColumns.workoutVersion.value: 1,
          WorkoutSetExerciseColumns.workoutSetId.value: 1,
          WorkoutSetExerciseColumns.exerciseId.value: 1,
          WorkoutSetExerciseColumns.position.value: 1,
          WorkoutSetExerciseColumns.minReps.value: 8,
          WorkoutSetExerciseColumns.toMaxReps.value: false,
          WorkoutSetExerciseColumns.difficulty.value:
              const WorkoutSetExerciseDifficulty(
                type: WorkoutSetExerciseDifficultyType.rpe,
                value: 8,
              ).toMap(),
          WorkoutSetExerciseColumns.createdBy.value: CreatedBy.user.value,
          WorkoutSetExerciseColumns.createdAt.value: 1,
          WorkoutSetExerciseColumns.updatedAt.value: 1,
        });
        expect(setExercise.difficulty?.value, 8);
      },
    );
  });

  group('Repository validation hardening', () {
    test('ExerciseRecordRepository rejects cardio exercises, negative weight, and <= 0 reps', () async {
      final exerciseRepo = ExerciseRepository.create(helper);
      final recordRepo = ExerciseRecordRepository.create(helper);

      final strength = await exerciseRepo.createExercise(
        const ExerciseInput(
          name: 'Pull Up',
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.pull,
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      );
      final cardio = await exerciseRepo.createExercise(
        const ExerciseInput(
          name: 'Run',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'm',
          ),
        ),
      );

      final bodyweight = await recordRepo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: strength.value.id,
          weight: 0,
          reps: 8,
          recordDate: DateTime(2026, 12, 1),
        ),
      );
      expect(bodyweight.isOk(), isTrue);

      final negWeight = await recordRepo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: strength.value.id,
          weight: -1000,
          reps: 5,
          recordDate: DateTime(2026, 12, 1),
        ),
      );
      expect(negWeight.error.type, SingleErrorTypes.invalidInput);

      final zeroReps = await recordRepo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: strength.value.id,
          weight: 1000,
          reps: 0,
          recordDate: DateTime(2026, 12, 1),
        ),
      );
      expect(zeroReps.error.type, SingleErrorTypes.invalidInput);

      final wrongType = await recordRepo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: cardio.value.id,
          weight: 1000,
          reps: 5,
          recordDate: DateTime(2026, 12, 1),
        ),
      );
      expect(wrongType.error.type, SingleErrorTypes.invalidInput);

      final updateWrongType = await recordRepo.updateExerciseRecord(
        bodyweight.value.id,
        ExerciseRecordInput(
          exerciseId: cardio.value.id,
          weight: 1000,
          reps: 5,
          recordDate: DateTime(2026, 12, 1),
        ),
      );
      expect(updateWrongType.error.type, SingleErrorTypes.invalidInput);

      final updateNegWeight = await recordRepo.updateExerciseRecord(
        bodyweight.value.id,
        ExerciseRecordInput(
          exerciseId: strength.value.id,
          weight: -100,
          reps: 5,
          recordDate: DateTime(2026, 12, 1),
        ),
      );
      expect(updateNegWeight.error.type, SingleErrorTypes.invalidInput);

      final updateZeroReps = await recordRepo.updateExerciseRecord(
        bodyweight.value.id,
        ExerciseRecordInput(
          exerciseId: strength.value.id,
          weight: 1000,
          reps: 0,
          recordDate: DateTime(2026, 12, 1),
        ),
      );
      expect(updateZeroReps.error.type, SingleErrorTypes.invalidInput);
    });

    test('MacroTrackingRepository validates water bounds and rejects non-quick-add updates', () async {
      final foodRepo = FoodRepository.create(helper);
      final recipeRepo = RecipeRepository.create(helper);
      final macroRepo = MacroTrackingRepository.create(helper);
      final date = DateTime(2026, 12, 20, 9, 0);

      expect(
        (await macroRepo.updateWaterIntake(
          date: date,
          waterIntakeMl: -1,
        )).error.type,
        SingleErrorTypes.invalidInput,
      );
      expect(
        (await macroRepo.updateWaterIntake(
          date: date,
          waterIntakeMl: 100001,
        )).error.type,
        SingleErrorTypes.invalidInput,
      );
      expect(
        (await macroRepo.updateWaterIntake(
          date: date,
          waterIntakeMl: 0,
        )).isOk(),
        isTrue,
      );
      expect(
        (await macroRepo.updateWaterIntake(
          date: date,
          waterIntakeMl: 100000,
        )).isOk(),
        isTrue,
      );

      final food = await foodRepo.createFood(
        const FoodInput(
          name: 'Rice',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 130,
          proteinBase: 3,
          carbsBase: 28,
          fatBase: 0,
          portions: [],
        ),
      );
      final loggedFood = await macroRepo.logFoodItem(
        logTime: date,
        mealType: MealType.lunch,
        foodId: food.value.id,
        amount: 100,
      );
      final foodItemId = loggedFood.value.items.single.id;

      final recipe = await recipeRepo.createRecipe(
        RecipeInput(
          name: 'Rice Bowl',
          description: const Nullable(null),
          servingsYield: 1,
          items: [RecipeItemInput(foodId: food.value.id, amount: 100)],
        ),
      );
      final loggedRecipe = await macroRepo.logRecipe(
        logTime: date.add(const Duration(hours: 2)),
        mealType: MealType.dinner,
        recipeId: recipe.value.id,
        servings: 1,
      );
      final recipeItemId = loggedRecipe.value.items.single.id;

      final quickInput = const QuickFoodLogInput(
        name: 'Override',
        calories: 100,
        protein: 5,
        carbs: 10,
        fat: 2,
      );
      expect(
        (await macroRepo.updateQuickFoodItem(
          itemId: foodItemId,
          input: quickInput,
        )).error.type,
        SingleErrorTypes.invalidInput,
      );
      expect(
        (await macroRepo.updateQuickFoodItem(
          itemId: recipeItemId,
          input: quickInput,
        )).error.type,
        SingleErrorTypes.invalidInput,
      );

      // After deleting the recipe, EditMealLogItemSheet falls back to quick-add;
      // updateQuickFoodItem must allow the edit and clear the dangling recipeId.
      expect((await recipeRepo.deleteRecipe(recipe.value.id)).isOk(), isTrue);
      final deletedRecipeEdit = await macroRepo.updateQuickFoodItem(
        itemId: recipeItemId,
        input: quickInput,
      );
      expect(deletedRecipeEdit.isOk(), isTrue);
      expect(deletedRecipeEdit.value.recipeId, isNull);
      final editedItem = deletedRecipeEdit.value.items.single;
      expect(editedItem.loggedFoodName, 'Override');
      expect(editedItem.loggedCalories, 100);
      expect(editedItem.loggedProtein, 5);
      expect(editedItem.loggedCarbs, 10);
      expect(editedItem.loggedFat, 2);
    });

    test('WeightRecordCubit clears recovered mutation error on in-memory fast path', () async {
      final weightRepo = WeightRecordRepository.create(helper);
      final cubit = WeightRecordCubit(weightRecordRepository: weightRepo);
      addTearDown(cubit.close);

      await cubit.getWeightRecords(pagination: null);
      await cubit.getLatestRecordedWeightRecord();
      expect(cubit.state.error, isNull);

      final deletedMissing = await cubit.deleteWeightRecord(999999);
      expect(deletedMissing, isFalse);
      final firstError = cubit.state.error;
      expect(firstError, isNotNull);

      final created = await cubit.createWeightRecord(
        WeightRecordInput(
          weight: 75000,
          recordDate: DateTime(2026, 12, 20, 8, 0),
        ),
      );
      expect(created, isTrue);
      expect(cubit.state.weightRecords, hasLength(1));
      expect(cubit.state.latestWeightRecord?.weight, 75000);
      expect(cubit.state.error, isNull);
    });
  });
}
