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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_target_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/paginated_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/complex_set_exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/complex_set_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/standard_set_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/common.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/utils/result.dart';
import 'package:sqflite/sqflite.dart';

import '../../support/test_database.dart';
import '../../support/workout_test_fixtures.dart';

class _CountingWorkoutRepository implements WorkoutRepository {
  final WorkoutRepository _inner;
  int getActiveWorkoutTargetsCalls = 0;
  Completer<
    Result<
      Map<int, List<WorkoutSetExerciseTargetDto>>,
      ServiceError<SingleErrorTypes>
    >
  >?
  delayedActiveTargetsCompleter;

  _CountingWorkoutRepository(this._inner);

  @override
  Future<
    Result<
      Map<int, List<WorkoutSetExerciseTargetDto>>,
      ServiceError<SingleErrorTypes>
    >
  >
  getActiveWorkoutTargets({
    required int workoutId,
    int? version,
    int? targetsAsOf,
  }) {
    getActiveWorkoutTargetsCalls++;
    final completer = delayedActiveTargetsCompleter;
    if (completer != null) {
      delayedActiveTargetsCompleter = null;
      return completer.future;
    }
    return _inner.getActiveWorkoutTargets(
      workoutId: workoutId,
      version: version,
      targetsAsOf: targetsAsOf,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ProxyWorkoutRepository extends _CountingWorkoutRepository {
  final WorkoutRepository _delegate;
  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  Function(int workoutId, List<WorkoutSetExerciseTargetUpsertInput> targets)?
  onUpsert;
  Future<
    Result<
      Map<int, List<WorkoutSetExerciseTargetDto>>,
      ServiceError<SingleErrorTypes>
    >
  >
  Function()?
  onGetActiveTargets;
  Future<
    Result<
      PaginatedDto<WorkoutSetExerciseTargetDto, WorkoutSetExerciseTarget>,
      ServiceError<SingleErrorTypes>
    >
  >
  Function(int offset)?
  onGetHistory;

  _ProxyWorkoutRepository(this._delegate, _CountingWorkoutRepository counter)
    : _counter = counter,
      super(_delegate);

  final _CountingWorkoutRepository _counter;

  @override
  Future<
    Result<
      Map<int, List<WorkoutSetExerciseTargetDto>>,
      ServiceError<SingleErrorTypes>
    >
  >
  getActiveWorkoutTargets({
    required int workoutId,
    int? version,
    int? targetsAsOf,
  }) {
    if (onGetActiveTargets != null) {
      return onGetActiveTargets!();
    }
    return _counter.getActiveWorkoutTargets(
      workoutId: workoutId,
      version: version,
      targetsAsOf: targetsAsOf,
    );
  }

  @override
  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  upsertWorkoutTargets({
    required int workoutId,
    required List<WorkoutSetExerciseTargetUpsertInput> targets,
  }) {
    if (onUpsert != null) {
      return onUpsert!(workoutId, targets);
    }
    return _delegate.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: targets,
    );
  }

  @override
  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutTarget({
    required int workoutId,
    required int targetId,
  }) => _delegate.deleteWorkoutTarget(workoutId: workoutId, targetId: targetId);

  @override
  Future<
    Result<
      PaginatedDto<WorkoutSetExerciseTargetDto, WorkoutSetExerciseTarget>,
      ServiceError<SingleErrorTypes>
    >
  >
  getWorkoutSetExerciseTargetHistory({
    required int workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) {
    if (onGetHistory != null) {
      return onGetHistory!(offset);
    }
    return _delegate.getWorkoutSetExerciseTargetHistory(
      workoutSetExerciseId: workoutSetExerciseId,
      exerciseId: exerciseId,
      setNumber: setNumber,
      limit: limit,
      offset: offset,
    );
  }

  @override
  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>> getWorkout(
    int id, {
    int? version,
    int? targetsAsOf,
  }) => _delegate.getWorkout(id, version: version, targetsAsOf: targetsAsOf);
}

void main() {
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
      final complexTargets =
          cubit.state.selectedWorkout!.sets!.single.exercises!.single.targets!;
      expect(complexTargets, hasLength(2));
      expect(complexTargets[0].setNumber, 1);
      expect(complexTargets[1].exerciseId, exB);
    });

    test('upsertWorkoutTargets, deleteWorkoutTarget, and clearTargetHistory update state and errors', () async {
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

      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExerciseId,
      );
      expect(cubit.state.targetHistorySetExerciseId, setExerciseId);
      expect(cubit.state.targetHistory, isEmpty);
      expect(cubit.state.isLoadingTargetHistory, isFalse);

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
      expect(cubit.state.isSavingTargets, isFalse);
      expect(
        cubit.state.selectedWorkout!.sets!.single.exercises!.single.targets,
        isNotEmpty,
      );
      expect(cubit.state.targetHistory, hasLength(1));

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

      final targetId = cubit.state.targetHistory.single.id;
      final delOk = await cubit.deleteWorkoutTarget(
        workoutId: workoutId,
        targetId: targetId,
      );
      expect(delOk, isTrue);
      expect(cubit.state.targetHistory, isEmpty);

      final delMissing = await cubit.deleteWorkoutTarget(
        workoutId: workoutId,
        targetId: 999999,
      );
      expect(delMissing, isFalse);
      expect(cubit.state.error, isNotNull);

      cubit.clearTargetHistory();
      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistoryQuery, isNull);
      expect(cubit.state.targetHistory, isEmpty);
      expect(cubit.state.isLoadingTargetHistory, isFalse);
    });

    test('refreshWorkoutSets and getWorkout support targetsAsOf', () async {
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

      await cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700000000,
          ),
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            targetReps: 8,
            targetWeight: 70000,
            effectiveFrom: 1700200000,
          ),
        ],
      );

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

      await cubit.getWorkout(workoutId, targetsAsOf: 1700200000);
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

      final f3 = cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setEx1Id,
      );
      cubit.clearTargetHistory();
      await f3;

      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistory, isEmpty);
      expect(cubit.state.isLoadingTargetHistory, isFalse);
    });

    test('upsertWorkoutTargets and deleteWorkoutTarget emit <= 2 states and clear targets on last delete', () async {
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

      expect(
        await cubit.upsertWorkoutTargets(
          workoutId: workoutId,
          targets: [
            WorkoutSetExerciseTargetUpsertInput(
              workoutSetExerciseId: setExerciseId,
              targetReps: 10,
              targetWeight: 60000,
              effectiveFrom: 1700000000,
            ),
          ],
        ),
        isTrue,
      );
      await Future<void>.delayed(Duration.zero);
      expect(upsertEmissions, hasLength(2));
      expect(
        upsertEmissions.first.isSavingTargets &&
            !upsertEmissions.first.isLoading,
        isTrue,
      );
      expect(upsertEmissions.last.isSavingTargets, isFalse);
      expect(cubit.state.targetHistoryQuery?.total, 1);

      final targetId = cubit.state.targetHistory.single.id;
      final List<WorkoutState> deleteEmissions = [];
      final sub2 = cubit.stream.listen(deleteEmissions.add);
      addTearDown(sub2.cancel);

      expect(
        await cubit.deleteWorkoutTarget(
          workoutId: workoutId,
          targetId: targetId,
        ),
        isTrue,
      );
      await Future<void>.delayed(Duration.zero);
      expect(deleteEmissions, hasLength(2));
      expect(deleteEmissions.first.isSavingTargets, isTrue);
      expect(deleteEmissions.last.isSavingTargets, isFalse);
      expect(
        cubit.state.selectedWorkout!.sets!.single.exercises!.single.targets,
        isNull,
      );
      expect(cubit.state.targetHistory, isEmpty);
      expect(cubit.state.targetHistoryQuery?.total, 0);
    });

    test('concurrent upsertWorkoutTargets while isSavingTargets is true returns false', () async {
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
    });

    test('getWorkoutSetExerciseTargetHistory stores pagination total and clears on workout switch, batchUpsert, and delete', () async {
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

      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExA,
        exerciseId: exId,
        setNumber: const Nullable(null),
        limit: 1,
        offset: 1,
      );
      expect(cubit.state.targetHistorySetExerciseId, setExA);
      expect(
        cubit.state.targetHistoryQuery,
        WorkoutTargetHistoryQuery(
          workoutSetExerciseId: setExA,
          exerciseId: exId,
          filterBySetNumber: true,
          setNumber: null,
          limit: 1,
          offset: 1,
          total: 2,
        ),
      );
      expect(cubit.state.targetHistory, hasLength(1));
      expect(cubit.state.targetHistory.single.targetWeight, 60000);

      await cubit.getWorkout(workoutB);
      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistoryQuery, isNull);
      expect(cubit.state.targetHistory, isEmpty);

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
      expect(cubit.state.targetHistoryQuery, isNull);
      expect(cubit.state.targetHistory, isEmpty);

      final setExA2 =
          cubit.state.selectedWorkout!.sets!.single.exercises!.single.id;
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExA2,
      );
      expect(cubit.state.targetHistorySetExerciseId, setExA2);
      await cubit.deleteWorkout(workoutA);
      expect(cubit.state.targetHistorySetExerciseId, isNull);
      expect(cubit.state.targetHistoryQuery, isNull);
      expect(cubit.state.targetHistory, isEmpty);
    });

    test('concurrent filter/page change during upsertWorkoutTargets is not overwritten', () async {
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

      final saveFuture = cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExerciseId,
            setNumber: 1,
            targetReps: 8,
            targetWeight: 70000,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      final filterFuture = cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExerciseId,
        setNumber: const Nullable(2),
      );

      expect(await saveFuture, isTrue);
      await filterFuture;
      expect(cubit.state.targetHistoryQuery?.filterBySetNumber, isTrue);
      expect(cubit.state.targetHistoryQuery?.setNumber, 2);
      expect(cubit.state.targetHistory, isEmpty);
    });

    test(
      'batched upsert + clears triggers exactly one active targets refresh',
      () async {
        final db = await testDatabase.db;
        final workoutId = await createWorkout(db, editorType: EditorType.basic);
        final exId = await createStrengthExercise(db);

        await workoutRepository.batchUpsertWorkoutSets(
          workoutId: workoutId,
          inputs: [
            WorkoutSetUpsertInput(
              setType: WorkoutSetType.standard,
              minSets: 3,
              maxSets: 3,
              recommendedRestSecs: 90,
              position: 1,
              exercises: [
                WorkoutSetExerciseUpsertInput(
                  position: 1,
                  exerciseId: exId,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                ),
              ],
            ),
          ],
        );
        final seeded = (await workoutRepository.getWorkout(workoutId)).value;
        final setExerciseId = seeded.sets!.single.exercises!.single.id;
        await workoutRepository.upsertWorkoutTargets(
          workoutId: workoutId,
          targets: [
            WorkoutSetExerciseTargetUpsertInput(
              workoutSetExerciseId: setExerciseId,
              targetReps: 10,
              targetWeight: 60000,
              effectiveFrom: 1700000000,
            ),
            WorkoutSetExerciseTargetUpsertInput(
              workoutSetExerciseId: setExerciseId,
              setNumber: 1,
              targetReps: 8,
              targetWeight: 70000,
              effectiveFrom: 1700000000,
            ),
            WorkoutSetExerciseTargetUpsertInput(
              workoutSetExerciseId: setExerciseId,
              setNumber: 2,
              targetReps: 8,
              targetWeight: 72500,
              effectiveFrom: 1700000000,
            ),
          ],
        );

        final countingRepo = _CountingWorkoutRepository(workoutRepository);
        final fakeCubit = WorkoutCubit(workoutRepository: workoutRepository);
        addTearDown(fakeCubit.close);
        // Use a small delegate repository that forwards all methods to workoutRepository
        // while counting getActiveWorkoutTargets calls.
        final proxyRepo = _ProxyWorkoutRepository(
          workoutRepository,
          countingRepo,
        );
        final cubit = WorkoutCubit(workoutRepository: proxyRepo);
        addTearDown(cubit.close);

        await cubit.getWorkout(workoutId);
        expect(countingRepo.getActiveWorkoutTargetsCalls, 0);

        final ok = await cubit.upsertWorkoutTargets(
          workoutId: workoutId,
          targets: [
            WorkoutSetExerciseTargetUpsertInput(
              workoutSetExerciseId: setExerciseId,
              targetReps: 12,
              targetWeight: 62500,
            ),
            WorkoutSetExerciseTargetUpsertInput.clear(
              workoutSetExerciseId: setExerciseId,
              setNumber: 1,
            ),
            WorkoutSetExerciseTargetUpsertInput.clear(
              workoutSetExerciseId: setExerciseId,
              setNumber: 2,
            ),
          ],
        );
        expect(ok, isTrue);
        expect(countingRepo.getActiveWorkoutTargetsCalls, 1);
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
              .targetReps,
          12,
        );
      },
    );

    test('delayed active target refresh does not overwrite newer selection and preserves newer fields', () async {
      final db = await testDatabase.db;
      final workoutA = await createWorkout(db, editorType: EditorType.basic);
      final workoutB = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      for (final wId in [workoutA, workoutB]) {
        await workoutRepository.batchUpsertWorkoutSets(
          workoutId: wId,
          inputs: [
            WorkoutSetUpsertInput(
              setType: WorkoutSetType.standard,
              minSets: 2,
              maxSets: 2,
              recommendedRestSecs: 90,
              position: 1,
              exercises: [
                WorkoutSetExerciseUpsertInput(
                  position: 1,
                  exerciseId: exId,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                ),
              ],
            ),
          ],
        );
      }

      final aLoaded = (await workoutRepository.getWorkout(workoutA)).value;
      final setExA = aLoaded.sets!.single.exercises!.single.id;

      final countingRepo = _CountingWorkoutRepository(workoutRepository);
      final proxyRepo = _ProxyWorkoutRepository(
        workoutRepository,
        countingRepo,
      );
      final cubit = WorkoutCubit(workoutRepository: proxyRepo);
      addTearDown(cubit.close);

      await cubit.getWorkout(workoutA);

      // Delay getActiveWorkoutTargets while user switches to workoutB.
      final completer =
          Completer<
            Result<
              Map<int, List<WorkoutSetExerciseTargetDto>>,
              ServiceError<SingleErrorTypes>
            >
          >();
      countingRepo.delayedActiveTargetsCompleter = completer;

      final mutateFuture = cubit.upsertWorkoutTargets(
        workoutId: workoutA,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExA,
            targetReps: 10,
            targetWeight: 60000,
          ),
        ],
      );
      await cubit.getWorkout(workoutB);
      expect(cubit.state.selectedWorkout?.id, workoutB);

      completer.complete(ok(const {}));
      expect(await mutateFuture, isTrue);
      expect(cubit.state.selectedWorkout?.id, workoutB);

      // Now test preserving newer fields (e.g. isFavorite) when workoutA remains selected.
      await cubit.getWorkout(workoutA);
      final completer2 =
          Completer<
            Result<
              Map<int, List<WorkoutSetExerciseTargetDto>>,
              ServiceError<SingleErrorTypes>
            >
          >();
      countingRepo.delayedActiveTargetsCompleter = completer2;
      final mutateFuture2 = cubit.upsertWorkoutTargets(
        workoutId: workoutA,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExA,
            targetReps: 12,
            targetWeight: 65000,
          ),
        ],
      );
      // Simulate newer field update on workoutA while active target refresh is pending.
      cubit.emit(
        cubit.state.copyWith(
          selectedWorkout: Nullable(
            cubit.state.selectedWorkout!.copyWith(isFavorite: true),
          ),
        ),
      );
      final actualActive = await workoutRepository.getActiveWorkoutTargets(
        workoutId: workoutA,
      );
      completer2.complete(actualActive);
      expect(await mutateFuture2, isTrue);
      expect(cubit.state.selectedWorkout?.id, workoutA);
      expect(cubit.state.selectedWorkout?.isFavorite, isTrue);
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
            .targetReps,
        12,
      );
    });

    test(
      'deleting the sole row on page 2 reloads previous valid page 1',
      () async {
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

        await cubit.upsertWorkoutTargets(
          workoutId: workoutId,
          targets: [
            for (int i = 0; i < kDefaultLimit + 1; i++)
              WorkoutSetExerciseTargetUpsertInput(
                workoutSetExerciseId: setExerciseId,
                targetReps: 10,
                targetWeight: 50000 + i * 1000,
                effectiveFrom: 1700000000 + i * 1000,
              ),
          ],
        );

        await cubit.getWorkoutSetExerciseTargetHistory(
          workoutSetExerciseId: setExerciseId,
          limit: kDefaultLimit,
          offset: kDefaultLimit,
        );
        expect(cubit.state.targetHistory, hasLength(1));
        expect(cubit.state.targetHistoryQuery?.offset, kDefaultLimit);
        expect(cubit.state.targetHistoryQuery?.total, kDefaultLimit + 1);

        final solePage2Id = cubit.state.targetHistory.single.id;
        final delOk = await cubit.deleteWorkoutTarget(
          workoutId: workoutId,
          targetId: solePage2Id,
        );
        expect(delOk, isTrue);
        expect(cubit.state.targetHistoryQuery?.offset, 0);
        expect(cubit.state.targetHistoryQuery?.total, kDefaultLimit);
        expect(cubit.state.targetHistory, hasLength(kDefaultLimit));
      },
    );

    test('delayed active target refresh does not overwrite same-version historical targetsAsOf load', () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 2,
            maxSets: 2,
            recommendedRestSecs: 90,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                exerciseId: exId,
                minReps: 8,
                maxReps: 10,
                toMaxReps: false,
              ),
            ],
          ),
        ],
      );

      final loaded = (await workoutRepository.getWorkout(workoutId)).value;
      final setExId = loaded.sets!.single.exercises!.single.id;
      await workoutRepository.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 8,
            targetWeight: 50000,
            effectiveFrom: 1700000000,
          ),
        ],
      );

      final countingRepo = _CountingWorkoutRepository(workoutRepository);
      final proxyRepo = _ProxyWorkoutRepository(
        workoutRepository,
        countingRepo,
      );
      final cubit = WorkoutCubit(workoutRepository: proxyRepo);
      addTearDown(cubit.close);

      await cubit.getWorkout(workoutId);

      final completer =
          Completer<
            Result<
              Map<int, List<WorkoutSetExerciseTargetDto>>,
              ServiceError<SingleErrorTypes>
            >
          >();
      countingRepo.delayedActiveTargetsCompleter = completer;

      final mutateFuture = cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 12,
            targetWeight: 70000,
            effectiveFrom: 1700500000,
          ),
        ],
      );

      // Wait until the DB write finishes and getActiveWorkoutTargets is pending.
      while (countingRepo.getActiveWorkoutTargetsCalls == 0) {
        await Future<void>.delayed(Duration.zero);
      }

      // User loads historical targets for the same workoutId and version.
      await cubit.getWorkout(workoutId, targetsAsOf: 1700100000);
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
        50000,
      );

      final latestActive = await workoutRepository.getActiveWorkoutTargets(
        workoutId: workoutId,
      );
      completer.complete(latestActive);
      expect(await mutateFuture, isTrue);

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
        50000,
      );
    });

    test('same-version historical getWorkout during mutation await skips active-target refresh', () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 2,
            maxSets: 2,
            recommendedRestSecs: 90,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                exerciseId: exId,
                minReps: 8,
                maxReps: 10,
                toMaxReps: false,
              ),
            ],
          ),
        ],
      );

      final loaded = (await workoutRepository.getWorkout(workoutId)).value;
      final setExId = loaded.sets!.single.exercises!.single.id;
      await workoutRepository.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 8,
            targetWeight: 50000,
            effectiveFrom: 1700000000,
          ),
        ],
      );

      final countingRepo = _CountingWorkoutRepository(workoutRepository);
      final proxyRepo = _ProxyWorkoutRepository(
        workoutRepository,
        countingRepo,
      );
      final upsertStarted = Completer<void>();
      final upsertGate = Completer<void>();
      proxyRepo.onUpsert = (wId, targets) async {
        upsertStarted.complete();
        await upsertGate.future;
        return workoutRepository.upsertWorkoutTargets(
          workoutId: wId,
          targets: targets,
        );
      };

      final cubit = WorkoutCubit(workoutRepository: proxyRepo);
      addTearDown(cubit.close);

      await cubit.getWorkout(workoutId);

      final mutateFuture = cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 12,
            targetWeight: 70000,
            effectiveFrom: 1700500000,
          ),
        ],
      );

      await upsertStarted.future;
      // Same-version historical read completes while operation() is in flight.
      await cubit.getWorkout(workoutId, targetsAsOf: 1700100000);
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
        50000,
      );

      upsertGate.complete();
      expect(await mutateFuture, isTrue);

      // Post-mutation active refresh was skipped, preserving historical 50000g.
      expect(countingRepo.getActiveWorkoutTargetsCalls, 0);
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
        50000,
      );
    });

    test('post-mutation active target or history refresh failure returns false and surfaces error state', () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 2,
            maxSets: 2,
            recommendedRestSecs: 90,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                exerciseId: exId,
                minReps: 8,
                maxReps: 10,
                toMaxReps: false,
              ),
            ],
          ),
        ],
      );

      final loaded = (await workoutRepository.getWorkout(workoutId)).value;
      final setExId = loaded.sets!.single.exercises!.single.id;

      final countingRepo = _CountingWorkoutRepository(workoutRepository);
      final proxyRepo = _ProxyWorkoutRepository(
        workoutRepository,
        countingRepo,
      );
      proxyRepo.onGetActiveTargets = () async => err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Active target refresh failed',
        ),
      );

      final cubit = WorkoutCubit(workoutRepository: proxyRepo);
      addTearDown(cubit.close);

      await cubit.getWorkout(workoutId);

      final ok1 = await cubit.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      expect(ok1, isFalse);
      expect(cubit.state.targetRefreshFailed, isTrue);
      expect(cubit.state.error?.description, 'Active target refresh failed');

      // Recovery via getWorkout clears targetRefreshFailed.
      await cubit.getWorkout(workoutId, refresh: true);
      expect(cubit.state.targetRefreshFailed, isFalse);
      expect(cubit.state.error, isNull);

      // Now test post-delete history refresh failure.
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExId,
        exerciseId: exId,
      );
      final targetId = cubit.state.targetHistory.single.id;
      proxyRepo.onGetActiveTargets = null;
      proxyRepo.onGetHistory = (_) async => err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'History refresh failed',
        ),
      );

      final delOk = await cubit.deleteWorkoutTarget(
        workoutId: workoutId,
        targetId: targetId,
      );
      expect(delOk, isFalse);
      expect(cubit.state.targetRefreshFailed, isFalse);
      expect(
        cubit.state.targetHistoryError?.description,
        'History refresh failed',
      );
      expect(cubit.state.error?.description, 'History refresh failed');
    });

    test('getWorkoutSetExerciseTargetHistory sets targetHistoryError on initial and Next failure and clears on retry', () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(db, editorType: EditorType.basic);
      final exId = await createStrengthExercise(db);

      await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            setType: WorkoutSetType.standard,
            minSets: 2,
            maxSets: 2,
            recommendedRestSecs: 90,
            position: 1,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                exerciseId: exId,
                minReps: 8,
                maxReps: 10,
                toMaxReps: false,
              ),
            ],
          ),
        ],
      );

      final loaded = (await workoutRepository.getWorkout(workoutId)).value;
      final setExId = loaded.sets!.single.exercises!.single.id;
      await workoutRepository.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: [
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 8,
            targetWeight: 50000,
            effectiveFrom: 1700000000,
          ),
          WorkoutSetExerciseTargetUpsertInput(
            workoutSetExerciseId: setExId,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700100000,
          ),
        ],
      );

      final countingRepo = _CountingWorkoutRepository(workoutRepository);
      final proxyRepo = _ProxyWorkoutRepository(
        workoutRepository,
        countingRepo,
      );
      final cubit = WorkoutCubit(workoutRepository: proxyRepo);
      addTearDown(cubit.close);

      // Initial load failure
      proxyRepo.onGetHistory = (_) async => err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Initial history load failed',
        ),
      );
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExId,
        exerciseId: exId,
        limit: 1,
        offset: 0,
      );
      expect(
        cubit.state.targetHistoryError?.description,
        'Initial history load failed',
      );
      expect(cubit.state.isLoadingTargetHistory, isFalse);

      // Retry succeeds
      proxyRepo.onGetHistory = null;
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExId,
        exerciseId: exId,
        limit: 1,
        offset: 0,
      );
      expect(cubit.state.targetHistoryError, isNull);
      expect(cubit.state.targetHistory, hasLength(1));

      // Next page failure
      proxyRepo.onGetHistory = (_) async => err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Next page load failed',
        ),
      );
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExId,
        exerciseId: exId,
        limit: 1,
        offset: 1,
      );
      expect(
        cubit.state.targetHistoryError?.description,
        'Next page load failed',
      );
      expect(cubit.state.targetHistoryQuery?.offset, 1);

      // Retry Next page succeeds and clears error
      proxyRepo.onGetHistory = null;
      await cubit.getWorkoutSetExerciseTargetHistory(
        workoutSetExerciseId: setExId,
        exerciseId: exId,
        limit: 1,
        offset: 1,
      );
      expect(cubit.state.targetHistoryError, isNull);
      expect(cubit.state.targetHistory, hasLength(1));
    });
  });
}
