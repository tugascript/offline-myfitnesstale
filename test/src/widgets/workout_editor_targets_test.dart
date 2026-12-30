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
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/profile/dtos/system_dto.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_option_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/complex_set_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/standard_set_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';

import '../../support/editor_test_helpers.dart';
import '../../support/test_database.dart';

import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/utils/converters.dart';
import 'package:myfitnesstale/src/ui/core/view_models/states/common_state.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_edit_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/advanced_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/basic_editor/basic_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/basic_editor/basic_set_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/exercise_target_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/exercise_targets_input.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/sets_input.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _RecordingWorkoutCubit extends WorkoutCubit {
  _RecordingWorkoutCubit({this.refreshedWorkout})
    : super(workoutRepository: WorkoutRepository.create());

  WorkoutDto? refreshedWorkout;
  Completer<void>? getWorkoutCompleter;
  ErrorState? nextGetWorkoutError;
  int getWorkoutCalls = 0;
  bool? lastRefresh;
  List<StandardSetInput>? lastBasicSets;
  List<ComplexSetInput>? lastComplexSets;

  @override
  Future<void> getWorkout(
    int id, {
    int? version,
    int? targetsAsOf,
    bool refresh = false,
  }) async {
    getWorkoutCalls++;
    lastRefresh = refresh;
    final completer = getWorkoutCompleter;
    if (completer != null && !completer.isCompleted) {
      await completer.future;
    }
    if (nextGetWorkoutError != null) {
      final err = nextGetWorkoutError!;
      nextGetWorkoutError = null;
      emit(state.copyWith(isLoading: false, error: Nullable(err)));
      return;
    }
    if (refreshedWorkout != null) {
      emit(
        state.copyWith(
          selectedWorkout: Nullable(refreshedWorkout),
          isLoading: false,
          error: const Nullable(null),
        ),
      );
    }
  }

  @override
  Future<bool> batchUpsertBasicWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<StandardSetInput> sets,
  }) async {
    lastBasicSets = sets;
    return true;
  }

  @override
  Future<bool> batchUpsertComplexWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<ComplexSetInput> sets,
  }) async {
    lastComplexSets = sets;
    return true;
  }
}

class _StubProfileCubit extends ProfileCubit {
  _StubProfileCubit() : super(profileRepository: ProfileRepository.create()) {
    emit(
      state.copyWith(
        system: const Nullable(
          SystemDto(
            id: 1,
            units: Units.metric,
            theme: ThemeType.light,
            initialSetup: SetUpStatus.completed,
            notificationsOn: false,
          ),
        ),
        isInitiated: true,
      ),
    );
  }
}

class _StubExerciseCubit extends ExerciseCubit {
  _StubExerciseCubit({this._selection = const []})
    : super(exerciseRepository: ExerciseRepository.create());

  final List<ExerciseDto> _selection;

  @override
  Future<void> getSelectionExercises({
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    String name = "",
    bool isFavorite = false,
  }) async {
    emit(state.copyWith(exerciseSelection: _selection, isLoading: false));
  }
}

void main() {
  final testDatabase = TestDatabase();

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
  const inclinePress = ExerciseDto(
    id: 2,
    name: 'Incline Press',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  );
  const dumbbellFly = ExerciseDto(
    id: 3,
    name: 'Dumbbell Fly',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  );

  Future<void> pumpEditor(
    WidgetTester tester, {
    required Widget child,
    required WorkoutCubit workoutCubit,
    required ExerciseCubit exerciseCubit,
    Size surfaceSize = const Size(420, 900),
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/edit',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: SizedBox.shrink()),
        ),
        GoRoute(path: '/edit', builder: (_, _) => child),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<WorkoutCubit>.value(value: workoutCubit),
          BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, routerChild) => MediaQuery(
            data: MediaQueryData(
              size: surfaceSize,
              textScaler: TextScaler.linear(textScale),
            ),
            child: routerChild!,
          ),
        ),
      ),
    );
    for (int i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (find.text('Exercises').evaluate().isNotEmpty ||
          find.text('Set Groups').evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  Future<void> openFirstSetSheet(WidgetTester tester) async {
    await tester.tap(find.text('Bench Press').first);
    await tester.pumpAndSettle();
  }

  Future<void> tapDone(WidgetTester tester) async {
    final sheetFinder = find.byType(AppBottomSheet);
    final doneFinder = sheetFinder.evaluate().isNotEmpty
        ? find.descendant(of: sheetFinder, matching: find.text('DONE'))
        : find.text('DONE');
    await tester.tap(doneFinder);
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    final saveFinder = find.text('SAVE');
    await tester.ensureVisible(saveFinder);
    await tester.tap(saveFinder);
    await tester.pumpAndSettle();
  }

  group('BasicEditor targets', () {
    testWidgets(
      'hydrates summary and preserves existing targets when untouched (targets: null)',
      (tester) async {
        final workoutCubit = _RecordingWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        final sets = [
          const WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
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
                targets: [
                  WorkoutSetExerciseTargetDto(
                    id: 1000,
                    workoutSetExerciseId: 100,
                    exerciseId: 1,
                    setNumber: null,
                    targetReps: 10,
                    targetWeight: 80000,
                    effectiveFrom: 1700000000,
                  ),
                  WorkoutSetExerciseTargetDto(
                    id: 1001,
                    workoutSetExerciseId: 100,
                    exerciseId: 1,
                    setNumber: 1,
                    targetReps: 8,
                    targetWeight: 90000,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
            ],
          ),
        ];

        await pumpEditor(
          tester,
          workoutCubit: workoutCubit,
          exerciseCubit: exerciseCubit,
          child: BasicEditor(
            header: const Text('Header'),
            startsDirty: true,
            workoutId: 1,
            initialSets: sets,
          ),
        );

        await openFirstSetSheet(tester);
        expect(find.text('2 targets'), findsOneWidget);
        await tapDone(tester);

        await tapSave(tester);

        expect(workoutCubit.lastBasicSets, hasLength(1));
        expect(workoutCubit.lastBasicSets!.single.targets, isNull);
      },
    );

    testWidgets(
      'adds metric default and bodyweight per-set override, converting kg to grams',
      (tester) async {
        final workoutCubit = _RecordingWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        final sets = [
          const WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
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
        ];

        await pumpEditor(
          tester,
          workoutCubit: workoutCubit,
          exerciseCubit: exerciseCubit,
          child: BasicEditor(
            header: const Text('Header'),
            workoutId: 1,
            initialSets: sets,
          ),
        );

        await openFirstSetSheet(tester);
        await tester.tap(find.text('Targets'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('ADD TARGET'));
        await tester.pumpAndSettle();

        // Prefilled with minReps (8) and weight 0
        final targetsScope = find.byType(ExerciseTargetsInput);
        final weightFields = find.descendant(
          of: targetsScope,
          matching: find.widgetWithText(TextFormField, 'Weight'),
        );
        final repsFields = find.descendant(
          of: targetsScope,
          matching: find.widgetWithText(TextFormField, 'Reps'),
        );
        expect(
          find.descendant(of: repsFields.first, matching: find.text('8')),
          findsOneWidget,
        );
        await tester.enterText(weightFields.first, '82.5');
        await tester.enterText(repsFields.first, '10');
        await tester.pumpAndSettle();
        // Add per-set override for Set 1 with 0 kg bodyweight and 12 reps
        final overrideBtn = find.text('Add Set 1');
        await tester.ensureVisible(overrideBtn);
        await tester.tap(overrideBtn);
        await tester.pumpAndSettle();

        final updatedWeightFields = find.descendant(
          of: targetsScope,
          matching: find.widgetWithText(TextFormField, 'Weight'),
        );
        await tester.enterText(updatedWeightFields.at(1), '0');
        await tester.enterText(repsFields.at(1), '12');
        await tester.pumpAndSettle();
        await tapDone(tester);
        await tapSave(tester);

        final savedTargets = workoutCubit.lastBasicSets!.single.targets;
        expect(savedTargets, [
          const WorkoutSetExerciseTargetInput(
            exerciseId: null,
            setNumber: null,
            targetReps: 10,
            targetWeight: 82500,
            effectiveFrom: null,
          ),
          const WorkoutSetExerciseTargetInput(
            exerciseId: null,
            setNumber: 1,
            targetReps: 12,
            targetWeight: 0,
            effectiveFrom: null,
          ),
        ]);
      },
    );

    testWidgets('converts imperial lbs to grams and back', (tester) async {
      final workoutCubit = _RecordingWorkoutCubit();
      final exerciseCubit = _StubExerciseCubit();
      addTearDown(workoutCubit.close);
      addTearDown(exerciseCubit.close);

      final grams135 = Converters.lbsToGrams(135);
      final sets = [
        WorkoutSetDto(
          id: 10,
          position: 1,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          totalExercises: 1,
          totalReps: 30,
          exercises: [
            WorkoutSetExerciseDto(
              id: 100,
              position: 1,
              minReps: 5,
              maxReps: 5,
              exerciseId: 1,
              toMaxReps: false,
              exercise: benchPress,
              targets: [
                WorkoutSetExerciseTargetDto(
                  id: 1000,
                  workoutSetExerciseId: 100,
                  exerciseId: 1,
                  setNumber: null,
                  targetReps: 5,
                  targetWeight: grams135,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ];

      await pumpEditor(
        tester,
        workoutCubit: workoutCubit,
        exerciseCubit: exerciseCubit,
        child: BasicEditor(
          header: const Text('Header'),
          workoutId: 1,
          initialSets: sets,
          units: Units.imperial,
        ),
      );

      await openFirstSetSheet(tester);
      expect(find.text('Target: 135 lb × 5'), findsOneWidget);

      await tester.tap(find.text('Target: 135 lb × 5'));
      await tester.pumpAndSettle();

      expect(find.text('LB'), findsOneWidget);
      final weightField = find.widgetWithText(TextFormField, 'Weight');
      await tester.enterText(weightField, '225');
      await tester.pumpAndSettle();

      await tapDone(tester);
      await tapSave(tester);

      final savedTargets = workoutCubit.lastBasicSets!.single.targets;
      expect(savedTargets, [
        WorkoutSetExerciseTargetInput(
          exerciseId: null,
          setNumber: null,
          targetReps: 5,
          targetWeight: Converters.lbsToGrams(225),
          effectiveFrom: null,
        ),
      ]);
    });

    testWidgets(
      'accepts numeric target reps and shows soft rep-range hint while allowing save',
      (tester) async {
        final workoutCubit = _RecordingWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        final sets = [
          const WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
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
        ];

        await pumpEditor(
          tester,
          workoutCubit: workoutCubit,
          exerciseCubit: exerciseCubit,
          child: BasicEditor(
            header: const Text('Header'),
            workoutId: 1,
            initialSets: sets,
          ),
        );

        await openFirstSetSheet(tester);
        await tester.tap(find.text('Targets'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('ADD TARGET'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.descendant(
            of: find.byType(ExerciseTargetsInput),
            matching: find.widgetWithText(TextFormField, 'Reps'),
          ),
          '12',
        );
        await tester.pumpAndSettle();

        expect(find.text('Outside 8–10 rep range'), findsOneWidget);
        await tapDone(tester);
        await tapSave(tester);

        expect(workoutCubit.lastBasicSets, hasLength(1));
        expect(workoutCubit.lastBasicSets!.single.targets, [
          const WorkoutSetExerciseTargetInput(
            exerciseId: null,
            setNumber: null,
            targetReps: 12,
            targetWeight: 0,
            effectiveFrom: null,
          ),
        ]);
      },
    );

    testWidgets('deleting all targets passes empty list to clear them', (
      tester,
    ) async {
      final workoutCubit = _RecordingWorkoutCubit();
      final exerciseCubit = _StubExerciseCubit();
      addTearDown(workoutCubit.close);
      addTearDown(exerciseCubit.close);

      final sets = [
        const WorkoutSetDto(
          id: 10,
          position: 1,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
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
              targets: [
                WorkoutSetExerciseTargetDto(
                  id: 1000,
                  workoutSetExerciseId: 100,
                  exerciseId: 1,
                  setNumber: null,
                  targetReps: 10,
                  targetWeight: 60000,
                  effectiveFrom: 1700000000,
                ),
              ],
            ),
          ],
        ),
      ];

      await pumpEditor(
        tester,
        workoutCubit: workoutCubit,
        exerciseCubit: exerciseCubit,
        child: BasicEditor(
          header: const Text('Header'),
          workoutId: 1,
          initialSets: sets,
        ),
      );

      await openFirstSetSheet(tester);
      await tester.tap(find.text('Target: 60 kg × 10'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Remove target'));
      await tester.pumpAndSettle();

      expect(find.text('Targets'), findsOneWidget);

      await tapDone(tester);
      await tapSave(tester);

      expect(workoutCubit.lastBasicSets!.single.targets, isEmpty);
    });

    testWidgets(
      'prunes out-of-range per-set overrides on set shrink and clears on exercise swap',
      (tester) async {
        final workoutCubit = _RecordingWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit(
          selection: const [benchPress, inclinePress],
        );
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        final sets = [
          const WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 4,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 40,
            exercises: [
              WorkoutSetExerciseDto(
                id: 100,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
                targets: [
                  WorkoutSetExerciseTargetDto(
                    id: 1000,
                    workoutSetExerciseId: 100,
                    exerciseId: 1,
                    setNumber: null,
                    targetReps: 10,
                    targetWeight: 60000,
                    effectiveFrom: 1700000000,
                  ),
                  WorkoutSetExerciseTargetDto(
                    id: 1001,
                    workoutSetExerciseId: 100,
                    exerciseId: 1,
                    setNumber: 2,
                    targetReps: 8,
                    targetWeight: 70000,
                    effectiveFrom: 1700000000,
                  ),
                  WorkoutSetExerciseTargetDto(
                    id: 1002,
                    workoutSetExerciseId: 100,
                    exerciseId: 1,
                    setNumber: 4,
                    targetReps: 6,
                    targetWeight: 80000,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
            ],
          ),
        ];

        await pumpEditor(
          tester,
          workoutCubit: workoutCubit,
          exerciseCubit: exerciseCubit,
          child: BasicEditor(
            header: const Text('Header'),
            workoutId: 1,
            initialSets: sets,
          ),
        );

        await openFirstSetSheet(tester);
        expect(find.text('3 targets'), findsOneWidget);

        // Shrink sets from 4 to 2 via BasicSetEditor callback (SetsInput.onSetsChanged)
        final setsInput = tester.widget<SetsInput>(find.byType(SetsInput));
        setsInput.onSetsChanged!(2, 2);
        await tester.pumpAndSettle();
        await tester.tap(find.text('REDUCE'));
        await tester.pumpAndSettle();

        expect(find.text('2 targets'), findsOneWidget);

        // Now swap exercise -> clears remaining targets
        final basicSetEditor = tester.widget<BasicSetEditor>(
          find.byType(BasicSetEditor),
        );
        basicSetEditor.onExerciseChanged!(inclinePress);
        await tester.pumpAndSettle();

        expect(find.text('Targets'), findsOneWidget);

        await tapDone(tester);
        await tapSave(tester);

        expect(workoutCubit.lastBasicSets!.single.targets, isEmpty);
      },
    );
  });

  group('AdvancedEditor targets', () {
    testWidgets(
      'preserves option targets when editing main targets, retains state across _cloneSetData, and leaves sibling untouched',
      (tester) async {
        final workoutCubit = _RecordingWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        final sets = [
          const WorkoutSetDto(
            id: 20,
            position: 1,
            setType: WorkoutSetType.superSet,
            minSets: 3,
            recommendedRestSecs: 90,
            totalExercises: 2,
            totalReps: 60,
            exercises: [
              WorkoutSetExerciseDto(
                id: 200,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
                options: [
                  WorkoutSetExerciseOptionDto(
                    id: 201,
                    workoutSetExerciseId: 200,
                    exerciseId: 2,
                    position: 1,
                    exercise: inclinePress,
                  ),
                ],
                targets: [
                  WorkoutSetExerciseTargetDto(
                    id: 2000,
                    workoutSetExerciseId: 200,
                    exerciseId: 1,
                    setNumber: null,
                    targetReps: 10,
                    targetWeight: 80000,
                    effectiveFrom: 1700000000,
                  ),
                  WorkoutSetExerciseTargetDto(
                    id: 2001,
                    workoutSetExerciseId: 200,
                    exerciseId: 2,
                    setNumber: null,
                    targetReps: 10,
                    targetWeight: 60000,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
              WorkoutSetExerciseDto(
                id: 202,
                position: 2,
                minReps: 12,
                maxReps: 15,
                exerciseId: 3,
                toMaxReps: false,
                exercise: dumbbellFly,
              ),
            ],
          ),
        ];

        await pumpEditor(
          tester,
          workoutCubit: workoutCubit,
          exerciseCubit: exerciseCubit,
          child: AdvancedEditor(
            header: const Text('Header'),
            workoutId: 1,
            initialSets: sets,
          ),
        );

        await tester.tap(find.text('Super').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Bench Press').first);
        await tester.pumpAndSettle();

        // First exercise shows only its main target in summary
        expect(find.text('Target: 80 kg × 10'), findsOneWidget);

        // Expand and edit first exercise's main target weight
        await tester.tap(find.text('Target: 80 kg × 10'));
        await tester.pumpAndSettle();

        final weightField = find.widgetWithText(TextFormField, 'Weight');
        await tester.enterText(weightField, '85');
        await tester.pumpAndSettle();
        await tapDone(tester);

        // Trigger another set mutation (_cloneSetData) to verify targets aren't dropped
        final setsInput = tester.widget<SetsInput>(find.byType(SetsInput));
        setsInput.onSetsChanged!(3, 4);
        await tester.pumpAndSettle();

        await tapDone(tester);
        await tapSave(tester);

        final savedSet = workoutCubit.lastComplexSets!.single;
        expect(savedSet.exercises, hasLength(2));
        expect(savedSet.exercises[0].targets, [
          const WorkoutSetExerciseTargetInput(
            exerciseId: null,
            setNumber: null,
            targetReps: 10,
            targetWeight: 85000,
            effectiveFrom: null,
          ),
        ]);
        expect(savedSet.exercises[0].replacePrimaryTargetsOnly, isTrue);
        // Untouched sibling exercise keeps targets: null
        expect(savedSet.exercises[1].targets, isNull);
        expect(savedSet.exercises[1].replacePrimaryTargetsOnly, isFalse);
      },
    );
  });

  group('Responsive & 200% text scaling', () {
    testWidgets(
      'ExerciseTargetsInput renders without overflow at 320px width and 2.0x text scale',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = prevOnError);

        final workoutCubit = _RecordingWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        await pumpEditor(
          tester,
          surfaceSize: const Size(320, 640),
          textScale: 2.0,
          workoutCubit: workoutCubit,
          exerciseCubit: exerciseCubit,
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ExerciseTargetsInput(
                  targets: [
                    ExerciseTargetEditorData(
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 80000,
                    ),
                    ExerciseTargetEditorData(
                      setNumber: 1,
                      targetReps: 8,
                      targetWeight: 90000,
                    ),
                  ],
                  maxAllowedSets: 3,
                  minReps: 8,
                  maxReps: 10,
                  toMaxReps: false,
                  units: Units.metric,
                  isLoading: false,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('2 targets'));
        await tester.pumpAndSettle();

        expect(errors, isEmpty);
      },
    );
  });

  group('Copilot review regression tests', () {
    testWidgets(
      'WorkoutEditScreen refreshes cached workout on entry, blocks editors until complete, and supports retry on failure',
      (tester) async {
        const staleWorkout = WorkoutDto(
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
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 1000,
                      workoutSetExerciseId: 100,
                      exerciseId: 1,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 80000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        const refreshedWorkout = WorkoutDto(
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
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 1001,
                      workoutSetExerciseId: 100,
                      exerciseId: 1,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 90000,
                      effectiveFrom: 1700500000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        final completer = Completer<void>();
        final workoutCubit = _RecordingWorkoutCubit(
          refreshedWorkout: refreshedWorkout,
        )..getWorkoutCompleter = completer;
        workoutCubit.emit(
          workoutCubit.state.copyWith(
            selectedWorkout: const Nullable(staleWorkout),
          ),
        );
        final exerciseCubit = _StubExerciseCubit();
        final profileCubit = _StubProfileCubit();
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);
        addTearDown(profileCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
              BlocProvider<ProfileCubit>.value(value: profileCubit),
            ],
            child: const MaterialApp(home: WorkoutEditScreen(workoutId: 1)),
          ),
        );
        await tester.pump();

        expect(workoutCubit.getWorkoutCalls, 1);
        expect(workoutCubit.lastRefresh, isTrue);
        // Editor must not mount while refresh is in-flight.
        expect(find.byType(BasicEditor), findsNothing);
        expect(find.byType(AppSkeleton), findsOneWidget);

        // Complete refresh with an error -> error screen with Retry, not stale editor.
        workoutCubit.nextGetWorkoutError = const ErrorState(
          type: 'operationFailure',
          description: 'Refresh failed',
        );
        completer.complete();
        await tester.pumpAndSettle();

        expect(find.byType(AppEntityErrorScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppErrorState),
            matching: find.text('Refresh failed'),
          ),
          findsOneWidget,
        );
        expect(find.byType(BasicEditor), findsNothing);

        // Tap Retry -> succeeds and hydrates BasicEditor with refreshed target (90 kg).
        await tester.tap(find.text('RETRY'));
        await pumpUntilFound(
          tester,
          find.textContaining('Target: 90 kg × 10'),
          maxAttempts: 40,
        );

        expect(workoutCubit.getWorkoutCalls, 2);
        expect(find.byType(BasicEditor), findsOneWidget);
        expect(find.textContaining('Target: 90 kg × 10'), findsOneWidget);
      },
    );

    testWidgets(
      'BasicEditor and AdvancedEditor keep targets: null when set shrink only prunes draft overrides',
      (tester) async {
        final sets = [
          const WorkoutSetDto(
            id: 10,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 4,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 40,
            exercises: [
              WorkoutSetExerciseDto(
                id: 100,
                position: 1,
                minReps: 8,
                maxReps: 10,
                exerciseId: 1,
                toMaxReps: false,
                exercise: benchPress,
                targets: [
                  WorkoutSetExerciseTargetDto(
                    id: 1000,
                    workoutSetExerciseId: 100,
                    exerciseId: 1,
                    setNumber: null,
                    targetReps: 10,
                    targetWeight: 60000,
                    effectiveFrom: 1700000000,
                  ),
                  WorkoutSetExerciseTargetDto(
                    id: 1001,
                    workoutSetExerciseId: 100,
                    exerciseId: 1,
                    setNumber: 4,
                    targetReps: 6,
                    targetWeight: 80000,
                    effectiveFrom: 1700000000,
                  ),
                ],
              ),
            ],
          ),
        ];

        // 1. BasicEditor
        final basicCubit = _RecordingWorkoutCubit();
        final exerciseCubit = _StubExerciseCubit();
        addTearDown(basicCubit.close);
        addTearDown(exerciseCubit.close);

        await pumpEditor(
          tester,
          workoutCubit: basicCubit,
          exerciseCubit: exerciseCubit,
          child: BasicEditor(
            header: const Text('Header'),
            startsDirty: true,
            workoutId: 1,
            initialSets: sets,
          ),
        );
        await openFirstSetSheet(tester);
        expect(find.text('2 targets'), findsOneWidget);
        tester.widget<SetsInput>(find.byType(SetsInput)).onSetsChanged!(2, 2);
        await tester.pumpAndSettle();
        await tester.tap(find.text('REDUCE'));
        await tester.pumpAndSettle();
        expect(find.text('Target: 60 kg × 10'), findsOneWidget);
        await tapDone(tester);

        await tapSave(tester);
        expect(basicCubit.lastBasicSets!.single.targets, isNull);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        // 2. AdvancedEditor
        final advCubit = _RecordingWorkoutCubit();
        addTearDown(advCubit.close);
        await pumpEditor(
          tester,
          workoutCubit: advCubit,
          exerciseCubit: exerciseCubit,
          child: AdvancedEditor(
            draftScope: 'workout:1:adv',
            header: const Text('Header'),
            startsDirty: true,
            workoutId: 1,
            initialSets: sets,
          ),
        );
        await tester.tap(find.text('Standard').first);
        await tester.pumpAndSettle();
        expect(find.text('2 targets'), findsOneWidget);
        tester.widget<SetsInput>(find.byType(SetsInput)).onSetsChanged!(2, 2);
        await tester.pumpAndSettle();
        await tester.tap(find.text('REDUCE'));
        await tester.pumpAndSettle();
        expect(find.text('Target: 60 kg × 10'), findsOneWidget);
        await tapDone(tester);

        await tapSave(tester);
        final advExercise = advCubit.lastComplexSets!.single.exercises.single;
        expect(advExercise.targets, isNull);
        expect(advExercise.replacePrimaryTargetsOnly, isFalse);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
      },
    );
  });
}
