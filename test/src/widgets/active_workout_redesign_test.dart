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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/view_models/editor_draft_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/active_workout_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/active_workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/active_workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_bottom_action_bar.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_cardio_units_exercise.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_progress_bar.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_rest_timer.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_set_exercise_log.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_target_tracker.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_workout_draft.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

class _StubActiveWorkoutCubit extends ActiveWorkoutCubit {
  _StubActiveWorkoutCubit(ActiveWorkoutState initial)
    : super(
        workoutRepository: WorkoutRepository.create(),
        workoutRecordRepository: WorkoutRecordRepository.create(),
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
      ) {
    emit(initial);
  }

  @override
  Future<void> startWorkout(
    int workoutId, {
    int? workoutPlanRecordId,
    int? week,
    int? day,
    int? workoutPosition,
  }) async {}

  @override
  void startRest({int? recommendedSecs, bool? isRoundRest}) {
    emit(
      state.copyWith(
        isResting: true,
        pendingRestSecs: Nullable(
          recommendedSecs ?? state.currentSet?.recommendedRestSecs,
        ),
        isRoundRest: isRoundRest ?? false,
      ),
    );
  }
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      throw TestFailure('Timed out waiting for $finder');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
  }
}

void main() {
  final testDatabase = TestDatabase();
  const emptyMuscles = TargetMuscles(primary: {}, secondary: {});
  const benchPress = ExerciseDto(
    id: 1,
    name: 'Bench Press',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  );

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.delete(EditorDraft.table);
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  testWidgets(
    'ActiveRestTimer counts down to Ready and negative overtime while submitting positive elapsed seconds',
    (tester) async {
      var now = DateTime.utc(2026, 12, 18, 7, 0);
      int? reportedElapsed;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActiveRestTimer(
              recommendedSecs: 90,
              maxSecs: 120,
              now: () => now,
              nextStepSummary: 'Set 2 · Bench Press',
              onNext: (secs) {
                reportedElapsed = secs;
              },
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(AppLinearProgressBar), findsOneWidget);
      expect(find.text('02:00'), findsOneWidget);
      expect(find.text('Resting'), findsOneWidget);
      expect(find.text('Next up: Set 2 · Bench Press'), findsOneWidget);

      now = now.add(const Duration(seconds: 90));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('00:30'), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);

      now = now.add(const Duration(seconds: 35));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('-00:05'), findsOneWidget);
      expect(find.text('Over max'), findsOneWidget);

      await tester.tap(find.text('NEXT'));
      await tester.pump();
      expect(reportedElapsed, 125);
    },
  );

  testWidgets(
    'ActiveSetExerciseLog tracks target live, snaps back on Match, opens Effort sheet, and shows prior sets',
    (tester) async {
      const ResolvedWorkoutSetExerciseTarget target = (
        targetReps: 10,
        targetWeight: 80000,
        effectiveFrom: 1700000000,
        isSetOverride: true,
      );
      int? submittedWeight;
      int? submittedReps;
      WorkoutSetExerciseDifficulty? submittedDifficulty;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActiveSetExerciseLog(
                units: Units.metric,
                initialDifficultyType: WorkoutSetExerciseDifficultyType.rir,
                initialDifficultyValue: 2,
                workoutSetExerciseId: 100,
                exerciseId: 1,
                setNumber: 2,
                initialWeightGrams: 80000,
                initialReps: 10,
                isLoading: false,
                target: target,
                priorSets: const [
                  (setNumber: 1, weightGrams: 80000, reps: 10, hitTarget: true),
                ],
                onLogSet:
                    ({
                      required weightGrams,
                      required reps,
                      required difficulty,
                    }) {
                      submittedWeight = weightGrams;
                      submittedReps = reps;
                      submittedDifficulty = difficulty;
                    },
                onSkip: () {},
                isOptional: false,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(ActiveTargetTracker), findsOneWidget);
      expect(find.text('Target: 80 kg × 10'), findsOneWidget);
      expect(find.text('On target'), findsOneWidget);
      expect(find.text('MATCH'), findsNothing);
      expect(find.text('S1 80×10 ✓'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('active-weight-input')),
        '75',
      );
      await tester.pump();
      expect(find.text('-5 kg'), findsOneWidget);
      expect(find.text('MATCH'), findsOneWidget);

      await tester.tap(find.text('MATCH'));
      await tester.pump();
      expect(find.text('On target'), findsOneWidget);
      expect(find.text('MATCH'), findsNothing);

      // Open Effort sheet and confirm
      await tester.tap(find.text('Effort'));
      await tester.pumpAndSettle();
      expect(find.text('DONE'), findsOneWidget);
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('LOG SET'));
      await tester.pump();
      expect(submittedWeight, 80000);
      expect(submittedReps, 10);
      expect(submittedDifficulty?.type, WorkoutSetExerciseDifficultyType.rir);
    },
  );

  testWidgets(
    'ActiveWorkoutScreen PopScope saves EditorDraft on Leave & resume later, restores paused rest state, and fits 320px/2.0x scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final startedAt = DateTime.now().subtract(const Duration(minutes: 2));
      const workout = WorkoutDto(
        id: 1,
        name: 'Push Day',
        muscleGroups: {MuscleGroup.push},
        muscles: emptyMuscles,
        difficulty: Difficulty.intermediate,
        version: 1,
        isFavorite: false,
        totalSets: 3,
        totalReps: 30,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
        sets: [
          WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            maxRestSecs: 120,
            totalExercises: 1,
            totalReps: 30,
            exercises: [
              WorkoutSetExerciseDto(
                id: 100,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
              ),
            ],
          ),
        ],
      );
      final record = WorkoutRecordDto(
        id: 42,
        workoutId: 1,
        version: 1,
        currentSetPosition: 0,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        startedAt: startedAt,
        totalSets: 3,
        totalReps: 30,
        totalRestSecs: 0,
        totalVolume: 0,
        muscles: emptyMuscles,
      );

      final draftCubit = EditorDraftCubit();
      final profileCubit = ProfileCubit(
        profileRepository: ProfileRepository.create(),
      );
      final planRecordCubit = WorkoutPlanRecordCubit(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final activeCubit = _StubActiveWorkoutCubit(
        ActiveWorkoutState(
          workout: workout,
          workoutRecord: record,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          isResting: true,
          pendingRestSecs: 90,
          currentSetStartedAt: startedAt,
          isLoading: false,
          isCompleted: false,
        ),
      );
      addTearDown(() async {
        await draftCubit.close();
        await profileCubit.close();
        await planRecordCubit.close();
        await activeCubit.close();
      });

      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('Home')),
          ),
          GoRoute(
            path: '/workouts/:id',
            builder: (_, _) => const Scaffold(body: Text('Workout Detail')),
          ),
          GoRoute(
            path: '/workouts/1/active',
            builder: (_, _) => const ActiveWorkoutScreen(workoutId: 1),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
            BlocProvider<WorkoutPlanRecordCubit>.value(value: planRecordCubit),
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            builder: (_, child) => MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 568),
                textScaler: TextScaler.linear(2.0),
              ),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pump();
      router.push('/workouts/1/active');
      await _pumpUntilFound(tester, find.byType(ActiveRestTimer));

      expect(tester.takeException(), isNull);
      expect(find.byType(ActiveProgressBar), findsOneWidget);
      expect(find.byType(ActiveBottomActionBar), findsOneWidget);
      expect(find.byType(ActiveRestTimer), findsOneWidget);

      // Back -> Stay keeps workout open
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Leave workout?'), findsOneWidget);
      await tester.ensureVisible(find.text('STAY'));
      await tester.tap(find.text('STAY'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(ActiveRestTimer), findsOneWidget);

      // Back -> Leave & resume later saves EditorDraft and pops
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.ensureVisible(find.text('LEAVE & RESUME LATER'));
      await tester.tap(find.text('LEAVE & RESUME LATER'));
      await _pumpUntilFound(tester, find.text('Home'));
      expect(find.text('Home'), findsOneWidget);

      final saved = await tester.runAsync(
        () => EditorDraftDao().read(activeWorkoutDraftScope(42)),
      );
      expect(saved, isNotNull);
      final decoded = ActiveWorkoutDraft.tryDecode(saved);
      expect(decoded?.isResting, isTrue);
    },
  );

  testWidgets(
    'ActiveWorkoutScreen restores saved EditorDraft for both Strength rest and paused Cardio time',
    (tester) async {
      final startedAt = DateTime.now().subtract(const Duration(minutes: 3));
      const strengthWorkout = WorkoutDto(
        id: 1,
        name: 'Push Day',
        muscleGroups: {MuscleGroup.push},
        muscles: emptyMuscles,
        difficulty: Difficulty.intermediate,
        version: 1,
        isFavorite: false,
        totalSets: 3,
        totalReps: 30,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
        sets: [
          WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            maxRestSecs: 120,
            totalExercises: 1,
            totalReps: 30,
            exercises: [
              WorkoutSetExerciseDto(
                id: 100,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
              ),
            ],
          ),
        ],
      );
      final strengthRecord = WorkoutRecordDto(
        id: 42,
        workoutId: 1,
        version: 1,
        currentSetPosition: 0,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        startedAt: startedAt,
        totalSets: 3,
        totalReps: 30,
        totalRestSecs: 0,
        totalVolume: 0,
        muscles: emptyMuscles,
      );

      final restStartedAtMs = DateTime.now()
          .subtract(const Duration(seconds: 45))
          .millisecondsSinceEpoch;
      await tester.runAsync(
        () => EditorDraftDao().write(
          activeWorkoutDraftScope(42),
          ActiveWorkoutDraft(
            setPosition: 0,
            setNumber: 1,
            exercisePosition: 0,
            isResting: true,
            restStartedAtMs: restStartedAtMs,
            pendingRestSecs: 90,
            isRoundRest: false,
          ).encode(),
        ),
      );

      final draftCubit = EditorDraftCubit();
      final profileCubit = ProfileCubit(
        profileRepository: ProfileRepository.create(),
      );
      final planRecordCubit = WorkoutPlanRecordCubit(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final strengthCubit = _StubActiveWorkoutCubit(
        ActiveWorkoutState(
          workout: strengthWorkout,
          workoutRecord: strengthRecord,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          isResting: false,
          currentSetStartedAt: startedAt,
          isLoading: false,
          isCompleted: false,
        ),
      );
      addTearDown(() async {
        await draftCubit.close();
        await profileCubit.close();
        await planRecordCubit.close();
        await strengthCubit.close();
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ActiveWorkoutCubit>.value(value: strengthCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
            BlocProvider<WorkoutPlanRecordCubit>.value(value: planRecordCubit),
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
          ],
          child: const MaterialApp(home: ActiveWorkoutScreen(workoutId: 1)),
        ),
      );
      await _pumpUntilFound(tester, find.byType(ActiveRestTimer));
      expect(find.byType(ActiveRestTimer), findsOneWidget);

      // Now verify paused Cardio time draft restore
      const cardioExercise = ExerciseDto(
        id: 2,
        name: 'Treadmill Run',
        description: '',
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.time,
          unitType: CardioUnitType.distance,
          unit: 'm',
        ),
        createdBy: CreatedBy.system,
      );
      const cardioWorkout = WorkoutDto(
        id: 2,
        name: 'Cardio Interval',
        muscleGroups: {MuscleGroup.full},
        muscles: emptyMuscles,
        difficulty: Difficulty.beginner,
        version: 1,
        isFavorite: false,
        totalSets: 1,
        totalReps: 1,
        editorType: EditorType.cardio,
        createdBy: CreatedBy.user,
        cardioSets: [
          WorkoutCardioSetDto(
            id: 20,
            position: 1,
            setType: CardioSetType.interval,
            restSecs: 30,
            rounds: 1,
            exercises: [
              WorkoutCardioSetExerciseDto(
                id: 200,
                position: 1,
                quantity: 60,
                restSecs: 30,
                exerciseId: 2,
                mode: CardioBaseMode.time,
                exercise: cardioExercise,
              ),
            ],
          ),
        ],
      );
      final cardioRecord = WorkoutRecordDto(
        id: 99,
        workoutId: 2,
        version: 1,
        currentSetPosition: 0,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        startedAt: startedAt,
        totalSets: 1,
        totalReps: 1,
        totalRestSecs: 0,
        totalVolume: 0,
        muscles: emptyMuscles,
      );

      await tester.runAsync(
        () => EditorDraftDao().write(
          activeWorkoutDraftScope(99),
          const ActiveWorkoutDraft(
            setPosition: 0,
            setNumber: 1,
            exercisePosition: 0,
            isResting: false,
            cardioAccumulatedMs: 12000,
            cardioRunningSinceMs: null,
            cardioPaused: true,
            cardioRpe: 9,
          ).encode(),
        ),
      );

      final cardioCubit = _StubActiveWorkoutCubit(
        ActiveWorkoutState(
          workout: cardioWorkout,
          workoutRecord: cardioRecord,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          isResting: false,
          currentSetStartedAt: startedAt,
          isLoading: false,
          isCompleted: false,
        ),
      );
      addTearDown(cardioCubit.close);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ActiveWorkoutCubit>.value(value: cardioCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
            BlocProvider<WorkoutPlanRecordCubit>.value(value: planRecordCubit),
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
          ],
          child: const MaterialApp(home: ActiveWorkoutScreen(workoutId: 2)),
        ),
      );
      await _pumpUntilFound(tester, find.text('RESUME'));
      expect(find.text('Paused'), findsOneWidget);
      expect(find.text('00:12'), findsOneWidget);
    },
  );

  testWidgets(
    'ActiveSetExerciseLog nudges weight and reps with live target feedback across metric and imperial',
    (tester) async {
      const ResolvedWorkoutSetExerciseTarget target = (
        targetReps: 10,
        targetWeight: 80000,
        effectiveFrom: 1700000000,
        isSetOverride: false,
      );
      int? loggedWeightGrams;
      int? loggedReps;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActiveSetExerciseLog(
                units: Units.metric,
                initialDifficultyType: WorkoutSetExerciseDifficultyType.rir,
                initialDifficultyValue: 2,
                workoutSetExerciseId: 100,
                exerciseId: 1,
                setNumber: 1,
                initialWeightGrams: 80000,
                initialReps: 10,
                target: target,
                isLoading: false,
                isOptional: false,
                onLogSet:
                    ({
                      required weightGrams,
                      required reps,
                      required difficulty,
                    }) {
                      loggedWeightGrams = weightGrams;
                      loggedReps = reps;
                    },
                onSkip: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('On target'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('active-weight-increment')));
      await tester.pump();
      expect(find.text('+2.5 kg'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('active-weight-decrement')));
      await tester.pump();
      expect(find.text('On target'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('active-reps-increment')));
      await tester.pump();
      expect(find.text('+1 reps'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('active-reps-decrement')));
      await tester.pump();
      expect(find.text('On target'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('active-weight-increment')));
      await tester.tap(find.byKey(const ValueKey('active-reps-increment')));
      await tester.pump();
      await tester.tap(find.text('LOG SET'));
      await tester.pump();
      expect(loggedWeightGrams, 82500);
      expect(loggedReps, 11);

      // Verify imperial ±5 lb steppers and 320px/2.0x fit
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(2.0),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActiveSetExerciseLog(
                units: Units.imperial,
                initialDifficultyType: WorkoutSetExerciseDifficultyType.rir,
                initialDifficultyValue: 2,
                workoutSetExerciseId: 100,
                exerciseId: 1,
                setNumber: 1,
                initialWeightGrams: 45359, // ~100 lb
                initialReps: 10,
                target: target,
                isLoading: false,
                isOptional: false,
                onLogSet: ({
                  required weightGrams,
                  required reps,
                  required difficulty,
                }) {},
                onSkip: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('-5'), findsOneWidget);
      expect(find.text('+5'), findsOneWidget);
    },
  );

  testWidgets(
    'ActiveRestTimer ±15s buttons adjust countdown without altering elapsed seconds submitted',
    (tester) async {
      final now = DateTime.utc(2026, 12, 18, 8, 0);
      int? reportedElapsed;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActiveRestTimer(
              recommendedSecs: 90,
              maxSecs: 120,
              now: () => now,
              onNext: (secs) {
                reportedElapsed = secs;
              },
            ),
          ),
        ),
      );

      expect(find.text('02:00'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('active-rest-plus-15')));
      await tester.pump();
      expect(find.text('02:15'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('active-rest-minus-15')));
      await tester.pump();
      expect(find.text('02:00'), findsOneWidget);

      await tester.tap(find.text('NEXT'));
      await tester.pump();
      expect(reportedElapsed, 0);
    },
  );

  testWidgets(
    'ActiveCardioUnitsExercise nudges quantity by smart step and fits 320px/2.0x scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int? submittedQuantity;
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(2.0),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActiveCardioUnitsExercise(
                workoutCardioSetExerciseId: 201,
                roundNumber: 1,
                initialQuantity: 500,
                targetQuantity: 500,
                unit: 'm',
                isLoading: false,
                onComplete:
                    ({required quantity, required elapsedSecs, required rpe}) {
                      submittedQuantity = quantity;
                    },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('-50'), findsOneWidget);
      expect(find.text('+50'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('active-cardio-units-increment')),
      );
      await tester.tap(
        find.byKey(const ValueKey('active-cardio-units-increment')),
      );
      await tester.pump();
      expect(find.text('+50 m'), findsOneWidget);

      await tester.ensureVisible(find.text('COMPLETE & NEXT'));
      await tester.tap(find.text('COMPLETE & NEXT'));
      await tester.pump();
      expect(submittedQuantity, 550);
    },
  );

  testWidgets(
    'ActiveWorkoutScreen restores rest targets from originating strength group when cursor already advanced',
    (tester) async {
      final startedAt = DateTime.now().subtract(const Duration(minutes: 4));
      const strengthWorkout = WorkoutDto(
        id: 3,
        name: 'Upper Body',
        muscleGroups: {MuscleGroup.push},
        muscles: emptyMuscles,
        difficulty: Difficulty.intermediate,
        version: 1,
        isFavorite: false,
        totalSets: 2,
        totalReps: 20,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
        sets: [
          WorkoutSetDto(
            id: 31,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 1,
            recommendedRestSecs: 120,
            maxRestSecs: 180,
            totalExercises: 1,
            totalReps: 10,
            exercises: [
              WorkoutSetExerciseDto(
                id: 301,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
              ),
            ],
          ),
          WorkoutSetDto(
            id: 32,
            position: 2,
            setType: WorkoutSetType.standard,
            minSets: 1,
            recommendedRestSecs: 30,
            maxRestSecs: 45,
            totalExercises: 1,
            totalReps: 10,
            exercises: [
              WorkoutSetExerciseDto(
                id: 302,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
              ),
            ],
          ),
        ],
      );
      final strengthRecord = WorkoutRecordDto(
        id: 142,
        workoutId: 3,
        version: 1,
        currentSetPosition: 1,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        startedAt: startedAt,
        totalSets: 2,
        totalReps: 20,
        totalRestSecs: 0,
        totalVolume: 0,
        muscles: emptyMuscles,
      );

      final restStartedAtMs = DateTime.now()
          .subtract(const Duration(seconds: 20))
          .millisecondsSinceEpoch;
      await tester.runAsync(
        () => EditorDraftDao().write(
          activeWorkoutDraftScope(142),
          ActiveWorkoutDraft(
            setPosition: 0,
            setNumber: 1,
            exercisePosition: 0,
            isResting: true,
            restStartedAtMs: restStartedAtMs,
            pendingRestSecs: 120,
            isRoundRest: true,
            restOriginSetPosition: 0,
            restOriginSetNumber: 1,
            restOriginExercisePosition: 0,
          ).encode(),
        ),
      );

      final draftCubit = EditorDraftCubit();
      final profileCubit = ProfileCubit(
        profileRepository: ProfileRepository.create(),
      );
      final planRecordCubit = WorkoutPlanRecordCubit(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final strengthCubit = _StubActiveWorkoutCubit(
        ActiveWorkoutState(
          workout: strengthWorkout,
          workoutRecord: strengthRecord,
          currentSetPosition: 1,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          isResting: false,
          currentSetStartedAt: startedAt,
          isLoading: false,
          isCompleted: false,
        ),
      );
      addTearDown(() async {
        await draftCubit.close();
        await profileCubit.close();
        await planRecordCubit.close();
        await strengthCubit.close();
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ActiveWorkoutCubit>.value(value: strengthCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
            BlocProvider<WorkoutPlanRecordCubit>.value(value: planRecordCubit),
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
          ],
          child: const MaterialApp(home: ActiveWorkoutScreen(workoutId: 3)),
        ),
      );
      await _pumpUntilFound(tester, find.byType(ActiveRestTimer));

      final timer = tester.widget<ActiveRestTimer>(
        find.byType(ActiveRestTimer),
      );
      expect(timer.recommendedSecs, 120);
      expect(timer.maxSecs, 180);
    },
  );

  testWidgets(
    'ActiveWorkoutScreen keeps screen open on failed draft checkpoint and retries same payload',
    (tester) async {
      final db = await testDatabase.db;
      const recordId = 242;
      final scope = activeWorkoutDraftScope(recordId);
      await tester.runAsync(() async {
        await db.execute('''
          CREATE TRIGGER block_active_draft_insert
          BEFORE INSERT ON ${EditorDraft.table}
          WHEN NEW.${EditorDraftColumns.scope.value} = '$scope'
          BEGIN
            SELECT RAISE(ABORT, 'Simulated SQLite draft failure');
          END;
        ''');
      });
      addTearDown(
        () => db.execute('DROP TRIGGER IF EXISTS block_active_draft_insert'),
      );

      final startedAt = DateTime.now().subtract(const Duration(minutes: 2));
      const strengthWorkout = WorkoutDto(
        id: 4,
        name: 'Checkpoint Failure Workout',
        muscleGroups: {MuscleGroup.push},
        muscles: emptyMuscles,
        difficulty: Difficulty.beginner,
        version: 1,
        isFavorite: false,
        totalSets: 2,
        totalReps: 20,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
        sets: [
          WorkoutSetDto(
            id: 41,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 2,
            recommendedRestSecs: 90,
            maxRestSecs: 120,
            totalExercises: 1,
            totalReps: 20,
            exercises: [
              WorkoutSetExerciseDto(
                id: 401,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
              ),
            ],
          ),
        ],
      );
      final strengthRecord = WorkoutRecordDto(
        id: recordId,
        workoutId: 4,
        version: 1,
        currentSetPosition: 0,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        startedAt: startedAt,
        totalSets: 2,
        totalReps: 20,
        totalRestSecs: 0,
        totalVolume: 0,
        muscles: emptyMuscles,
      );

      final draftCubit = EditorDraftCubit();
      final profileCubit = ProfileCubit(
        profileRepository: ProfileRepository.create(),
      );
      final planRecordCubit = WorkoutPlanRecordCubit(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final strengthCubit = _StubActiveWorkoutCubit(
        ActiveWorkoutState(
          workout: strengthWorkout,
          workoutRecord: strengthRecord,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          isResting: false,
          currentSetStartedAt: startedAt,
          isLoading: false,
          isCompleted: false,
        ),
      );
      addTearDown(() async {
        await draftCubit.close();
        await profileCubit.close();
        await planRecordCubit.close();
        await strengthCubit.close();
      });

      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('HOME_SENTINEL')),
          ),
          GoRoute(
            path: '/active',
            builder: (_, _) => const ActiveWorkoutScreen(workoutId: 4),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ActiveWorkoutCubit>.value(value: strengthCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
            BlocProvider<WorkoutPlanRecordCubit>.value(value: planRecordCubit),
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      router.push('/active');
      await tester.pumpAndSettle();

      // 1. Failing write keeps screen open and surfaces an error snackbar.
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('LEAVE & RESUME LATER'));
      await _pumpUntilFound(tester, find.text('Could not save workout draft.'));
      expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
      expect(find.text('HOME_SENTINEL'), findsNothing);
      expect(await tester.runAsync(() => EditorDraftDao().read(scope)), isNull);

      // 2. Drop trigger and retry without changing inputs: must actually write and pop.
      await tester.runAsync(
        () => db.execute('DROP TRIGGER IF EXISTS block_active_draft_insert'),
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('LEAVE & RESUME LATER'));
      await _pumpUntilFound(tester, find.text('HOME_SENTINEL'));
      expect(
        await tester.runAsync(() => EditorDraftDao().read(scope)),
        isNotNull,
      );
    },
  );

  testWidgets(
    'ActiveWorkoutScreen skips delayed draft restore when user edits before read completes',
    (tester) async {
      const recordId = 342;
      final scope = activeWorkoutDraftScope(recordId);
      final startedAt = DateTime.now().subtract(const Duration(minutes: 2));
      await tester.runAsync(
        () => EditorDraftDao().write(
          scope,
          ActiveWorkoutDraft(
            setPosition: 0,
            setNumber: 1,
            exercisePosition: 0,
            isResting: true,
            restStartedAtMs: DateTime.now()
                .subtract(const Duration(seconds: 15))
                .millisecondsSinceEpoch,
            pendingRestSecs: 90,
            isRoundRest: false,
            restOriginSetPosition: 0,
            restOriginSetNumber: 1,
            restOriginExercisePosition: 0,
          ).encode(),
        ),
      );

      const strengthWorkout = WorkoutDto(
        id: 5,
        name: 'Race Guard Workout',
        muscleGroups: {MuscleGroup.push},
        muscles: emptyMuscles,
        difficulty: Difficulty.beginner,
        version: 1,
        isFavorite: false,
        totalSets: 2,
        totalReps: 20,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
        sets: [
          WorkoutSetDto(
            id: 51,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 2,
            recommendedRestSecs: 90,
            maxRestSecs: 120,
            totalExercises: 1,
            totalReps: 20,
            exercises: [
              WorkoutSetExerciseDto(
                id: 501,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
              ),
            ],
          ),
        ],
      );
      final strengthRecord = WorkoutRecordDto(
        id: recordId,
        workoutId: 5,
        version: 1,
        currentSetPosition: 0,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        startedAt: startedAt,
        totalSets: 2,
        totalReps: 20,
        totalRestSecs: 0,
        totalVolume: 0,
        muscles: emptyMuscles,
      );

      final draftCubit = EditorDraftCubit();
      final profileCubit = ProfileCubit(
        profileRepository: ProfileRepository.create(),
      );
      final planRecordCubit = WorkoutPlanRecordCubit(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final strengthCubit = _StubActiveWorkoutCubit(
        ActiveWorkoutState(
          workout: strengthWorkout,
          workoutRecord: strengthRecord,
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          isResting: false,
          currentSetStartedAt: startedAt,
          isLoading: false,
          isCompleted: false,
        ),
      );
      addTearDown(() async {
        await draftCubit.close();
        await profileCubit.close();
        await planRecordCubit.close();
        await strengthCubit.close();
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<ActiveWorkoutCubit>.value(value: strengthCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
            BlocProvider<WorkoutPlanRecordCubit>.value(value: planRecordCubit),
            BlocProvider<EditorDraftCubit>.value(value: draftCubit),
          ],
          child: const MaterialApp(home: ActiveWorkoutScreen(workoutId: 5)),
        ),
      );
      // Before the async draft read resolves, simulate a user edit on reps.
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('active-reps-increment')));
      await tester.pump();

      // Let the async draft read complete; the edit generation changed so the
      // delayed rest draft must NOT replace the active input form.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(find.byType(ActiveRestTimer), findsNothing);
      expect(find.byType(ActiveSetExerciseLog), findsOneWidget);
    },
  );
}
