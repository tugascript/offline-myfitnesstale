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
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/complex_set_exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/complex_set_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/standard_set_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:sqflite/sqflite.dart';

import '../../support/test_database.dart';
import '../../support/workout_test_fixtures.dart';

void main() {
  group('DTO target resolution helpers', () {
    const mainExerciseId = 10;
    const optionWithOwnTargetId = 20;
    const optionWithoutOwnTargetId = 30;

    const exercise = WorkoutSetExerciseDto(
      id: 1,
      position: 1,
      minReps: 8,
      maxReps: 12,
      exerciseId: mainExerciseId,
      toMaxReps: false,
      targets: [
        WorkoutSetExerciseTargetDto(
          id: 1,
          workoutSetExerciseId: 1,
          exerciseId: mainExerciseId,
          targetReps: 10,
          targetWeight: 80000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetDto(
          id: 2,
          workoutSetExerciseId: 1,
          exerciseId: mainExerciseId,
          setNumber: 1,
          targetReps: 8,
          targetWeight: 90000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetDto(
          id: 3,
          workoutSetExerciseId: 1,
          exerciseId: optionWithOwnTargetId,
          targetReps: 12,
          targetWeight: 32000,
          effectiveFrom: 1700000000,
        ),
      ],
    );

    test('resolveTarget resolves per-set, default fallback, option own target, and option reps-only fallback', () {
      // Main exercise exact per-set match.
      expect(exercise.resolveTarget(setNumber: 1), (
        targetReps: 8,
        targetWeight: 90000,
        effectiveFrom: 1700000000,
      ));

      // Main exercise falls back to default (setNumber: null) for Set 2.
      expect(exercise.resolveTarget(setNumber: 2), (
        targetReps: 10,
        targetWeight: 80000,
        effectiveFrom: 1700000000,
      ));

      // Option with own target returns its own reps + weight.
      expect(
        exercise.resolveTarget(exerciseId: optionWithOwnTargetId, setNumber: 1),
        (targetReps: 12, targetWeight: 32000, effectiveFrom: 1700000000),
      );

      // Option without own target falls back to main exercise targetReps with targetWeight: null.
      expect(
        exercise.resolveTarget(
          exerciseId: optionWithoutOwnTargetId,
          setNumber: 1,
        ),
        (targetReps: 8, targetWeight: null, effectiveFrom: 1700000000),
      );
      expect(
        exercise.resolveTarget(
          exerciseId: optionWithoutOwnTargetId,
          setNumber: 2,
        ),
        (targetReps: 10, targetWeight: null, effectiveFrom: 1700000000),
      );

      // No targets returns null.
      expect(
        exercise.copyWith(targets: const Nullable(null)).resolveTarget(),
        isNull,
      );
    });

    test('resolveTarget breaks multi-timestamp ties consistently by effectiveFrom then id', () {
      const multiTimestamp = WorkoutSetExerciseDto(
        id: 1,
        position: 1,
        minReps: 8,
        maxReps: 12,
        exerciseId: mainExerciseId,
        toMaxReps: false,
        targets: [
          WorkoutSetExerciseTargetDto(
            id: 2,
            workoutSetExerciseId: 1,
            exerciseId: mainExerciseId,
            setNumber: 1,
            targetReps: 8,
            targetWeight: 95000,
            effectiveFrom: 1700100000,
          ),
          WorkoutSetExerciseTargetDto(
            id: 1,
            workoutSetExerciseId: 1,
            exerciseId: mainExerciseId,
            setNumber: 1,
            targetReps: 8,
            targetWeight: 85000,
            effectiveFrom: 1700000000,
          ),
          WorkoutSetExerciseTargetDto(
            id: 4,
            workoutSetExerciseId: 1,
            exerciseId: mainExerciseId,
            targetReps: 10,
            targetWeight: 82500,
            effectiveFrom: 1700100000,
          ),
          WorkoutSetExerciseTargetDto(
            id: 3,
            workoutSetExerciseId: 1,
            exerciseId: mainExerciseId,
            targetReps: 10,
            targetWeight: 75000,
            effectiveFrom: 1700000000,
          ),
        ],
      );

      expect(multiTimestamp.resolveTarget(setNumber: 1), (
        targetReps: 8,
        targetWeight: 95000,
        effectiveFrom: 1700100000,
      ));
      expect(multiTimestamp.resolveTarget(setNumber: 2), (
        targetReps: 10,
        targetWeight: 82500,
        effectiveFrom: 1700100000,
      ));
    });

    test('WorkoutSetDto.hasTargets reflects child exercise targets', () {
      const emptySet = WorkoutSetDto(
        id: 1,
        position: 1,
        setType: WorkoutSetType.standard,
        minSets: 3,
        recommendedRestSecs: 90,
        totalExercises: 1,
        totalReps: 30,
      );
      expect(emptySet.hasTargets, isFalse);
      expect(
        emptySet.copyWith(exercises: const Nullable([exercise])).hasTargets,
        isTrue,
      );
    });
  });

  group('WorkoutCubit targets & history', () {
    final testDatabase = TestDatabase();
    final workoutRepository = WorkoutRepository.create();
    int seedCounter = 0;

    String uniqueName(String prefix) => '$prefix-${seedCounter++}';

    Future<int> createStrengthExercise(Database db) =>
        createTestStrengthExercise(db, name: uniqueName('strength'));

    Future<int> createWorkout(
      Database db, {
      EditorType editorType = EditorType.basic,
    }) => createTestWorkout(
      db,
      name: uniqueName('workout'),
      editorType: editorType,
    );

    setUpAll(() => testDatabase.initialize());
    tearDown(() => testDatabase.clearWorkoutTables());
    tearDownAll(() => testDatabase.destroy());

    test('batchUpsertBasicWorkoutSets and batchUpsertComplexWorkoutSets forward targets and hydrate selectedWorkout', () async {
      final db = await testDatabase.db;
      final basicWorkoutId = await createWorkout(
        db,
        editorType: EditorType.basic,
      );
      final complexWorkoutId = await createWorkout(
        db,
        editorType: EditorType.advanced,
      );
      final exA = await createStrengthExercise(db);
      final exB = await createStrengthExercise(db);

      final cubit = WorkoutCubit(workoutRepository: workoutRepository);
      addTearDown(cubit.close);

      await cubit.batchUpsertBasicWorkoutSets(
        workoutId: basicWorkoutId,
        sets: [
          StandardSetInput(
            minSets: 3,
            maxSets: 3,
            minReps: 8,
            maxReps: 12,
            toMaxReps: false,
            recommendedRestSecs: 90,
            maxRestSecs: 120,
            exerciseId: exA,
            targets: const [
              WorkoutSetExerciseTargetInput(
                targetReps: 10,
                targetWeight: 70000,
                effectiveFrom: 1700000000,
              ),
            ],
          ),
        ],
      );
      expect(cubit.state.error, isNull);
      expect(cubit.state.selectedWorkout?.id, basicWorkoutId);
      final basicTarget = cubit
          .state
          .selectedWorkout!
          .sets!
          .single
          .exercises!
          .single
          .targets!
          .single;
      expect(basicTarget.targetReps, 10);
      expect(basicTarget.targetWeight, 70000);

      await cubit.batchUpsertComplexWorkoutSets(
        workoutId: complexWorkoutId,
        sets: [
          ComplexSetInput(
            setType: WorkoutSetType.standard,
            position: 1,
            minSets: 2,
            recommendedRestSecs: 90,
            exercises: [
              ComplexSetExerciseInput(
                position: 1,
                exerciseId: exA,
                minReps: 8,
                toMaxReps: false,
                alternativeExerciseIds: {exB},
                targets: [
                  const WorkoutSetExerciseTargetInput(
                    setNumber: 1,
                    targetReps: 8,
                    targetWeight: 80000,
                    effectiveFrom: 1700000000,
                  ),
                  WorkoutSetExerciseTargetInput(
                    exerciseId: exB,
                    targetReps: 10,
                    targetWeight: 35000,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      expect(cubit.state.error, isNull);
      expect(cubit.state.selectedWorkout?.id, complexWorkoutId);
      expect(cubit.state.selectedWorkout!.sets!.single.hasTargets, isTrue);
      final complexTargets =
          cubit.state.selectedWorkout!.sets!.single.exercises!.single.targets!;
      expect(complexTargets, hasLength(2));
      expect(complexTargets[0].setNumber, 1);
      expect(complexTargets[1].exerciseId, exB);
    });

    test('upsertWorkoutTargets, deleteWorkoutTarget, getWorkoutSetExerciseTargetHistory, clearTargetHistory, and targetsAsOf', () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      final cubit = WorkoutCubit(workoutRepository: workoutRepository);
      addTearDown(cubit.close);

      await cubit.batchUpsertBasicWorkoutSets(
        workoutId: workoutId,
        sets: [
          StandardSetInput(
            minSets: 3,
            maxSets: 3,
            minReps: 8,
            maxReps: 10,
            toMaxReps: false,
            recommendedRestSecs: 90,
            maxRestSecs: 90,
            exerciseId: exId,
          ),
        ],
      );
      final setExerciseId =
          cubit.state.selectedWorkout!.sets!.single.exercises!.single.id;

      // Load empty history for setExerciseId.
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExerciseId,
      );
      expect(cubit.state.targetHistorySetExerciseId, setExerciseId);
      expect(cubit.state.targetHistory, isEmpty);
      expect(cubit.state.isLoadingTargetHistory, isFalse);

      // Watch emitted states to verify isSavingTargets toggles without flipping isLoading.
      final List<WorkoutState> emitted = [];
      final sub = cubit.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      final ok1 = await cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      expect(ok1, isTrue);
      expect(emitted.any((s) => s.isSavingTargets && !s.isLoading), isTrue);
      expect(cubit.state.isSavingTargets, isFalse);
      expect(cubit.state.selectedWorkout!.sets!.single.hasTargets, isTrue);
      expect(cubit.state.targetHistory, hasLength(1));

      // Append a newer target at t2.
      final ok2 = await cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 8,
            targetWeight: 70000,
            effectiveFrom: 1700200000,
          ),
        ],
      );
      expect(ok2, isTrue);
      expect(cubit.state.targetHistory, hasLength(2));
      expect(cubit.state.targetHistory.first.targetWeight, 70000);

      // targetsAsOf on refreshWorkoutSets resolves historical snapshot.
      await cubit.refreshWorkoutSets(workoutId, targetsAsOf: 1700100000);
      expect(
        cubit
            .state
            .selectedWorkout!
            .sets!
            .single
            .exercises!
            .single
            .targets!
            .single
            .targetWeight,
        60000,
      );
      await cubit.refreshWorkoutSets(workoutId, targetsAsOf: 1700200000);
      expect(
        cubit
            .state
            .selectedWorkout!
            .sets!
            .single
            .exercises!
            .single
            .targets!
            .single
            .targetWeight,
        70000,
      );

      // Invalid upsert returns false, sets error, clears isSavingTargets.
      final invalidOk = await cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            setNumber: 99,
            targetReps: 10,
            targetWeight: 60000,
          ),
        ],
      );
      expect(invalidOk, isFalse);
      expect(cubit.state.isSavingTargets, isFalse);
      expect(cubit.state.error, isNotNull);

      // Delete target refreshes selectedWorkout and targetHistory.
      final latestTargetId = cubit.state.targetHistory.first.id;
      final delOk = await cubit.deleteWorkoutTarget(
        workoutId: workoutId,
        targetId: latestTargetId,
      );
      expect(delOk, isTrue);
      expect(cubit.state.targetHistory, hasLength(1));
      expect(cubit.state.targetHistory.single.targetWeight, 60000);

      final delMissing = await cubit.deleteWorkoutTarget(
        workoutId: workoutId,
        targetId: 999999,
      );
      expect(delMissing, isFalse);
      expect(cubit.state.error, isNotNull);

      // clearTargetHistory resets state.
      cubit.clearTargetHistory();
      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistory, isEmpty);
      expect(cubit.state.isLoadingTargetHistory, isFalse);
    });

    test('getWorkoutSetExerciseTargetHistory drops stale responses when superseded or cleared', () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(
        db,
        editorType: EditorType.advanced,
      );
      final ex1 = await createStrengthExercise(db);
      final ex2 = await createStrengthExercise(db);

      final cubit = WorkoutCubit(workoutRepository: workoutRepository);
      addTearDown(cubit.close);

      await cubit.batchUpsertComplexWorkoutSets(
        workoutId: workoutId,
        sets: [
          ComplexSetInput(
            setType: WorkoutSetType.superSet,
            position: 1,
            minSets: 2,
            recommendedRestSecs: 90,
            exercises: [
              ComplexSetExerciseInput(
                position: 1,
                exerciseId: ex1,
                minReps: 8,
                toMaxReps: false,
                targets: const [
                  WorkoutSetExerciseTargetInput(
                    targetReps: 8,
                    targetWeight: 80000,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
              ComplexSetExerciseInput(
                position: 2,
                exerciseId: ex2,
                minReps: 12,
                toMaxReps: false,
                targets: const [
                  WorkoutSetExerciseTargetInput(
                    targetReps: 12,
                    targetWeight: 50000,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      final exercises = cubit.state.selectedWorkout!.sets!.single.exercises!;
      final setEx1Id = exercises[0].id;
      final setEx2Id = exercises[1].id;

      // Issue overlapping requests: f1 is superseded by f2 via targetHistoryRequestId.
      final f1 = cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setEx1Id,
      );
      final f2 = cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setEx2Id,
      );
      await Future.wait([f1, f2]);

      expect(cubit.state.targetHistorySetExerciseId, setEx2Id);
      expect(cubit.state.targetHistory, hasLength(1));
      expect(cubit.state.targetHistory.single.exerciseId, ex2);
      expect(cubit.state.isLoadingTargetHistory, isFalse);

      // clearTargetHistory invalidates an in-flight load.
      final f3 = cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setEx1Id,
      );
      cubit.clearTargetHistory();
      await f3;

      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistory, isEmpty);
      expect(cubit.state.isLoadingTargetHistory, isFalse);
    });

    test('upsertWorkoutTargets and deleteWorkoutTarget emit <= 2 states, guard concurrent saves, and clear hasTargets on last delete', () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      final cubit = WorkoutCubit(workoutRepository: workoutRepository);
      addTearDown(cubit.close);

      await cubit.batchUpsertBasicWorkoutSets(
        workoutId: workoutId,
        sets: [
          StandardSetInput(
            minSets: 2,
            maxSets: 2,
            minReps: 8,
            maxReps: 10,
            toMaxReps: false,
            recommendedRestSecs: 90,
            maxRestSecs: 90,
            exerciseId: exId,
          ),
        ],
      );
      final setExerciseId =
          cubit.state.selectedWorkout!.sets!.single.exercises!.single.id;
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExerciseId,
      );

      final List<WorkoutState> upsertEmissions = [];
      final sub = cubit.stream.listen(upsertEmissions.add);
      addTearDown(sub.cancel);

      final f1 = cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      // Concurrent save while isSavingTargets == true is rejected immediately.
      final f2 = cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 12,
            targetWeight: 65000,
            effectiveFrom: 1700100000,
          ),
        ],
      );
      expect(await f1, isTrue);
      expect(await f2, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(upsertEmissions, hasLength(2));
      expect(upsertEmissions.first.isSavingTargets, isTrue);
      expect(upsertEmissions.last.isSavingTargets, isFalse);
      expect(cubit.state.selectedWorkout!.sets!.single.hasTargets, isTrue);
      expect(cubit.state.targetHistory, hasLength(1));

      final targetId = cubit.state.targetHistory.single.id;
      final List<WorkoutState> deleteEmissions = [];
      final sub2 = cubit.stream.listen(deleteEmissions.add);
      addTearDown(sub2.cancel);

      final delOk = await cubit.deleteWorkoutTarget(
        workoutId: workoutId,
        targetId: targetId,
      );
      expect(delOk, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(deleteEmissions, hasLength(2));
      expect(deleteEmissions.first.isSavingTargets, isTrue);
      expect(deleteEmissions.last.isSavingTargets, isFalse);
      expect(cubit.state.selectedWorkout!.sets!.single.hasTargets, isFalse);
      expect(cubit.state.targetHistory, isEmpty);
    });

    test('getWorkout supports targetsAsOf, history pagination, and clears targetHistory on workout switch/delete/batchUpsert', () async {
      final db = await testDatabase.db;
      final workoutA = await createWorkout(db, editorType: EditorType.basic);
      final workoutB = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      final cubit = WorkoutCubit(workoutRepository: workoutRepository);
      addTearDown(cubit.close);

      await cubit.batchUpsertBasicWorkoutSets(
        workoutId: workoutA,
        sets: [
          StandardSetInput(
            minSets: 2,
            maxSets: 2,
            minReps: 8,
            maxReps: 10,
            toMaxReps: false,
            recommendedRestSecs: 90,
            maxRestSecs: 90,
            exerciseId: exId,
          ),
        ],
      );
      final setExA =
          cubit.state.selectedWorkout!.sets!.single.exercises!.single.id;

      await cubit.upsertWorkoutTargets(
        workoutId: workoutA,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExA,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700000000,
          ),
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExA,
            targetReps: 8,
            targetWeight: 70000,
            effectiveFrom: 1700200000,
          ),
        ],
      );

      // getWorkout(targetsAsOf:) resolves historical snapshot.
      await cubit.getWorkout(workoutA, targetsAsOf: 1700100000);
      expect(
        cubit
            .state
            .selectedWorkout!
            .sets!
            .single
            .exercises!
            .single
            .targets!
            .single
            .targetWeight,
        60000,
      );

      // Pagination on getWorkoutSetExerciseTargetHistory.
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExA,
        limit: 1,
        offset: 1,
      );
      expect(cubit.state.targetHistorySetExerciseId, setExA);
      expect(cubit.state.targetHistory, hasLength(1));
      expect(cubit.state.targetHistory.single.targetWeight, 60000);

      // Switching workout clears targetHistory.
      await cubit.getWorkout(workoutB);
      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistory, isEmpty);

      // batchUpsertBasicWorkoutSets clears targetHistory.
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExA,
      );
      expect(cubit.state.targetHistory, hasLength(2));
      await cubit.batchUpsertBasicWorkoutSets(
        workoutId: workoutA,
        sets: [
          StandardSetInput(
            minSets: 2,
            maxSets: 2,
            minReps: 8,
            maxReps: 10,
            toMaxReps: false,
            recommendedRestSecs: 90,
            maxRestSecs: 90,
            exerciseId: exId,
          ),
        ],
      );
      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistory, isEmpty);

      // deleteWorkout clears targetHistory.
      final setExA2 =
          cubit.state.selectedWorkout!.sets!.single.exercises!.single.id;
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExA2,
      );
      expect(cubit.state.targetHistorySetExerciseId, setExA2);
      await cubit.deleteWorkout(workoutA);
      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistory, isEmpty);
    });
  });
}
