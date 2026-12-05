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
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_record_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/update_workout_record_editor.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

class _SpyWorkoutRecordCubit extends WorkoutRecordCubit {
  _SpyWorkoutRecordCubit({WorkoutRecordDto? initialRecord})
    : super(workoutRecordRepository: WorkoutRecordRepository.create()) {
    if (initialRecord != null) {
      emit(state.copyWith(selectedWorkoutRecord: Nullable(initialRecord)));
    }
  }

  final List<({int id, WorkoutRecordBatchInput input})> submittedUpdates = [];

  void setLoadedRecord(WorkoutRecordDto record) {
    emit(
      state.copyWith(isLoading: false, selectedWorkoutRecord: Nullable(record)),
    );
  }

  @override
  Future<WorkoutRecordDto?> batchUpdateWorkoutRecord(
    int id,
    WorkoutRecordBatchInput input,
  ) async {
    submittedUpdates.add((id: id, input: input));
    return state.selectedWorkoutRecord;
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

  WorkoutSetDto buildSupersetTemplate() {
    return WorkoutSetDto(
      id: 1,
      position: 1,
      setType: WorkoutSetType.superSet,
      minSets: 2,
      maxSets: 3,
      recommendedRestSecs: 90,
      totalExercises: 2,
      totalReps: 36,
      exercises: [
        WorkoutSetExerciseDto(
          id: 100,
          position: 1,
          exerciseId: bench.id,
          minReps: 8,
          maxReps: 10,
          toMaxReps: false,
          exercise: bench,
          options: [
            WorkoutSetExerciseOptionDto(
              id: 1,
              position: 1,
              workoutSetExerciseId: 100,
              exerciseId: inclineDb.id,
              exercise: inclineDb,
            ),
          ],
        ),
        WorkoutSetExerciseDto(
          id: 101,
          position: 2,
          exerciseId: row.id,
          minReps: 10,
          maxReps: 12,
          toMaxReps: false,
          exercise: row,
        ),
      ],
    );
  }

  WorkoutRecordDto buildRecordedAlternativeWorkout({int id = 500}) {
    final startedAt = DateTime(2026, 12, 1, 9, 0);
    final completedAt = DateTime(2026, 12, 1, 9, 45);
    return WorkoutRecordDto(
      id: id,
      workoutId: 1,
      version: 1,
      currentSetPosition: 0,
      currentSetNumber: 2,
      currentExercisePosition: 1,
      totalSets: 2,
      totalReps: 38,
      totalRestSecs: 90,
      totalVolume: 200000,
      muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
      startedAt: startedAt,
      completedAt: completedAt,
      setRecords: [
        WorkoutSetRecordDto(
          id: 1001,
          workoutSetId: 1,
          setNumber: 1,
          totalRestSecs: 90,
          startedAt: startedAt,
          completedAt: completedAt,
          setExerciseRecords: [
            WorkoutSetExerciseRecordDto(
              id: 2001,
              workoutSetExerciseId: 100,
              exerciseId: inclineDb.id,
              reps: 9,
              weightGrams: 50000,
              difficulty: WorkoutSetExerciseDifficulty.create(
                value: 8,
                type: WorkoutSetExerciseDifficultyType.rpe,
              ),
              exercise: inclineDb,
            ),
            WorkoutSetExerciseRecordDto(
              id: 2002,
              workoutSetExerciseId: 101,
              exerciseId: row.id,
              reps: 10,
              weightGrams: 40000,
              difficulty: WorkoutSetExerciseDifficulty.create(
                value: 8,
                type: WorkoutSetExerciseDifficultyType.rpe,
              ),
              exercise: row,
            ),
          ],
        ),
        WorkoutSetRecordDto(
          id: 1002,
          workoutSetId: 1,
          setNumber: 2,
          totalRestSecs: 90,
          startedAt: startedAt,
          completedAt: completedAt,
          setExerciseRecords: [
            WorkoutSetExerciseRecordDto(
              id: 2003,
              workoutSetExerciseId: 100,
              exerciseId: inclineDb.id,
              reps: 9,
              weightGrams: 50000,
              difficulty: WorkoutSetExerciseDifficulty.create(
                value: 9,
                type: WorkoutSetExerciseDifficultyType.rpe,
              ),
              exercise: inclineDb,
            ),
            WorkoutSetExerciseRecordDto(
              id: 2004,
              workoutSetExerciseId: 101,
              exerciseId: row.id,
              reps: 10,
              weightGrams: 40000,
              difficulty: WorkoutSetExerciseDifficulty.create(
                value: 8,
                type: WorkoutSetExerciseDifficultyType.rpe,
              ),
              exercise: row,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> pumpEditor(
    WidgetTester tester, {
    required _SpyWorkoutRecordCubit cubit,
    required List<WorkoutSetDto> sets,
    int workoutRecordId = 500,
  }) async {
    final router = GoRouter(
      initialLocation: '/edit',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('History')),
          routes: [
            GoRoute(
              path: 'edit',
              builder: (context, state) => Scaffold(
                body: Builder(
                  builder: (context) {
                    final bp = BreakPoint.fromContext(context);
                    final sizes = DataDisplaySizes.getDataDisplaySizes(
                      bp.screenSize,
                    );
                    return SingleChildScrollView(
                      child: UpdateWorkoutRecordEditor(
                        sizes: sizes,
                        units: Units.metric,
                        workoutId: 1,
                        version: 1,
                        workoutRecordId: workoutRecordId,
                        sets: sets,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      BlocProvider<WorkoutRecordCubit>.value(
        value: cubit,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'displays and preserves recorded alternative exerciseId across sets when saving without changing exercise',
    (tester) async {
      final record = buildRecordedAlternativeWorkout();
      final cubit = _SpyWorkoutRecordCubit(initialRecord: record);
      addTearDown(cubit.close);

      await pumpEditor(tester, cubit: cubit, sets: [buildSupersetTemplate()]);

      // Displays the recorded alternative across all 3 set sections (not default).
      expect(find.text(' Incline Dumbbell Press'), findsNWidgets(3));
      expect(find.text(' Barbell Bench Press'), findsNothing);
      expect(find.text(' Barbell Row'), findsNWidgets(3));

      // Skip and re-include optional Set 3 to verify remounted form keeps
      // the recorded alternative exerciseId too.
      final skipButton = find.widgetWithText(TextButton, 'Skip');
      await tester.ensureVisible(skipButton);
      await tester.tap(skipButton);
      await tester.pumpAndSettle();

      final includeButton = find.widgetWithText(TextButton, 'Log this set');
      await tester.ensureVisible(includeButton);
      await tester.tap(includeButton);
      await tester.pumpAndSettle();

      final saveButton = find.text('SAVE WORKOUT RECORD');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.submittedUpdates, hasLength(1));
      final batch = cubit.submittedUpdates.single.input;
      expect(batch.sets, hasLength(3));
      for (final setInput in batch.sets) {
        final slot100 = setInput.exercises.firstWhere(
          (e) => e.workoutSetExerciseId == 100,
        );
        final slot101 = setInput.exercises.firstWhere(
          (e) => e.workoutSetExerciseId == 101,
        );
        expect(slot100.exerciseId, inclineDb.id);
        expect(slot101.exerciseId, row.id);
      }
    },
  );

  testWidgets(
    'syncs and preserves recorded alternative exerciseId when selectedWorkoutRecord loads asynchronously after mount',
    (tester) async {
      final cubit = _SpyWorkoutRecordCubit();
      addTearDown(cubit.close);

      await pumpEditor(tester, cubit: cubit, sets: [buildSupersetTemplate()]);

      // Before record loads, template defaults are shown and initial post-frame
      // callbacks have already emitted default exerciseIds into _setExercises.
      expect(find.text(' Barbell Bench Press'), findsNWidgets(3));

      cubit.setLoadedRecord(buildRecordedAlternativeWorkout());
      await tester.pumpAndSettle();

      // After async load, recorded alternative name replaces template default.
      expect(find.text(' Incline Dumbbell Press'), findsNWidgets(3));
      expect(find.text(' Barbell Bench Press'), findsNothing);

      final saveButton = find.text('SAVE WORKOUT RECORD');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();

      expect(cubit.submittedUpdates, hasLength(1));
      final batch = cubit.submittedUpdates.single.input;
      expect(batch.sets, hasLength(3));
      for (final setInput in batch.sets) {
        final slot100 = setInput.exercises.firstWhere(
          (e) => e.workoutSetExerciseId == 100,
        );
        final slot101 = setInput.exercises.firstWhere(
          (e) => e.workoutSetExerciseId == 101,
        );
        expect(slot100.exerciseId, inclineDb.id);
        expect(slot101.exerciseId, row.id);
        if (setInput.setNumber <= 2) {
          expect(slot100.weight, 50000);
          expect(slot100.reps, 9);
          expect(slot101.weight, 40000);
          expect(slot101.reps, 10);
        }
      }
    },
  );
}
