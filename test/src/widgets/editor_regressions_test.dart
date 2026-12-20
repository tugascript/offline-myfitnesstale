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

import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_cubit.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_weeks_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/advanced_set_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/alternative_exercises_input.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/complex_set_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/advanced_editor/set_exercise_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/cardio_editor/cardio_set_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/cardio_editor/cardio_set_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/exercise_selection_button.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/exercise_target_editor_data.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/editors/set_exercise_search_modal.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (finder.evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
  }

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
    'compact AdvancedSetEditor updates minReps atomically on Superset exercises',
    (tester) async {
      var latestSet = ComplexSetEditorData(
        setType: WorkoutSetType.superSet,
        position: 1,
        minSets: 3,
        recommendedRestSecs: 90,
        exercises: [
          ComplexSetExerciseEditorData(
            position: 1,
            exerciseId: 1,
            exerciseName: 'Bench Press',
            minReps: 8,
            maxReps: 12,
            toMaxReps: false,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => AdvancedSetEditor(
                  setData: latestSet,
                  isLoading: false,
                  onChanged: (next) => setState(() => latestSet = next),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Bench Press'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('8 - 12'));
      await tester.pumpAndSettle();

      final wheels = find.byType(ListWheelScrollView);
      expect(wheels, findsNWidgets(2));
      await tester.drag(wheels.first, const Offset(0, -100));
      await tester.pumpAndSettle();

      await tester.tap(find.text('CONFIRM'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      expect(latestSet.exercises.single.minReps, greaterThan(8));
    },
  );

  testWidgets(
    'CardioSetEditor visually reverts dropdown to Interval when Switch to constant is cancelled',
    (tester) async {
      var setData = CardioSetEditorData(
        position: 1,
        setType: CardioSetType.interval,
        restSecs: 60,
        rounds: 3,
        exercises: [
          CardioSetExerciseEditorData(
            position: 1,
            exerciseId: 1,
            exerciseName: 'Rowing',
            mode: CardioBaseMode.time,
            quantity: 60,
            restSecs: 15,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => CardioSetEditor(
                  setData: setData,
                  isLoading: false,
                  onChanged: (next) => setState(() => setData = next),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Interval'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Constant').last);
      await tester.pumpAndSettle();

      expect(find.text('SWITCH TO CONSTANT?'), findsOneWidget);
      await tester.tap(find.text('CANCEL'));
      await tester.pumpAndSettle();

      expect(setData.setType, CardioSetType.interval);
      expect(find.text('Interval'), findsOneWidget);
    },
  );

  testWidgets(
    'UnpublishedEditors renders fallback label when name is missing and ignores invalid badge types',
    (tester) async {
      final dao = EditorDraftDao();
      await tester.runAsync(
        () => dao.write(
          'workout:new:bad',
          jsonEncode({
            'base': '',
            'items': {
              'revision': '',
              'details': {'difficulty': 123, 'editorType': true},
              'rows': const [],
            },
          }),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: UnpublishedEditors(
              kinds: const ['workout'],
              onSelect: (_) {},
            ),
          ),
        ),
      );
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
        if (find.text('RESUME DRAFT').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('RESUME DRAFT'), findsOneWidget);
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor moves _invalidKey cleanly when block 1 becomes invalid before invalid block 2',
    (tester) async {
      final planCubit = WorkoutPlanCubit(
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final workoutCubit = WorkoutCubit(
        workoutRepository: WorkoutRepository.create(),
      );
      addTearDown(() async {
        await planCubit.close();
        await workoutCubit.close();
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
            BlocProvider<WorkoutCubit>.value(value: workoutCubit),
          ],
          child: MaterialApp(
            home: WorkoutPlanWeeksEditor(
              workoutPlanId: 1,
              currentVersion: 1,
              scheduleType: WorkoutPlanScheduleType.moving,
              initialWeeks: const [
                WorkoutPlanWeekDto(
                  id: 1,
                  planVersion: 1,
                  startWeek: 1,
                  endWeek: 1,
                  totalDays: 1,
                  totalWorkouts: 0,
                  scheduleMode: WorkoutPlanWeekScheduleMode.moving,
                  days: [
                    WorkoutPlanDayDto(
                      id: 1,
                      planVersion: 1,
                      day: 1,
                      totalWorkouts: 0,
                      isRestDay: true,
                      isOptional: false,
                      planWorkouts: [],
                    ),
                  ],
                ),
                WorkoutPlanWeekDto(
                  id: 2,
                  planVersion: 1,
                  startWeek: 2,
                  endWeek: 2,
                  totalDays: 0,
                  totalWorkouts: 0,
                  scheduleMode: WorkoutPlanWeekScheduleMode.moving,
                  days: [],
                ),
              ],
              header: const Text('Header'),
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('SAVE'));

      // Open Block 1 (valid) and delete its only day so Block 1 becomes invalid
      // while Block 2 already holds _invalidKey.
      await tester.tap(find.text('Week 1'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.more_vert).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DELETE'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Add at least one day to this block'), findsNWidgets(2));
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor moves _invalidKey to block 2 when block 1 becomes valid',
    (tester) async {
      final planCubit = WorkoutPlanCubit(
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final workoutCubit = WorkoutCubit(
        workoutRepository: WorkoutRepository.create(),
      );
      addTearDown(() async {
        await planCubit.close();
        await workoutCubit.close();
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
            BlocProvider<WorkoutCubit>.value(value: workoutCubit),
          ],
          child: MaterialApp(
            home: WorkoutPlanWeeksEditor(
              workoutPlanId: 1,
              currentVersion: 1,
              scheduleType: WorkoutPlanScheduleType.moving,
              initialWeeks: const [
                WorkoutPlanWeekDto(
                  id: 1,
                  planVersion: 1,
                  startWeek: 1,
                  endWeek: 1,
                  totalDays: 0,
                  totalWorkouts: 0,
                  scheduleMode: WorkoutPlanWeekScheduleMode.moving,
                  days: [],
                ),
                WorkoutPlanWeekDto(
                  id: 2,
                  planVersion: 1,
                  startWeek: 2,
                  endWeek: 2,
                  totalDays: 0,
                  totalWorkouts: 0,
                  scheduleMode: WorkoutPlanWeekScheduleMode.moving,
                  days: [],
                ),
              ],
              header: const Text('Header'),
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('SAVE'));

      // Open Block 1 (holds _invalidKey) and add a Rest Day so Block 1 becomes valid.
      await tester.tap(find.text('Week 1'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add day'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rest day'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      // Block 2 should now be the only invalid block and hold _invalidKey.
      expect(find.text('Add at least one day to this block'), findsOneWidget);
      // Verify SAVE scrolls/validates cleanly without duplicate/missing key errors.
      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text('A moving-days cycle must have at least 1 day'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor treats empty fixed block as valid like _validateWeeks',
    (tester) async {
      final planCubit = WorkoutPlanCubit(
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final workoutCubit = WorkoutCubit(
        workoutRepository: WorkoutRepository.create(),
      );
      addTearDown(() async {
        await planCubit.close();
        await workoutCubit.close();
      });

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
            BlocProvider<WorkoutCubit>.value(value: workoutCubit),
          ],
          child: MaterialApp(
            home: WorkoutPlanWeeksEditor(
              workoutPlanId: 1,
              currentVersion: 1,
              scheduleType: WorkoutPlanScheduleType.fixed,
              initialWeeks: const [
                WorkoutPlanWeekDto(
                  id: 1,
                  planVersion: 1,
                  startWeek: 1,
                  endWeek: 1,
                  totalDays: 0,
                  totalWorkouts: 0,
                  scheduleMode: WorkoutPlanWeekScheduleMode.manual,
                  days: [],
                ),
              ],
              header: const Text('Header'),
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('SAVE'));

      expect(find.text('Add at least one day to this block'), findsNothing);
    },
  );

  testWidgets(
    'WorkoutPlanWeeksEditor SAVE scrolls offscreen Week 20 invalid block into view',
    (tester) async {
      final planCubit = WorkoutPlanCubit(
        workoutPlanRepository: WorkoutPlanRepository.create(),
      );
      final workoutCubit = WorkoutCubit(
        workoutRepository: WorkoutRepository.create(),
      );
      addTearDown(() async {
        await planCubit.close();
        await workoutCubit.close();
      });

      final weeks = [
        for (int i = 1; i <= 20; i++)
          WorkoutPlanWeekDto(
            id: i,
            planVersion: 1,
            startWeek: i,
            endWeek: i,
            totalDays: i == 20 ? 0 : 1,
            totalWorkouts: 0,
            scheduleMode: WorkoutPlanWeekScheduleMode.moving,
            days: i == 20
                ? const []
                : const [
                    WorkoutPlanDayDto(
                      id: 1,
                      planVersion: 1,
                      day: 1,
                      totalWorkouts: 0,
                      isRestDay: true,
                      isOptional: false,
                      planWorkouts: [],
                    ),
                  ],
          ),
      ];

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<WorkoutPlanCubit>.value(value: planCubit),
            BlocProvider<WorkoutCubit>.value(value: workoutCubit),
          ],
          child: MaterialApp(
            home: WorkoutPlanWeeksEditor(
              workoutPlanId: 0,
              currentVersion: 1,
              scheduleType: WorkoutPlanScheduleType.moving,
              initialWeeks: weeks,
              header: const Text('Header'),
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.text('Week 1'));
      expect(find.text('Week 20'), findsNothing);

      // Make the editor dirty so SAVE triggers validation and revealFirstInvalid().
      await tester.tap(find.text('Week 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No phase'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hypertrophy').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();

      expect(find.text('Week 20'), findsNothing);

      await tester.tap(find.text('SAVE'));
      await tester.pumpAndSettle();

      expect(find.text('Week 20'), findsOneWidget);
      expect(find.text('Add at least one day to this block'), findsOneWidget);
    },
  );

  group('Drop set single shared exercise and alternatives', () {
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

    testWidgets(
      'empty Drop set uses single-select modal, subsequent Add Exercise clones first exercise & alternatives, and editing step 1 syncs to step 2 while step 2 locks exercise',
      (tester) async {
        final exerciseCubit = ExerciseCubit(
          exerciseRepository: ExerciseRepository.create(),
        );
        addTearDown(exerciseCubit.close);

        var current = ComplexSetEditorData(
          position: 1,
          setType: WorkoutSetType.drop,
          minSets: 3,
          recommendedRestSecs: 90,
          exercises: const [],
        );

        await tester.pumpWidget(
          BlocProvider<ExerciseCubit>.value(
            value: exerciseCubit,
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: StatefulBuilder(
                    builder: (_, setState) => AdvancedSetEditor(
                      setData: current,
                      isLoading: false,
                      onChanged: (next) => setState(() => current = next),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        // 1. Empty Drop set Add Exercise opens single-select SetExerciseSearchModal.
        await tester.tap(find.text('Add Exercise'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final modal = tester.widget<SetExerciseSearchModal>(
          find.byType(SetExerciseSearchModal),
        );
        expect(modal.capacity, 1);
        expect(modal.onSelected, isNull);
        modal.onExerciseSelected(benchPress);
        await tester.pumpAndSettle();
        expect(current.exercises, hasLength(1));
        expect(current.exercises.single.exerciseId, 1);

        // Seed alternative + targets on step 1, then add step 2.
        current.exercises.first.alternativeExercises = {
          AlternativeExerciseData(id: 3, name: 'Dumbbell Fly'),
        };
        await tester.tap(find.text('Add Exercise'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(SetExerciseSearchModal), findsNothing);
        expect(current.exercises, hasLength(2));
        expect(current.exercises[1].exerciseId, 1);
        expect(current.exercises[1].exerciseName, 'Bench Press');
        expect(current.exercises[1].alternativeExercises.map((a) => a.id), [3]);

        // Give step 2 a target so we can verify changing step 1 clears stale targets.
        current.exercises[1].targets = [
          ExerciseTargetEditorData(
            setNumber: null,
            targetReps: 8,
            targetWeight: 50000,
          ),
        ];

        // 2. Editing step 2 hides ExerciseSelectionButton & AlternativeExercisesInput.
        await tester.tap(find.text('Bench Press').at(1));
        await tester.pumpAndSettle();
        expect(find.byType(SetExerciseEditor), findsOneWidget);
        expect(find.byType(ExerciseSelectionButton), findsNothing);
        expect(find.byType(AlternativeExercisesInput), findsNothing);
        await tester.tap(find.text('DONE'));
        await tester.pumpAndSettle();

        // 3. Editing step 1 exposes ExerciseSelectionButton & AlternativeExercisesInput,
        // and changing exercise + alternatives propagates to step 2 (clearing targets).
        await tester.tap(find.text('Bench Press').first);
        await tester.pumpAndSettle();
        expect(find.byType(ExerciseSelectionButton), findsOneWidget);
        expect(find.byType(AlternativeExercisesInput), findsOneWidget);

        final editor = tester.widget<SetExerciseEditor>(
          find.byType(SetExerciseEditor),
        );
        editor.onExerciseChanged!(inclinePress);
        await tester.pumpAndSettle();
        final updatedEditor = tester.widget<SetExerciseEditor>(
          find.byType(SetExerciseEditor),
        );
        updatedEditor.onAlternativeExercisesChanged!({
          AlternativeExerciseData(id: 4, name: 'Cable Fly'),
        });
        await tester.pumpAndSettle();
        await tester.tap(find.text('DONE'));
        await tester.pumpAndSettle();

        expect(current.exercises[0].exerciseId, 2);
        expect(current.exercises[1].exerciseId, 2);
        expect(current.exercises[1].exerciseName, 'Incline Press');
        expect(current.exercises[1].alternativeExercises.map((a) => a.id), [4]);
        expect(current.exercises[1].targets, isEmpty);
        expect(current.exercises[1].targetsModified, isTrue);
      },
    );

    testWidgets(
      'switching a 2-exercise Superset to Drop syncs step 2 to step 1 exercise and alternatives',
      (tester) async {
        var current = ComplexSetEditorData(
          position: 1,
          setType: WorkoutSetType.superSet,
          minSets: 3,
          recommendedRestSecs: 90,
          exercises: [
            ComplexSetExerciseEditorData(
              position: 1,
              minReps: 10,
              toMaxReps: false,
              exerciseId: 1,
              exerciseName: 'Bench Press',
              alternativeExercises: {
                AlternativeExerciseData(id: 3, name: 'Dumbbell Fly'),
              },
            ),
            ComplexSetExerciseEditorData(
              position: 2,
              minReps: 12,
              toMaxReps: false,
              exerciseId: 2,
              exerciseName: 'Incline Press',
              targets: [
                ExerciseTargetEditorData(
                  setNumber: null,
                  targetReps: 10,
                  targetWeight: 40000,
                ),
              ],
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (_, setState) => AdvancedSetEditor(
                    setData: current,
                    isLoading: false,
                    onChanged: (next) => setState(() => current = next),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Super'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Drop').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('SWITCH'));
        await tester.pumpAndSettle();

        expect(current.setType, WorkoutSetType.drop);
        expect(current.exercises[1].exerciseId, 1);
        expect(current.exercises[1].exerciseName, 'Bench Press');
        expect(current.exercises[1].alternativeExercises.map((a) => a.id), [3]);
        expect(current.exercises[1].targets, isEmpty);
        expect(current.exercises[1].targetsModified, isTrue);
      },
    );
  });
}
