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
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/inputs/page_request.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_record_cubit.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/states/exercise_record_state.dart';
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
      await txn.delete(CardioExerciseRecord.table);
      await txn.delete(CardioGoal.table);
      await txn.delete(CardioExercise.table);
      await txn.delete(StrengthExercise.table);
      await txn.delete(Exercise.table);
    });
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  group('ExerciseRecordCubit cardio goals', () {
    test('handles empty active goal, create, update, complete, pagination, and delete', () async {
      final db = await testDatabase.db;
      final runId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('running'),
          type: ExerciseType.cardio,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
      );
      final cubit = ExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      addTearDown(cubit.close);

      // Empty state: notFound sets hasLoadedActiveCardioGoal without error.
      await cubit.getActiveCardioGoal();
      expect(cubit.state.hasLoadedActiveCardioGoal, isTrue);
      expect(cubit.state.activeCardioGoal, isNull);
      expect(cubit.state.activeCardioGoalError, isNull);
      expect(cubit.state.error, isNull);

      // Create first goal -> refreshes active and list.
      final created1 = await cubit.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('First 5K'),
          mode: CardioBaseMode.units,
          targetQuantity: 5000,
          targetDurationSecs: 1500,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(created1, isTrue);
      expect(cubit.state.activeCardioGoal?.name, 'First 5K');
      expect(cubit.state.cardioGoals, hasLength(1));
      expect(cubit.state.isLoading, isFalse);

      final goal1Id = cubit.state.activeCardioGoal!.id;

      // Update goal.
      final updated = await cubit.updateCardioGoal(
        goal1Id,
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('Fast 5K'),
          mode: CardioBaseMode.units,
          targetQuantity: 5000,
          targetDurationSecs: 1350,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(updated, isTrue);
      expect(cubit.state.activeCardioGoal?.name, 'Fast 5K');
      expect(cubit.state.activeCardioGoal?.targetDurationSecs, 1350);

      // Complete goal -> clears activeCardioGoal and moves to completed history.
      final completed = await cubit.completeCardioGoal(goal1Id);
      expect(completed, isTrue);
      expect(cubit.state.activeCardioGoal, isNull);
      expect(cubit.state.hasLoadedActiveCardioGoal, isTrue);
      expect(cubit.state.cardioGoals.single.status, ProgressStatus.completed);
      expect(cubit.state.cardioGoals.single.completedAt, isNotNull);

      // Create 2 more goals (across 2 cardio exercises so both remain active)
      // to verify pagination and active-goal fallback on delete.
      final rowId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('rowing'),
          type: ExerciseType.cardio,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
      );
      await cubit.createCardioGoal(
        CardioGoalInput(
          exerciseId: rowId,
          name: const Nullable('Endurance 30m'),
          mode: CardioBaseMode.time,
          targetQuantity: 0,
          targetDurationSecs: 1800,
          startDate: DateTime(2026, 11, 2),
        ),
      );
      await cubit.createCardioGoal(
        CardioGoalInput(
          exerciseId: runId,
          name: const Nullable('10K Challenge'),
          mode: CardioBaseMode.units,
          targetQuantity: 10000,
          targetDurationSecs: 3000,
          startDate: DateTime(2026, 11, 3),
        ),
      );

      await cubit.getCardioGoals(limit: 2, offset: 0);
      expect(cubit.state.cardioGoals, hasLength(2));
      expect(cubit.state.cardioGoalPagination.total, 3);
      expect(cubit.state.cardioGoalPagination.limit, 2);
      expect(cubit.state.cardioGoalPagination.offset, 0);

      await cubit.getCardioGoals(limit: 2, offset: 2);
      expect(cubit.state.cardioGoals, hasLength(3));
      expect(cubit.state.cardioGoalPagination.offset, 2);

      // Delete active goal -> refreshes active to the remaining in-progress goal.
      final activeId = cubit.state.activeCardioGoal!.id;
      final deleted = await cubit.deleteCardioGoal(activeId);
      expect(deleted, isTrue);
      expect(cubit.state.cardioGoalPagination.total, 2);
      expect(cubit.state.activeCardioGoal?.name, 'Endurance 30m');
    });

    test('emits error state on invalid cardio goal mutation', () async {
      final cubit = ExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      addTearDown(cubit.close);

      final result = await cubit.createCardioGoal(
        CardioGoalInput(
          exerciseId: 999999,
          mode: CardioBaseMode.units,
          targetQuantity: 5000,
          targetDurationSecs: 0,
          startDate: DateTime(2026, 11, 1),
        ),
      );
      expect(result, isFalse);
      expect(cubit.state.error, isNotNull);
      expect(cubit.state.errorGoalType, ExerciseType.cardio);
      expect(cubit.state.cardioGoalsError, isNull);
      expect(cubit.state.error?.type, SingleErrorTypes.notFound.name);
      expect(cubit.state.isLoading, isFalse);

      // Switching away from cardio cancels and clears the cardio mutation error.
      cubit.cancelGoalRequests(ExerciseType.cardio);
      expect(cubit.state.error, isNull);
      expect(cubit.state.errorGoalType, isNull);

      // Retrying the same failing mutation clears error first so Bloc listeners
      // receive a new non-null error transition on repeated identical failures.
      final emittedErrors = <ErrorState?>[];
      final sub = cubit.stream.listen((s) => emittedErrors.add(s.error));
      addTearDown(sub.cancel);
      final retryFailure = await cubit.deleteCardioGoal(999999);
      expect(retryFailure, isFalse);
      final repeatFailure = await cubit.deleteCardioGoal(999999);
      expect(repeatFailure, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(
        emittedErrors.where((e) => e == null).length,
        greaterThanOrEqualTo(2),
      );
      expect(
        emittedErrors.where((e) => e != null).length,
        greaterThanOrEqualTo(2),
      );
      expect(cubit.state.errorGoalType, ExerciseType.cardio);

      // Cross-tab strength goal load also clears a stale cardio mutation error.
      await cubit.getStrengthGoals();
      expect(cubit.state.error, isNull);
      expect(cubit.state.errorGoalType, isNull);
    });

    test(
      'tracks request IDs so latest overlapping cardio goal queries win',
      () async {
        final db = await testDatabase.db;
        final runId = await insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: uniqueName('running'),
            type: ExerciseType.cardio,
          ),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'm',
          ),
        );
        final rowId = await insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: uniqueName('rowing'),
            type: ExerciseType.cardio,
          ),
          details: const CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'm',
          ),
        );
        final repo = ExerciseRecordRepository.create();
        await repo.createCardioGoal(
          CardioGoalInput(
            exerciseId: runId,
            name: const Nullable('Run Goal'),
            mode: CardioBaseMode.units,
            targetQuantity: 5000,
            targetDurationSecs: 0,
            startDate: DateTime(2026, 11, 1),
          ),
        );
        await repo.createCardioGoal(
          CardioGoalInput(
            exerciseId: rowId,
            name: const Nullable('Row Goal'),
            mode: CardioBaseMode.time,
            targetQuantity: 0,
            targetDurationSecs: 1200,
            startDate: DateTime(2026, 11, 2),
          ),
        );

        final cubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
        addTearDown(cubit.close);

        final active1 = cubit.getActiveCardioGoal(exerciseId: runId);
        final active2 = cubit.getActiveCardioGoal(exerciseId: rowId);
        final list1 = cubit.getCardioGoals(exerciseId: runId);
        final list2 = cubit.getCardioGoals(exerciseId: rowId);

        expect(cubit.state.activeCardioGoalRequestId, 2);
        expect(cubit.state.cardioGoalsRequestId, 2);

        await Future.wait([active1, active2, list1, list2]);

        expect(cubit.state.activeCardioGoal?.name, 'Row Goal');
        expect(cubit.state.cardioGoals.map((g) => g.name), ['Row Goal']);
        expect(cubit.state.cardioGoalPagination.exerciseId, rowId);
      },
    );

    test('cancelGoalRequests invalidates in-flight fetches and clears stale tab errors', () async {
      final cubit = _SeedableExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      addTearDown(cubit.close);

      final inFlightActive = cubit.getActiveStrengthGoal();
      final inFlightList = cubit.getStrengthGoals();
      expect(cubit.state.isLoadingActiveGoal, isTrue);
      expect(cubit.state.isLoadingGoals, isTrue);

      cubit.cancelGoalRequests(ExerciseType.strength);
      expect(cubit.state.isLoadingActiveGoal, isFalse);
      expect(cubit.state.isLoadingGoals, isFalse);
      expect(cubit.state.activeGoalRequestId, 2);
      expect(cubit.state.goalsRequestId, 2);

      await Future.wait([inFlightActive, inFlightList]);
      expect(cubit.state.hasLoadedActiveGoal, isFalse);
      expect(cubit.state.error, isNull);

      // Stale strength error is cleared when switching away from strength.
      const strengthError = ErrorState(
        type: 'operationFailure',
        description: 'Strength failed',
      );
      cubit.seed(
        cubit.state.copyWith(
          goalsError: const Nullable(strengthError),
          error: const Nullable(strengthError),
        ),
      );
      cubit.cancelGoalRequests(ExerciseType.strength);
      expect(cubit.state.error, isNull);
    });

    test('goal loaders clear stale cross-tab errors while preserving same-tab sibling errors', () async {
      final cubit = _SeedableExerciseRecordCubit(
        exerciseRecordRepository: ExerciseRecordRepository.create(),
      );
      addTearDown(cubit.close);

      // Cross-tab error from strength goals is cleared when cardio goals load.
      const strengthError = ErrorState(
        type: 'operationFailure',
        description: 'Strength goals failed',
      );
      cubit.seed(
        cubit.state.copyWith(
          goalsError: const Nullable(strengthError),
          error: const Nullable(strengthError),
        ),
      );
      await cubit.getCardioGoals();
      expect(cubit.state.error, isNull);

      // Same-tab sibling error (activeCardioGoalError) is preserved when
      // getCardioGoals succeeds.
      const activeCardioError = ErrorState(
        type: 'operationFailure',
        description: 'Active cardio failed',
      );
      cubit.seed(
        cubit.state.copyWith(
          activeCardioGoalError: const Nullable(activeCardioError),
          error: const Nullable(activeCardioError),
        ),
      );
      await cubit.getCardioGoals();
      expect(cubit.state.error, activeCardioError);

      // Cross-tab cardio error is cleared when strength goals load.
      await cubit.getStrengthGoals();
      expect(cubit.state.error, isNull);
    });

    test('cardio save while scoped load is in-flight preserves exercise scope', () async {
      final db = await testDatabase.db;
      final runId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('scoped_run'),
          type: ExerciseType.cardio,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
      );
      final cycleId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: uniqueName('other_cycle'),
          type: ExerciseType.cardio,
        ),
        details: const CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'km',
        ),
      );
      final repo = ExerciseRecordRepository.create();
      // Seed a newer record for another exercise.
      await repo.createCardioExerciseRecord(
        CardioExerciseRecordInput(
          exerciseId: cycleId,
          mode: CardioBaseMode.time,
          quantity: 20,
          durationSecs: 2400,
          recordDate: DateTime(2026, 12, 10),
        ),
      );

      final cubit = ExerciseRecordCubit(exerciseRecordRepository: repo);
      addTearDown(cubit.close);

      // Previous screen left global scope in state.
      await cubit.getCardioExerciseRecords(pagination: const PageRequest());
      await cubit.getLatestCardioExerciseRecord();
      expect(cubit.state.cardioRecordPagination.exerciseId, isNull);
      expect(cubit.state.latestCardioExerciseId, isNull);

      // Open scoped screen and start initial queries without awaiting.
      final pendingHistory = cubit.getCardioExerciseRecords(
        exerciseId: runId,
        dateRange: (DateTime(2026, 11, 1), DateTime(2026, 12, 31)),
        pagination: const PageRequest(limit: 1000),
      );
      final pendingLatest = cubit.getLatestCardioExerciseRecord(
        exerciseId: runId,
      );

      // Save a backdated record for runId while initial queries are in-flight.
      final created = await cubit.createCardioExerciseRecord(
        CardioExerciseRecordInput(
          exerciseId: runId,
          mode: CardioBaseMode.units,
          quantity: 5000,
          durationSecs: 1500,
          recordDate: DateTime(2026, 11, 15),
        ),
      );
      await Future.wait([pendingHistory, pendingLatest]);

      expect(created, isNotNull);
      expect(cubit.state.cardioRecordPagination.exerciseId, runId);
      expect(cubit.state.cardioRecords, hasLength(1));
      expect(cubit.state.cardioRecords.single.id, created!.id);
      expect(cubit.state.latestCardioExerciseId, runId);
      expect(cubit.state.latestCardioRecord?.id, created.id);

      // Deleting while latest is still loading must refresh latest.
      final reloadLatest = cubit.getLatestCardioExerciseRecord(
        exerciseId: runId,
      );
      final deleted = await cubit.deleteCardioExerciseRecord(
        created.id,
        exerciseId: runId,
      );
      await reloadLatest;
      expect(deleted, isTrue);
      expect(cubit.state.cardioRecords, isEmpty);
      expect(cubit.state.latestCardioRecord, isNull);
    });
  });
}

class _SeedableExerciseRecordCubit extends ExerciseRecordCubit {
  _SeedableExerciseRecordCubit({required super.exerciseRecordRepository});

  void seed(ExerciseRecordState next) => emit(next);
}
