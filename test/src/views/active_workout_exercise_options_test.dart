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
import 'package:material_ui/material_ui.dart';

import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/profile_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_option_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/states/profile_state.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/active_workout_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/active_workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/active_workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/workout_set_exercise_option_modal.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _TestProfileCubit extends ProfileCubit {
  _TestProfileCubit() : super(profileRepository: ProfileRepository.create()) {
    emit(
      ProfileState(
        profile: ProfileDto(
          id: 1,
          name: 'Tester',
          height: 175,
          gender: Gender.other,
          birthdate: DateTime(1995),
        ),
        system: const SystemDto(
          id: 1,
          units: Units.metric,
          theme: ThemeType.system,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
        ),
        isLoading: false,
        isInitiated: true,
      ),
    );
  }
}

class _TestActiveWorkoutCubit extends ActiveWorkoutCubit {
  _TestActiveWorkoutCubit(ActiveWorkoutState initialState)
    : super(
        workoutRepository: WorkoutRepository.create(),
        workoutRecordRepository: WorkoutRecordRepository.create(),
        workoutPlanRecordRepository: WorkoutPlanRecordRepository.create(),
      ) {
    emit(initialState);
  }

  final List<int> loggedExerciseIds = [];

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
  }) async {
    final currentExercise = state.currentExercise;
    if (currentExercise != null) {
      loggedExerciseIds.add(
        state.currentSelectedExerciseId ?? currentExercise.exerciseId,
      );
    }
    return true;
  }
}

ExerciseDto _exercise(int id, String name) {
  return ExerciseDto(
    id: id,
    name: name,
    description: '',
    details: const StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
      weightProgress: ExerciseWeightProgress.positive,
    ),
    difficulty: Difficulty.intermediate,
    createdBy: CreatedBy.system,
    isFavorite: false,
  );
}

ActiveWorkoutState _buildState({
  required List<WorkoutSetDto> sets,
  int currentSetPosition = 0,
  int currentSetNumber = 1,
  int currentExercisePosition = 0,
  bool isResting = false,
  Map<int, int> selectedExerciseIds = const {},
}) {
  final workout = WorkoutDto(
    id: 1,
    name: 'Upper Body',
    muscleGroups: const {MuscleGroup.push},
    muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
    difficulty: Difficulty.intermediate,
    version: 1,
    isFavorite: false,
    totalSets: sets.fold(0, (sum, s) => sum + (s.maxSets ?? s.minSets)),
    totalReps: 30,
    editorType: EditorType.advanced,
    createdBy: CreatedBy.user,
    sets: sets,
  );
  final record = WorkoutRecordDto(
    id: 100,
    workoutId: 1,
    currentSetPosition: currentSetPosition,
    currentSetNumber: currentSetNumber,
    currentExercisePosition: currentExercisePosition,
    totalSets: 0,
    totalReps: 0,
    totalRestSecs: 0,
    totalVolume: 0,
    muscles: const TargetMuscles(primary: {}, secondary: {}),
    startedAt: DateTime(2026, 5, 1),
  );
  return ActiveWorkoutState.initial().copyWith(
    workout: Nullable(workout),
    workoutRecord: Nullable(record),
    currentSetPosition: currentSetPosition,
    currentSetNumber: currentSetNumber,
    currentExercisePosition: currentExercisePosition,
    isResting: isResting,
    selectedExerciseIds: selectedExerciseIds,
  );
}

void main() {
  final bench = _exercise(10, 'Barbell Bench Press');
  final inclineDb = _exercise(11, 'Incline Dumbbell Press');
  final machinePress = _exercise(12, 'Machine Chest Press');
  final row = _exercise(20, 'Barbell Row');
  final cableRow = _exercise(21, 'Seated Cable Row');

  final setWithOptions = WorkoutSetDto(
    id: 1,
    position: 1,
    setType: WorkoutSetType.standard,
    minSets: 3,
    recommendedRestSecs: 90,
    totalExercises: 1,
    totalReps: 24,
    exercises: [
      WorkoutSetExerciseDto(
        id: 101,
        position: 1,
        minReps: 8,
        exerciseId: bench.id,
        toMaxReps: false,
        exercise: bench,
        options: [
          WorkoutSetExerciseOptionDto(
            id: 1,
            workoutSetExerciseId: 101,
            exerciseId: inclineDb.id,
            position: 1,
            exercise: inclineDb,
          ),
          WorkoutSetExerciseOptionDto(
            id: 2,
            workoutSetExerciseId: 101,
            exerciseId: machinePress.id,
            position: 2,
            exercise: machinePress,
          ),
        ],
      ),
    ],
  );

  final setWithoutOptions = WorkoutSetDto(
    id: 2,
    position: 1,
    setType: WorkoutSetType.standard,
    minSets: 3,
    recommendedRestSecs: 90,
    totalExercises: 1,
    totalReps: 24,
    exercises: [
      WorkoutSetExerciseDto(
        id: 102,
        position: 1,
        minReps: 8,
        exerciseId: row.id,
        toMaxReps: false,
        exercise: row,
      ),
    ],
  );

  final superset = WorkoutSetDto(
    id: 3,
    position: 1,
    setType: WorkoutSetType.superSet,
    minSets: 2,
    recommendedRestSecs: 90,
    totalExercises: 2,
    totalReps: 32,
    exercises: [
      WorkoutSetExerciseDto(
        id: 201,
        position: 1,
        minReps: 8,
        exerciseId: bench.id,
        toMaxReps: false,
        exercise: bench,
        options: [
          WorkoutSetExerciseOptionDto(
            id: 10,
            workoutSetExerciseId: 201,
            exerciseId: inclineDb.id,
            position: 1,
            exercise: inclineDb,
          ),
        ],
      ),
      WorkoutSetExerciseDto(
        id: 202,
        position: 2,
        minReps: 8,
        exerciseId: row.id,
        toMaxReps: false,
        exercise: row,
        options: [
          WorkoutSetExerciseOptionDto(
            id: 11,
            workoutSetExerciseId: 202,
            exerciseId: cableRow.id,
            position: 1,
            exercise: cableRow,
          ),
        ],
      ),
    ],
  );

  Future<void> pumpScreen(
    WidgetTester tester, {
    required _TestActiveWorkoutCubit cubit,
    double textScale = 1.0,
  }) async {
    final profileCubit = _TestProfileCubit();
    addTearDown(profileCubit.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<ActiveWorkoutCubit>.value(value: cubit),
          BlocProvider<ProfileCubit>.value(value: profileCubit),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const ActiveWorkoutScreen(workoutId: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'allows changing exercise on Set 1 via modal and updates ActiveExerciseCard',
    (tester) async {
      final cubit = _TestActiveWorkoutCubit(
        _buildState(sets: [setWithOptions], currentSetNumber: 1),
      );
      addTearDown(cubit.close);

      await pumpScreen(tester, cubit: cubit);

      expect(find.text('Barbell Bench Press'), findsOneWidget);
      expect(find.text('CHANGE EXERCISE'), findsOneWidget);

      await tester.tap(find.text('CHANGE EXERCISE'));
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutSetExerciseOptionModal), findsOneWidget);
      expect(find.text('Incline Dumbbell Press'), findsOneWidget);
      expect(find.text('Machine Chest Press'), findsOneWidget);

      final semanticsHandle = tester.ensureSemantics();
      try {
        final modalFinder = find.byType(WorkoutSetExerciseOptionModal);
        final selectedTileSemantics = tester.getSemantics(
          find.descendant(
            of: modalFinder,
            matching: find.text('Barbell Bench Press'),
          ),
        );
        expect(
          selectedTileSemantics,
          matchesSemantics(
            isButton: true,
            hasSelectedState: true,
            isSelected: true,
            isFocusable: true,
            hasFocusAction: true,
            hasTapAction: true,
            label: 'Barbell Bench Press\nDefault',
          ),
        );

        final unselectedTileSemantics = tester.getSemantics(
          find.descendant(
            of: modalFinder,
            matching: find.text('Incline Dumbbell Press'),
          ),
        );
        expect(
          unselectedTileSemantics,
          matchesSemantics(
            isButton: true,
            hasSelectedState: true,
            isSelected: false,
            isFocusable: true,
            hasFocusAction: true,
            hasTapAction: true,
            label: 'Incline Dumbbell Press',
          ),
        );
      } finally {
        semanticsHandle.dispose();
      }

      await tester.tap(find.text('Incline Dumbbell Press'));
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutSetExerciseOptionModal), findsNothing);
      expect(find.text('Incline Dumbbell Press'), findsOneWidget);
      expect(cubit.state.currentSelectedExerciseId, inclineDb.id);
    },
  );

  testWidgets(
    'hides Change exercise button on Set 2+, while resting, and when no options exist',
    (tester) async {
      // Set 2+
      final set2Cubit = _TestActiveWorkoutCubit(
        _buildState(
          sets: [setWithOptions],
          currentSetNumber: 2,
          selectedExerciseIds: {101: inclineDb.id},
        ),
      );
      addTearDown(set2Cubit.close);
      await pumpScreen(tester, cubit: set2Cubit);
      expect(find.text('Incline Dumbbell Press'), findsOneWidget);
      expect(find.text('CHANGE EXERCISE'), findsNothing);

      // Resting after Set 1
      final restingCubit = _TestActiveWorkoutCubit(
        _buildState(
          sets: [setWithOptions],
          currentSetNumber: 1,
          isResting: true,
        ),
      );
      addTearDown(restingCubit.close);
      await pumpScreen(tester, cubit: restingCubit);
      expect(find.text('CHANGE EXERCISE'), findsNothing);

      // No options configured
      final noOptionsCubit = _TestActiveWorkoutCubit(
        _buildState(sets: [setWithoutOptions], currentSetNumber: 1),
      );
      addTearDown(noOptionsCubit.close);
      await pumpScreen(tester, cubit: noOptionsCubit);
      expect(find.text('Barbell Row'), findsOneWidget);
      expect(find.text('CHANGE EXERCISE'), findsNothing);
    },
  );

  testWidgets('superset slots swap independently on Set 1', (tester) async {
    final cubit = _TestActiveWorkoutCubit(
      _buildState(
        sets: [superset],
        currentSetNumber: 1,
        currentExercisePosition: 0,
      ),
    );
    addTearDown(cubit.close);

    await pumpScreen(tester, cubit: cubit);
    expect(find.text('Barbell Bench Press'), findsOneWidget);

    await tester.tap(find.text('CHANGE EXERCISE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Incline Dumbbell Press'));
    await tester.pumpAndSettle();
    expect(cubit.state.selectedExerciseIds, {201: inclineDb.id});

    // Advance to second exercise of Set 1
    cubit.nextExercise();
    await tester.pumpAndSettle();
    expect(find.text('Barbell Row'), findsOneWidget);
    expect(find.text('CHANGE EXERCISE'), findsOneWidget);

    await tester.tap(find.text('CHANGE EXERCISE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seated Cable Row'));
    await tester.pumpAndSettle();
    expect(cubit.state.selectedExerciseIds, {
      201: inclineDb.id,
      202: cableRow.id,
    });
  });

  testWidgets(
    'drop set keeps selected alternative across all steps and sets and hides Change exercise after step 1',
    (tester) async {
      final dropSet = WorkoutSetDto(
        id: 4,
        position: 1,
        setType: WorkoutSetType.drop,
        minSets: 2,
        recommendedRestSecs: 60,
        totalExercises: 2,
        totalReps: 32,
        exercises: [
          WorkoutSetExerciseDto(
            id: 401,
            position: 1,
            minReps: 10,
            exerciseId: bench.id,
            toMaxReps: false,
            exercise: bench,
            options: [
              WorkoutSetExerciseOptionDto(
                id: 41,
                workoutSetExerciseId: 401,
                exerciseId: inclineDb.id,
                position: 1,
                exercise: inclineDb,
              ),
            ],
          ),
          WorkoutSetExerciseDto(
            id: 402,
            position: 2,
            minReps: 8,
            exerciseId: bench.id,
            toMaxReps: false,
            exercise: bench,
            options: [
              WorkoutSetExerciseOptionDto(
                id: 42,
                workoutSetExerciseId: 402,
                exerciseId: inclineDb.id,
                position: 1,
                exercise: inclineDb,
              ),
            ],
          ),
        ],
      );

      final cubit = _TestActiveWorkoutCubit(
        _buildState(
          sets: [dropSet],
          currentSetNumber: 1,
          currentExercisePosition: 0,
        ),
      );
      addTearDown(cubit.close);

      await pumpScreen(tester, cubit: cubit);
      expect(find.text('Barbell Bench Press'), findsOneWidget);
      expect(find.text('CHANGE EXERCISE'), findsOneWidget);

      await tester.tap(find.text('CHANGE EXERCISE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Incline Dumbbell Press'));
      await tester.pumpAndSettle();

      expect(find.text('Incline Dumbbell Press'), findsOneWidget);
      expect(cubit.state.selectedExerciseIds, {
        401: inclineDb.id,
        402: inclineDb.id,
      });

      // Set 1 Step 2: stays on alternative and locks Change exercise.
      cubit.nextExercise();
      await tester.pumpAndSettle();
      expect(find.text('Incline Dumbbell Press'), findsOneWidget);
      expect(find.text('Barbell Bench Press'), findsNothing);
      expect(find.text('CHANGE EXERCISE'), findsNothing);

      // Set 2 Step 1: stays on alternative and stays locked.
      cubit.nextExercise();
      await tester.pumpAndSettle();
      expect(find.text('Incline Dumbbell Press'), findsOneWidget);
      expect(find.text('CHANGE EXERCISE'), findsNothing);

      // Set 2 Step 2: stays on alternative and stays locked.
      cubit.nextExercise();
      await tester.pumpAndSettle();
      expect(find.text('Incline Dumbbell Press'), findsOneWidget);
      expect(find.text('CHANGE EXERCISE'), findsNothing);
    },
  );

  testWidgets(
    'renders ActiveExerciseCard and option modal without overflow at 320px width and 200% text scale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final longPrimary = _exercise(
        30,
        'Single-Arm Neutral-Grip Incline Dumbbell Bench Press',
      );
      final longAlt = _exercise(
        31,
        'Plate-Loaded Converging Incline Chest Press Machine',
      );
      final longSet = WorkoutSetDto(
        id: 4,
        position: 1,
        setType: WorkoutSetType.standard,
        minSets: 3,
        recommendedRestSecs: 90,
        totalExercises: 1,
        totalReps: 24,
        exercises: [
          WorkoutSetExerciseDto(
            id: 301,
            position: 1,
            minReps: 8,
            maxReps: 12,
            exerciseId: longPrimary.id,
            toMaxReps: false,
            exercise: longPrimary,
            options: [
              WorkoutSetExerciseOptionDto(
                id: 31,
                workoutSetExerciseId: 301,
                exerciseId: longAlt.id,
                position: 1,
                exercise: longAlt,
              ),
            ],
          ),
        ],
      );

      final cubit = _TestActiveWorkoutCubit(
        _buildState(sets: [longSet], currentSetNumber: 1),
      );
      addTearDown(cubit.close);

      await pumpScreen(tester, cubit: cubit, textScale: 2.0);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('CHANGE EXERCISE'));
      await tester.tap(find.text('CHANGE EXERCISE'));
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutSetExerciseOptionModal), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text(longAlt.name));
      await tester.tap(find.text(longAlt.name));
      await tester.pumpAndSettle();
      expect(cubit.state.currentSelectedExerciseId, longAlt.id);
      expect(tester.takeException(), isNull);
    },
  );
}
