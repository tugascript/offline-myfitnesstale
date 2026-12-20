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
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/basic_editor/basic_editor.dart';

import '../../support/test_database.dart';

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
  const exerciseA = ExerciseDto(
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
  const exerciseB = ExerciseDto(
    id: 2,
    name: 'Overhead Press',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: emptyMuscles,
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  );

  final sets = [
    const WorkoutSetDto(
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
          exercise: exerciseA,
        ),
      ],
    ),
    const WorkoutSetDto(
      id: 20,
      position: 2,
      setType: WorkoutSetType.standard,
      minSets: 3,
      recommendedRestSecs: 60,
      totalExercises: 1,
      totalReps: 24,
      exercises: [
        WorkoutSetExerciseDto(
          id: 200,
          position: 1,
          minReps: 8,
          maxReps: 10,
          exerciseId: 2,
          toMaxReps: false,
          exercise: exerciseB,
        ),
      ],
    ),
  ];

  testWidgets('BasicEditor reorders sets once when dragging items', (
    tester,
  ) async {
    final cubit = WorkoutCubit(workoutRepository: WorkoutRepository.create());
    final exerciseCubit = ExerciseCubit(
      exerciseRepository: ExerciseRepository.create(),
    );
    addTearDown(cubit.close);
    addTearDown(exerciseCubit.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<WorkoutCubit>.value(value: cubit),
          BlocProvider<ExerciseCubit>.value(value: exerciseCubit),
        ],
        child: MaterialApp(
          home: BasicEditor(
            header: const Text('Header'),
            workoutId: 1,
            initialSets: sets,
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

    expect(
      tester.getTopLeft(find.text('Bench Press')).dy,
      lessThan(tester.getTopLeft(find.text('Overhead Press')).dy),
    );

    final reorderable = tester.widget<SliverReorderableList>(
      find.byType(SliverReorderableList),
    );
    reorderable.onReorderItem!(0, 1);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Overhead Press')).dy,
      lessThan(tester.getTopLeft(find.text('Bench Press')).dy),
    );
  });
}
