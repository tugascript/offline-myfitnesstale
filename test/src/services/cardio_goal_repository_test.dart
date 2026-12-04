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
import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  var counter = 0;

  String uniqueName(String prefix) {
    counter += 1;
    return '${prefix}_$counter';
  }

  Future<int> insertCardioExercise(
    Database db,
    String name, {
    CardioBaseMode defaultMode = CardioBaseMode.units,
    CardioUnitType unitType = CardioUnitType.distance,
    String unit = 'km',
  }) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(name: name, type: ExerciseType.cardio),
      details: CardioExerciseDetails(
        defaultMode: defaultMode,
        unitType: unitType,
        unit: unit,
      ),
    );
  }

  Future<int> insertStrengthExercise(Database db, String name) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(name: name, type: ExerciseType.strength),
      details: const StrengthExerciseDetails(
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
  }

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.transaction((txn) async {
      await txn.delete(CardioGoal.table);
      await txn.delete(CardioExercise.table);
      await txn.delete(StrengthExercise.table);
      await txn.delete(Exercise.table);
    });
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  group('ExerciseRecordRepository CardioGoal CRUD', () {
    test('create, read, update PUT semantics, abandon active goal, complete, and delete work', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(db, uniqueName('running'));
      final repo = ExerciseRecordRepository.create();

      final created = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('  Sub-25 5K  '),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 10, 1),
          status: ProgressStatus.completed,
          completedAt: Nullable(DateTime(2026, 10, 2)),
        ),
      );
      expect(created.isOk(), isTrue);
      expect(created.value.name, 'Sub-25 5K');
      expect(created.value.mode, CardioBaseMode.units);
      expect(created.value.targetQuantity, 5);
      expect(created.value.targetDurationSecs, 1500);
      expect(created.value.status, ProgressStatus.completed);
      expect(created.value.completedAt, isNotNull);

      // Creating an inProgress goal leaves completed goal untouched.
      final firstActive = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Active 10K'),
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 3000,
          startDate: DateTime(2026, 10, 3),
        ),
      );
      expect(firstActive.isOk(), isTrue);
      expect(
        (await repo.getCardioGoal(created.value.id)).value.status,
        ProgressStatus.completed,
      );

      // Creating a second inProgress goal abandons the first active one.
      final secondActive = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('   '),
          mode: CardioBaseMode.time,
          targetQuantity: 0,
          targetDurationSecs: 1800,
          startDate: DateTime(2026, 10, 4),
        ),
      );
      expect(secondActive.isOk(), isTrue);
      expect(secondActive.value.name, isNull);
      final abandonedFirst = (await repo.getCardioGoal(firstActive.value.id))
          .value;
      expect(abandonedFirst.status, ProgressStatus.abandoned);
      expect(abandonedFirst.completedAt, isNotNull);

      // Reopening created goal via PUT clears nullable name/completedAt and abandons secondActive.
      final updated = await repo.updateCardioGoal(
        created.value.id,
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable(null),
          mode: CardioBaseMode.time,
          targetQuantity: 6,
          targetDurationSecs: 1800,
          startDate: DateTime(2026, 10, 5),
        ),
      );
      expect(updated.isOk(), isTrue);
      expect(updated.value.name, isNull);
      expect(updated.value.mode, CardioBaseMode.time);
      expect(updated.value.targetQuantity, 6);
      expect(updated.value.targetDurationSecs, 1800);
      expect(updated.value.status, ProgressStatus.inProgress);
      expect(updated.value.completedAt, isNull);
      expect(
        (await repo.getCardioGoal(secondActive.value.id)).value.status,
        ProgressStatus.abandoned,
      );
      expect((await repo.getCardioGoal(created.value.id)).value, updated.value);

      // Complete goal manually.
      final completed = await repo.completeCardioGoal(created.value.id);
      expect(completed.isOk(), isTrue);
      expect(completed.value.status, ProgressStatus.completed);
      expect(completed.value.completedAt, isNotNull);

      // No active goal remains.
      final noActive = await repo.getActiveCardioGoal(exerciseId: runId);
      expect(noActive.isErr(), isTrue);
      expect(noActive.error.type, SingleErrorTypes.notFound);

      // Delete goal and verify notFound on subsequent fetch/delete/complete.
      final deleted = await repo.deleteCardioGoal(created.value.id);
      expect(deleted.isOk(), isTrue);

      final missingGet = await repo.getCardioGoal(created.value.id);
      expect(missingGet.isErr(), isTrue);
      expect(missingGet.error.type, SingleErrorTypes.notFound);

      final missingComplete = await repo.completeCardioGoal(created.value.id);
      expect(missingComplete.isErr(), isTrue);
      expect(missingComplete.error.type, SingleErrorTypes.notFound);

      final missingDelete = await repo.deleteCardioGoal(created.value.id);
      expect(missingDelete.isErr(), isTrue);
      expect(missingDelete.error.type, SingleErrorTypes.notFound);
    });

    test('getActiveCardioGoal and getCardioGoals hydrate exercise only when exerciseId is null and support pagination and skipInProgress', () async {
      final db = await testDatabase.db;
      final runName = uniqueName('running');
      final rowName = uniqueName('rowing');
      final runId = await insertCardioExercise(db, runName);
      final rowId = await insertCardioExercise(
        db,
        rowName,
        defaultMode: CardioBaseMode.time,
        unit: 'm',
      );
      final repo = ExerciseRecordRepository.create();

      await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: rowId,
          name: const Nullable('Row 20m'),
          mode: CardioBaseMode.time,
          targetQuantity: 4000,
          targetDurationSecs: 1200,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Past 5K'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1600,
          startDate: DateTime(2026, 11, 2),
          status: ProgressStatus.completed,
          completedAt: Nullable(DateTime(2026, 11, 2)),
        ),
      );
      await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Active 5K'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 3),
        ),
      );

      final globalActive = await repo.getActiveCardioGoal();
      expect(globalActive.isOk(), isTrue);
      expect(globalActive.value.name, 'Active 5K');
      expect(globalActive.value.exercise?.name, runName);

      final scopedActive = await repo.getActiveCardioGoal(exerciseId: rowId);
      expect(scopedActive.isOk(), isTrue);
      expect(scopedActive.value.name, 'Row 20m');
      expect(scopedActive.value.exercise, isNull);

      final allGoals = await repo.getCardioGoals(limit: 2, offset: 0);
      expect(allGoals.isOk(), isTrue);
      expect(allGoals.value.total, 3);
      expect(allGoals.value.data, hasLength(2));
      expect(
        allGoals.value.data.every((goal) => goal.exercise != null),
        isTrue,
      );

      final secondPage = await repo.getCardioGoals(limit: 2, offset: 2);
      expect(secondPage.isOk(), isTrue);
      expect(secondPage.value.total, 3);
      expect(secondPage.value.data, hasLength(1));
      expect(secondPage.value.data.single.exercise?.name, rowName);

      final historyOnly = await repo.getCardioGoals(skipInProgress: true);
      expect(historyOnly.isOk(), isTrue);
      expect(historyOnly.value.data, hasLength(1));
      expect(historyOnly.value.data.single.name, 'Past 5K');

      final scopedGoals = await repo.getCardioGoals(exerciseId: runId);
      expect(scopedGoals.isOk(), isTrue);
      expect(scopedGoals.value.data, hasLength(2));
      expect(
        scopedGoals.value.data.every((goal) => goal.exercise == null),
        isTrue,
      );
    });

    test('rejects missing exercises, strength exercises, and invalid cardio targets on create and update', () async {
      final db = await testDatabase.db;
      final cardioId = await insertCardioExercise(db, uniqueName('cycling'));
      final strengthId = await insertStrengthExercise(db, uniqueName('bench'));
      final repo = ExerciseRecordRepository.create();

      // Missing exercise -> notFound
      final missingExercise = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: 999999,
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(missingExercise.isErr(), isTrue);
      expect(missingExercise.error.type, SingleErrorTypes.notFound);

      // Strength exercise -> invalidInput
      final wrongType = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: strengthId,
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(wrongType.isErr(), isTrue);
      expect(wrongType.error.type, SingleErrorTypes.invalidInput);

      // Units mode requires targetQuantity > 0
      final zeroUnits = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: cardioId,
          mode: CardioBaseMode.units,
          targetQuantity: 0,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(zeroUnits.isErr(), isTrue);
      expect(zeroUnits.error.type, SingleErrorTypes.invalidInput);

      // Time mode requires targetDurationSecs > 0
      final zeroDuration = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: cardioId,
          mode: CardioBaseMode.time,
          targetQuantity: 10,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(zeroDuration.isErr(), isTrue);
      expect(zeroDuration.error.type, SingleErrorTypes.invalidInput);

      // Negative targets rejected
      final negativeQuantity = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: cardioId,
          mode: CardioBaseMode.time,
          targetQuantity: -1,
          targetDurationSecs: 1200,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(negativeQuantity.isErr(), isTrue);
      expect(negativeQuantity.error.type, SingleErrorTypes.invalidInput);

      final negativeDuration = await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: cardioId,
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: -10,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(negativeDuration.isErr(), isTrue);
      expect(negativeDuration.error.type, SingleErrorTypes.invalidInput);

      // Valid creation then invalid updates
      final valid = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: cardioId,
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 1),
        ),
      )).value;

      final missingGoalUpdate = await repo.updateCardioGoal(
        999999,
        CardioGoalInput(
          exerciseId: cardioId,
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(missingGoalUpdate.isErr(), isTrue);
      expect(missingGoalUpdate.error.type, SingleErrorTypes.notFound);

      final wrongTypeUpdate = await repo.updateCardioGoal(
        valid.id,
        CardioGoalInput(
          exerciseId: strengthId,
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(wrongTypeUpdate.isErr(), isTrue);
      expect(wrongTypeUpdate.error.type, SingleErrorTypes.invalidInput);

      final missingExerciseUpdate = await repo.updateCardioGoal(
        valid.id,
        CardioGoalInput(
          exerciseId: 999999,
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(missingExerciseUpdate.isErr(), isTrue);
      expect(missingExerciseUpdate.error.type, SingleErrorTypes.notFound);
    });

    test('updateCardioGoal rolls back active goal abandonment when target goal disappears before update', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(db, uniqueName('running'));
      final repo = ExerciseRecordRepository.create();

      final completedGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Completed 5K'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 1),
          status: ProgressStatus.completed,
          completedAt: Nullable(DateTime(2026, 11, 2)),
        ),
      )).value;

      final activeGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Current 10K'),
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 3000,
          startDate: DateTime(2026, 11, 3),
        ),
      )).value;

      const triggerName = 'test_delete_goal_on_abandon';
      await db.execute('''
          CREATE TRIGGER $triggerName
          AFTER UPDATE OF ${CardioGoalColumns.status.value} ON ${CardioGoal.table}
          WHEN NEW.${CardioGoalColumns.id.value} = ${activeGoal.id}
            AND NEW.${CardioGoalColumns.status.value} = '${ProgressStatus.abandoned.value}'
          BEGIN
            DELETE FROM ${CardioGoal.table}
            WHERE ${CardioGoalColumns.id.value} = ${completedGoal.id};
          END;
        ''');

      try {
        final updateResult = await repo.updateCardioGoal(
          completedGoal.id,
          CardioGoalInput(
            exerciseId: runId,
            name: const Nullable('Reopened 5K'),
            mode: CardioBaseMode.units,
            targetQuantity: 5,
            targetDurationSecs: 1450,
            startDate: DateTime(2026, 11, 4),
            status: ProgressStatus.inProgress,
          ),
        );

        expect(updateResult.isErr(), isTrue);
        expect(updateResult.error.type, SingleErrorTypes.notFound);

        final preservedActive = await repo.getCardioGoal(activeGoal.id);
        expect(preservedActive.isOk(), isTrue);
        expect(preservedActive.value.status, ProgressStatus.inProgress);
        expect(preservedActive.value.completedAt, isNull);
      } finally {
        await db.execute('DROP TRIGGER IF EXISTS $triggerName');
      }
    });

    test('getActiveCardioGoal and getCardioGoals break startDate and createdAt ties by descending ID', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(db, uniqueName('running'));
      final rowId = await insertCardioExercise(db, uniqueName('rowing'));
      final repo = ExerciseRecordRepository.create();
      final sharedStartDate = DateTime(2026, 11, 5);

      final firstGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('First Goal'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 0,
          startDate: sharedStartDate,
        ),
      )).value;

      final secondGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: rowId,
          name: const Nullable('Second Goal'),
          mode: CardioBaseMode.time,
          targetQuantity: 0,
          targetDurationSecs: 1200,
          startDate: sharedStartDate,
        ),
      )).value;

      expect(secondGoal.id, greaterThan(firstGoal.id));

      const sharedCreatedAt = 1793836800;
      await db.update(
        CardioGoal.table,
        {CardioGoalColumns.createdAt.value: sharedCreatedAt},
        where: '${CardioGoalColumns.id.value} IN (?, ?)',
        whereArgs: [firstGoal.id, secondGoal.id],
      );

      final activeResult = await repo.getActiveCardioGoal();
      expect(activeResult.isOk(), isTrue);
      expect(activeResult.value.id, secondGoal.id);

      final listResult = await repo.getCardioGoals();
      expect(listResult.isOk(), isTrue);
      expect(listResult.value.data.map((goal) => goal.id).toList(), [
        secondGoal.id,
        firstGoal.id,
      ]);
    });
  });

  group('ExerciseRecordRepository completeMatchingCardioGoals', () {
    test('completes units-mode goals with and without time cap while respecting startDate and other exercises', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(db, uniqueName('running'));
      final swimId = await insertCardioExercise(
        db,
        uniqueName('swimming'),
        unit: 'm',
      );
      final repo = ExerciseRecordRepository.create();

      final timed5k = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Sub-25 5K'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 10, 18, 0),
        ),
      )).value;

      final swimGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: swimId,
          name: const Nullable('Swim 1000m'),
          mode: CardioBaseMode.units,
          targetQuantity: 1000,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 10),
        ),
      )).value;

      // Predating calendar day must not complete goal.
      await repo.completeMatchingCardioGoals(
        exerciseId: runId,
        quantity: 6,
        durationSecs: 1400,
        recordDate: DateTime(2026, 11, 9, 23, 59),
      );
      expect(
        (await repo.getCardioGoal(timed5k.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Short distance must not complete goal.
      await repo.completeMatchingCardioGoals(
        exerciseId: runId,
        quantity: 4,
        durationSecs: 1200,
        recordDate: DateTime(2026, 11, 10, 8, 0),
      );
      expect(
        (await repo.getCardioGoal(timed5k.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Slower than time cap must not complete goal.
      await repo.completeMatchingCardioGoals(
        exerciseId: runId,
        quantity: 5,
        durationSecs: 1501,
        recordDate: DateTime(2026, 11, 10, 8, 0),
      );
      expect(
        (await repo.getCardioGoal(timed5k.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Unrecorded duration (0s) must not complete a goal with a positive time cap.
      await repo.completeMatchingCardioGoals(
        exerciseId: runId,
        quantity: 5,
        durationSecs: 0,
        recordDate: DateTime(2026, 11, 10, 8, 0),
      );
      expect(
        (await repo.getCardioGoal(timed5k.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Earlier time on the same calendar date with matching quantity & duration completes goal.
      final matchResult = await repo.completeMatchingCardioGoals(
        exerciseId: runId,
        quantity: 5,
        durationSecs: 1500,
        recordDate: DateTime(2026, 11, 10, 7, 30),
      );
      expect(matchResult.isOk(), isTrue);
      final completed5k = (await repo.getCardioGoal(timed5k.id)).value;
      expect(completed5k.status, ProgressStatus.completed);
      expect(completed5k.completedAt, isNotNull);

      // Other exercise's goal remains open.
      expect(
        (await repo.getCardioGoal(swimGoal.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Units goal with targetDurationSecs == 0 ignores duration cap (even 0s or long duration).
      await repo.completeMatchingCardioGoals(
        exerciseId: swimId,
        quantity: 1000,
        durationSecs: 0,
        recordDate: DateTime(2026, 11, 11),
      );
      expect(
        (await repo.getCardioGoal(swimGoal.id)).value.status,
        ProgressStatus.completed,
      );
    });

    test('completes time-mode goals with and without quantity target and supports caller-owned transaction', () async {
      final db = await testDatabase.db;
      final bikeId = await insertCardioExercise(
        db,
        uniqueName('cycling'),
        defaultMode: CardioBaseMode.time,
      );
      final repo = ExerciseRecordRepository.create();

      final distanceInTime = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: bikeId,
          name: const Nullable('20 km in 45 min'),
          mode: CardioBaseMode.time,
          targetQuantity: 20,
          targetDurationSecs: 2700,
          startDate: DateTime(2026, 11, 1),
        ),
      )).value;

      // Enough time but insufficient quantity must not complete.
      await repo.completeMatchingCardioGoals(
        exerciseId: bikeId,
        quantity: 19,
        durationSecs: 2700,
        recordDate: DateTime(2026, 11, 2),
      );
      expect(
        (await repo.getCardioGoal(distanceInTime.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Enough quantity but insufficient time must not complete.
      await repo.completeMatchingCardioGoals(
        exerciseId: bikeId,
        quantity: 22,
        durationSecs: 2699,
        recordDate: DateTime(2026, 11, 2),
      );
      expect(
        (await repo.getCardioGoal(distanceInTime.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Meeting both duration and quantity inside caller transaction completes goal.
      await db.transaction((txn) async {
        final result = await repo.completeMatchingCardioGoals(
          trx: txn,
          exerciseId: bikeId,
          quantity: 21,
          durationSecs: 2700,
          recordDate: DateTime(2026, 11, 3),
        );
        expect(result.isOk(), isTrue);
      });
      expect(
        (await repo.getCardioGoal(distanceInTime.id)).value.status,
        ProgressStatus.completed,
      );

      // Time-only goal (targetQuantity == 0) ignores quantity.
      final enduranceOnly = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: bikeId,
          name: const Nullable('30 min endurance'),
          mode: CardioBaseMode.time,
          targetQuantity: 0,
          targetDurationSecs: 1800,
          startDate: DateTime(2026, 11, 4),
        ),
      )).value;

      await repo.completeMatchingCardioGoals(
        exerciseId: bikeId,
        quantity: 0,
        durationSecs: 1800,
        recordDate: DateTime(2026, 11, 4),
      );
      expect(
        (await repo.getCardioGoal(enduranceOnly.id)).value.status,
        ProgressStatus.completed,
      );

      // Negative metrics are rejected.
      final negativeQuantity = await repo.completeMatchingCardioGoals(
        exerciseId: bikeId,
        quantity: -1,
        durationSecs: 1800,
        recordDate: DateTime(2026, 11, 5),
      );
      expect(negativeQuantity.isErr(), isTrue);
      expect(negativeQuantity.error.type, SingleErrorTypes.invalidInput);

      final negativeDuration = await repo.completeMatchingCardioGoals(
        exerciseId: bikeId,
        quantity: 10,
        durationSecs: -1,
        recordDate: DateTime(2026, 11, 5),
      );
      expect(negativeDuration.isErr(), isTrue);
      expect(negativeDuration.error.type, SingleErrorTypes.invalidInput);
    });

    test('ExerciseRepository locks cardio unit and unitType while referenced by a cardio goal', () async {
      final db = await testDatabase.db;
      final runName = uniqueName('locked-run');
      final runId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: runName,
          type: ExerciseType.cardio,
          createdBy: CreatedBy.user,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      );
      final recordRepo = ExerciseRecordRepository.create();
      final exerciseRepo = ExerciseRepository.create();

      // Before any cardio goal exists, unit is unlocked.
      final beforeGet = await exerciseRepo.getExercise(runId);
      expect(beforeGet.isOk(), isTrue);
      expect(beforeGet.value.isCardioUnitLocked, isFalse);

      // Create a cardio goal referencing this exercise.
      final goalResult = await recordRepo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(goalResult.isOk(), isTrue);

      // Now unit is locked and changing unit/unitType is rejected.
      final lockedGet = await exerciseRepo.getExercise(runId);
      expect(lockedGet.isOk(), isTrue);
      expect(lockedGet.value.isCardioUnitLocked, isTrue);

      final rejectedUpdate = await exerciseRepo.updateExercise(
        runId,
        ExerciseInput(
          name: runName,
          description: const Nullable('Updated description'),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'mi',
          ),
        ),
      );
      expect(rejectedUpdate.isErr(), isTrue);
      expect(rejectedUpdate.error.type, SingleErrorTypes.invalidInput);
      expect(rejectedUpdate.error.description, contains('cardio goals'));

      // Changing defaultMode without changing unit/unitType still succeeds.
      final allowedUpdate = await exerciseRepo.updateExercise(
        runId,
        ExerciseInput(
          name: runName,
          description: const Nullable('Updated description'),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
          ),
        ),
      );
      expect(allowedUpdate.isOk(), isTrue);

      // Deleting the cardio goal unlocks the unit again.
      final deleteGoal = await recordRepo.deleteCardioGoal(goalResult.value.id);
      expect(deleteGoal.isOk(), isTrue);

      final unlockedGet = await exerciseRepo.getExercise(runId);
      expect(unlockedGet.isOk(), isTrue);
      expect(unlockedGet.value.isCardioUnitLocked, isFalse);
    });
  });
}
