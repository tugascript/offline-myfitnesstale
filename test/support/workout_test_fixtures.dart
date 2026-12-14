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

import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:sqflite/sqflite.dart';

import './test_database.dart';

Future<int> createTestStrengthExercise(Database db, {required String name}) {
  return insertExerciseWithDetails(
    db,
    exercise: Exercise.create(name: name, difficulty: Difficulty.intermediate),
    details: const StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: TargetMuscles(
        primary: {Muscle.chest},
        secondary: {Muscle.triceps},
      ),
      weightProgress: ExerciseWeightProgress.positive,
    ),
  );
}

Future<int> createTestWorkout(
  Database db, {
  required String name,
  EditorType editorType = EditorType.basic,
  CreatedBy createdBy = CreatedBy.user,
}) {
  final workout = Workout.create(
    name: name,
    difficulty: Difficulty.intermediate,
    muscleGroups: const {MuscleGroup.push},
    muscles: const TargetMuscles(
      primary: {Muscle.chest},
      secondary: {Muscle.triceps},
    ),
    editorType: editorType,
    createdBy: createdBy,
  );
  return db.insert(Workout.table, workout.toMap());
}

Future<int> createTestWorkoutRecord(
  Database db, {
  required int workoutId,
  required int version,
  int startedAt = 1700000000,
  int? completedAt,
}) {
  final record = WorkoutRecord.create(
    workoutId: workoutId,
    totalSets: 1,
    totalReps: 8,
    totalRestSecs: 60,
    totalVolume: 0,
    muscleGroups: const {MuscleGroup.push},
    muscles: const TargetMuscles(
      primary: {Muscle.chest},
      secondary: {Muscle.triceps},
    ),
    version: version,
    startedAt: startedAt,
    completedAt: completedAt,
  );
  return db.insert(WorkoutRecord.table, record.toMap());
}

WorkoutSetExerciseUpsertInput buildSetExerciseUpsert({
  int? id,
  required int exerciseId,
  int position = 1,
  int minReps = 8,
  int? maxReps,
  List<int>? alternativeExerciseIds,
  List<WorkoutSetExerciseTargetInput>? targets,
  bool replacePrimaryTargetsOnly = false,
}) {
  return WorkoutSetExerciseUpsertInput(
    id: id,
    exerciseId: exerciseId,
    position: position,
    minReps: minReps,
    maxReps: maxReps,
    alternativeExerciseIds: alternativeExerciseIds,
    targets: targets,
    replacePrimaryTargetsOnly: replacePrimaryTargetsOnly,
  );
}

WorkoutSetUpsertInput buildStandardSetUpsert({
  int? id,
  WorkoutSetType setType = WorkoutSetType.standard,
  int minSets = 2,
  int? maxSets,
  int recommendedRestSecs = 60,
  int position = 1,
  required List<WorkoutSetExerciseUpsertInput> exercises,
}) {
  return WorkoutSetUpsertInput(
    id: id,
    setType: setType,
    minSets: minSets,
    maxSets: maxSets,
    recommendedRestSecs: recommendedRestSecs,
    position: position,
    exercises: exercises,
  );
}
