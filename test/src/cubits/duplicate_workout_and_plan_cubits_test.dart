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

import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/states/workout_plan_state.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    await testDatabase.clearWorkoutPlanTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  test('WorkoutCubit.duplicateWorkout refreshes matching list in background, hands off prefetched DTO without skeleton flash, and leaves state clean on error', () async {
    final db = await testDatabase.db;
    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Pull Day',
        difficulty: Difficulty.intermediate,
      ).toMap(),
    );

    final cubit = WorkoutCubit(workoutRepository: WorkoutRepository.create());
    addTearDown(cubit.close);

    await cubit.getWorkouts();
    await cubit.getWorkout(sourceId);
    expect(cubit.state.selectedWorkout?.id, sourceId);

    final okOutcome = await cubit.duplicateWorkout(sourceId);
    expect(okOutcome.value, isNotNull);
    expect(okOutcome.errorMessage, isNull);
    expect(okOutcome.value!.name, '(Duplicated) Pull Day');
    // selectedWorkout remains the source workout while navigating away
    expect(cubit.state.selectedWorkout?.id, sourceId);

    // Background list refresh completes
    await cubit.stream.firstWhere(
      (s) => !s.isLoading && s.workouts.any((w) => w.id == okOutcome.value!.id),
    );
    expect(cubit.state.error, isNull);

    // One-shot prefetch handoff: getWorkout emits immediately without isDetailLoading
    final emitted = <WorkoutState>[];
    final sub = cubit.stream.listen(emitted.add);
    addTearDown(sub.cancel);

    await cubit.getWorkout(okOutcome.value!.id);
    expect(emitted.any((s) => s.isDetailLoading), isFalse);
    expect(cubit.state.selectedWorkout?.id, okOutcome.value!.id);

    // Subsequent refresh hits DB normally
    emitted.clear();
    await cubit.getWorkout(okOutcome.value!.id, refresh: true);
    expect(cubit.state.selectedWorkout?.id, okOutcome.value!.id);

    final errOutcome = await cubit.duplicateWorkout(
      sourceId,
      name: '(Duplicated) Pull Day',
    );
    expect(errOutcome.value, isNull);
    expect(errOutcome.errorMessage, isNotNull);
    // Modal handles error inline without polluting cubit state.error
    expect(cubit.state.error, isNull);
    expect(cubit.state.selectedWorkout?.id, okOutcome.value!.id);
  });

  test('WorkoutCubit.duplicateWorkout skips list refresh when list is unloaded or filtered out', () async {
    final db = await testDatabase.db;
    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'System Cardio',
        difficulty: Difficulty.beginner,
        editorType: EditorType.cardio,
        createdBy: CreatedBy.system,
        isFavorite: true,
      ).toMap(),
    );

    final cubit = WorkoutCubit(workoutRepository: WorkoutRepository.create());
    addTearDown(cubit.close);

    // Cold list (workoutsRequestId == 0): should not trigger a list query
    final coldOutcome = await cubit.duplicateWorkout(sourceId);
    expect(coldOutcome.value, isNotNull);
    await pumpEventQueue();
    expect(cubit.state.workoutsRequestId, 0);
    expect(cubit.state.workouts, isEmpty);

    // Filtered out by isFavorite: true (duplicates always reset isFavorite to false)
    await cubit.getWorkouts(type: ExerciseType.cardio, isFavorite: true);
    final reqIdBefore = cubit.state.workoutsRequestId;
    final favOutcome = await cubit.duplicateWorkout(
      sourceId,
      name: 'My Cardio Copy',
    );
    expect(favOutcome.value, isNotNull);
    await pumpEventQueue();
    expect(cubit.state.workoutsRequestId, reqIdBefore);
  });

  test('WorkoutPlanCubit.duplicateWorkoutPlan refreshes matching list in background, hands off prefetched DTO without skeleton flash, and leaves state clean on error', () async {
    final db = await testDatabase.db;
    final sourceId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'PPL Plan',
        difficulty: Difficulty.intermediate,
      ).toMap(),
    );

    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    addTearDown(cubit.close);

    await cubit.getWorkoutPlans();
    await cubit.getWorkoutPlan(sourceId);
    expect(cubit.state.selectedWorkoutPlan?.id, sourceId);

    final okOutcome = await cubit.duplicateWorkoutPlan(sourceId);
    expect(okOutcome.value, isNotNull);
    expect(okOutcome.errorMessage, isNull);
    expect(okOutcome.value!.name, '(Duplicated) PPL Plan');
    expect(cubit.state.selectedWorkoutPlan?.id, sourceId);

    await cubit.stream.firstWhere(
      (s) =>
          !s.isLoading &&
          s.workoutPlans.any((p) => p.id == okOutcome.value!.id),
    );
    expect(cubit.state.error, isNull);

    // One-shot prefetch handoff
    final emitted = <WorkoutPlanState>[];
    final sub = cubit.stream.listen(emitted.add);
    addTearDown(sub.cancel);

    await cubit.getWorkoutPlan(okOutcome.value!.id);
    expect(emitted.any((s) => s.isDetailLoading), isFalse);
    expect(cubit.state.selectedWorkoutPlan?.id, okOutcome.value!.id);

    final errOutcome = await cubit.duplicateWorkoutPlan(
      sourceId,
      name: '(Duplicated) PPL Plan',
    );
    expect(errOutcome.value, isNull);
    expect(errOutcome.errorMessage, isNotNull);
    expect(cubit.state.error, isNull);
    expect(cubit.state.selectedWorkoutPlan?.id, okOutcome.value!.id);
  });

  test('WorkoutPlanCubit.duplicateWorkoutPlan skips list refresh when list is unloaded or filtered out', () async {
    final db = await testDatabase.db;
    final sourceId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'System Plan',
        difficulty: Difficulty.beginner,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    addTearDown(cubit.close);

    final coldOutcome = await cubit.duplicateWorkoutPlan(sourceId);
    expect(coldOutcome.value, isNotNull);
    await pumpEventQueue();
    expect(cubit.state.plansRequestId, 0);
    expect(cubit.state.workoutPlans, isEmpty);

    await cubit.getWorkoutPlans(createdBy: CreatedBy.system);
    final reqIdBefore = cubit.state.plansRequestId;
    final filteredOutcome = await cubit.duplicateWorkoutPlan(
      sourceId,
      name: 'User Copy',
    );
    expect(filteredOutcome.value, isNotNull);
    await pumpEventQueue();
    expect(cubit.state.plansRequestId, reqIdBefore);
  });

  test('WorkoutCubit silent background refresh preserves list on error, clears prefetch on invalidation, and refreshes on LIKE wildcards', () async {
    final db = await testDatabase.db;
    final sourceId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Push Day',
        difficulty: Difficulty.intermediate,
      ).toMap(),
    );

    final cubit = WorkoutCubit(workoutRepository: WorkoutRepository.create());
    addTearDown(cubit.close);

    await cubit.getWorkouts();
    expect(cubit.state.workouts, hasLength(1));

    // clearPrefetchedWorkout forces next getWorkout to emit isDetailLoading (DB read)
    final dup1 = await cubit.duplicateWorkout(sourceId);
    expect(dup1.value, isNotNull);
    cubit.clearPrefetchedWorkout();
    final emittedAfterClear = <WorkoutState>[];
    final sub1 = cubit.stream.listen(emittedAfterClear.add);
    addTearDown(sub1.cancel);
    await cubit.getWorkout(dup1.value!.id);
    expect(emittedAfterClear.any((s) => s.isDetailLoading), isTrue);

    // User-initiated getWorkouts clears unconsumed prefetch
    final dup2 = await cubit.duplicateWorkout(sourceId);
    expect(dup2.value, isNotNull);
    await cubit.getWorkouts();
    final emittedAfterReload = <WorkoutState>[];
    final sub2 = cubit.stream.listen(emittedAfterReload.add);
    addTearDown(sub2.cancel);
    await cubit.getWorkout(dup2.value!.id);
    expect(emittedAfterReload.any((s) => s.isDetailLoading), isTrue);

    // LIKE wildcard in query.name must not skip background refresh
    await cubit.getWorkouts(name: 'Push%Day');
    final reqIdBeforeWildcard = cubit.state.workoutsRequestId;
    final dup3 = await cubit.duplicateWorkout(sourceId);
    expect(dup3.value, isNotNull);
    await pumpEventQueue();
    expect(cubit.state.workoutsRequestId, greaterThan(reqIdBeforeWildcard));

    // Silent background refresh fails: outcome succeeds, error stays null, existing list preserved
    final countBeforeFail = cubit.state.workouts.length;
    final reqIdBeforeFail = cubit.state.workoutsRequestId;
    await db.insert(Workout.table, {
      ...Workout.create(
        name: 'Push Corrupt Day',
        difficulty: Difficulty.beginner,
      ).toMap(),
      'created_at': 'bad',
    });
    final dup4 = await cubit.duplicateWorkout(sourceId);
    expect(dup4.value, isNotNull);
    await pumpEventQueue();
    expect(cubit.state.workoutsRequestId, greaterThan(reqIdBeforeFail));
    expect(cubit.state.error, isNull);
    expect(cubit.state.workouts, hasLength(countBeforeFail));
    expect(cubit.state.pendingWorkoutsQuery, isNull);
  });

  test('WorkoutPlanCubit silent background refresh preserves list on error, clears prefetch on invalidation, and refreshes on LIKE wildcards', () async {
    final db = await testDatabase.db;
    final sourceId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'Push Plan',
        difficulty: Difficulty.intermediate,
      ).toMap(),
    );

    final cubit = WorkoutPlanCubit(
      workoutPlanRepository: WorkoutPlanRepository.create(),
    );
    addTearDown(cubit.close);

    await cubit.getWorkoutPlans();
    expect(cubit.state.workoutPlans, hasLength(1));

    final dup1 = await cubit.duplicateWorkoutPlan(sourceId);
    expect(dup1.value, isNotNull);
    cubit.clearPrefetchedWorkoutPlan();
    final emittedAfterClear = <WorkoutPlanState>[];
    final sub1 = cubit.stream.listen(emittedAfterClear.add);
    addTearDown(sub1.cancel);
    await cubit.getWorkoutPlan(dup1.value!.id);
    expect(emittedAfterClear.any((s) => s.isDetailLoading), isTrue);

    final dup2 = await cubit.duplicateWorkoutPlan(sourceId);
    expect(dup2.value, isNotNull);
    await cubit.getWorkoutPlans();
    final emittedAfterReload = <WorkoutPlanState>[];
    final sub2 = cubit.stream.listen(emittedAfterReload.add);
    addTearDown(sub2.cancel);
    await cubit.getWorkoutPlan(dup2.value!.id);
    expect(emittedAfterReload.any((s) => s.isDetailLoading), isTrue);

    await cubit.getWorkoutPlans(name: 'Push%Plan');
    final reqIdBeforeWildcard = cubit.state.plansRequestId;
    final dup3 = await cubit.duplicateWorkoutPlan(sourceId);
    expect(dup3.value, isNotNull);
    await pumpEventQueue();
    expect(cubit.state.plansRequestId, greaterThan(reqIdBeforeWildcard));

    final countBeforeFail = cubit.state.workoutPlans.length;
    final reqIdBeforeFail = cubit.state.plansRequestId;
    await db.insert(WorkoutPlan.table, {
      ...WorkoutPlan.create(
        name: 'Push Corrupt Plan',
        difficulty: Difficulty.beginner,
      ).toMap(),
      'created_at': 'bad',
    });
    final dup4 = await cubit.duplicateWorkoutPlan(sourceId);
    expect(dup4.value, isNotNull);
    await pumpEventQueue();
    expect(cubit.state.plansRequestId, greaterThan(reqIdBeforeFail));
    expect(cubit.state.error, isNull);
    expect(cubit.state.workoutPlans, hasLength(countBeforeFail));
    expect(cubit.state.pendingWorkoutPlansQuery, isNull);
  });
}
