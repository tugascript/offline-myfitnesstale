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
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/exercise_record_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:sqflite/sqflite.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final repo = ExerciseRecordRepository.create();
  var counter = 0;

  String uniqueName(String prefix) {
    counter += 1;
    return '${prefix}_$counter';
  }

  Future<int> insertStrengthExercise(Database db, {String? name}) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: name ?? uniqueName('strength'),
        type: ExerciseType.strength,
      ),
      details: const StrengthExerciseDetails(
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        weightProgress: ExerciseWeightProgress.positive,
      ),
    );
  }

  Future<int> insertCardioExercise(
    Database db, {
    String? name,
    CardioBaseMode defaultMode = CardioBaseMode.units,
    CardioUnitType unitType = CardioUnitType.distance,
    String unit = 'km',
  }) {
    return insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: name ?? uniqueName('cardio'),
        type: ExerciseType.cardio,
      ),
      details: CardioExerciseDetails(
        defaultMode: defaultMode,
        unitType: unitType,
        unit: unit,
      ),
    );
  }

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.execute('DROP TRIGGER IF EXISTS test_block_cardio_record_insert');
    await db.execute(
      'DROP TRIGGER IF EXISTS test_block_strength_record_insert',
    );
    await db.execute('DROP TRIGGER IF EXISTS test_block_cardio_goal_update');
    await db.transaction((txn) async {
      await txn.delete(CardioGoal.table);
      await txn.delete(StrengthGoal.table);
      await txn.delete(CardioExerciseRecord.table);
      await txn.delete(StrengthExerciseRecord.table);
      await txn.delete(ExerciseRecord.table);
      await txn.delete(CardioExercise.table);
      await txn.delete(StrengthExercise.table);
      await txn.delete(Exercise.table);
    });
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  group('ExerciseRecordRepository strength and cardio records', () {
    test('supports full CRUD, hydration, and cascade delete for strength and cardio records', () async {
      final db = await testDatabase.db;
      final benchId = await insertStrengthExercise(db, name: 'Bench Press');
      final runId = await insertCardioExercise(db, name: 'Trail Run');

      final strengthCreate = await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: benchId,
          details: StrengthExerciseRecordDetails.create(
            weight: 100000,
            reps: 5,
          ),
          recordDate: DateTime.utc(2026, 11, 1),
        ),
      );
      expect(strengthCreate.isOk(), isTrue);
      expect(strengthCreate.value.type, ExerciseType.strength);
      final strengthDetails = strengthCreate.value
          .getDetails<StrengthExerciseRecordDetails>();
      expect(strengthDetails?.weight, 100000);
      expect(strengthDetails?.reps, 5);
      expect(strengthDetails?.maxStrength, greaterThan(100000));

      final cardioCreate = await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1500,
          ),
          recordDate: DateTime.utc(2026, 11, 2),
        ),
      );
      expect(cardioCreate.isOk(), isTrue);
      expect(cardioCreate.value.type, ExerciseType.cardio);
      expect(
        cardioCreate.value.getDetails<CardioExerciseRecordDetails>(),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.units,
          quantity: 5,
          durationSecs: 1500,
        ),
      );

      final fetchedCardio = await repo.getExerciseRecord(cardioCreate.value.id);
      expect(fetchedCardio.isOk(), isTrue);
      expect(fetchedCardio.value.exercise?.name, 'Trail Run');
      expect(
        fetchedCardio.value.getDetails<CardioExerciseRecordDetails>(),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.units,
          quantity: 5,
          durationSecs: 1500,
        ),
      );

      final updatedCardio = await repo.updateExerciseRecord(
        cardioCreate.value.id,
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 6,
            durationSecs: 1800,
          ),
          recordDate: DateTime.utc(2026, 11, 3),
        ),
      );
      expect(updatedCardio.isOk(), isTrue);
      expect(
        updatedCardio.value.getDetails<CardioExerciseRecordDetails>(),
        const CardioExerciseRecordDetails(
          mode: CardioBaseMode.time,
          quantity: 6,
          durationSecs: 1800,
        ),
      );

      final cardioOnlyList = await repo.getExerciseRecords(
        type: ExerciseType.cardio,
      );
      expect(cardioOnlyList.isOk(), isTrue);
      expect(cardioOnlyList.value.total, 1);
      expect(cardioOnlyList.value.data.single.id, cardioCreate.value.id);
      expect(cardioOnlyList.value.data.single.exercise?.name, 'Trail Run');

      final strengthOnlyList = await repo.getExerciseRecords(
        type: ExerciseType.strength,
      );
      expect(strengthOnlyList.isOk(), isTrue);
      expect(strengthOnlyList.value.total, 1);
      expect(strengthOnlyList.value.data.single.id, strengthCreate.value.id);
      expect(strengthOnlyList.value.data.single.exercise?.name, 'Bench Press');

      final latestCardio = await repo.getLatestRecord(
        type: ExerciseType.cardio,
      );
      expect(latestCardio.isOk(), isTrue);
      expect(latestCardio.value.id, cardioCreate.value.id);

      final latestStrength = await repo.getLatestRecord(
        type: ExerciseType.strength,
      );
      expect(latestStrength.isOk(), isTrue);
      expect(latestStrength.value.id, strengthCreate.value.id);

      // Deleting base records cascades to subtype rows.
      expect(
        (await repo.deleteExerciseRecord(cardioCreate.value.id)).isOk(),
        isTrue,
      );
      expect(await db.query(CardioExerciseRecord.table), isEmpty);

      expect(
        (await repo.deleteExerciseRecord(strengthCreate.value.id)).isOk(),
        isTrue,
      );
      expect(await db.query(StrengthExerciseRecord.table), isEmpty);
    });

    test(
      'validates strength and cardio inputs and rejects type mismatches',
      () async {
        final db = await testDatabase.db;
        final benchId = await insertStrengthExercise(db);
        final runId = await insertCardioExercise(db);

        // Invalid strength inputs
        final negativeWeight = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: benchId,
            details: StrengthExerciseRecordDetails.create(
              weight: -100,
              reps: 5,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        );
        expect(negativeWeight.isErr(), isTrue);
        expect(negativeWeight.error.type, SingleErrorTypes.invalidInput);

        final zeroReps = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: benchId,
            details: StrengthExerciseRecordDetails.create(
              weight: 10000,
              reps: 0,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        );
        expect(zeroReps.isErr(), isTrue);
        expect(zeroReps.error.type, SingleErrorTypes.invalidInput);

        // Invalid cardio inputs
        final unitsZeroQuantity = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 0,
              durationSecs: 1200,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        );
        expect(unitsZeroQuantity.isErr(), isTrue);
        expect(unitsZeroQuantity.error.type, SingleErrorTypes.invalidInput);

        final timeZeroDuration = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.time,
              quantity: 5,
              durationSecs: 0,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        );
        expect(timeZeroDuration.isErr(), isTrue);
        expect(timeZeroDuration.error.type, SingleErrorTypes.invalidInput);

        final negativeDuration = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 5,
              durationSecs: -10,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        );
        expect(negativeDuration.isErr(), isTrue);
        expect(negativeDuration.error.type, SingleErrorTypes.invalidInput);

        // Cross-type mismatches on create
        final cardioOnStrength = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: benchId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 5,
              durationSecs: 1500,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        );
        expect(cardioOnStrength.isErr(), isTrue);
        expect(cardioOnStrength.error.type, SingleErrorTypes.invalidInput);

        final strengthOnCardio = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: StrengthExerciseRecordDetails.create(
              weight: 50000,
              reps: 5,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        );
        expect(strengthOnCardio.isErr(), isTrue);
        expect(strengthOnCardio.error.type, SingleErrorTypes.invalidInput);

        // Record type immutability on update
        final createdCardio = (await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 5,
              durationSecs: 1500,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        )).value;

        final updateTypeChange = await repo.updateExerciseRecord(
          createdCardio.id,
          ExerciseRecordInput(
            exerciseId: benchId,
            details: StrengthExerciseRecordDetails.create(
              weight: 50000,
              reps: 5,
            ),
            recordDate: DateTime.utc(2026, 11, 2),
          ),
        );
        expect(updateTypeChange.isErr(), isTrue);
        expect(updateTypeChange.error.type, SingleErrorTypes.invalidInput);

        // Contradictory exerciseId + type filters rejected with invalidInput
        final mismatchedList = await repo.getExerciseRecords(
          exerciseId: runId,
          type: ExerciseType.strength,
        );
        expect(mismatchedList.isErr(), isTrue);
        expect(mismatchedList.error.type, SingleErrorTypes.invalidInput);

        final mismatchedLatest = await repo.getLatestRecord(
          exerciseId: benchId,
          type: ExerciseType.cardio,
        );
        expect(mismatchedLatest.isErr(), isTrue);
        expect(mismatchedLatest.error.type, SingleErrorTypes.invalidInput);
      },
    );

    test(
      'rolls back base exercise_records insert when subtype insert fails',
      () async {
        final db = await testDatabase.db;
        final runId = await insertCardioExercise(db);

        await db.execute('''
        CREATE TRIGGER test_block_cardio_record_insert
        BEFORE INSERT ON ${CardioExerciseRecord.table}
        BEGIN
          SELECT RAISE(ABORT, 'subtype insert blocked');
        END;
      ''');

        final result = await repo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: runId,
            details: const CardioExerciseRecordDetails(
              mode: CardioBaseMode.units,
              quantity: 5,
              durationSecs: 1500,
            ),
            recordDate: DateTime.utc(2026, 11, 1),
          ),
        );
        expect(result.isErr(), isTrue);
        expect(result.error.type, SingleErrorTypes.operationFailure);
        expect(await db.query(ExerciseRecord.table), isEmpty);
        expect(await db.query(CardioExerciseRecord.table), isEmpty);
      },
    );

    test('auto-completes matching cardio goals on createExerciseRecord and updateExerciseRecord', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(db, name: '5K Run');

      // 1) Units mode with max duration: 5 km in <= 25:00 (1500s)
      final unitsWithCapGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Sub-25 5K'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime.utc(2026, 11, 10),
        ),
      )).value;

      // Predating record does not complete goal
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1400,
          ),
          recordDate: DateTime.utc(2026, 11, 9),
        ),
      );
      expect(
        (await repo.getCardioGoal(unitsWithCapGoal.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Missing duration (0s) or slower than cap (1600s) does not complete
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 0,
          ),
          recordDate: DateTime.utc(2026, 11, 10),
        ),
      );
      final slowRecord = (await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1600,
          ),
          recordDate: DateTime.utc(2026, 11, 11),
        ),
      )).value;
      expect(
        (await repo.getCardioGoal(unitsWithCapGoal.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Updating slowRecord to 1480s completes the goal atomically!
      final updatedFast = await repo.updateExerciseRecord(
        slowRecord.id,
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1480,
          ),
          recordDate: DateTime.utc(2026, 11, 11),
        ),
      );
      expect(updatedFast.isOk(), isTrue);
      final completedUnitsGoal = (await repo.getCardioGoal(unitsWithCapGoal.id))
          .value;
      expect(completedUnitsGoal.status, ProgressStatus.completed);
      expect(completedUnitsGoal.completedAt, isNotNull);

      // 2) Units mode without max duration (targetDurationSecs == 0)
      final unitsOnlyGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Run 10 km'),
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 0,
          startDate: DateTime.utc(2026, 11, 12),
        ),
      )).value;
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 10,
            durationSecs: 0,
          ),
          recordDate: DateTime.utc(2026, 11, 12),
        ),
      );
      expect(
        (await repo.getCardioGoal(unitsOnlyGoal.id)).value.status,
        ProgressStatus.completed,
      );

      // 3) Time mode with minimum quantity: >= 30:00 (1800s) and >= 6 km
      final timeWithMinGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('30m Tempo >= 6km'),
          mode: CardioBaseMode.time,
          targetQuantity: 6,
          targetDurationSecs: 1800,
          startDate: DateTime.utc(2026, 11, 15),
        ),
      )).value;

      // Meets duration but below min quantity -> still in progress
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 5,
            durationSecs: 1900,
          ),
          recordDate: DateTime.utc(2026, 11, 16),
        ),
      );
      expect(
        (await repo.getCardioGoal(timeWithMinGoal.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Meets duration and min quantity -> completed
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 6,
            durationSecs: 1800,
          ),
          recordDate: DateTime.utc(2026, 11, 17),
        ),
      );
      expect(
        (await repo.getCardioGoal(timeWithMinGoal.id)).value.status,
        ProgressStatus.completed,
      );
    });

    test('completes cardio goals when posting equal or better records across units and time modes', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(db, name: 'Goal Audit Run');
      final swimId = await insertCardioExercise(
        db,
        name: 'Goal Audit Swim',
        unit: 'm',
      );
      final bikeId = await insertCardioExercise(
        db,
        name: 'Goal Audit Bike',
        defaultMode: CardioBaseMode.time,
      );

      final unrelatedSwimGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: swimId,
          name: const Nullable('Swim 1500m'),
          mode: CardioBaseMode.units,
          targetQuantity: 1500,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 1),
        ),
      )).value;

      // 1) Units mode with max duration cap: equal (5 km in 1500s) completes on create
      final equalUnitsCapGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('5K in 25:00'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 1, 18, 0),
        ),
      )).value;

      // Short distance (4 km) and slower duration (1501s) do not complete
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 4,
            durationSecs: 1200,
          ),
          recordDate: DateTime(2026, 11, 1, 8, 0),
        ),
      );
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1501,
          ),
          recordDate: DateTime(2026, 11, 1, 8, 30),
        ),
      );
      expect(
        (await repo.getCardioGoal(equalUnitsCapGoal.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Exact match (equal quantity + equal cap on same calendar day) completes
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1500,
          ),
          recordDate: DateTime(2026, 11, 1, 9, 0),
        ),
      );
      final equalUnitsCapAfter = (await repo.getCardioGoal(
        equalUnitsCapGoal.id,
      )).value;
      expect(equalUnitsCapAfter.status, ProgressStatus.completed);
      expect(equalUnitsCapAfter.completedAt, isNotNull);

      // Units mode with cap: better (greater quantity + faster time) completes on create
      final betterUnitsCapGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('5K Sub-25'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 2),
        ),
      )).value;
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 6,
            durationSecs: 1400,
          ),
          recordDate: DateTime(2026, 11, 2),
        ),
      );
      expect(
        (await repo.getCardioGoal(betterUnitsCapGoal.id)).value.status,
        ProgressStatus.completed,
      );

      // Cross-mode record (time-mode record meeting units+cap target) completes units goal
      final crossModeUnitsGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('5K Cross-Mode'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 3),
        ),
      )).value;
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 5,
            durationSecs: 1450,
          ),
          recordDate: DateTime(2026, 11, 3),
        ),
      );
      expect(
        (await repo.getCardioGoal(crossModeUnitsGoal.id)).value.status,
        ProgressStatus.completed,
      );

      // 2) Units mode without duration cap: below fails, better (> target) completes
      final betterUnitsOnlyGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('10K Distance'),
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 4),
        ),
      )).value;
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 9,
            durationSecs: 2700,
          ),
          recordDate: DateTime(2026, 11, 4),
        ),
      );
      expect(
        (await repo.getCardioGoal(betterUnitsOnlyGoal.id)).value.status,
        ProgressStatus.inProgress,
      );
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 12,
            durationSecs: 4000,
          ),
          recordDate: DateTime(2026, 11, 4),
        ),
      );
      expect(
        (await repo.getCardioGoal(betterUnitsOnlyGoal.id)).value.status,
        ProgressStatus.completed,
      );

      // 3) Time-only mode (targetQuantity == 0): shorter fails, equal & better complete
      final equalTimeOnlyGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: bikeId,
          name: const Nullable('30m Ride'),
          mode: CardioBaseMode.time,
          targetQuantity: 0,
          targetDurationSecs: 1800,
          startDate: DateTime(2026, 11, 5),
        ),
      )).value;
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: bikeId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 0,
            durationSecs: 1799,
          ),
          recordDate: DateTime(2026, 11, 5),
        ),
      );
      expect(
        (await repo.getCardioGoal(equalTimeOnlyGoal.id)).value.status,
        ProgressStatus.inProgress,
      );
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: bikeId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 0,
            durationSecs: 1800,
          ),
          recordDate: DateTime(2026, 11, 5),
        ),
      );
      expect(
        (await repo.getCardioGoal(equalTimeOnlyGoal.id)).value.status,
        ProgressStatus.completed,
      );

      final betterTimeOnlyGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: bikeId,
          name: const Nullable('30m+ Ride'),
          mode: CardioBaseMode.time,
          targetQuantity: 0,
          targetDurationSecs: 1800,
          startDate: DateTime(2026, 11, 6),
        ),
      )).value;
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: bikeId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 0,
            durationSecs: 2100,
          ),
          recordDate: DateTime(2026, 11, 6),
        ),
      );
      expect(
        (await repo.getCardioGoal(betterTimeOnlyGoal.id)).value.status,
        ProgressStatus.completed,
      );

      // 4) Time mode with minimum quantity: insufficient time fails, better completes
      final betterTimeWithMinGoal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: bikeId,
          name: const Nullable('45m >= 20km'),
          mode: CardioBaseMode.time,
          targetQuantity: 20,
          targetDurationSecs: 2700,
          startDate: DateTime(2026, 11, 7),
        ),
      )).value;
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: bikeId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 25,
            durationSecs: 2699,
          ),
          recordDate: DateTime(2026, 11, 7),
        ),
      );
      expect(
        (await repo.getCardioGoal(betterTimeWithMinGoal.id)).value.status,
        ProgressStatus.inProgress,
      );
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: bikeId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.time,
            quantity: 24,
            durationSecs: 2800,
          ),
          recordDate: DateTime(2026, 11, 7),
        ),
      );
      expect(
        (await repo.getCardioGoal(betterTimeWithMinGoal.id)).value.status,
        ProgressStatus.completed,
      );

      // Unrelated cardio exercise goal remains untouched
      expect(
        (await repo.getCardioGoal(unrelatedSwimGoal.id)).value.status,
        ProgressStatus.inProgress,
      );
    });

    test('rolls back cardio record create and update if cardio goal completion fails', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(db, name: 'Atomic Goal Run');

      final goal = (await repo.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('5K in 25:00'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 10),
        ),
      )).value;

      // Seed a non-matching record before installing the failure trigger
      final seededRecord = (await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1700,
          ),
          recordDate: DateTime(2026, 11, 10),
        ),
      )).value;

      await db.execute('''
        CREATE TRIGGER test_block_cardio_goal_update
        BEFORE UPDATE ON ${CardioGoal.table}
        BEGIN
          SELECT RAISE(ABORT, 'cardio goal update blocked');
        END;
      ''');

      // Qualifying create must fail and roll back both base and subtype inserts
      final failedCreate = await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1500,
          ),
          recordDate: DateTime(2026, 11, 11),
        ),
      );
      expect(failedCreate.isErr(), isTrue);
      expect(failedCreate.error.type, SingleErrorTypes.operationFailure);
      expect(await db.query(ExerciseRecord.table), hasLength(1));
      expect(await db.query(CardioExerciseRecord.table), hasLength(1));
      expect(
        (await repo.getCardioGoal(goal.id)).value.status,
        ProgressStatus.inProgress,
      );

      // Qualifying update must fail and roll back both base and subtype updates
      final failedUpdate = await repo.updateExerciseRecord(
        seededRecord.id,
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 6,
            durationSecs: 1450,
          ),
          recordDate: DateTime(2026, 11, 12),
        ),
      );
      expect(failedUpdate.isErr(), isTrue);
      expect(failedUpdate.error.type, SingleErrorTypes.operationFailure);

      final reloadedRecord = (await repo.getExerciseRecord(seededRecord.id))
          .value;
      final reloadedDetails = reloadedRecord
          .getDetails<CardioExerciseRecordDetails>()!;
      expect(reloadedDetails.quantity, 5);
      expect(reloadedDetails.durationSecs, 1700);
      expect(reloadedRecord.recordDate, seededRecord.recordDate);
      expect(
        (await repo.getCardioGoal(goal.id)).value.status,
        ProgressStatus.inProgress,
      );
    });

    test('rejects cardio record create and update if unit or unitType changed before transaction', () async {
      final db = await testDatabase.db;
      final runId = await insertCardioExercise(
        db,
        name: 'Concurrent Unit Run',
        unitType: CardioUnitType.distance,
        unit: 'mi',
      );
      final helper = DatabaseHelper();

      ExerciseRecordRepository buildRepoWithStalePreRead(
        CardioExercise Function(CardioExercise actual) staleTransform,
      ) {
        var reads = 0;
        return ExerciseRecordRepository(
          exerciseRecordDao: Dao(
            databaseHelper: helper,
            tableName: ExerciseRecord.table,
            fromMap: ExerciseRecord.fromMap,
          ),
          strengthExerciseRecordDao: Dao(
            databaseHelper: helper,
            tableName: StrengthExerciseRecord.table,
            fromMap: StrengthExerciseRecord.fromMap,
          ),
          cardioExerciseRecordDao: Dao(
            databaseHelper: helper,
            tableName: CardioExerciseRecord.table,
            fromMap: CardioExerciseRecord.fromMap,
          ),
          exerciseDao: Dao(
            databaseHelper: helper,
            tableName: Exercise.table,
            fromMap: Exercise.fromMap,
          ),
          strengthExerciseDao: Dao(
            databaseHelper: helper,
            tableName: StrengthExercise.table,
            fromMap: StrengthExercise.fromMap,
          ),
          cardioExerciseDao: Dao(
            databaseHelper: helper,
            tableName: CardioExercise.table,
            fromMap: (map) {
              reads += 1;
              final actual = CardioExercise.fromMap(map);
              return reads == 1 ? staleTransform(actual) : actual;
            },
          ),
          strengthGoalDao: Dao(
            databaseHelper: helper,
            tableName: StrengthGoal.table,
            fromMap: StrengthGoal.fromMap,
          ),
          cardioGoalDao: Dao(
            databaseHelper: helper,
            tableName: CardioGoal.table,
            fromMap: CardioGoal.fromMap,
          ),
        );
      }

      // 1) Unit changed ('km' -> 'mi') between pre-read and create transaction
      final unitChangedRepo = buildRepoWithStalePreRead(
        (actual) => actual.copyWith(unit: 'km'),
      );
      final createUnitConflict = await unitChangedRepo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1500,
          ),
          recordDate: DateTime(2026, 11, 10),
        ),
      );
      expect(createUnitConflict.isErr(), isTrue);
      expect(createUnitConflict.error.type, SingleErrorTypes.invalidInput);
      expect(await db.query(ExerciseRecord.table), isEmpty);
      expect(await db.query(CardioExerciseRecord.table), isEmpty);

      // 2) UnitType changed (action -> distance) between pre-read and create transaction
      final unitTypeChangedRepo = buildRepoWithStalePreRead(
        (actual) => actual.copyWith(unitType: CardioUnitType.action),
      );
      final createTypeConflict = await unitTypeChangedRepo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1500,
          ),
          recordDate: DateTime(2026, 11, 10),
        ),
      );
      expect(createTypeConflict.isErr(), isTrue);
      expect(createTypeConflict.error.type, SingleErrorTypes.invalidInput);
      expect(await db.query(ExerciseRecord.table), isEmpty);
      expect(await db.query(CardioExerciseRecord.table), isEmpty);

      // 3) Update also rejects when unit changed before write transaction and preserves old values
      final seeded = (await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1500,
          ),
          recordDate: DateTime(2026, 11, 10),
        ),
      )).value;

      final updateConflictRepo = buildRepoWithStalePreRead(
        (actual) => actual.copyWith(unit: 'km'),
      );
      final updateConflict = await updateConflictRepo.updateExerciseRecord(
        seeded.id,
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 8,
            durationSecs: 2400,
          ),
          recordDate: DateTime(2026, 11, 11),
        ),
      );
      expect(updateConflict.isErr(), isTrue);
      expect(updateConflict.error.type, SingleErrorTypes.invalidInput);

      final reloaded = (await repo.getExerciseRecord(seeded.id)).value;
      expect(reloaded.getDetails<CardioExerciseRecordDetails>()?.quantity, 5);
      expect(
        reloaded.getDetails<CardioExerciseRecordDetails>()?.durationSecs,
        1500,
      );
    });
  });
}
