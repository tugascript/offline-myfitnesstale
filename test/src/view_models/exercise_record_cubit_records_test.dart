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
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/exercise_record_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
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

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.transaction((txn) async {
      await txn.delete(CardioGoal.table);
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

  group('ExerciseRecordCubit strength and cardio records', () {
    test('scopes list and latest by ExerciseType and preserves scope on delete', () async {
      final db = await testDatabase.db;
      final benchId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('bench'),
          type: ExerciseType.strength,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      final runId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('run'),
          type: ExerciseType.cardio,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      );

      final cubit = ExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      addTearDown(cubit.close);

      await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: benchId,
          details: StrengthExerciseRecordDetails.create(
            weight: 100000,
            reps: 5,
          ),
          recordDate: DateTime.utc(2026, 11, 10),
        ),
      );
      await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1500,
          ),
          recordDate: DateTime.utc(2026, 11, 5),
        ),
      );
      final newerCardioCreated = await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 8,
            durationSecs: 2400,
          ),
          recordDate: DateTime.utc(2026, 11, 8),
        ),
      );
      expect(newerCardioCreated, isTrue);
      final newerCardioId = cubit.state.selectedExerciseRecord!.id;

      await cubit.getLatestExerciseRecord(type: ExerciseType.cardio);
      await cubit.getExerciseRecords(type: ExerciseType.cardio, offset: 0);

      expect(cubit.state.latestExerciseType, ExerciseType.cardio);
      expect(cubit.state.recordPagination.exerciseType, ExerciseType.cardio);
      expect(cubit.state.latestExerciseRecord?.id, newerCardioId);
      expect(cubit.state.exerciseRecords, hasLength(2));
      expect(
        cubit.state.exerciseRecords.every((r) => r.type == ExerciseType.cardio),
        isTrue,
      );

      // Deleting the newer cardio record must keep cardio scope and fall back
      // to the older cardio record (not the newer 2026-11-10 strength record).
      await cubit.deleteExerciseRecord(newerCardioId);
      expect(cubit.state.latestExerciseType, ExerciseType.cardio);
      expect(cubit.state.latestExerciseRecord?.type, ExerciseType.cardio);
      expect(
        cubit.state.latestExerciseRecord
            ?.getDetails<CardioExerciseRecordDetails>()
            ?.quantity,
        5,
      );
      expect(cubit.state.exerciseRecords, hasLength(1));
    });

    test('createExerciseRecord and updateExerciseRecord refresh cardio goals when cardio record auto-completes goal', () async {
      final db = await testDatabase.db;
      final runId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('run_goal'),
          type: ExerciseType.cardio,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      );

      final cubit = ExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      addTearDown(cubit.close);

      await cubit.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('5K Target'),
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          startDate: DateTime.utc(2026, 11, 1),
        ),
      );
      expect(cubit.state.activeCardioGoal, isNotNull);
      expect(cubit.state.cardioGoals, hasLength(1));

      // Non-qualifying record leaves cardio goal active
      await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1700,
          ),
          recordDate: DateTime.utc(2026, 11, 2),
        ),
      );
      final recordId = cubit.state.selectedExerciseRecord!.id;
      expect(cubit.state.activeCardioGoal, isNotNull);
      expect(cubit.state.cardioGoals.single.status, ProgressStatus.inProgress);

      // Updating the record to qualify auto-completes and refreshes cardioGoals
      await cubit.updateExerciseRecord(
        recordId,
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 5,
            durationSecs: 1450,
          ),
          recordDate: DateTime.utc(2026, 11, 2),
        ),
      );
      expect(cubit.state.activeCardioGoal, isNull);
      expect(cubit.state.cardioGoals.single.status, ProgressStatus.completed);
      expect(cubit.state.cardioGoals.single.completedAt, isNotNull);

      // Creating a record equal to or better than a new cardio goal completes it directly
      await cubit.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('10K Target'),
          mode: CardioBaseMode.units,
          targetQuantity: 10,
          targetDurationSecs: 3000,
          startDate: DateTime(2026, 11, 3),
        ),
      );
      expect(cubit.state.activeCardioGoal?.name, '10K Target');

      await cubit.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 10,
            durationSecs: 3000,
          ),
          recordDate: DateTime(2026, 11, 3),
        ),
      );
      expect(cubit.state.activeCardioGoal, isNull);
      expect(
        cubit.state.cardioGoals.every(
          (goal) =>
              goal.status == ProgressStatus.completed &&
              goal.completedAt != null,
        ),
        isTrue,
      );
    });

    test('cancelRecordRequests discards stale responses and tags errors with errorRecordType', () async {
      final db = await testDatabase.db;
      final benchId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('bench_cancel'),
          type: ExerciseType.strength,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      final runId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('run_cancel'),
          type: ExerciseType.cardio,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      );
      final repo = ExerciseRecordRepository.create();
      await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: benchId,
          details: StrengthExerciseRecordDetails.create(weight: 90000, reps: 5),
          recordDate: DateTime.utc(2026, 11, 1),
        ),
      );

      final cubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      addTearDown(cubit.close);

      // Start in-flight strength fetches then cancel immediately -> stale
      // responses must be ignored once they finish.
      final inFlightList = cubit.getExerciseRecords(
        type: ExerciseType.strength,
      );
      final inFlightLatest = cubit.getLatestExerciseRecord(
        type: ExerciseType.strength,
      );
      expect(cubit.state.isLoadingRecords, isTrue);
      expect(cubit.state.isLoadingLatest, isTrue);

      cubit.cancelRecordRequests();
      expect(cubit.state.isLoadingRecords, isFalse);
      expect(cubit.state.isLoadingLatest, isFalse);
      expect(cubit.state.recordsRequestId, 2);
      expect(cubit.state.latestRequestId, 2);

      await Future.wait([inFlightList, inFlightLatest]);
      expect(cubit.state.exerciseRecords, isEmpty);
      expect(cubit.state.latestExerciseRecord, isNull);
      expect(cubit.state.error, isNull);

      // Mismatched cardio filter fails and tags errorRecordType == cardio.
      await cubit.getExerciseRecords(
        exerciseId: benchId,
        type: ExerciseType.cardio,
      );
      expect(cubit.state.error?.type, SingleErrorTypes.invalidInput.name);
      expect(cubit.state.errorRecordType, ExerciseType.cardio);
      expect(cubit.state.recordsError, isNotNull);

      // cancelRecordRequests clears the active record error.
      cubit.cancelRecordRequests();
      expect(cubit.state.error, isNull);
      expect(cubit.state.errorRecordType, isNull);

      // Cross-type load clears stale error from the other type.
      await cubit.getExerciseRecords(
        exerciseId: runId,
        type: ExerciseType.strength,
      );
      expect(cubit.state.errorRecordType, ExerciseType.strength);

      await cubit.getExerciseRecords(type: ExerciseType.cardio);
      expect(cubit.state.error, isNull);
      expect(cubit.state.recordsError, isNull);
    });

    test('deleteExerciseRecord refreshes global latest using latest scope instead of history pagination exerciseId', () async {
      final db = await testDatabase.db;
      final benchId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('bench_scope'),
          type: ExerciseType.strength,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      final runId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('run_scope'),
          type: ExerciseType.cardio,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      );

      final repo = ExerciseRecordRepository.create();
      final olderCardio = (await repo.createExerciseRecord(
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
      final newerCardio = (await repo.createExerciseRecord(
        ExerciseRecordInput(
          exerciseId: runId,
          details: const CardioExerciseRecordDetails(
            mode: CardioBaseMode.units,
            quantity: 10,
            durationSecs: 3000,
          ),
          recordDate: DateTime.utc(2026, 11, 5),
        ),
      )).value;

      final cubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      addTearDown(cubit.close);

      // Latest is scoped globally to Cardio (latestExerciseId == null),
      // while history pagination is scoped to a Strength exercise.
      await cubit.getLatestExerciseRecord(type: ExerciseType.cardio);
      await cubit.getExerciseRecords(exerciseId: benchId);
      expect(cubit.state.latestExerciseId, isNull);
      expect(cubit.state.latestExerciseType, ExerciseType.cardio);
      expect(cubit.state.recordPagination.exerciseId, benchId);
      expect(cubit.state.latestExerciseRecord?.id, newerCardio.id);

      await cubit.deleteExerciseRecord(newerCardio.id);
      expect(cubit.state.latestError, isNull);
      expect(cubit.state.error, isNull);
      expect(cubit.state.latestExerciseRecord?.id, olderCardio.id);
    });
  });
}
