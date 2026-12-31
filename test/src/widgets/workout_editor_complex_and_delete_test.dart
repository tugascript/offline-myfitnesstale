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
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/core/utils/converters.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/advanced_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/advanced_set_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/complex_set_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/complex_set_editor_rules.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/drop_weight_calculator_modal.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/basic_editor/basic_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/cardio_editor/cardio_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/cardio_editor/cardio_set_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/cardio_editor/cardio_set_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/exercise_target_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/set_exercise_search_modal.dart';

import '../../support/test_database.dart';

void main() {
  const emptyMuscles = TargetMuscles(primary: {}, secondary: {});

  ExerciseDto strengthExercise(int id, String name, MuscleGroup group) =>
      ExerciseDto(
        id: id,
        name: name,
        description: '',
        details: StrengthExerciseDetails(
          muscleGroup: group,
          muscles: emptyMuscles,
          weightProgress: ExerciseWeightProgress.positive,
        ),
        createdBy: CreatedBy.system,
      );

  ExerciseDto cardioExercise(int id, String name) => ExerciseDto(
    id: id,
    name: name,
    description: '',
    details: const CardioExerciseDetails(
      unitType: CardioUnitType.distance,
      unit: 'm',
      defaultMode: CardioBaseMode.time,
    ),
    createdBy: CreatedBy.system,
  );

  group('complex_set_editor_rules helpers', () {
    final curls = strengthExercise(
      1,
      'Machine Preacher Curls',
      MuscleGroup.pull,
    );
    final shoulder = strengthExercise(
      2,
      'Machine Shoulder Press',
      MuscleGroup.push,
    );
    final facePull = strengthExercise(3, 'Face-Pulls', MuscleGroup.pull);
    final running = cardioExercise(99, 'Running');

    test('defaultDropPercents returns exact length for 0..6 drops', () {
      expect(defaultDropPercents(0), isEmpty);
      expect(defaultDropPercents(1), [20.0]);
      expect(defaultDropPercents(2), [20.0, 15.0]);
      expect(defaultDropPercents(3), [20.0, 15.0, 10.0]);
      expect(defaultDropPercents(4), [20.0, 15.0, 10.0, 10.0]);
      expect(defaultDropPercents(6), [20.0, 15.0, 10.0, 10.0, 10.0, 10.0]);
    });

    test('computeDropWeightsGrams handles IEEE-754 metric rounding and compounding', () {
      // 55 kg * 0.85 = 46.75 -> rounds UP to 47.0 kg (not 46.5 kg).
      final metricEdge = computeDropWeightsGrams(
        workingWeightGrams: Converters.kgToGrams(55),
        dropPercents: const [15],
        units: Units.metric,
        compounding: true,
      );
      expect(metricEdge, [
        Converters.kgToGrams(55),
        Converters.kgToGrams(47.0),
      ]);

      // November Week 5-8: 100 -> -20% -> -15% -> -10% compounding.
      final novemberCompounding = computeDropWeightsGrams(
        workingWeightGrams: Converters.kgToGrams(100),
        dropPercents: const [20, 15, 10],
        units: Units.metric,
        compounding: true,
      );
      expect(novemberCompounding, [
        Converters.kgToGrams(100),
        Converters.kgToGrams(80),
        Converters.kgToGrams(68),
        Converters.kgToGrams(61),
      ]);

      // Cumulative non-compounding: 100 -> -20% (80) -> -35% (65) -> -45% (55).
      final novemberCumulative = computeDropWeightsGrams(
        workingWeightGrams: Converters.kgToGrams(100),
        dropPercents: const [20, 15, 10],
        units: Units.metric,
        compounding: false,
      );
      expect(novemberCumulative, [
        Converters.kgToGrams(100),
        Converters.kgToGrams(80),
        Converters.kgToGrams(65),
        Converters.kgToGrams(55),
      ]);
    });

    test(
      'computeDropWeightsGrams avoids imperial drift and clamps negative/NaN',
      () {
        // 105 lb -> 90% = 94.5 -> rounds UP to 95 lb.
        final imperialEdge = computeDropWeightsGrams(
          workingWeightGrams: Converters.lbsToGrams(105),
          dropPercents: const [10],
          units: Units.imperial,
          compounding: true,
        );
        expect(imperialEdge[1], Converters.lbsToGrams(95));

        final clamped = computeDropWeightsGrams(
          workingWeightGrams: -5000,
          dropPercents: const [double.nan, -10, 150],
          units: Units.metric,
          compounding: true,
        );
        expect(clamped, [0, 0, 0, 0]);
      },
    );

    test(
      'findAdjacentSameExerciseGroupIndices groups Standard + Drop pairs',
      () {
        final groups = [
          ComplexSetEditorData(
            id: 1,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 1,
            recommendedRestSecs: 90,
            exercises: [
              ComplexSetExerciseEditorData(
                position: 1,
                minReps: 12,
                maxReps: 15,
                toMaxReps: false,
                exerciseId: curls.id,
                exerciseName: curls.name,
              ),
            ],
          ),
          ComplexSetEditorData(
            id: 2,
            position: 2,
            setType: WorkoutSetType.drop,
            minSets: 1,
            recommendedRestSecs: 90,
            exercises: [
              ComplexSetExerciseEditorData(
                position: 1,
                minReps: 5,
                toMaxReps: true,
                exerciseId: curls.id,
                exerciseName: curls.name,
              ),
            ],
          ),
          ComplexSetEditorData(
            id: 3,
            position: 3,
            setType: WorkoutSetType.standard,
            minSets: 1,
            recommendedRestSecs: 90,
            exercises: [
              ComplexSetExerciseEditorData(
                position: 1,
                minReps: 10,
                maxReps: 12,
                toMaxReps: false,
                exerciseId: shoulder.id,
                exerciseName: shoulder.name,
              ),
            ],
          ),
        ];

        expect(findAdjacentSameExerciseGroupIndices(groups, 0), [0, 1]);
        expect(findAdjacentSameExerciseGroupIndices(groups, 1), [0, 1]);
        expect(findAdjacentSameExerciseGroupIndices(groups, 2), [2]);
        expect(findAdjacentSameExerciseGroupIndices(groups, -1), isEmpty);
        expect(findAdjacentSameExerciseGroupIndices(groups, 9), isEmpty);
      },
    );

    test('cloneGroupsForExercises validates and clears targets/alternatives unconditionally', () {
      final template = [
        ComplexSetEditorData(
          id: 10,
          position: 1,
          setType: WorkoutSetType.standard,
          minSets: 1,
          recommendedRestSecs: 90,
          exercises: [
            ComplexSetExerciseEditorData(
              id: 100,
              position: 1,
              minReps: 12,
              maxReps: 15,
              toMaxReps: false,
              exerciseId: curls.id,
              exerciseName: curls.name,
              alternativeExercises: {
                const AlternativeExerciseData(id: 50, name: 'Cable Curl'),
              },
              targets: [
                ExerciseTargetEditorData(
                  setNumber: null,
                  targetReps: 12,
                  targetWeight: 20000,
                ),
              ],
            ),
          ],
        ),
        ComplexSetEditorData(
          id: 11,
          position: 2,
          setType: WorkoutSetType.drop,
          minSets: 1,
          recommendedRestSecs: 90,
          exercises: [
            ComplexSetExerciseEditorData(
              id: 101,
              position: 1,
              minReps: 5,
              toMaxReps: true,
              exerciseId: curls.id,
              exerciseName: curls.name,
              targets: [
                ExerciseTargetEditorData(
                  setNumber: null,
                  targetReps: 5,
                  targetWeight: 15000,
                ),
              ],
            ),
          ],
        ),
      ];

      final cloned = cloneGroupsForExercises(
        templateGroups: template,
        exercises: [shoulder, facePull, curls],
      );
      expect(cloned, hasLength(6));
      expect(cloned[0].id, isNull);
      expect(cloned[0].exercises.single.exerciseId, shoulder.id);
      expect(cloned[0].exercises.single.targets, isEmpty);
      expect(cloned[0].exercises.single.targetsModified, isTrue);
      expect(cloned[0].exercises.single.alternativeExercises, isEmpty);
      // Even when cloning onto the same exercise, targets are cleared.
      expect(cloned[4].exercises.single.exerciseId, curls.id);
      expect(cloned[4].exercises.single.targets, isEmpty);

      expect(
        () => cloneGroupsForExercises(
          templateGroups: template,
          exercises: [running],
        ),
        throwsArgumentError,
      );
    });
  });

  group('DropWeightCalculatorModal & editor delete/undo widgets', () {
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

    testWidgets(
      'DropWeightCalculatorModal warns on overrides and renders cleanly at 320px/200% scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        List<int>? applied;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => AppElevatedButton(
                  label: 'Open Calc',
                  onPressed: () async {
                    applied = await showAppModal<List<int>>(
                      context: context,
                      builder: (_) => DropWeightCalculatorModal(
                        dropCount: 3,
                        units: Units.metric,
                        initialWorkingWeightGrams: Converters.kgToGrams(100),
                        hasPerSetOverrides: true,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN CALC'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Existing per-set target overrides on these steps will be replaced.',
          ),
          findsOneWidget,
        );
        expect(find.text('80 kg'), findsOneWidget);
        expect(find.text('68 kg'), findsOneWidget);
        expect(find.text('61 kg'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(
          find.byKey(const ValueKey('drop-calc-apply')),
        );
        await tester.tap(find.byKey(const ValueKey('drop-calc-apply')));
        await tester.pumpAndSettle();

        expect(applied, [
          Converters.kgToGrams(100),
          Converters.kgToGrams(80),
          Converters.kgToGrams(68),
          Converters.kgToGrams(61),
        ]);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'AdvancedSetEditor Drop Weight calculator preserves per-step reps',
      (tester) async {
        var current = ComplexSetEditorData(
          position: 1,
          setType: WorkoutSetType.drop,
          minSets: 1,
          recommendedRestSecs: 90,
          exercises: [
            ComplexSetExerciseEditorData(
              position: 1,
              minReps: 6,
              maxReps: 8,
              toMaxReps: false,
              exerciseId: 1,
              exerciseName: 'Barbell RDL',
              targets: [
                ExerciseTargetEditorData(
                  setNumber: null,
                  targetReps: 7,
                  targetWeight: Converters.kgToGrams(100),
                ),
              ],
            ),
            ComplexSetExerciseEditorData(
              position: 2,
              minReps: 8,
              maxReps: 10,
              toMaxReps: false,
              exerciseId: 1,
              exerciseName: 'Barbell RDL',
              targets: [
                ExerciseTargetEditorData(
                  setNumber: null,
                  targetReps: 9,
                  targetWeight: Converters.kgToGrams(80),
                ),
              ],
            ),
            ComplexSetExerciseEditorData(
              position: 3,
              minReps: 10,
              toMaxReps: true,
              exerciseId: 1,
              exerciseName: 'Barbell RDL',
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (_, setState) => AdvancedSetEditor(
                    setData: current,
                    units: Units.metric,
                    isLoading: false,
                    onChanged: (next) => setState(() => current = next),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(
          find.byKey(const ValueKey('weight-drops-calculator-button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('drop-calc-apply')));
        await tester.pumpAndSettle();

        expect(current.exercises[0].targets.single.targetWeight, 100000);
        expect(current.exercises[0].targets.single.targetReps, 7);
        expect(current.exercises[1].targets.single.targetWeight, 80000);
        expect(current.exercises[1].targets.single.targetReps, 9);
        expect(current.exercises[2].targets.single.targetWeight, 68000);
        expect(current.exercises[2].targets.single.targetReps, 10);
      },
    );

    testWidgets(
      'BasicEditor requires delete confirmation, restores on Undo, and dismisses on dispose',
      (tester) async {
        final workoutCubit = WorkoutCubit(
          workoutRepository: WorkoutRepository.create(),
        );
        final exerciseCubit = ExerciseCubit(
          exerciseRepository: ExerciseRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            ],
            child: MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: BasicEditor(
                header: const Text('Header'),
                workoutId: 1,
                initialSets: [
                  WorkoutSetDto(
                    id: 10,
                    position: 1,
                    setType: WorkoutSetType.standard,
                    minSets: 3,
                    recommendedRestSecs: 60,
                    totalExercises: 1,
                    totalReps: 24,
                    exercises: [
                      WorkoutSetExerciseDto(
                        id: 100,
                        position: 1,
                        minReps: 8,
                        maxReps: 10,
                        exerciseId: 1,
                        toMaxReps: false,
                        exercise: strengthExercise(
                          1,
                          'Bench Press',
                          MuscleGroup.push,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        for (int i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
          if (find.text('Bench Press').evaluate().isNotEmpty) break;
        }
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Item actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        expect(find.text('DELETE EXERCISE?'), findsOneWidget);
        await tester.tap(find.text('CANCEL'));
        await tester.pumpAndSettle();
        expect(find.text('Bench Press'), findsOneWidget);

        await tester.tap(find.byTooltip('Item actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();

        expect(find.text('Bench Press'), findsNothing);
        expect(find.text('Exercise removed'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(find.text('Bench Press'), findsOneWidget);

        // Delete again, then dispose — Undo snackbar must dismiss cleanly.
        await tester.tap(find.byTooltip('Item actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();
        expect(find.text('Exercise removed'), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: Text('Away'))),
        );
        await tester.pumpAndSettle();
        expect(find.text('Exercise removed'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdvancedEditor supports Clone all N for exercises and multi-select Duplicate at 320px/200%',
      (tester) async {
        final workoutCubit = WorkoutCubit(
          workoutRepository: WorkoutRepository.create(),
        );
        final exerciseCubit = ExerciseCubit(
          exerciseRepository: ExerciseRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        final curls = strengthExercise(
          1,
          'Machine Preacher Curls',
          MuscleGroup.pull,
        );
        final shoulder = strengthExercise(
          2,
          'Machine Shoulder Press',
          MuscleGroup.push,
        );

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            ],
            child: MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: AdvancedEditor(
                header: const Text('Header'),
                workoutId: 1,
                initialSets: const [],
                initialEditorSets: [
                  ComplexSetEditorData(
                    position: 1,
                    setType: WorkoutSetType.standard,
                    minSets: 1,
                    recommendedRestSecs: 90,
                    exercises: [
                      ComplexSetExerciseEditorData(
                        position: 1,
                        minReps: 12,
                        maxReps: 15,
                        toMaxReps: false,
                        exerciseId: curls.id,
                        exerciseName: curls.name,
                      ),
                    ],
                  ),
                  ComplexSetEditorData(
                    position: 2,
                    setType: WorkoutSetType.drop,
                    minSets: 1,
                    recommendedRestSecs: 90,
                    exercises: [
                      ComplexSetExerciseEditorData(
                        position: 1,
                        minReps: 5,
                        toMaxReps: true,
                        exerciseId: curls.id,
                        exerciseName: curls.name,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
          final hasTooltip = find
              .byTooltip('Item actions')
              .evaluate()
              .isNotEmpty;
          final skeletonActive = find
              .byWidgetPredicate((w) => w is AppSkeleton && w.enabled)
              .evaluate()
              .isNotEmpty;
          if (hasTooltip &&
              !skeletonActive &&
              !exerciseCubit.state.isSelectionLoading &&
              !exerciseCubit.state.isLoading) {
            break;
          }
        }
        await tester.pumpAndSettle();

        // Single-combo clone via overflow menu.
        await tester.tap(find.byTooltip('Item actions').first);
        await tester.pumpAndSettle();
        expect(find.text('Clone all 2 for exercises…'), findsOneWidget);
        await tester.tap(find.text('Clone all 2 for exercises…'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final modal = tester.widget<SetExerciseSearchModal>(
          find.byType(SetExerciseSearchModal),
        );
        modal.onSelected!([shoulder]);
        await tester.pumpAndSettle();
        expect(find.textContaining('Machine Shoulder Press'), findsNWidgets(2));

        // Multi-select mode Duplicate + 320px/200% layout safety.
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-select-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.check_box_outline_blank).first);
        await tester.pumpAndSettle();
        expect(find.text('1 selected'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-duplicate-selected')),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Item actions'), findsNWidgets(5));

        // Drain debounced EditorDraftDao write before test tearDown.
        for (int i = 0; i < 15; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
        }
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'CardioEditor confirms activity deletion and restores on Undo',
      (tester) async {
        final workoutCubit = WorkoutCubit(
          workoutRepository: WorkoutRepository.create(),
        );
        final exerciseCubit = ExerciseCubit(
          exerciseRepository: ExerciseRepository.create(),
        );
        addTearDown(workoutCubit.close);
        addTearDown(exerciseCubit.close);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<WorkoutCubit>.value(value: workoutCubit),
              BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
            ],
            child: MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: CardioEditor(
                header: const Text('Header'),
                workoutId: 1,
                initialSets: [
                  WorkoutCardioSetDto(
                    id: 1,
                    position: 1,
                    setType: CardioSetType.constant,
                    restSecs: 60,
                    rounds: 1,
                    exercises: [
                      WorkoutCardioSetExerciseDto(
                        id: 10,
                        position: 1,
                        exerciseId: 99,
                        restSecs: 0,
                        mode: CardioBaseMode.time,
                        quantity: 600,
                        exercise: cardioExercise(99, 'Indoor Rowing'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        for (int i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
          final hasTooltip = find
              .byTooltip('Item actions')
              .evaluate()
              .isNotEmpty;
          final skeletonActive = find
              .byWidgetPredicate((w) => w is AppSkeleton && w.enabled)
              .evaluate()
              .isNotEmpty;
          if (hasTooltip &&
              !skeletonActive &&
              !exerciseCubit.state.isSelectionLoading &&
              !exerciseCubit.state.isLoading) {
            break;
          }
        }
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Item actions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(find.text('DELETE ACTIVITY?'), findsOneWidget);
        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();
        expect(find.text('Activity removed'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Indoor Rowing'), findsOneWidget);
      },
    );

    testWidgets(
      'CardioSetEditor Interval confirms exercise deletion and restores on Undo',
      (tester) async {
        var setData = CardioSetEditorData(
          position: 1,
          setType: CardioSetType.interval,
          restSecs: 60,
          rounds: 3,
          exercises: [
            CardioSetExerciseEditorData(
              position: 1,
              exerciseId: 99,
              exerciseName: 'Rowing',
              mode: CardioBaseMode.time,
              quantity: 60,
              restSecs: 15,
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (_, setState) => CardioSetEditor(
                    setData: setData,
                    isLoading: false,
                    wrapInCard: false,
                    onChanged: (next) => setState(() => setData = next),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('DELETE EXERCISE?'), findsOneWidget);
        await tester.tap(find.text('DELETE'));
        await tester.pumpAndSettle();

        expect(setData.exercises, isEmpty);
        expect(find.text('Exercise removed'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(setData.exercises, hasLength(1));
        expect(setData.exercises.single.exerciseName, 'Rowing');
      },
    );
  });
}
