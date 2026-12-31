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
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';
import 'package:myfitnesstale/src/ui/core/utils/converters.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/advanced_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/advanced_set_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/clone_exercise_mapping_modal.dart';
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

    test('canCloneToDifferentExercises checks step 1 on shared-exercise types and all steps otherwise', () {
      final unassignedStandard = ComplexSetEditorData(
        position: 1,
        setType: WorkoutSetType.standard,
        minSets: 1,
        recommendedRestSecs: 90,
        exercises: [
          ComplexSetExerciseEditorData(
            position: 1,
            minReps: 10,
            toMaxReps: false,
          ),
        ],
      );
      final desyncedDrop = ComplexSetEditorData(
        position: 1,
        setType: WorkoutSetType.drop,
        minSets: 1,
        recommendedRestSecs: 90,
        exercises: [
          ComplexSetExerciseEditorData(
            position: 1,
            minReps: 10,
            toMaxReps: false,
            exerciseId: curls.id,
            exerciseName: curls.name,
          ),
          ComplexSetExerciseEditorData(
            position: 2,
            minReps: 8,
            toMaxReps: true,
            exerciseId: null,
          ),
        ],
      );
      final emptyGroup = ComplexSetEditorData(
        position: 1,
        setType: WorkoutSetType.standard,
        minSets: 1,
        recommendedRestSecs: 90,
      );
      final partialSuperset = ComplexSetEditorData(
        position: 1,
        setType: WorkoutSetType.superSet,
        minSets: 2,
        recommendedRestSecs: 90,
        exercises: [
          ComplexSetExerciseEditorData(
            position: 1,
            minReps: 10,
            toMaxReps: false,
            exerciseId: curls.id,
            exerciseName: curls.name,
          ),
          ComplexSetExerciseEditorData(
            position: 2,
            minReps: 10,
            toMaxReps: false,
          ),
        ],
      );

      expect(canCloneToDifferentExercises(const []), isFalse);
      expect(canCloneToDifferentExercises([emptyGroup]), isFalse);
      expect(canCloneToDifferentExercises([unassignedStandard]), isFalse);
      expect(canCloneToDifferentExercises([partialSuperset]), isFalse);
      expect(canCloneToDifferentExercises([desyncedDrop]), isTrue);
    });

    test('extractCloneSourceExercises normalizes shared types, preserves order, backfills, and falls back', () {
      final groups = [
        ComplexSetEditorData(
          position: 1,
          setType: WorkoutSetType.drop,
          minSets: 1,
          recommendedRestSecs: 90,
          exercises: [
            ComplexSetExerciseEditorData(
              position: 1,
              minReps: 10,
              toMaxReps: false,
              exerciseId: curls.id,
              exerciseName: '   ',
            ),
            ComplexSetExerciseEditorData(
              position: 2,
              minReps: 8,
              toMaxReps: true,
              // Stale exerciseId on Drop step 2 must be ignored after sync.
              exerciseId: facePull.id,
              exerciseName: facePull.name,
            ),
          ],
        ),
        ComplexSetEditorData(
          position: 2,
          setType: WorkoutSetType.superSet,
          minSets: 2,
          recommendedRestSecs: 90,
          exercises: [
            ComplexSetExerciseEditorData(
              position: 1,
              minReps: 10,
              toMaxReps: false,
              exerciseId: shoulder.id,
              exerciseName: null,
            ),
            ComplexSetExerciseEditorData(
              position: 2,
              minReps: 12,
              toMaxReps: false,
              exerciseId: curls.id,
              exerciseName: curls.name,
              exerciseMuscleGroup: MuscleGroup.pull,
            ),
          ],
        ),
      ];

      final sources = extractCloneSourceExercises(groups);
      expect(sources, [
        CloneSourceExercise(
          exerciseId: curls.id,
          name: curls.name,
          muscleGroup: MuscleGroup.pull,
        ),
        CloneSourceExercise(
          exerciseId: shoulder.id,
          name: 'Exercise #${shoulder.id}',
          muscleGroup: null,
        ),
      ]);
    });

    test('cloneGroupsWithSameExercises preserves targets, marks targetsModified, strips self-refs, and syncs drops', () {
      final groups = [
        ComplexSetEditorData(
          id: 50,
          position: 1,
          setType: WorkoutSetType.drop,
          minSets: 1,
          recommendedRestSecs: 90,
          exercises: [
            ComplexSetExerciseEditorData(
              id: 500,
              position: 1,
              minReps: 10,
              toMaxReps: false,
              exerciseId: curls.id,
              exerciseName: curls.name,
              alternativeExercises: {
                AlternativeExerciseData(id: curls.id, name: curls.name),
                const AlternativeExerciseData(id: 55, name: 'Cable Curl'),
              },
              targets: [
                ExerciseTargetEditorData(
                  setNumber: null,
                  targetReps: 10,
                  targetWeight: 20000,
                ),
              ],
              targetsModified: false,
            ),
            ComplexSetExerciseEditorData(
              id: 501,
              position: 2,
              minReps: 8,
              toMaxReps: true,
              exerciseId: shoulder.id,
              exerciseName: shoulder.name,
              targets: [
                ExerciseTargetEditorData(
                  setNumber: null,
                  targetReps: 8,
                  targetWeight: 40000,
                ),
              ],
            ),
          ],
        ),
        ComplexSetEditorData(
          id: 51,
          position: 2,
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          exercises: [
            ComplexSetExerciseEditorData(
              position: 1,
              minReps: 12,
              toMaxReps: false,
            ),
          ],
        ),
      ];

      final cloned = cloneGroupsWithSameExercises(groups);
      expect(cloned, hasLength(2));
      expect(cloned[0].id, isNull);
      expect(cloned[0].exercises[0].id, isNull);
      expect(cloned[0].exercises[0].targetsModified, isTrue);
      expect(cloned[0].exercises[0].targets.single.targetWeight, 20000);
      expect(cloned[0].exercises[0].alternativeExercises, {
        const AlternativeExerciseData(id: 55, name: 'Cable Curl'),
      });
      // Desynced Drop step 2 gets synced to step 1 and stale target cleared.
      expect(cloned[0].exercises[1].exerciseId, curls.id);
      expect(cloned[0].exercises[1].targets, isEmpty);
      // Unassigned groups are also cloned cleanly.
      expect(cloned[1].id, isNull);
      expect(cloned[1].exercises.single.exerciseId, isNull);
    });

    test('cloneGroupsForExercises accepts 1-exercise Superset, keeps targets on same id, clears on changed, rejects cardio', () {
      final template = [
        ComplexSetEditorData(
          id: 10,
          position: 1,
          setType: WorkoutSetType.superSet,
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
                AlternativeExerciseData(id: curls.id, name: curls.name),
                const AlternativeExerciseData(id: 50, name: 'Cable Curl'),
              },
              targets: [
                ExerciseTargetEditorData(
                  setNumber: null,
                  targetReps: 12,
                  targetWeight: 20000,
                ),
              ],
              targetsModified: false,
            ),
          ],
        ),
      ];

      final cloned = cloneGroupsForExercises(
        templateGroups: template,
        exercises: [shoulder, curls],
      );
      expect(cloned, hasLength(2));
      expect(cloned[0].id, isNull);
      expect(cloned[0].exercises.single.exerciseId, shoulder.id);
      expect(cloned[0].exercises.single.targets, isEmpty);
      expect(cloned[0].exercises.single.targetsModified, isTrue);
      expect(cloned[0].exercises.single.alternativeExercises, isEmpty);

      // Same exercise keeps targets + sanitized alternatives with targetsModified = true.
      expect(cloned[1].exercises.single.exerciseId, curls.id);
      expect(cloned[1].exercises.single.targets.single.targetWeight, 20000);
      expect(cloned[1].exercises.single.targetsModified, isTrue);
      expect(cloned[1].exercises.single.alternativeExercises, {
        const AlternativeExerciseData(id: 50, name: 'Cable Curl'),
      });

      expect(
        () => cloneGroupsForExercises(
          templateGroups: template,
          exercises: [running],
        ),
        throwsArgumentError,
      );
    });

    test('cloneGroupsWithExerciseMapping handles A<->B swap, A->B/B->C chain, and selective target clearing', () {
      final targetA = ExerciseTargetEditorData(
        setNumber: null,
        targetReps: 10,
        targetWeight: 20000,
      );
      final targetB = ExerciseTargetEditorData(
        setNumber: null,
        targetReps: 12,
        targetWeight: 30000,
      );
      final targetC = ExerciseTargetEditorData(
        setNumber: null,
        targetReps: 15,
        targetWeight: 10000,
      );

      final template = [
        ComplexSetEditorData(
          id: 20,
          position: 1,
          setType: WorkoutSetType.superSet,
          minSets: 3,
          recommendedRestSecs: 90,
          exercises: [
            ComplexSetExerciseEditorData(
              id: 200,
              position: 1,
              minReps: 10,
              toMaxReps: false,
              exerciseId: curls.id,
              exerciseName: curls.name,
              alternativeExercises: {
                const AlternativeExerciseData(id: 50, name: 'Alt A'),
              },
              targets: [targetA],
            ),
            ComplexSetExerciseEditorData(
              id: 201,
              position: 2,
              minReps: 12,
              toMaxReps: false,
              exerciseId: shoulder.id,
              exerciseName: shoulder.name,
              alternativeExercises: {
                const AlternativeExerciseData(id: 51, name: 'Alt B'),
              },
              targets: [targetB],
            ),
          ],
        ),
        ComplexSetEditorData(
          id: 21,
          position: 2,
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 60,
          exercises: [
            ComplexSetExerciseEditorData(
              id: 202,
              position: 1,
              minReps: 15,
              toMaxReps: false,
              exerciseId: facePull.id,
              exerciseName: facePull.name,
              alternativeExercises: {
                AlternativeExerciseData(id: facePull.id, name: facePull.name),
                const AlternativeExerciseData(id: 52, name: 'Alt C'),
              },
              targets: [targetC],
              targetsModified: false,
            ),
          ],
        ),
      ];

      // A <-> B swap, C left unchanged.
      final swapped = cloneGroupsWithExerciseMapping(
        templateGroups: template,
        replacementsBySourceId: {curls.id: shoulder, shoulder.id: curls},
      );
      expect(swapped[0].id, isNull);
      expect(swapped[0].exercises[0].exerciseId, shoulder.id);
      expect(swapped[0].exercises[0].targets, isEmpty);
      expect(swapped[0].exercises[0].alternativeExercises, isEmpty);
      expect(swapped[0].exercises[0].targetsModified, isTrue);

      expect(swapped[0].exercises[1].exerciseId, curls.id);
      expect(swapped[0].exercises[1].targets, isEmpty);
      expect(swapped[0].exercises[1].alternativeExercises, isEmpty);
      expect(swapped[0].exercises[1].targetsModified, isTrue);

      // Unchanged slot keeps targets & sanitized alternatives with targetsModified = true.
      expect(swapped[1].exercises[0].exerciseId, facePull.id);
      expect(swapped[1].exercises[0].targets.single.targetWeight, 10000);
      expect(swapped[1].exercises[0].targetsModified, isTrue);
      expect(swapped[1].exercises[0].alternativeExercises, {
        const AlternativeExerciseData(id: 52, name: 'Alt C'),
      });

      // A -> B, B -> C chain must not double-rewrite A to C.
      final chained = cloneGroupsWithExerciseMapping(
        templateGroups: template,
        replacementsBySourceId: {curls.id: shoulder, shoulder.id: facePull},
      );
      expect(chained[0].exercises[0].exerciseId, shoulder.id);
      expect(chained[0].exercises[1].exerciseId, facePull.id);
      expect(chained[1].exercises[0].exerciseId, facePull.id);

      expect(
        () => cloneGroupsWithExerciseMapping(
          templateGroups: template,
          replacementsBySourceId: {curls.id: running},
        ),
        throwsArgumentError,
      );

      // Multi-source and unassigned templates rejected by cloneGroupsForExercises.
      expect(
        () => cloneGroupsForExercises(
          templateGroups: template,
          exercises: [curls],
        ),
        throwsArgumentError,
      );
      final unassignedGroup = ComplexSetEditorData(
        position: 1,
        setType: WorkoutSetType.standard,
        minSets: 1,
        recommendedRestSecs: 60,
        exercises: [
          ComplexSetExerciseEditorData(
            position: 1,
            minReps: 10,
            toMaxReps: false,
          ),
        ],
      );
      expect(
        () => cloneGroupsForExercises(
          templateGroups: [unassignedGroup],
          exercises: [curls],
        ),
        throwsArgumentError,
      );

      // Shared-exercise drop group syncs all steps & clears targets on swap,
      // while identity mapping keeps targets & sanitized alternatives.
      final dropGroup = ComplexSetEditorData(
        id: 30,
        position: 1,
        setType: WorkoutSetType.drop,
        minSets: 1,
        recommendedRestSecs: 90,
        exercises: [
          ComplexSetExerciseEditorData(
            id: 300,
            position: 1,
            minReps: 10,
            toMaxReps: false,
            exerciseId: curls.id,
            exerciseName: curls.name,
            alternativeExercises: {
              AlternativeExerciseData(id: curls.id, name: curls.name),
              const AlternativeExerciseData(id: 60, name: 'Alt D'),
            },
            targets: [targetA],
            targetsModified: false,
          ),
          ComplexSetExerciseEditorData(
            id: 301,
            position: 2,
            minReps: 8,
            toMaxReps: true,
            exerciseId: curls.id,
            exerciseName: curls.name,
            targets: [targetB],
            targetsModified: false,
          ),
        ],
      );
      final mappedDrop = cloneGroupsWithExerciseMapping(
        templateGroups: [dropGroup],
        replacementsBySourceId: {curls.id: shoulder},
      );
      expect(mappedDrop.single.exercises[0].exerciseId, shoulder.id);
      expect(mappedDrop.single.exercises[1].exerciseId, shoulder.id);
      expect(mappedDrop.single.exercises[0].targets, isEmpty);
      expect(mappedDrop.single.exercises[1].targets, isEmpty);
      expect(mappedDrop.single.exercises[0].alternativeExercises, isEmpty);
      expect(mappedDrop.single.exercises[1].alternativeExercises, isEmpty);

      final identityDrop = cloneGroupsWithExerciseMapping(
        templateGroups: [dropGroup],
        replacementsBySourceId: {curls.id: curls},
      );
      expect(identityDrop.single.exercises[0].exerciseId, curls.id);
      expect(
        identityDrop.single.exercises[0].targets.single.targetWeight,
        20000,
      );
      expect(identityDrop.single.exercises[0].targetsModified, isTrue);
      expect(identityDrop.single.exercises[0].alternativeExercises, {
        const AlternativeExerciseData(id: 60, name: 'Alt D'),
      });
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
      'showEditorChoiceModal respects enabled: false on card and button options',
      (tester) async {
        int? picked;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    AppElevatedButton(
                      label: 'Open Cards',
                      onPressed: () async {
                        picked = await showEditorChoiceModal<int>(
                          context,
                          title: 'Pick card',
                          options: const [
                            EditorChoiceOption(
                              label: 'Allowed',
                              subtitle: 'Enabled card',
                              value: 1,
                            ),
                            EditorChoiceOption(
                              label: 'Blocked',
                              subtitle: 'Disabled card',
                              value: 2,
                              enabled: false,
                            ),
                          ],
                        );
                      },
                    ),
                    AppElevatedButton(
                      label: 'Open Buttons',
                      onPressed: () async {
                        picked = await showEditorChoiceModal<int>(
                          context,
                          title: 'Pick button',
                          options: const [
                            EditorChoiceOption(
                              label: 'Blocked Btn',
                              value: 3,
                              isPrimary: true,
                              enabled: false,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN CARDS'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Blocked'));
        await tester.pumpAndSettle();
        expect(picked, isNull);
        expect(find.text('Pick card'), findsOneWidget);
        await tester.tap(find.text('Allowed'));
        await tester.pumpAndSettle();
        expect(picked, 1);

        picked = null;
        await tester.tap(find.text('OPEN BUTTONS'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('BLOCKED BTN'));
        await tester.pumpAndSettle();
        expect(picked, isNull);
        expect(find.text('Pick button'), findsOneWidget);
      },
    );

    testWidgets(
      'CloneExerciseMappingModal supports pick, reset, same-exercise pick, and 320px/200%',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final exerciseCubit = ExerciseCubit(
          exerciseRepository: ExerciseRepository.create(),
        );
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
        final facePull = strengthExercise(3, 'Face-Pulls', MuscleGroup.pull);

        Map<int, ExerciseDto>? result;
        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: exerciseCubit,
            child: MaterialApp(
              theme: ThemeGenerator.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2.0)),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) => AppElevatedButton(
                    label: 'Open Map',
                    onPressed: () async {
                      result = await showAppModal<Map<int, ExerciseDto>>(
                        context: context,
                        builder: (_) => CloneExerciseMappingModal(
                          sources: [
                            CloneSourceExercise(
                              exerciseId: curls.id,
                              name: curls.name,
                              muscleGroup: MuscleGroup.pull,
                            ),
                            CloneSourceExercise(
                              exerciseId: shoulder.id,
                              name: shoulder.name,
                              muscleGroup: MuscleGroup.push,
                            ),
                          ],
                          isLoading: false,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN MAP'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Unchanged'), findsNWidgets(2));

        // Clone disabled while nothing is swapped.
        final applyBtn = find.byKey(const ValueKey('clone-map-apply'));
        await tester.ensureVisible(applyBtn);
        expect(tester.widget<AppElevatedButton>(applyBtn).onPressed, isNull);

        // Pick a replacement for slot 1.
        await tester.ensureVisible(
          find.byKey(ValueKey('clone-map-slot-${curls.id}')),
        );
        await tester.tap(find.byKey(ValueKey('clone-map-slot-${curls.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester
            .widget<SetExerciseSearchModal>(find.byType(SetExerciseSearchModal))
            .onExerciseSelected(facePull);
        await tester.pumpAndSettle();

        expect(find.text('Swapped'), findsOneWidget);
        expect(find.text('Face-Pulls'), findsOneWidget);

        // Reset clears override and disables Clone again.
        await tester.ensureVisible(
          find.byKey(ValueKey('clone-map-reset-${curls.id}')),
        );
        await tester.tap(find.byKey(ValueKey('clone-map-reset-${curls.id}')));
        await tester.pumpAndSettle();
        expect(find.text('Unchanged'), findsNWidgets(2));

        // Pick replacement then pick original -> clears override.
        await tester.ensureVisible(
          find.byKey(ValueKey('clone-map-slot-${curls.id}')),
        );
        await tester.tap(find.byKey(ValueKey('clone-map-slot-${curls.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester
            .widget<SetExerciseSearchModal>(find.byType(SetExerciseSearchModal))
            .onExerciseSelected(facePull);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey('clone-map-slot-${curls.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester
            .widget<SetExerciseSearchModal>(find.byType(SetExerciseSearchModal))
            .onExerciseSelected(curls);
        await tester.pumpAndSettle();
        expect(find.text('Unchanged'), findsNWidgets(2));

        // Swap slot 1 and apply.
        await tester.tap(find.byKey(ValueKey('clone-map-slot-${curls.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester
            .widget<SetExerciseSearchModal>(find.byType(SetExerciseSearchModal))
            .onExerciseSelected(facePull);
        await tester.pumpAndSettle();
        await tester.ensureVisible(applyBtn);
        await tester.tap(applyBtn);
        await tester.pumpAndSettle();

        expect(result, {curls.id: facePull});
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'AdvancedEditor unified Select -> Clone (Same, Case A, Case B, unassigned) and Delete + Undo',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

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
        final facePull = strengthExercise(3, 'Face-Pulls', MuscleGroup.pull);

        Widget buildEditor({required bool editingHeader}) => MultiBlocProvider(
          providers: [
            BlocProvider<WorkoutCubit>.value(value: workoutCubit),
            BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
          ],
          child: MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: AdvancedEditor(
              header: const Text('Header'),
              editingHeader: editingHeader,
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
                ComplexSetEditorData(
                  position: 3,
                  setType: WorkoutSetType.standard,
                  minSets: 1,
                  recommendedRestSecs: 90,
                  exercises: [
                    ComplexSetExerciseEditorData(
                      position: 1,
                      minReps: 10,
                      toMaxReps: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        await tester.pumpWidget(buildEditor(editingHeader: false));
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

        // Overflow menu no longer contains removed clone actions.
        await tester.tap(find.byTooltip('Item actions').first);
        await tester.pumpAndSettle();
        expect(find.text('Clone for exercises…'), findsNothing);
        expect(find.text('Clone all 2 for exercises…'), findsNothing);
        expect(find.text('Duplicate'), findsOneWidget);
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();

        // Select first 2 groups (same single source) -> Case A clone to Shoulder Press.
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-select-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byWidgetPredicate((w) => w is AppCheckbox && !w.value).at(0),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byWidgetPredicate((w) => w is AppCheckbox && !w.value).at(0),
        );
        await tester.pumpAndSettle();
        expect(find.text('2 selected'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-clone-selected')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Clone 2 groups'), findsOneWidget);
        await tester.tap(find.text('Different exercise(s)'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester
            .widget<SetExerciseSearchModal>(find.byType(SetExerciseSearchModal))
            .onSelected!([shoulder]);
        await tester.pumpAndSettle();
        expect(find.textContaining('Machine Shoulder Press'), findsNWidgets(2));
        expect(find.byTooltip('Item actions'), findsNWidgets(5));

        // Select unassigned group (last row) -> Different exercise(s) disabled, Same works.
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-select-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byWidgetPredicate((w) => w is AppCheckbox && !w.value).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-clone-selected')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Assign exercises to all selected groups first'),
          findsOneWidget,
        );
        await tester.tap(find.text('Different exercise(s)'));
        await tester.pumpAndSettle();
        expect(find.text('Clone 1 group'), findsOneWidget);
        await tester.tap(find.text('Same exercise(s)'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Item actions'), findsNWidgets(6));

        // Select row 0 (Curls) + row 2 (Shoulder) -> Case B CloneExerciseMappingModal.
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-select-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byWidgetPredicate((w) => w is AppCheckbox && !w.value).at(0),
        );
        await tester.pumpAndSettle();
        // Now rows 1..5 are unchecked, so Shoulder (original index 2) is unchecked at index 1.
        await tester.tap(
          find.byWidgetPredicate((w) => w is AppCheckbox && !w.value).at(1),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-clone-selected')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Different exercise(s)'));
        await tester.pumpAndSettle();
        expect(find.byType(CloneExerciseMappingModal), findsOneWidget);
        await tester.tap(find.byKey(ValueKey('clone-map-slot-${curls.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester
            .widget<SetExerciseSearchModal>(find.byType(SetExerciseSearchModal))
            .onExerciseSelected(facePull);
        await tester.pumpAndSettle();
        final mapApply = find.byKey(const ValueKey('clone-map-apply'));
        await tester.ensureVisible(mapApply);
        await tester.tap(mapApply);
        await tester.pumpAndSettle();
        expect(find.textContaining('Face-Pulls'), findsOneWidget);
        expect(find.byTooltip('Item actions'), findsNWidgets(8));

        // Select 2 non-contiguous rows (0 and 2) -> Delete with confirmation + Undo.
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-select-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byWidgetPredicate((w) => w is AppCheckbox && !w.value).at(0),
        );
        await tester.pumpAndSettle();
        // After checking row 0, original index 2 is unchecked index 1.
        await tester.tap(
          find.byWidgetPredicate((w) => w is AppCheckbox && !w.value).at(1),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-delete-selected')),
        );
        await tester.pumpAndSettle();
        expect(find.text('DELETE 2 SET GROUPS?'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AppConfirmationDialog),
            matching: find.text('DELETE'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Item actions'), findsNWidgets(6));
        expect(find.text('2 set groups removed'), findsOneWidget);
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Item actions'), findsNWidgets(8));

        // Select 1 row -> singular bulk delete copy + Undo.
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-select-toggle')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byWidgetPredicate((w) => w is AppCheckbox && !w.value).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-delete-selected')),
        );
        await tester.pumpAndSettle();
        expect(find.text('DELETE SET GROUP?'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AppConfirmationDialog),
            matching: find.text('DELETE'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Item actions'), findsNWidgets(7));
        expect(find.text('Set group removed'), findsOneWidget);
        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Item actions'), findsNWidgets(8));

        // Select all / Deselect all toggle + 320px/200% layout safety.
        await tester.tap(
          find.byKey(const ValueKey('advanced-editor-select-toggle')),
        );
        await tester.pumpAndSettle();
        expect(find.text('0 selected'), findsOneWidget);
        expect(find.text('SELECT ALL'), findsOneWidget);

        final selectAllBtn = find.byKey(
          const ValueKey('advanced-editor-select-all'),
        );
        await tester.tap(selectAllBtn);
        await tester.pumpAndSettle();
        expect(find.text('8 selected'), findsOneWidget);
        expect(find.text('DESELECT ALL'), findsOneWidget);

        tester.view.physicalSize = const Size(320, 640);
        tester.platformDispatcher.textScaleFactorTestValue = 2.0;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(selectAllBtn);
        await tester.tap(selectAllBtn);
        await tester.pumpAndSettle();
        expect(find.text('0 selected'), findsOneWidget);
        expect(find.text('SELECT ALL'), findsOneWidget);

        tester.platformDispatcher.clearTextScaleFactorTestValue();
        tester.view.physicalSize = const Size(800, 1800);
        await tester.pumpAndSettle();

        // Entering editingHeader exits Select mode and dismisses Undo.
        await tester.pumpWidget(buildEditor(editingHeader: true));
        await tester.pumpAndSettle();
        expect(find.text('0 selected'), findsNothing);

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
