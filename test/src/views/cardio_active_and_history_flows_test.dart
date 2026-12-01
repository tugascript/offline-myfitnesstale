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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/screens/not_found_screen.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/active/active_workout_plan_day_tile.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/details/workout_plan_workout_card.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/active_workout_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/create_workout_record_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/update_workout_record_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_history_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_history_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/active_workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/active_workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/workout_skeleton_placeholder.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_cardio_exercise_card.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_cardio_time_exercise.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_cardio_units_exercise.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_pending_completion_card.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_rest_timer.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/cardio_rpe_input.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/create_cardio_workout_record_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/history/detail/workout_cardio_record_sets.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/update_cardio_workout_record_editor.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

const _runExercise = ExerciseDto(
  id: 201,
  name: 'Outdoor Running',
  description: 'Steady pace run',
  details: CardioExerciseDetails(
    defaultMode: CardioBaseMode.time,
    unitType: CardioUnitType.distance,
    unit: 'km',
  ),
  createdBy: CreatedBy.system,
);

const _rowExercise = ExerciseDto(
  id: 202,
  name: 'Concept2 Rowing',
  description: 'Meter target row',
  details: CardioExerciseDetails(
    defaultMode: CardioBaseMode.units,
    unitType: CardioUnitType.distance,
    unit: 'm',
  ),
  createdBy: CreatedBy.system,
);

WorkoutDto _buildCardioWorkout() {
  return const WorkoutDto(
    id: 77,
    name: 'Hybrid Cardio Session',
    description: 'Time run followed by rowing distance',
    muscleGroups: {},
    muscles: TargetMuscles(primary: {}, secondary: {}),
    difficulty: Difficulty.intermediate,
    version: 1,
    isFavorite: false,
    totalSets: 2,
    totalReps: 0,
    editorType: EditorType.cardio,
    createdBy: CreatedBy.user,
    cardioSets: [
      WorkoutCardioSetDto(
        id: 701,
        position: 1,
        setType: CardioSetType.constant,
        restSecs: 45,
        rounds: 1,
        exercises: [
          WorkoutCardioSetExerciseDto(
            id: 711,
            position: 1,
            exerciseId: 201,
            restSecs: 0,
            mode: CardioBaseMode.time,
            quantity: 120,
            exercise: _runExercise,
          ),
        ],
      ),
      WorkoutCardioSetDto(
        id: 702,
        position: 2,
        setType: CardioSetType.constant,
        restSecs: 0,
        rounds: 1,
        exercises: [
          WorkoutCardioSetExerciseDto(
            id: 712,
            position: 1,
            exerciseId: 202,
            restSecs: 0,
            mode: CardioBaseMode.units,
            quantity: 500,
            exercise: _rowExercise,
          ),
        ],
      ),
    ],
  );
}

WorkoutRecordDto _buildCardioRecord(WorkoutDto workout) {
  final start = DateTime(2026, 6, 10, 9, 0);
  final end = DateTime(2026, 6, 10, 9, 25);
  return WorkoutRecordDto(
    id: 901,
    workoutId: workout.id,
    version: workout.version,
    currentSetPosition: 1,
    currentSetNumber: 1,
    currentExercisePosition: 0,
    totalSets: 2,
    totalReps: 0,
    totalRestSecs: 45,
    totalVolume: 0,
    muscles: const TargetMuscles(primary: {}, secondary: {}),
    startedAt: start,
    completedAt: end,
    workout: workout,
    cardioSetRecords: [
      WorkoutCardioSetRecordDto(
        id: 801,
        workoutCardioSetId: 701,
        roundNumber: 1,
        totalRestSecs: 45,
        startedAt: start,
        completedAt: start.add(const Duration(minutes: 2)),
        exerciseRecords: const [
          WorkoutCardioSetExerciseRecordDto(
            id: 811,
            workoutCardioSetExerciseId: 711,
            exerciseId: 201,
            position: 1,
            mode: CardioBaseMode.time,
            quantity: 120,
            durationSecs: 120,
            restSecs: 0,
            rpe: 7,
            exercise: _runExercise,
          ),
        ],
      ),
      WorkoutCardioSetRecordDto(
        id: 802,
        workoutCardioSetId: 702,
        roundNumber: 1,
        totalRestSecs: 0,
        startedAt: start.add(const Duration(minutes: 3)),
        completedAt: end,
        exerciseRecords: const [
          WorkoutCardioSetExerciseRecordDto(
            id: 812,
            workoutCardioSetExerciseId: 712,
            exerciseId: 202,
            position: 1,
            mode: CardioBaseMode.units,
            quantity: 520,
            durationSecs: 115,
            restSecs: 0,
            rpe: 9,
            exercise: _rowExercise,
          ),
        ],
      ),
    ],
  );
}

class _LoggedCardioCall {
  final int position;
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;
  final int roundNumber;
  final int rpe;
  final int exerciseRestSecs;
  final int? roundRestSecs;
  final bool markRoundCompleted;

  const _LoggedCardioCall({
    required this.position,
    required this.mode,
    required this.quantity,
    required this.durationSecs,
    required this.roundNumber,
    required this.rpe,
    required this.exerciseRestSecs,
    required this.roundRestSecs,
    required this.markRoundCompleted,
  });
}

class _FakeActiveWorkoutCubit extends ActiveWorkoutCubit {
  final WorkoutDto workout;
  final List<_LoggedCardioCall> loggedCalls = [];
  int completedCount = 0;
  bool failOnRestLog = false;
  bool startPendingCompletion = false;
  Completer<void>? pendingExerciseLogCompleter;
  Completer<void>? pendingRestLogCompleter;

  _FakeActiveWorkoutCubit(this.workout)
    : super(
        workoutRepository: WorkoutRepository.create(),
        workoutRecordRepository: WorkoutRecordRepository.create(),
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
      );

  @override
  Future<void> startWorkout(
    int workoutId, {
    int? workoutPlanRecordId,
    int? week,
    int? day,
    int? workoutPosition,
  }) async {
    final lastBlockIndex = (workout.cardioSets?.length ?? 1) - 1;
    final lastBlock =
        workout.cardioSets != null && workout.cardioSets!.isNotEmpty
        ? workout.cardioSets![lastBlockIndex]
        : null;
    final lastExerciseIndex = (lastBlock?.exercises?.length ?? 1) - 1;
    emit(
      ActiveWorkoutState.initial().copyWith(
        workout: Nullable(workout),
        workoutRecord: Nullable(
          WorkoutRecordDto(
            id: 500,
            workoutId: workout.id,
            version: workout.version,
            currentSetPosition: startPendingCompletion ? lastBlockIndex : 0,
            currentSetNumber: startPendingCompletion
                ? (lastBlock?.rounds ?? 1)
                : 1,
            currentExercisePosition: startPendingCompletion
                ? lastExerciseIndex
                : 0,
            totalSets: 0,
            totalReps: 0,
            totalRestSecs: 0,
            totalVolume: 0,
            muscles: const TargetMuscles(primary: {}, secondary: {}),
            startedAt: DateTime(2026, 6, 10, 9, 0),
          ),
        ),
        currentSetPosition: startPendingCompletion ? lastBlockIndex : 0,
        currentSetNumber: startPendingCompletion ? (lastBlock?.rounds ?? 1) : 1,
        currentExercisePosition: startPendingCompletion ? lastExerciseIndex : 0,
        isPendingCompletion: startPendingCompletion,
        isLoading: false,
      ),
    );
  }

  @override
  Future<void> logCardioExerciseSet({
    required int position,
    required CardioBaseMode mode,
    required int quantity,
    required int durationSecs,
    required int roundNumber,
    required int rpe,
    int exerciseRestSecs = 0,
    int? roundRestSecs,
    bool markRoundCompleted = false,
  }) async {
    loggedCalls.add(
      _LoggedCardioCall(
        position: position,
        mode: mode,
        quantity: quantity,
        durationSecs: durationSecs,
        roundNumber: roundNumber,
        rpe: rpe,
        exerciseRestSecs: exerciseRestSecs,
        roundRestSecs: roundRestSecs,
        markRoundCompleted: markRoundCompleted,
      ),
    );
    final isRestFollowUp = roundRestSecs != null || exerciseRestSecs > 0;
    if (!isRestFollowUp && pendingExerciseLogCompleter != null) {
      await pendingExerciseLogCompleter!.future;
    }
    if (isRestFollowUp && pendingRestLogCompleter != null) {
      await pendingRestLogCompleter!.future;
    }
    if (failOnRestLog && isRestFollowUp) {
      emit(
        state.copyWith(
          isLoading: false,
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to save rest',
            ),
          ),
        ),
      );
    }
  }

  @override
  Future<void> completeWorkout() async {
    completedCount++;
    emit(
      state.copyWith(
        isPendingCompletion: false,
        isCompleted: true,
        isLoading: false,
        isResting: false,
      ),
    );
  }
}

class _FakeWorkoutCubit extends WorkoutCubit {
  final WorkoutDto workout;
  final Completer<void>? loadCompleter;
  final bool failLoad;

  _FakeWorkoutCubit(
    this.workout, {
    WorkoutDto? initialWorkout,
    this.loadCompleter,
    this.failLoad = false,
  }) : super(workoutRepository: WorkoutRepository.create()) {
    emit(state.copyWith(selectedWorkout: Nullable(initialWorkout ?? workout)));
  }

  @override
  Future<void> getWorkout(int id, {int? version, bool refresh = false}) async {
    if (loadCompleter != null) {
      emit(state.copyWith(isLoading: true));
      await loadCompleter!.future;
    }
    if (failLoad) {
      emit(
        state.copyWith(
          isLoading: false,
          error: const Nullable(
            ErrorState(type: 'notFound', description: 'Workout not found'),
          ),
        ),
      );
      return;
    }
    emit(state.copyWith(selectedWorkout: Nullable(workout), isLoading: false));
  }
}

class _FakeWorkoutRecordCubit extends WorkoutRecordCubit {
  final WorkoutRecordDto record;
  WorkoutRecordBatchInput? lastCreatedBatch;
  int createBatchCallCount = 0;
  WorkoutRecordBatchInput? lastUpdatedBatch;
  Completer<void>? loadRecordCompleter;
  bool failNextGetWorkoutRecord;

  _FakeWorkoutRecordCubit(
    this.record, {
    bool startWithoutSelectedRecord = false,
    WorkoutRecordDto? initialSelectedRecord,
    this.loadRecordCompleter,
    this.failNextGetWorkoutRecord = false,
  }) : super(workoutRecordRepository: WorkoutRecordRepository.create()) {
    emit(
      state.copyWith(
        latestWorkoutRecord: Nullable(record),
        workoutRecords: [record],
        selectedWorkoutRecord: startWithoutSelectedRecord
            ? const Nullable(null)
            : Nullable(initialSelectedRecord ?? record),
        isLoadingLatest: false,
        isLoadingRecords: false,
        isLoading: false,
      ),
    );
  }

  @override
  Future<void> getLatestWorkoutRecord({
    int? workoutId,
    bool skipSkipped = false,
  }) async {}

  @override
  Future<void> getWorkoutRecords({
    int? workoutId,
    (DateTime, DateTime)? dateRange,
    bool? skipSkipped,
    int? limit,
    int? offset,
  }) async {}

  @override
  Future<void> getWorkoutRecord(int id) async {
    emit(state.copyWith(isLoading: true));
    if (loadRecordCompleter != null && !loadRecordCompleter!.isCompleted) {
      await loadRecordCompleter!.future;
    }
    if (failNextGetWorkoutRecord) {
      failNextGetWorkoutRecord = false;
      emit(
        state.copyWith(
          isLoading: false,
          error: const Nullable(
            ErrorState(
              type: 'operationFailure',
              description: 'Failed to get workout record',
            ),
          ),
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        selectedWorkoutRecord: Nullable(record),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  @override
  Future<WorkoutRecordDto?> batchCreateWorkoutRecord(
    WorkoutRecordBatchInput input,
  ) async {
    createBatchCallCount++;
    lastCreatedBatch = input;
    emit(state.copyWith(error: const Nullable(null), isLoading: false));
    return record;
  }

  @override
  Future<void> batchUpdateWorkoutRecord(
    int id,
    WorkoutRecordBatchInput input,
  ) async {
    lastUpdatedBatch = input;
    emit(state.copyWith(error: const Nullable(null), isLoading: false));
  }
}

class _CompletedPlanWorkoutCall {
  final int workoutPlanRecordId;
  final int workoutRecordId;
  final int week;
  final int day;
  final int workoutPosition;

  const _CompletedPlanWorkoutCall({
    required this.workoutPlanRecordId,
    required this.workoutRecordId,
    required this.week,
    required this.day,
    required this.workoutPosition,
  });
}

class _FakeWorkoutPlanRecordCubit extends WorkoutPlanRecordCubit {
  final List<_CompletedPlanWorkoutCall> completedCalls = [];
  bool succeedLink = true;
  String? failureDescription;
  Completer<void>? pendingCompleteCompleter;

  _FakeWorkoutPlanRecordCubit()
    : super(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );

  @override
  Future<bool> completePlanWorkout({
    required int workoutPlanRecordId,
    required int workoutRecordId,
    required int week,
    required int day,
    required int workoutPosition,
    DateTime? startedAt,
  }) async {
    completedCalls.add(
      _CompletedPlanWorkoutCall(
        workoutPlanRecordId: workoutPlanRecordId,
        workoutRecordId: workoutRecordId,
        week: week,
        day: day,
        workoutPosition: workoutPosition,
      ),
    );
    if (pendingCompleteCompleter != null &&
        !pendingCompleteCompleter!.isCompleted) {
      await pendingCompleteCompleter!.future;
    }
    if (!succeedLink) {
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: 'invalidInput',
              description:
                  failureDescription ??
                  'The selected workout plan is no longer active',
            ),
          ),
        ),
      );
      return false;
    }
    emit(state.copyWith(error: const Nullable(null)));
    return true;
  }
}

void main() {
  group('ActiveWorkoutScreen cardio flows', () {
    testWidgets(
      'runs time-based circular timer, rest timer, units-based elapsed time with editable units, and auto-completes',
      (tester) async {
        final workout = _buildCardioWorkout();
        final activeCubit = _FakeActiveWorkoutCubit(workout);
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(activeCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/workouts/77/active',
          routes: [
            GoRoute(
              path: '/workouts/:id',
              builder: (_, _) => const Scaffold(body: Text('Workout Detail')),
            ),
            GoRoute(
              path: '/workouts/:id/active',
              builder: (_, _) => const ActiveWorkoutScreen(workoutId: 77),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();

        // Step 1: Time-based exercise renders circular progress timer
        expect(find.byType(ActiveCardioExerciseCard), findsOneWidget);
        expect(find.byType(ActiveCardioTimeExercise), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.textContaining('Round 1 of 2'), findsOneWidget);
        expect(find.text('00:00'), findsOneWidget);

        // Advance timer by 3 seconds, pause, advance 2 more (must stay 00:03)
        await tester.pump(const Duration(seconds: 3));
        expect(find.text('00:03'), findsOneWidget);

        await tester.ensureVisible(find.text('PAUSE'));
        await tester.tap(find.text('PAUSE'));
        await tester.pump();
        expect(find.text('Paused'), findsOneWidget);

        await tester.pump(const Duration(seconds: 2));
        expect(find.text('00:03'), findsOneWidget);

        // Complete step 1 -> transitions into ActiveRestTimer (45s configured)
        await tester.ensureVisible(find.text('COMPLETE & NEXT'));
        await tester.tap(find.text('COMPLETE & NEXT'));
        await tester.pump();

        expect(activeCubit.loggedCalls, hasLength(1));
        expect(activeCubit.loggedCalls.first.mode, CardioBaseMode.time);
        expect(activeCubit.loggedCalls.first.durationSecs, 3);
        expect(activeCubit.loggedCalls.first.rpe, 8);
        expect(activeCubit.loggedCalls.first.markRoundCompleted, isTrue);
        expect(find.byType(ActiveRestTimer), findsOneWidget);

        // Advance rest by 2s and tap Next -> persists rest and shows units exercise
        await tester.pump(const Duration(seconds: 2));
        await tester.ensureVisible(find.text('Next'));
        await tester.tap(find.text('Next'));
        await tester.pump();

        expect(activeCubit.loggedCalls, hasLength(2));
        expect(activeCubit.loggedCalls[1].roundRestSecs, 2);
        expect(activeCubit.loggedCalls[1].markRoundCompleted, isFalse);

        // Step 2: Units-based exercise renders live elapsed timer + prefilled units
        expect(find.byType(ActiveCardioUnitsExercise), findsOneWidget);
        expect(find.text('Elapsed Time'), findsOneWidget);
        expect(find.text('500'), findsWidgets);

        await tester.pump(const Duration(seconds: 4));
        expect(find.text('00:04'), findsOneWidget);

        // Invalid quantity (0) shows SnackBar and blocks completion
        await tester.enterText(find.byType(TextFormField).first, '0');
        await tester.ensureVisible(find.text('FINISH WORKOUT'));
        await tester.tap(find.text('FINISH WORKOUT'));
        await tester.pump();
        expect(
          find.text('Please enter a valid completed amount'),
          findsOneWidget,
        );
        expect(activeCubit.completedCount, 0);

        // Valid updated quantity completes workout
        await tester.enterText(find.byType(TextFormField).first, '550');
        await tester.ensureVisible(find.text('FINISH WORKOUT'));
        await tester.tap(find.text('FINISH WORKOUT'));
        await tester.pumpAndSettle();

        expect(activeCubit.loggedCalls, hasLength(3));
        expect(activeCubit.loggedCalls[2].mode, CardioBaseMode.units);
        expect(activeCubit.loggedCalls[2].quantity, 550);
        expect(
          activeCubit.loggedCalls[2].durationSecs,
          greaterThanOrEqualTo(4),
        );
        expect(activeCubit.completedCount, 1);
      },
    );

    testWidgets(
      'offers Continue without saving rest escape hatch when cardio rest upsert fails',
      (tester) async {
        final workout = _buildCardioWorkout();
        final activeCubit = _FakeActiveWorkoutCubit(workout)
          ..failOnRestLog = true;
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(activeCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/workouts/77/active',
          routes: [
            GoRoute(
              path: '/workouts/:id',
              builder: (_, _) => const Scaffold(body: Text('Workout Detail')),
            ),
            GoRoute(
              path: '/workouts/:id/active',
              builder: (_, _) => const ActiveWorkoutScreen(workoutId: 77),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();

        await tester.pump(const Duration(seconds: 2));
        await tester.ensureVisible(find.text('COMPLETE & NEXT'));
        await tester.tap(find.text('COMPLETE & NEXT'));
        await tester.pump();

        expect(find.byType(ActiveRestTimer), findsOneWidget);
        expect(find.text('CONTINUE WITHOUT SAVING REST'), findsNothing);

        // Tap Next -> simulated rest upsert fails -> escape hatch appears
        await tester.pump(const Duration(seconds: 2));
        await tester.ensureVisible(find.text('Next'));
        await tester.tap(find.text('Next'));
        await tester.pump();

        expect(find.byType(ActiveRestTimer), findsOneWidget);
        expect(find.text('CONTINUE WITHOUT SAVING REST'), findsOneWidget);

        // Tapping Continue without saving rest advances and clears the error
        await tester.ensureVisible(find.text('CONTINUE WITHOUT SAVING REST'));
        await tester.tap(find.text('CONTINUE WITHOUT SAVING REST'));
        await tester.pump();

        expect(find.byType(ActiveCardioUnitsExercise), findsOneWidget);
        expect(activeCubit.state.error, isNull);
      },
    );

    testWidgets(
      'disables rest Next button while rest upsert is in flight to prevent duplicate saves',
      (tester) async {
        final workout = _buildCardioWorkout();
        final restCompleter = Completer<void>();
        final activeCubit = _FakeActiveWorkoutCubit(workout)
          ..pendingRestLogCompleter = restCompleter;
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(activeCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/workouts/77/active',
          routes: [
            GoRoute(
              path: '/workouts/:id',
              builder: (_, _) => const Scaffold(body: Text('Workout Detail')),
            ),
            GoRoute(
              path: '/workouts/:id/active',
              builder: (_, _) => const ActiveWorkoutScreen(workoutId: 77),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();

        await tester.pump(const Duration(seconds: 2));
        await tester.ensureVisible(find.text('COMPLETE & NEXT'));
        await tester.tap(find.text('COMPLETE & NEXT'));
        await tester.pump();

        expect(find.byType(ActiveRestTimer), findsOneWidget);
        expect(activeCubit.loggedCalls, hasLength(1));

        // Double-tap Next while the first rest upsert is still pending
        await tester.pump(const Duration(seconds: 2));
        await tester.ensureVisible(find.text('Next'));
        await tester.tap(find.text('Next'));
        await tester.pump();
        await tester.tap(find.text('Next'), warnIfMissed: false);
        await tester.pump();

        expect(activeCubit.loggedCalls, hasLength(2));

        // Completing the pending rest upsert advances to the next exercise
        restCompleter.complete();
        await tester.pumpAndSettle();
        expect(find.byType(ActiveCardioUnitsExercise), findsOneWidget);
      },
    );

    testWidgets(
      'disables Complete button while cardio exercise upsert is in flight on both time and units modes',
      (tester) async {
        final workout = _buildCardioWorkout();
        final timeCompleter = Completer<void>();
        final activeCubit = _FakeActiveWorkoutCubit(workout)
          ..pendingExerciseLogCompleter = timeCompleter;
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(activeCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/workouts/77/active',
          routes: [
            GoRoute(
              path: '/workouts/:id',
              builder: (_, _) => const Scaffold(body: Text('Workout Detail')),
            ),
            GoRoute(
              path: '/workouts/:id/active',
              builder: (_, _) => const ActiveWorkoutScreen(workoutId: 77),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();

        // Double-tap Complete on time-based exercise while first upsert is pending
        await tester.pump(const Duration(seconds: 2));
        await tester.ensureVisible(find.text('COMPLETE & NEXT'));
        await tester.tap(find.text('COMPLETE & NEXT'));
        await tester.pump();
        await tester.tap(find.text('COMPLETE & NEXT'), warnIfMissed: false);
        await tester.pump();

        expect(activeCubit.loggedCalls, hasLength(1));

        // Finish time upsert -> transitions to rest timer -> advance to units exercise
        timeCompleter.complete();
        await tester.pump();
        expect(find.byType(ActiveRestTimer), findsOneWidget);

        await tester.ensureVisible(find.text('Next'));
        await tester.tap(find.text('Next'));
        await tester.pump();
        expect(find.byType(ActiveCardioUnitsExercise), findsOneWidget);
        expect(activeCubit.loggedCalls, hasLength(2));

        // Double-tap Complete on units-based exercise while upsert is pending
        final unitsCompleter = Completer<void>();
        activeCubit.pendingExerciseLogCompleter = unitsCompleter;

        await tester.ensureVisible(find.text('FINISH WORKOUT'));
        await tester.tap(find.text('FINISH WORKOUT'));
        await tester.pump();
        await tester.tap(find.text('FINISH WORKOUT'), warnIfMissed: false);
        await tester.pump();

        expect(activeCubit.loggedCalls, hasLength(3));

        unitsCompleter.complete();
        await tester.pumpAndSettle();
        expect(activeCubit.completedCount, 1);
      },
    );

    testWidgets(
      'shows pending completion card when all exercises are already logged and finishes without re-logging',
      (tester) async {
        final workout = _buildCardioWorkout();
        final activeCubit = _FakeActiveWorkoutCubit(workout)
          ..startPendingCompletion = true;
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(activeCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/workouts/77/active',
          routes: [
            GoRoute(
              path: '/workouts/:id',
              builder: (_, _) => const Scaffold(body: Text('Workout Detail')),
            ),
            GoRoute(
              path: '/workouts/:id/active',
              builder: (_, _) => const ActiveWorkoutScreen(workoutId: 77),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();

        expect(find.byType(ActivePendingCompletionCard), findsOneWidget);
        expect(find.byType(ActiveCardioExerciseCard), findsNothing);
        expect(find.byType(ActiveCardioTimeExercise), findsNothing);
        expect(find.byType(ActiveCardioUnitsExercise), findsNothing);
        expect(find.text('All exercises completed'), findsOneWidget);

        await tester.ensureVisible(find.text('FINISH WORKOUT'));
        await tester.tap(find.text('FINISH WORKOUT'));
        await tester.pumpAndSettle();

        expect(activeCubit.loggedCalls, isEmpty);
        expect(activeCubit.completedCount, 1);
        expect(find.text('Workout Detail'), findsOneWidget);
      },
    );
  });

  group('Cardio history and manual record screens', () {
    testWidgets(
      'WorkoutHistoryScreen and WorkoutHistoryDetailScreen render cardio metrics and rounds',
      (tester) async {
        final workout = _buildCardioWorkout();
        final record = _buildCardioRecord(workout);
        final workoutCubit = _FakeWorkoutCubit(workout);
        final recordCubit = _FakeWorkoutRecordCubit(record);
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        // History screen
        final historyRouter = GoRouter(
          initialLocation: '/history',
          routes: [
            GoRoute(
              path: '/history',
              builder: (_, _) =>
                  const WorkoutHistoryScreen(workoutId: 77, version: 1),
            ),
          ],
        );
        addTearDown(historyRouter.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: historyRouter),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Rounds', findRichText: true), findsWidgets);
        expect(find.textContaining('Volume', findRichText: true), findsNothing);
        expect(find.textContaining('Reps', findRichText: true), findsNothing);

        // Detail screen
        final detailRouter = GoRouter(
          initialLocation: '/detail',
          routes: [
            GoRoute(
              path: '/detail',
              builder: (_, _) => const WorkoutHistoryDetailScreen(
                workoutId: 77,
                workoutRecordId: 901,
                version: 1,
              ),
            ),
          ],
        );
        addTearDown(detailRouter.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: detailRouter),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(WorkoutCardioRecordSets), findsOneWidget);
        expect(find.text('Outdoor Running'), findsOneWidget);
        expect(find.text('7 RPE'), findsOneWidget);
        expect(find.textContaining('Volume', findRichText: true), findsNothing);
      },
    );

    testWidgets(
      'CreateWorkoutRecordScreen and UpdateWorkoutRecordScreen submit cardio batch inputs',
      (tester) async {
        final workout = _buildCardioWorkout();
        final record = _buildCardioRecord(workout);
        final workoutCubit = _FakeWorkoutCubit(workout);
        final recordCubit = _FakeWorkoutRecordCubit(record);
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        final createRouter = GoRouter(
          initialLocation: '/back/create',
          routes: [
            GoRoute(
              path: '/back',
              builder: (_, _) => const Scaffold(body: Text('Back')),
              routes: [
                GoRoute(
                  path: 'create',
                  builder: (_, _) => const CreateWorkoutRecordScreen(
                    workoutId: 77,
                    version: 1,
                  ),
                ),
              ],
            ),
          ],
        );
        addTearDown(createRouter.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: createRouter),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Outdoor Running'), findsOneWidget);
        expect(find.text('Concept2 Rowing'), findsOneWidget);

        await tester.ensureVisible(find.text('SAVE WORKOUT RECORD'));
        await tester.tap(find.text('SAVE WORKOUT RECORD'));
        await tester.pumpAndSettle();

        expect(recordCubit.lastCreatedBatch, isNotNull);
        expect(recordCubit.lastCreatedBatch!.cardioSets, hasLength(2));
        expect(recordCubit.lastCreatedBatch!.sets, isEmpty);

        // Update screen
        final updateRouter = GoRouter(
          initialLocation: '/back/update',
          routes: [
            GoRoute(
              path: '/back',
              builder: (_, _) => const Scaffold(body: Text('Back')),
              routes: [
                GoRoute(
                  path: 'update',
                  builder: (_, _) => const UpdateWorkoutRecordScreen(
                    workoutId: 77,
                    workoutRecordId: 901,
                    version: 1,
                  ),
                ),
              ],
            ),
          ],
        );
        addTearDown(updateRouter.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(
              key: const ValueKey('update-record-app'),
              routerConfig: updateRouter,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('520'), findsWidgets);
        await tester.ensureVisible(find.text('SAVE WORKOUT RECORD'));
        await tester.tap(find.text('SAVE WORKOUT RECORD'));
        await tester.pumpAndSettle();

        expect(recordCubit.lastUpdatedBatch, isNotNull);
        expect(recordCubit.lastUpdatedBatch!.cardioSets, hasLength(2));
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets[1].exercises.first.quantity,
          520,
        );
      },
    );

    testWidgets(
      'UpdateWorkoutRecordScreen preserves last exercise rest between interval rounds when block rest is zero',
      (tester) async {
        final intervalWorkout = const WorkoutDto(
          id: 88,
          name: 'Zero Block Rest Intervals',
          description: 'Interval rounds using per-exercise rest',
          muscleGroups: {},
          muscles: TargetMuscles(primary: {}, secondary: {}),
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 2,
          totalReps: 0,
          createdBy: CreatedBy.user,
          editorType: EditorType.cardio,
          cardioSets: [
            WorkoutCardioSetDto(
              id: 501,
              position: 1,
              setType: CardioSetType.interval,
              restSecs: 0,
              rounds: 2,
              exercises: [
                WorkoutCardioSetExerciseDto(
                  id: 601,
                  exerciseId: 201,
                  position: 1,
                  restSecs: 20,
                  mode: CardioBaseMode.time,
                  quantity: 60,
                  exercise: _runExercise,
                ),
                WorkoutCardioSetExerciseDto(
                  id: 602,
                  exerciseId: 202,
                  position: 2,
                  restSecs: 30,
                  mode: CardioBaseMode.units,
                  quantity: 400,
                  exercise: _rowExercise,
                ),
              ],
            ),
          ],
        );

        final startedAt = DateTime(2026, 6, 2, 8, 0);
        final completedAt = DateTime(2026, 6, 2, 8, 12);
        final intervalRecord = WorkoutRecordDto(
          id: 950,
          workoutId: 88,
          version: 1,
          totalVolume: 0,
          totalSets: 2,
          totalReps: 0,
          totalRestSecs: 70,
          currentSetPosition: 1,
          currentSetNumber: 2,
          currentExercisePosition: 1,
          muscles: const TargetMuscles(primary: {}, secondary: {}),
          startedAt: startedAt,
          completedAt: completedAt,
          workout: intervalWorkout,
          cardioSetRecords: [
            WorkoutCardioSetRecordDto(
              id: 1101,
              workoutCardioSetId: 501,
              roundNumber: 1,
              startedAt: startedAt,
              completedAt: startedAt.add(const Duration(minutes: 5)),
              totalRestSecs: 0,
              exerciseRecords: const [
                WorkoutCardioSetExerciseRecordDto(
                  id: 1201,
                  workoutCardioSetExerciseId: 601,
                  exerciseId: 201,
                  position: 1,
                  mode: CardioBaseMode.time,
                  quantity: 60,
                  durationSecs: 60,
                  restSecs: 20,
                  rpe: 8,
                  exercise: _runExercise,
                ),
                WorkoutCardioSetExerciseRecordDto(
                  id: 1202,
                  workoutCardioSetExerciseId: 602,
                  exerciseId: 202,
                  position: 2,
                  mode: CardioBaseMode.units,
                  quantity: 400,
                  durationSecs: 95,
                  restSecs: 30,
                  rpe: 9,
                  exercise: _rowExercise,
                ),
              ],
            ),
            WorkoutCardioSetRecordDto(
              id: 1102,
              workoutCardioSetId: 501,
              roundNumber: 2,
              startedAt: startedAt.add(const Duration(minutes: 6)),
              completedAt: completedAt,
              totalRestSecs: 0,
              exerciseRecords: const [
                WorkoutCardioSetExerciseRecordDto(
                  id: 1203,
                  workoutCardioSetExerciseId: 601,
                  exerciseId: 201,
                  position: 1,
                  mode: CardioBaseMode.time,
                  quantity: 60,
                  durationSecs: 60,
                  restSecs: 20,
                  rpe: 8,
                  exercise: _runExercise,
                ),
                WorkoutCardioSetExerciseRecordDto(
                  id: 1204,
                  workoutCardioSetExerciseId: 602,
                  exerciseId: 202,
                  position: 2,
                  mode: CardioBaseMode.units,
                  quantity: 400,
                  durationSecs: 98,
                  restSecs: 0,
                  rpe: 9,
                  exercise: _rowExercise,
                ),
              ],
            ),
          ],
        );

        final workoutCubit = _FakeWorkoutCubit(intervalWorkout);
        final recordCubit = _FakeWorkoutRecordCubit(intervalRecord);
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/back/update',
          routes: [
            GoRoute(
              path: '/back',
              builder: (_, _) => const Scaffold(body: Text('Back')),
              routes: [
                GoRoute(
                  path: 'update',
                  builder: (_, _) => const UpdateWorkoutRecordScreen(
                    workoutId: 88,
                    workoutRecordId: 950,
                    version: 1,
                  ),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(
              key: const ValueKey('interval-zero-rest-update-app'),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('SAVE WORKOUT RECORD'));
        await tester.tap(find.text('SAVE WORKOUT RECORD'));
        await tester.pumpAndSettle();

        expect(recordCubit.lastUpdatedBatch, isNotNull);
        expect(recordCubit.lastUpdatedBatch!.cardioSets, hasLength(2));
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets[0].startedAt,
          startedAt,
        );
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets[0].completedAt,
          startedAt.add(const Duration(minutes: 5)),
        );
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets[1].startedAt,
          startedAt.add(const Duration(minutes: 6)),
        );
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets[1].completedAt,
          completedAt,
        );
        final round1Exercises =
            recordCubit.lastUpdatedBatch!.cardioSets[0].exercises;
        final round2Exercises =
            recordCubit.lastUpdatedBatch!.cardioSets[1].exercises;
        expect(round1Exercises[0].restSecs, 20);
        expect(round1Exercises[1].restSecs, 30);
        expect(round2Exercises[0].restSecs, 20);
        expect(round2Exercises[1].restSecs, 0);
      },
    );

    testWidgets(
      'active cardio, history, detail, and record forms render without overflow at 320px width and 200% text scaling',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final workout = _buildCardioWorkout();
        final record = _buildCardioRecord(workout);
        final activeCubit = _FakeActiveWorkoutCubit(workout);
        final workoutCubit = _FakeWorkoutCubit(workout);
        final recordCubit = _FakeWorkoutRecordCubit(record);
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(activeCubit.close);
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        Future<void> pumpScaled(Widget screen) async {
          final router = GoRouter(
            initialLocation: '/test',
            routes: [GoRoute(path: '/test', builder: (_, _) => screen)],
          );
          addTearDown(router.dispose);

          await tester.pumpWidget(
            MultiBlocProvider(
              providers: [
                BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
                BlocProvider<WorkoutCubit>.value(value: workoutCubit),
                BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
                BlocProvider<ProfileCubit>.value(value: profileCubit),
              ],
              child: MaterialApp.router(
                key: UniqueKey(),
                routerConfig: router,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2.0)),
                  child: child!,
                ),
              ),
            ),
          );
          await tester.pump();
          final exception = tester.takeException();
          expect(
            exception,
            isNull,
            reason: exception is FlutterError
                ? exception.toStringDeep()
                : exception?.toString(),
          );
        }

        // Active cardio (time-based)
        await pumpScaled(const ActiveWorkoutScreen(workoutId: 77));

        // Active cardio (units-based)
        activeCubit.nextExercise();
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Active cardio (pending completion)
        activeCubit.startPendingCompletion = true;
        await pumpScaled(const ActiveWorkoutScreen(workoutId: 77));
        expect(find.byType(ActivePendingCompletionCard), findsOneWidget);
        activeCubit.startPendingCompletion = false;

        // History, Detail, Create Record, Update Record
        await pumpScaled(const WorkoutHistoryScreen(workoutId: 77, version: 1));
        await pumpScaled(
          const WorkoutHistoryDetailScreen(
            workoutId: 77,
            workoutRecordId: 901,
            version: 1,
          ),
        );
        await pumpScaled(
          const CreateWorkoutRecordScreen(workoutId: 77, version: 1),
        );
        await pumpScaled(
          const UpdateWorkoutRecordScreen(
            workoutId: 77,
            workoutRecordId: 901,
            version: 1,
          ),
        );
      },
    );

    testWidgets(
      'UpdateWorkoutRecordScreen preserves unlogged exercises and round timestamps on partial cardio history unless explicitly logged',
      (tester) async {
        final workout = _buildCardioWorkout();
        final start = DateTime(2026, 6, 10, 9, 0);
        final round1Start = DateTime(2026, 6, 10, 9, 1);
        final end = DateTime(2026, 6, 10, 9, 10);
        // Only block 1 (id 701) was partially performed (completedAt: null);
        // block 2 (id 702) was skipped via early Complete.
        final partialRecord = WorkoutRecordDto(
          id: 905,
          workoutId: workout.id,
          version: workout.version,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          totalSets: 1,
          totalReps: 0,
          totalRestSecs: 0,
          totalVolume: 0,
          muscles: const TargetMuscles(primary: {}, secondary: {}),
          startedAt: start,
          completedAt: end,
          workout: workout,
          cardioSetRecords: [
            WorkoutCardioSetRecordDto(
              id: 805,
              workoutCardioSetId: 701,
              roundNumber: 1,
              totalRestSecs: 0,
              startedAt: round1Start,
              completedAt: null,
              exerciseRecords: const [
                WorkoutCardioSetExerciseRecordDto(
                  id: 815,
                  workoutCardioSetExerciseId: 711,
                  exerciseId: 201,
                  position: 1,
                  mode: CardioBaseMode.time,
                  quantity: 120,
                  durationSecs: 120,
                  restSecs: 0,
                  rpe: 7,
                  exercise: _runExercise,
                ),
              ],
            ),
          ],
        );

        final workoutCubit = _FakeWorkoutCubit(workout);
        final recordCubit = _FakeWorkoutRecordCubit(partialRecord);
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        Future<void> pumpEditor(Key key) async {
          final router = GoRouter(
            initialLocation: '/back/update',
            routes: [
              GoRoute(
                path: '/back',
                builder: (_, _) => const Scaffold(body: Text('Back')),
                routes: [
                  GoRoute(
                    path: 'update',
                    builder: (_, _) => const UpdateWorkoutRecordScreen(
                      workoutId: 77,
                      workoutRecordId: 905,
                      version: 1,
                    ),
                  ),
                ],
              ),
            ],
          );
          addTearDown(router.dispose);

          await tester.pumpWidget(
            MultiBlocProvider(
              providers: [
                BlocProvider<WorkoutCubit>.value(value: workoutCubit),
                BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
                BlocProvider<ProfileCubit>.value(value: profileCubit),
              ],
              child: MaterialApp.router(key: key, routerConfig: router),
            ),
          );
          await tester.pumpAndSettle();
        }

        // Opening and saving a partial record must NOT fabricate block 2
        // and must preserve block 1's individual start time and null completedAt.
        await pumpEditor(const ValueKey('partial-cardio-preserve'));
        expect(find.text('Not logged — will not be saved.'), findsOneWidget);
        expect(find.text('Log exercise'), findsOneWidget);

        await tester.ensureVisible(find.text('SAVE WORKOUT RECORD'));
        await tester.tap(find.text('SAVE WORKOUT RECORD'));
        await tester.pumpAndSettle();

        expect(recordCubit.lastUpdatedBatch, isNotNull);
        expect(recordCubit.lastUpdatedBatch!.cardioSets, hasLength(1));
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets.first.workoutCardioSetId,
          701,
        );
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets.first.startedAt,
          round1Start,
        );
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets.first.completedAt,
          isNull,
        );

        // Explicitly tapping Log exercise adds block 2 with workout-level defaults
        // while still preserving block 1's original timestamps.
        await pumpEditor(const ValueKey('partial-cardio-add'));
        await tester.ensureVisible(find.text('Log exercise'));
        await tester.tap(find.text('Log exercise'));
        await tester.pumpAndSettle();

        expect(find.text('Not logged — will not be saved.'), findsNothing);

        await tester.ensureVisible(find.text('SAVE WORKOUT RECORD'));
        await tester.tap(find.text('SAVE WORKOUT RECORD'));
        await tester.pumpAndSettle();

        expect(recordCubit.lastUpdatedBatch!.cardioSets, hasLength(2));
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets.map(
            (s) => s.workoutCardioSetId,
          ),
          [701, 702],
        );
        expect(
          recordCubit.lastUpdatedBatch!.cardioSets[0].startedAt,
          round1Start,
        );
        expect(recordCubit.lastUpdatedBatch!.cardioSets[0].completedAt, isNull);
        expect(recordCubit.lastUpdatedBatch!.cardioSets[1].startedAt, start);
        expect(recordCubit.lastUpdatedBatch!.cardioSets[1].completedAt, end);
      },
    );

    testWidgets(
      'cardio time, units, and rest timers preserve elapsed time across app suspension and account for pauses',
      (tester) async {
        final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.md);
        final theme = ThemeData.light();
        var currentTime = DateTime(2026, 6, 10, 9, 0, 0);

        // 1. ActiveCardioTimeExercise
        int? timeElapsed;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ActiveCardioTimeExercise(
                  sizes: sizes,
                  theme: theme,
                  workoutCardioSetExerciseId: 711,
                  roundNumber: 1,
                  targetSecs: 600,
                  isLoading: false,
                  now: () => currentTime,
                  onComplete: ({required int elapsedSecs, required int rpe}) {
                    timeElapsed = elapsedSecs;
                  },
                ),
              ),
            ),
          ),
        );

        // Simulate 5 minutes suspended with zero timer callbacks
        currentTime = currentTime.add(const Duration(minutes: 5));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.text('05:00'), findsOneWidget);

        // Pause for 3 minutes -> display remains 05:00
        await tester.ensureVisible(find.text('PAUSE'));
        await tester.tap(find.text('PAUSE'));
        await tester.pump();
        currentTime = currentTime.add(const Duration(minutes: 3));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.text('05:00'), findsOneWidget);

        // Resume and suspend another 2 minutes -> total active = 7 minutes (420s)
        await tester.ensureVisible(find.text('RESUME'));
        await tester.tap(find.text('RESUME'));
        await tester.pump();
        currentTime = currentTime.add(const Duration(minutes: 2));
        await tester.ensureVisible(find.text('COMPLETE & NEXT'));
        await tester.tap(find.text('COMPLETE & NEXT'));
        await tester.pump();
        expect(timeElapsed, 420);

        // 2. ActiveCardioUnitsExercise
        int? unitsElapsed;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ActiveCardioUnitsExercise(
                  sizes: sizes,
                  theme: theme,
                  workoutCardioSetExerciseId: 712,
                  roundNumber: 1,
                  initialQuantity: 500,
                  unit: 'm',
                  isLoading: false,
                  now: () => currentTime,
                  onComplete:
                      ({
                        required int quantity,
                        required int elapsedSecs,
                        required int rpe,
                      }) {
                        unitsElapsed = elapsedSecs;
                      },
                ),
              ),
            ),
          ),
        );

        currentTime = currentTime.add(const Duration(minutes: 4));
        await tester.ensureVisible(find.text('PAUSE'));
        await tester.tap(find.text('PAUSE'));
        await tester.pump();
        expect(find.text('04:00'), findsOneWidget);

        currentTime = currentTime.add(const Duration(minutes: 2));
        await tester.ensureVisible(find.text('RESUME'));
        await tester.tap(find.text('RESUME'));
        await tester.pump();

        currentTime = currentTime.add(const Duration(minutes: 1));
        await tester.ensureVisible(find.text('COMPLETE & NEXT'));
        await tester.tap(find.text('COMPLETE & NEXT'));
        await tester.pump();
        expect(unitsElapsed, 300);

        // 3. ActiveRestTimer
        int? restElapsed;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: ActiveRestTimer(
                  breakPoint: const BreakPoint(400, 800),
                  sizes: sizes,
                  theme: theme,
                  recommendedSecs: 60,
                  now: () => currentTime,
                  onNext: (secs) {
                    restElapsed = secs;
                  },
                ),
              ),
            ),
          ),
        );

        currentTime = currentTime.add(const Duration(minutes: 2));
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.text('02:00'), findsOneWidget);

        await tester.tap(find.text('Next'));
        await tester.pump();
        expect(restElapsed, 120);
      },
    );

    testWidgets(
      'UpdateWorkoutRecordScreen waits for requested workout version instead of mounting cardio editor with stale cached template',
      (tester) async {
        final requestedWorkout = _buildCardioWorkout();
        final staleCachedWorkout = requestedWorkout.copyWith(
          version: 2,
          name: 'Stale Version 2 Template',
          cardioSets: const Nullable([
            WorkoutCardioSetDto(
              id: 999,
              position: 1,
              setType: CardioSetType.constant,
              restSecs: 0,
              rounds: 1,
              exercises: [
                WorkoutCardioSetExerciseDto(
                  id: 998,
                  position: 1,
                  exerciseId: 201,
                  restSecs: 0,
                  mode: CardioBaseMode.time,
                  quantity: 300,
                  exercise: _runExercise,
                ),
              ],
            ),
          ]),
        );
        final record = _buildCardioRecord(requestedWorkout);
        final loadCompleter = Completer<void>();
        final workoutCubit = _FakeWorkoutCubit(
          requestedWorkout,
          initialWorkout: staleCachedWorkout,
          loadCompleter: loadCompleter,
        );
        final recordCubit = _FakeWorkoutRecordCubit(record);
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/update',
          routes: [
            GoRoute(
              path: '/update',
              builder: (_, _) => const UpdateWorkoutRecordScreen(
                workoutId: 77,
                workoutRecordId: 901,
                version: 1,
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();

        // While version 1 is loading, editor must NOT mount with cached version 2 blocks
        expect(find.byType(WorkoutSkeletonPlaceholder), findsOneWidget);
        expect(find.byType(UpdateCardioWorkoutRecordEditor), findsNothing);

        // Once requested version finishes loading, cardio editor mounts with version 1 blocks
        loadCompleter.complete();
        await tester.pumpAndSettle();
        expect(find.byType(UpdateCardioWorkoutRecordEditor), findsOneWidget);
        expect(find.text('Outdoor Running'), findsOneWidget);
        expect(find.text('Concept2 Rowing'), findsOneWidget);
      },
    );

    testWidgets(
      'CardioRpeInput bottom sheet opens and confirms without overflow on a 320x480 short portrait screen',
      (tester) async {
        tester.view.physicalSize = const Size(320, 480);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.xs);
        final theme = ThemeData();
        int? selectedRpe;

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Padding(
                padding: EdgeInsets.all(sizes.padding),
                child: CardioRpeInput(
                  initialRpe: 8,
                  theme: theme,
                  sizes: sizes,
                  onChanged: (value) {
                    selectedRpe = value;
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byType(CardioRpeInput));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Effort (RPE)'), findsOneWidget);
        expect(find.text('Confirm'), findsOneWidget);

        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(selectedRpe, 8);
      },
    );

    testWidgets(
      'UpdateCardioWorkoutRecordEditor opens Start Time and End Time pickers for records older than one year',
      (tester) async {
        final workout = _buildCardioWorkout();
        final oldStart = DateTime(2022, 4, 15, 8, 30);
        final oldEnd = DateTime(2022, 4, 15, 9, 0);
        final oldRecord = _buildCardioRecord(workout)
            .copyWith(startedAt: oldStart, completedAt: Nullable(oldEnd));
        final workoutCubit = _FakeWorkoutCubit(workout);
        final recordCubit = _FakeWorkoutRecordCubit(oldRecord);
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/update',
          routes: [
            GoRoute(
              path: '/update',
              builder: (_, _) => const UpdateWorkoutRecordScreen(
                workoutId: 77,
                workoutRecordId: 901,
                version: 1,
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Start Time -> date picker opens without assertion error
        await tester.tap(find.widgetWithText(TextFormField, 'Start Time'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(DatePickerDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Tap End Time -> date picker opens without assertion error
        await tester.tap(find.widgetWithText(TextFormField, 'End Time'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(DatePickerDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'CreateWorkoutRecordScreen renders NotFoundScreen instead of mounting cached workout blocks when requested workout fails to load',
      (tester) async {
        final cachedWorkout = _buildCardioWorkout();
        final loadCompleter = Completer<void>();
        final workoutCubit = _FakeWorkoutCubit(
          cachedWorkout,
          initialWorkout: cachedWorkout,
          loadCompleter: loadCompleter,
          failLoad: true,
        );
        final recordCubit = _FakeWorkoutRecordCubit(
          _buildCardioRecord(cachedWorkout),
        );
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/create',
          routes: [
            GoRoute(
              path: '/create',
              builder: (_, _) =>
                  const CreateWorkoutRecordScreen(workoutId: 999, version: 2),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();

        // While loading, shows skeleton instead of cached workout #77
        expect(find.byType(WorkoutSkeletonPlaceholder), findsOneWidget);
        expect(find.byType(CreateCardioWorkoutRecordEditor), findsNothing);

        // When load fails, shows NotFoundScreen instead of mounting cached workout #77
        loadCompleter.complete();
        await tester.pumpAndSettle();
        expect(find.byType(NotFoundScreen), findsOneWidget);
        expect(find.byType(CreateCardioWorkoutRecordEditor), findsNothing);
      },
    );

    testWidgets(
      'UpdateCardioWorkoutRecordEditor blocks editing and saving when requested record fails to load and recovers on retry',
      (tester) async {
        final workout = _buildCardioWorkout();
        final targetRecord = _buildCardioRecord(workout);
        final loadCompleter = Completer<void>();
        final workoutCubit = _FakeWorkoutCubit(workout);
        final recordCubit = _FakeWorkoutRecordCubit(
          targetRecord,
          startWithoutSelectedRecord: true,
          loadRecordCompleter: loadCompleter,
          failNextGetWorkoutRecord: true,
        );
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/update',
          routes: [
            GoRoute(
              path: '/update',
              builder: (_, _) => const UpdateWorkoutRecordScreen(
                workoutId: 77,
                workoutRecordId: 901,
                version: 1,
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pump();

        // While the record is loading, shows skeleton and does not render editable form or Save button
        expect(find.byType(WorkoutSkeletonPlaceholder), findsOneWidget);
        expect(find.text('SAVE WORKOUT RECORD'), findsNothing);

        // When record load fails, surfaces the error and Retry button without exposing Save
        loadCompleter.complete();
        await tester.pumpAndSettle();
        expect(find.text('Unable to load workout record'), findsOneWidget);
        expect(find.text('Failed to get workout record'), findsOneWidget);
        expect(find.text('RETRY'), findsOneWidget);
        expect(find.text('SAVE WORKOUT RECORD'), findsNothing);
        expect(recordCubit.lastUpdatedBatch, isNull);

        // Tapping Retry loads the matching record and populates the editor
        await tester.tap(find.text('RETRY'));
        await tester.pumpAndSettle();
        expect(find.text('Unable to load workout record'), findsNothing);
        expect(find.text('Outdoor Running'), findsOneWidget);
        expect(find.text('Concept2 Rowing'), findsOneWidget);
        expect(find.text('SAVE WORKOUT RECORD'), findsOneWidget);
      },
    );

    testWidgets(
      'CreateWorkoutRecordScreen links saved cardio workout record to active workout plan on success and handles link failure',
      (tester) async {
        final workout = _buildCardioWorkout();
        final record = _buildCardioRecord(workout);
        final workoutCubit = _FakeWorkoutCubit(workout);
        final recordCubit = _FakeWorkoutRecordCubit(record);
        final planRecordCubit = _FakeWorkoutPlanRecordCubit();
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(planRecordCubit.close);
        addTearDown(profileCubit.close);

        Future<void> pumpCreateScreen(Key key) async {
          final router = GoRouter(
            initialLocation: '/back/create',
            routes: [
              GoRoute(
                path: '/back',
                builder: (_, _) => const Scaffold(body: Text('Plan Back')),
                routes: [
                  GoRoute(
                    path: 'create',
                    builder: (_, _) => const CreateWorkoutRecordScreen(
                      workoutId: 77,
                      version: 1,
                      workoutPlanRecordId: 501,
                      week: 2,
                      day: 3,
                      workoutPosition: 1,
                    ),
                  ),
                ],
              ),
            ],
          );
          addTearDown(router.dispose);

          await tester.pumpWidget(
            MultiBlocProvider(
              key: key,
              providers: [
                BlocProvider<WorkoutCubit>.value(value: workoutCubit),
                BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
                BlocProvider<WorkoutPlanRecordCubit>.value(
                  value: planRecordCubit,
                ),
                BlocProvider<ProfileCubit>.value(value: profileCubit),
              ],
              child: MaterialApp.router(routerConfig: router),
            ),
          );
          await tester.pumpAndSettle();
        }

        // Success path: saves cardio batch and links it to the active plan
        await pumpCreateScreen(const ValueKey('cardio-plan-link-success'));
        await tester.ensureVisible(find.text('SAVE WORKOUT RECORD'));
        await tester.tap(find.text('SAVE WORKOUT RECORD'));
        await tester.pumpAndSettle();

        expect(recordCubit.lastCreatedBatch, isNotNull);
        expect(planRecordCubit.completedCalls, hasLength(1));
        final call = planRecordCubit.completedCalls.first;
        expect(call.workoutPlanRecordId, 501);
        expect(call.workoutRecordId, record.id);
        expect(call.week, 2);
        expect(call.day, 3);
        expect(call.workoutPosition, 1);
        expect(find.text('Plan Back'), findsOneWidget);
        expect(
          find.text('Workout record saved and added to the plan.'),
          findsOneWidget,
        );

        // Failure path: shows plan error snackbar and still pops
        planRecordCubit.succeedLink = false;
        planRecordCubit.failureDescription =
            'The selected workout plan is no longer active';
        await pumpCreateScreen(const ValueKey('cardio-plan-link-failure'));
        await tester.ensureVisible(find.text('SAVE WORKOUT RECORD'));
        await tester.tap(find.text('SAVE WORKOUT RECORD'));
        await tester.pumpAndSettle();

        expect(planRecordCubit.completedCalls, hasLength(2));
        expect(find.text('Plan Back'), findsOneWidget);
        expect(
          find.text('The selected workout plan is no longer active'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'CreateCardioWorkoutRecordEditor keeps Save disabled while plan linking is pending to prevent duplicate records',
      (tester) async {
        final workout = _buildCardioWorkout();
        final record = _buildCardioRecord(workout);
        final planLinkCompleter = Completer<void>();
        final workoutCubit = _FakeWorkoutCubit(workout);
        final recordCubit = _FakeWorkoutRecordCubit(record);
        final planRecordCubit = _FakeWorkoutPlanRecordCubit()
          ..pendingCompleteCompleter = planLinkCompleter;
        final profileCubit = ProfileCubit(
          profileRepository: ProfileRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(recordCubit.close);
        addTearDown(planRecordCubit.close);
        addTearDown(profileCubit.close);

        final router = GoRouter(
          initialLocation: '/back/create',
          routes: [
            GoRoute(
              path: '/back',
              builder: (_, _) => const Scaffold(body: Text('Plan Back')),
              routes: [
                GoRoute(
                  path: 'create',
                  builder: (_, _) => const CreateWorkoutRecordScreen(
                    workoutId: 77,
                    version: 1,
                    workoutPlanRecordId: 501,
                    week: 2,
                    day: 3,
                    workoutPosition: 1,
                  ),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<WorkoutRecordCubit>.value(value: recordCubit),
              BlocProvider<WorkoutPlanRecordCubit>.value(
                value: planRecordCubit,
              ),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        final saveButtonFinder = find.text('SAVE WORKOUT RECORD');
        await tester.ensureVisible(saveButtonFinder);
        await tester.tap(saveButtonFinder);
        await tester.pump();

        // Record creation completed (WorkoutRecordCubit.state.isLoading == false),
        // while completePlanWorkout is still pending.
        expect(recordCubit.state.isLoading, isFalse);
        expect(recordCubit.createBatchCallCount, 1);
        expect(planRecordCubit.completedCalls, hasLength(1));

        // Repeated tap while plan linking is pending must not persist another record.
        await tester.tap(saveButtonFinder, warnIfMissed: false);
        await tester.pump();

        expect(recordCubit.createBatchCallCount, 1);
        expect(planRecordCubit.completedCalls, hasLength(1));

        // Completing plan linking pops back cleanly with confirmation.
        planLinkCompleter.complete();
        await tester.pumpAndSettle();

        expect(recordCubit.createBatchCallCount, 1);
        expect(planRecordCubit.completedCalls, hasLength(1));
        expect(find.text('Plan Back'), findsOneWidget);
        expect(
          find.text('Workout record saved and added to the plan.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'ActiveWorkoutPlanDayTile and WorkoutPlanWorkoutCard display cardio rounds and icon without overflow at 320px width and 200% text scaling',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final cardioWorkout = _buildCardioWorkout();
        final planWorkout = WorkoutPlanWorkoutDto(
          id: 10,
          planVersion: 1,
          position: 1,
          timeOfDay: WorkoutTimeOfDay.morning,
          workoutId: cardioWorkout.id,
          workout: cardioWorkout,
        );
        final planDay = WorkoutPlanDayDto(
          id: 20,
          planVersion: 1,
          day: 1,
          totalWorkouts: 1,
          isRestDay: false,
          planWorkouts: [planWorkout],
        );
        final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.xs);
        final theme = ThemeData();

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      WorkoutPlanWorkoutCard(
                        isDarkTheme: false,
                        sizes: sizes,
                        workoutPlanWorkout: planWorkout,
                      ),
                      ActiveWorkoutPlanDayTile(
                        sizes: sizes,
                        theme: theme,
                        isDarkTheme: false,
                        day: planDay,
                        status: DayProgressStatus.current,
                        week: 1,
                        workoutPlanRecordId: 501,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.directions_run), findsOneWidget);
        expect(find.text('2 rounds'), findsOneWidget);
        expect(find.textContaining('reps'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
