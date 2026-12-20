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

import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_option_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/create_workout_record_editor.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/workout_set_exercise_option_modal.dart';

class _SpyWorkoutRecordCubit extends WorkoutRecordCubit {
  _SpyWorkoutRecordCubit()
    : super(workoutRecordRepository: WorkoutRecordRepository.create());

  final List<WorkoutRecordBatchInput> submittedBatches = [];

  @override
  Future<WorkoutRecordDto?> batchCreateWorkoutRecord(
    WorkoutRecordBatchInput input,
  ) async {
    submittedBatches.add(input);
    return WorkoutRecordDto(
      id: 999,
      workoutId: input.workoutId,
      version: input.version,
      currentSetPosition: 0,
      currentSetNumber: 1,
      currentExercisePosition: 0,
      totalSets: input.sets.length,
      totalReps: 0,
      totalRestSecs: 0,
      totalVolume: 0,
      muscles: const TargetMuscles(primary: {}, secondary: {}),
      startedAt: input.startedAt,
      completedAt: input.completedAt,
    );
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

void main() {
  final bench = _exercise(10, 'Barbell Bench Press');
  final inclineDb = _exercise(11, 'Incline Dumbbell Press');
  final row = _exercise(20, 'Barbell Row');

  Future<void> pumpEditor(
    WidgetTester tester, {
    required _SpyWorkoutRecordCubit cubit,
    required List<WorkoutSetDto> sets,
    double textScale = 1.0,
  }) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Builder(
              builder: (context) {
                return SingleChildScrollView(
                  child: CreateWorkoutRecordEditor(
                    units: Units.metric,
                    workoutId: 1,
                    version: 1,
                    sets: sets,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<WorkoutRecordCubit>.value(
        value: cubit,
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'shows Change exercise button only on Set 1 for exercises with options and propagates choice to all sets on save',
    (tester) async {
      final cubit = _SpyWorkoutRecordCubit();
      addTearDown(cubit.close);

      final supersetWithOptional = WorkoutSetDto(
        id: 1,
        position: 1,
        setType: WorkoutSetType.superSet,
        minSets: 2,
        maxSets: 3,
        recommendedRestSecs: 90,
        totalExercises: 2,
        totalReps: 48,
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
            ],
          ),
          WorkoutSetExerciseDto(
            id: 102,
            position: 2,
            minReps: 10,
            exerciseId: row.id,
            toMaxReps: false,
            exercise: row,
          ),
        ],
      );

      await pumpEditor(tester, cubit: cubit, sets: [supersetWithOptional]);

      // 3 sets of 2 exercises, only Set 1 of exercise 101 has options -> exactly 1 Change exercise button
      expect(find.text('CHANGE EXERCISE'), findsOneWidget);
      expect(find.text(' Barbell Bench Press'), findsNWidgets(3));
      expect(find.text(' Barbell Row'), findsNWidgets(3));

      // Skip optional Set 3 first so we also test re-including after swap
      final skipButton = find.text('Skip');
      await tester.ensureVisible(skipButton);
      await tester.tap(skipButton);
      await tester.pumpAndSettle();

      // Scroll back to Set 1 and change exercise to Incline Dumbbell Press
      final changeButton = find.text('CHANGE EXERCISE');
      await tester.ensureVisible(changeButton);
      await tester.tap(changeButton);
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutSetExerciseOptionModal), findsOneWidget);
      await tester.tap(find.text('Incline Dumbbell Press'));
      await tester.pumpAndSettle();

      // Name updated on Set 1 and Set 2 (Set 3 is currently skipped)
      expect(find.text(' Incline Dumbbell Press'), findsNWidgets(2));
      expect(find.text(' Barbell Bench Press'), findsNothing);

      // Re-include optional Set 3 -> should immediately display and log the swapped exercise
      final includeButton = find.text('Log this set');
      await tester.ensureVisible(includeButton);
      await tester.tap(includeButton);
      await tester.pumpAndSettle();

      expect(find.text(' Incline Dumbbell Press'), findsNWidgets(3));

      // Save record and verify all 3 sets submit inclineDb.id for slot 101 and row.id for slot 102
      final saveButton = find.text('SAVE WORKOUT RECORD');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.submittedBatches, hasLength(1));
      final submitted = cubit.submittedBatches.first;
      expect(submitted.sets, hasLength(3));
      for (final setRecord in submitted.sets) {
        expect(setRecord.exercises, hasLength(2));
        expect(setRecord.exercises[0].workoutSetExerciseId, 101);
        expect(setRecord.exercises[0].exerciseId, inclineDb.id);
        expect(setRecord.exercises[1].workoutSetExerciseId, 102);
        expect(setRecord.exercises[1].exerciseId, row.id);
      }
    },
  );

  testWidgets(
    'renders CreateWorkoutRecordEditor and option modal without overflow at 320px width and 200% text scale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final cubit = _SpyWorkoutRecordCubit();
      addTearDown(cubit.close);

      final longPrimary = _exercise(
        40,
        'Single-Arm Neutral-Grip Incline Dumbbell Bench Press',
      );
      final longAlt = _exercise(
        41,
        'Plate-Loaded Converging Incline Chest Press Machine',
      );

      final longSet = WorkoutSetDto(
        id: 5,
        position: 1,
        setType: WorkoutSetType.standard,
        minSets: 2,
        recommendedRestSecs: 90,
        totalExercises: 1,
        totalReps: 16,
        exercises: [
          WorkoutSetExerciseDto(
            id: 501,
            position: 1,
            minReps: 8,
            maxReps: 12,
            exerciseId: longPrimary.id,
            toMaxReps: false,
            exercise: longPrimary,
            options: [
              WorkoutSetExerciseOptionDto(
                id: 51,
                workoutSetExerciseId: 501,
                exerciseId: longAlt.id,
                position: 1,
                exercise: longAlt,
              ),
            ],
          ),
        ],
      );

      await pumpEditor(tester, cubit: cubit, sets: [longSet], textScale: 2.0);
      expect(tester.takeException(), isNull);

      final changeButton = find.text('CHANGE EXERCISE');
      await tester.ensureVisible(changeButton);
      await tester.tap(changeButton);
      await tester.pumpAndSettle();

      expect(find.byType(WorkoutSetExerciseOptionModal), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text(longAlt.name));
      await tester.tap(find.text(longAlt.name));
      await tester.pumpAndSettle();
      expect(find.text(' ${longAlt.name}'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'drop set shows single Change exercise button on Set 1 Step 1 and propagates alternative to all steps and sets',
    (tester) async {
      final cubit = _SpyWorkoutRecordCubit();
      addTearDown(cubit.close);

      final dropSet = WorkoutSetDto(
        id: 2,
        position: 1,
        setType: WorkoutSetType.drop,
        minSets: 2,
        recommendedRestSecs: 90,
        totalExercises: 2,
        totalReps: 36,
        exercises: [
          WorkoutSetExerciseDto(
            id: 201,
            position: 1,
            minReps: 10,
            exerciseId: bench.id,
            toMaxReps: false,
            exercise: bench,
            options: [
              WorkoutSetExerciseOptionDto(
                id: 1,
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
            exerciseId: bench.id,
            toMaxReps: false,
            exercise: bench,
            options: [
              WorkoutSetExerciseOptionDto(
                id: 2,
                workoutSetExerciseId: 202,
                exerciseId: inclineDb.id,
                position: 1,
                exercise: inclineDb,
              ),
            ],
          ),
        ],
      );

      await pumpEditor(tester, cubit: cubit, sets: [dropSet]);

      expect(find.text('CHANGE EXERCISE'), findsOneWidget);
      expect(find.text(' Barbell Bench Press'), findsNWidgets(4));

      await tester.tap(find.text('CHANGE EXERCISE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Incline Dumbbell Press'));
      await tester.pumpAndSettle();

      expect(find.text(' Incline Dumbbell Press'), findsNWidgets(4));
      expect(find.text(' Barbell Bench Press'), findsNothing);

      final saveButton = find.text('SAVE WORKOUT RECORD');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.submittedBatches, hasLength(1));
      final submitted = cubit.submittedBatches.first;
      expect(submitted.sets, hasLength(2));
      for (final setRecord in submitted.sets) {
        expect(setRecord.exercises, hasLength(2));
        expect(
          setRecord.exercises.every((e) => e.exerciseId == inclineDb.id),
          isTrue,
        );
      }
    },
  );
}
