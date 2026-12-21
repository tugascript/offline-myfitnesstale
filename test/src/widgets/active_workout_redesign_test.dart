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
  Future<bool> logExerciseSet({
    required int position,
    required int reps,
    required int weight,
    required int setNumber,
    required WorkoutSetExerciseDifficulty difficulty,
    int? restSecs,
  }) async => true;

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

  Future<void> pumpSetLog(
    WidgetTester tester, {
    required ResolvedWorkoutSetExerciseTarget target,
    Units units = Units.metric,
    int setNumber = 1,
    int initialWeightGrams = 80000,
    List<({int setNumber, int weightGrams, int reps, bool hitTarget})>
        priorSets =
        const [],
    bool scale2x = false,
    void Function({
      required int weightGrams,
      required int reps,
      required WorkoutSetExerciseDifficulty difficulty,
    })?
    onLogSet,
  }) => tester.pumpWidget(
    MaterialApp(
      builder: scale2x
          ? (_, child) => MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 568),
                textScaler: TextScaler.linear(2.0),
              ),
              child: child!,
            )
          : null,
      home: Scaffold(
        body: SingleChildScrollView(
          child: ActiveSetExerciseLog(
            units: units,
            initialDifficultyType: WorkoutSetExerciseDifficultyType.rir,
            initialDifficultyValue: 2,
            workoutSetExerciseId: 100,
            exerciseId: 1,
            setNumber: setNumber,
            initialWeightGrams: initialWeightGrams,
            initialReps: 10,
            isLoading: false,
            target: target,
            priorSets: priorSets,
            onLogSet:
                onLogSet ??
                ({required weightGrams, required reps, required difficulty}) {},
            onSkip: () {},
            isOptional: false,
          ),
        ),
      ),
    ),
  );

  Future<void> writeRestDraft(
    WidgetTester tester,
    int recordId, {
    required int pendingRestSecs,
    int restAgoSecs = 20,
    bool isRoundRest = false,
    int? originSetPosition,
    int? originSetNumber,
    int? originExercisePosition,
  }) => tester.runAsync(
    () => EditorDraftDao().write(
      activeWorkoutDraftScope(recordId),
      ActiveWorkoutDraft(
        setPosition: 0,
        setNumber: 1,
        exercisePosition: 0,
        isResting: true,
        restStartedAtMs: DateTime.now()
            .subtract(Duration(seconds: restAgoSecs))
            .millisecondsSinceEpoch,
        pendingRestSecs: pendingRestSecs,
        isRoundRest: isRoundRest,
        restOriginSetPosition: originSetPosition,
        restOriginSetNumber: originSetNumber,
        restOriginExercisePosition: originExercisePosition,
      ).encode(),
    ),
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

      await pumpSetLog(
        tester,
        target: target,
        setNumber: 2,
        priorSets: const [
          (setNumber: 1, weightGrams: 80000, reps: 10, hitTarget: true),
        ],
        onLogSet: ({required weightGrams, required reps, required difficulty}) {
          submittedWeight = weightGrams;
          submittedReps = reps;
          submittedDifficulty = difficulty;
        },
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

  WorkoutSetDto makeSet({
    required int id,
    int position = 1,
    int minSets = 3,
    int recommendedRestSecs = 90,
    int maxRestSecs = 120,
    int totalReps = 30,
  }) => WorkoutSetDto(
    id: id,
    position: position,
    setType: WorkoutSetType.standard,
    minSets: minSets,
    recommendedRestSecs: recommendedRestSecs,
    maxRestSecs: maxRestSecs,
    totalExercises: 1,
    totalReps: totalReps,
    exercises: [
      WorkoutSetExerciseDto(
        id: id * 10,
        position: 1,
        minReps: 8,
        maxReps: 10,
        exerciseId: 1,
        toMaxReps: false,
        exercise: benchPress,
      ),
    ],
  );

  WorkoutDto makeWorkout({
    required int id,
    required String name,
    required List<WorkoutSetDto> sets,
    Difficulty difficulty = Difficulty.intermediate,
    int totalSets = 3,
    int totalReps = 30,
  }) => WorkoutDto(
    id: id,
    name: name,
    muscleGroups: const {MuscleGroup.push},
    muscles: emptyMuscles,
    difficulty: difficulty,
    version: 1,
    isFavorite: false,
    totalSets: totalSets,
    totalReps: totalReps,
    editorType: EditorType.basic,
    createdBy: CreatedBy.user,
    sets: sets,
  );

  WorkoutRecordDto makeRecord({
    required int id,
    required int workoutId,
    required DateTime startedAt,
    int currentSetPosition = 0,
    int totalSets = 3,
    int totalReps = 30,
  }) => WorkoutRecordDto(
    id: id,
    workoutId: workoutId,
    version: 1,
    currentSetPosition: currentSetPosition,
    currentSetNumber: 1,
    currentExercisePosition: 0,
    startedAt: startedAt,
    totalSets: totalSets,
    totalReps: totalReps,
    totalRestSecs: 0,
    totalVolume: 0,
    muscles: emptyMuscles,
  );

  Future<GoRouter?> pumpActive(
    WidgetTester tester, {
    required WorkoutDto workout,
    required WorkoutRecordDto record,
    required DateTime startedAt,
    int currentSetPosition = 0,
    bool isResting = false,
    int? pendingRestSecs,
    String? homeSentinel,
    Size? viewport,
    double textScale = 1.0,
    EditorDraftCubit? sharedDraftCubit,
    ProfileCubit? sharedProfileCubit,
    WorkoutPlanRecordCubit? sharedPlanRecordCubit,
  }) async {
    final draftCubit = sharedDraftCubit ?? EditorDraftCubit();
    final profileCubit =
        sharedProfileCubit ??
        ProfileCubit(profileRepository: ProfileRepository.create());
    final planRecordCubit =
        sharedPlanRecordCubit ??
        WorkoutPlanRecordCubit(
          workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
          workoutPlanRepository: WorkoutPlanRepository.create(),
        );
    final activeCubit = _StubActiveWorkoutCubit(
      ActiveWorkoutState(
        workout: workout,
        workoutRecord: record,
        currentSetPosition: currentSetPosition,
        currentSetNumber: 1,
        currentExercisePosition: 0,
        isResting: isResting,
        pendingRestSecs: pendingRestSecs,
        currentSetStartedAt: startedAt,
        isLoading: false,
        isCompleted: false,
      ),
    );
    addTearDown(() async {
      await activeCubit.close();
      if (sharedDraftCubit == null) await draftCubit.close();
      if (sharedProfileCubit == null) await profileCubit.close();
      if (sharedPlanRecordCubit == null) await planRecordCubit.close();
    });

    final providers = [
      BlocProvider<ActiveWorkoutCubit>.value(value: activeCubit),
      BlocProvider<ProfileCubit>.value(value: profileCubit),
      BlocProvider<WorkoutPlanRecordCubit>.value(value: planRecordCubit),
      BlocProvider<EditorDraftCubit>.value(value: draftCubit),
    ];

    Widget wrapMedia(Widget child) => viewport == null
        ? child
        : MediaQuery(
            data: MediaQueryData(
              size: viewport,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child,
          );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();

    if (homeSentinel == null) {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: providers,
          child: MaterialApp(home: ActiveWorkoutScreen(workoutId: workout.id)),
        ),
      );
      return null;
    }

    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, _) => Scaffold(body: Text(homeSentinel)),
        ),
        GoRoute(
          path: '/active',
          builder: (_, _) => ActiveWorkoutScreen(workoutId: workout.id),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: providers,
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => wrapMedia(child!),
        ),
      ),
    );
    await tester.pump();
    router.push('/active');
    return router;
  }

  testWidgets(
    'ActiveWorkoutScreen PopScope saves EditorDraft on Leave & resume later, restores paused rest state, and fits 320px/2.0x scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final startedAt = DateTime.now().subtract(const Duration(minutes: 2));
      await pumpActive(
        tester,
        workout: makeWorkout(id: 1, name: 'Push Day', sets: [makeSet(id: 10)]),
        record: makeRecord(id: 42, workoutId: 1, startedAt: startedAt),
        startedAt: startedAt,
        isResting: true,
        pendingRestSecs: 90,
        homeSentinel: 'Home',
        viewport: const Size(320, 568),
        textScale: 2.0,
      );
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
      await writeRestDraft(tester, 42, pendingRestSecs: 90, restAgoSecs: 45);

      final draftCubit = EditorDraftCubit();
      final profileCubit = ProfileCubit(
        profileRepository: ProfileRepository.create(),
      );
      final planRecordCubit = WorkoutPlanRecordCubit(
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      addTearDown(() async {
        await draftCubit.close();
        await profileCubit.close();
        await planRecordCubit.close();
      });

      await pumpActive(
        tester,
        workout: makeWorkout(id: 1, name: 'Push Day', sets: [makeSet(id: 10)]),
        record: makeRecord(id: 42, workoutId: 1, startedAt: startedAt),
        startedAt: startedAt,
        sharedDraftCubit: draftCubit,
        sharedProfileCubit: profileCubit,
        sharedPlanRecordCubit: planRecordCubit,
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

      await pumpActive(
        tester,
        workout: cardioWorkout,
        record: makeRecord(
          id: 99,
          workoutId: 2,
          startedAt: startedAt,
          totalSets: 1,
          totalReps: 1,
        ),
        startedAt: startedAt,
        sharedDraftCubit: draftCubit,
        sharedProfileCubit: profileCubit,
        sharedPlanRecordCubit: planRecordCubit,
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

      await pumpSetLog(
        tester,
        target: target,
        onLogSet: ({required weightGrams, required reps, required difficulty}) {
          loggedWeightGrams = weightGrams;
          loggedReps = reps;
        },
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

      await pumpSetLog(
        tester,
        target: target,
        units: Units.imperial,
        initialWeightGrams: 45359, // ~100 lb
        scale2x: true,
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
      await writeRestDraft(
        tester,
        142,
        pendingRestSecs: 120,
        isRoundRest: true,
        originSetPosition: 0,
        originSetNumber: 1,
        originExercisePosition: 0,
      );

      await pumpActive(
        tester,
        workout: makeWorkout(
          id: 3,
          name: 'Upper Body',
          totalSets: 2,
          totalReps: 20,
          sets: [
            makeSet(
              id: 31,
              minSets: 1,
              recommendedRestSecs: 120,
              maxRestSecs: 180,
              totalReps: 10,
            ),
            makeSet(
              id: 32,
              position: 2,
              minSets: 1,
              recommendedRestSecs: 30,
              maxRestSecs: 45,
              totalReps: 10,
            ),
          ],
        ),
        record: makeRecord(
          id: 142,
          workoutId: 3,
          startedAt: startedAt,
          currentSetPosition: 1,
          totalSets: 2,
          totalReps: 20,
        ),
        startedAt: startedAt,
        currentSetPosition: 1,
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
      await pumpActive(
        tester,
        workout: makeWorkout(
          id: 4,
          name: 'Checkpoint Failure Workout',
          difficulty: Difficulty.beginner,
          totalSets: 2,
          totalReps: 20,
          sets: [makeSet(id: 41, minSets: 2, totalReps: 20)],
        ),
        record: makeRecord(
          id: recordId,
          workoutId: 4,
          startedAt: startedAt,
          totalSets: 2,
          totalReps: 20,
        ),
        startedAt: startedAt,
        homeSentinel: 'HOME_SENTINEL',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('LEAVE & RESUME LATER'));
      await _pumpUntilFound(tester, find.text('Could not save workout draft.'));
      expect(find.byType(ActiveWorkoutScreen), findsOneWidget);
      expect(find.text('HOME_SENTINEL'), findsNothing);
      expect(await tester.runAsync(() => EditorDraftDao().read(scope)), isNull);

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
      final startedAt = DateTime.now().subtract(const Duration(minutes: 2));
      await writeRestDraft(
        tester,
        recordId,
        pendingRestSecs: 90,
        restAgoSecs: 15,
        originSetPosition: 0,
        originSetNumber: 1,
        originExercisePosition: 0,
      );

      await pumpActive(
        tester,
        workout: makeWorkout(
          id: 5,
          name: 'Race Guard Workout',
          difficulty: Difficulty.beginner,
          totalSets: 2,
          totalReps: 20,
          sets: [makeSet(id: 51, minSets: 2, totalReps: 20)],
        ),
        record: makeRecord(
          id: recordId,
          workoutId: 5,
          startedAt: startedAt,
          totalSets: 2,
          totalReps: 20,
        ),
        startedAt: startedAt,
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('active-reps-increment')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(find.byType(ActiveRestTimer), findsNothing);
      expect(find.byType(ActiveSetExerciseLog), findsOneWidget);
    },
  );

  testWidgets(
    'ActiveWorkoutScreen persists resting draft immediately when logging strength set into rest',
    (tester) async {
      const recordId = 442;
      final scope = activeWorkoutDraftScope(recordId);
      final startedAt = DateTime.now().subtract(const Duration(minutes: 1));
      final dao = EditorDraftDao();

      await pumpActive(
        tester,
        workout: makeWorkout(
          id: 6,
          name: 'Immediate Rest Draft Workout',
          difficulty: Difficulty.beginner,
          totalSets: 2,
          totalReps: 20,
          sets: [makeSet(id: 61, minSets: 2, totalReps: 20)],
        ),
        record: makeRecord(
          id: recordId,
          workoutId: 6,
          startedAt: startedAt,
          totalSets: 2,
          totalReps: 20,
        ),
        startedAt: startedAt,
      );
      await _pumpUntilFound(tester, find.byType(ActiveSetExerciseLog));

      await tester.tap(find.byKey(const ValueKey('active-reps-increment')));
      await tester.pump();
      await tester.tap(find.text('LOG SET'));
      await _pumpUntilFound(tester, find.byType(ActiveRestTimer));

      String? raw;
      for (int i = 0; i < 40; i++) {
        raw = await tester.runAsync<String?>(() => dao.read(scope));
        if (raw != null) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      expect(raw, isNotNull);
      final draft = ActiveWorkoutDraft.tryDecode(raw);
      expect(draft?.isResting, isTrue);
    },
  );
}
