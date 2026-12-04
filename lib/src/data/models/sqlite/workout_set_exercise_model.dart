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

import 'package:equatable/equatable.dart';

import '../../../utils/nullable.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/json_data.dart';
import 'exercise_model.dart';
import 'model.dart';
import 'workout_model.dart';
import 'workout_set_model.dart';

const String _table = 'workout_set_exercises';

enum WorkoutSetExerciseColumns with Columns {
  id("id"),
  workoutId("workout_id"),
  workoutVersion("workout_version"),
  workoutSetId("workout_set_id"),
  exerciseId("exercise_id"),
  position("position"),
  minReps("min_reps"),
  maxReps("max_reps"),
  toMaxReps("to_max_reps"),
  difficulty("difficulty"),
  createdBy("created_by"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const WorkoutSetExerciseColumns(this.value);
}

final class WorkoutSetExercise extends Equatable implements Model {
  @override
  final int? id;
  final int workoutId;
  final int workoutVersion;
  final int workoutSetId;
  final int exerciseId;
  final int position;
  final int minReps;
  final int? maxReps;
  final bool toMaxReps;
  final WorkoutSetExerciseDifficulty? difficulty;
  final CreatedBy createdBy;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const WorkoutSetExercise({
    this.id,
    required this.workoutId,
    required this.workoutVersion,
    required this.workoutSetId,
    required this.exerciseId,
    required this.position,
    required this.minReps,
    this.maxReps,
    required this.toMaxReps,
    this.difficulty,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${WorkoutSetExerciseColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${WorkoutSetExerciseColumns.workoutId.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseColumns.workoutVersion.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseColumns.workoutSetId.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseColumns.exerciseId.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseColumns.position.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseColumns.minReps.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseColumns.maxReps.value} INTEGER,
    ${WorkoutSetExerciseColumns.toMaxReps.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseColumns.difficulty.value} TEXT,
    ${WorkoutSetExerciseColumns.createdBy.value} TEXT NOT NULL,
    ${WorkoutSetExerciseColumns.createdAt.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${WorkoutSetExerciseColumns.workoutId.value}) REFERENCES ${Workout.table} (${WorkoutColumns.id.value})
      ON DELETE CASCADE,
    FOREIGN KEY (${WorkoutSetExerciseColumns.workoutSetId.value}) REFERENCES ${WorkoutSet.table} (${WorkoutSetColumns.id.value})
      ON DELETE CASCADE,
    FOREIGN KEY (${WorkoutSetExerciseColumns.exerciseId.value}) REFERENCES ${Exercise.table} (${ExerciseColumns.id.value})
      ON DELETE CASCADE
  );
  
  CREATE INDEX IF NOT EXISTS idx_set_exercise_set_id ON $_table (${WorkoutSetExerciseColumns.workoutSetId.value});
  CREATE INDEX IF NOT EXISTS idx_set_exercise_exercise_id ON $_table (${WorkoutSetExerciseColumns.exerciseId.value});
  CREATE INDEX IF NOT EXISTS idx_set_exercise_workout_id ON $_table (${WorkoutSetExerciseColumns.workoutId.value});
  CREATE INDEX IF NOT EXISTS idx_set_exercise_position_set_id ON $_table (${WorkoutSetExerciseColumns.position.value}, ${WorkoutSetExerciseColumns.workoutSetId.value});
  CREATE INDEX IF NOT EXISTS idx_set_exercise_workout_id_version ON $_table (${WorkoutSetExerciseColumns.workoutId.value}, ${WorkoutSetExerciseColumns.workoutVersion.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      WorkoutSetExerciseColumns.id.value: id,
      WorkoutSetExerciseColumns.workoutId.value: workoutId,
      WorkoutSetExerciseColumns.workoutVersion.value: workoutVersion,
      WorkoutSetExerciseColumns.workoutSetId.value: workoutSetId,
      WorkoutSetExerciseColumns.exerciseId.value: exerciseId,
      WorkoutSetExerciseColumns.position.value: position,
      WorkoutSetExerciseColumns.minReps.value: minReps,
      WorkoutSetExerciseColumns.maxReps.value: maxReps,
      WorkoutSetExerciseColumns.toMaxReps.value: toMaxReps ? 1 : 0,
      WorkoutSetExerciseColumns.difficulty.value: difficulty?.toJson(),
      WorkoutSetExerciseColumns.createdBy.value: createdBy.value,
      WorkoutSetExerciseColumns.createdAt.value: createdAt,
      WorkoutSetExerciseColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      WorkoutSetExerciseColumns.id.value: id,
      WorkoutSetExerciseColumns.workoutId.value: workoutId,
      WorkoutSetExerciseColumns.workoutVersion.value: workoutVersion,
      WorkoutSetExerciseColumns.workoutSetId.value: workoutSetId,
      WorkoutSetExerciseColumns.exerciseId.value: exerciseId,
      WorkoutSetExerciseColumns.position.value: position,
      WorkoutSetExerciseColumns.minReps.value: minReps,
      WorkoutSetExerciseColumns.maxReps.value: maxReps,
      WorkoutSetExerciseColumns.toMaxReps.value: toMaxReps,
      WorkoutSetExerciseColumns.difficulty.value: difficulty?.toMap(),
      WorkoutSetExerciseColumns.createdBy.value: createdBy.value,
      WorkoutSetExerciseColumns.createdAt.value: createdAt,
      WorkoutSetExerciseColumns.updatedAt.value: updatedAt,
    };
  }

  factory WorkoutSetExercise.fromMap(Map<String, Object?> map) {
    return WorkoutSetExercise(
      id: map[WorkoutSetExerciseColumns.id.value] as int?,
      workoutId: map[WorkoutSetExerciseColumns.workoutId.value] as int,
      workoutVersion:
          map[WorkoutSetExerciseColumns.workoutVersion.value] as int,
      workoutSetId: map[WorkoutSetExerciseColumns.workoutSetId.value] as int,
      exerciseId: map[WorkoutSetExerciseColumns.exerciseId.value] as int,
      position: map[WorkoutSetExerciseColumns.position.value] as int,
      minReps: map[WorkoutSetExerciseColumns.minReps.value] as int,
      maxReps: map[WorkoutSetExerciseColumns.maxReps.value] as int?,
      toMaxReps: map[WorkoutSetExerciseColumns.toMaxReps.value] as int == 1,
      difficulty: map[WorkoutSetExerciseColumns.difficulty.value] != null
          ? WorkoutSetExerciseDifficulty.fromJson(
              map[WorkoutSetExerciseColumns.difficulty.value] as String,
            )
          : null,
      createdBy: CreatedBy.fromValue(
        map[WorkoutSetExerciseColumns.createdBy.value] as String,
      ),
      createdAt: map[WorkoutSetExerciseColumns.createdAt.value] as int,
      updatedAt: map[WorkoutSetExerciseColumns.updatedAt.value] as int,
    );
  }

  factory WorkoutSetExercise.fromJson(Map<String, dynamic> json) {
    final rawToMaxReps = json[WorkoutSetExerciseColumns.toMaxReps.value];
    final rawDifficulty = json[WorkoutSetExerciseColumns.difficulty.value];
    return WorkoutSetExercise(
      id: json[WorkoutSetExerciseColumns.id.value] as int?,
      workoutId: json[WorkoutSetExerciseColumns.workoutId.value] as int,
      workoutVersion:
          json[WorkoutSetExerciseColumns.workoutVersion.value] as int,
      workoutSetId: json[WorkoutSetExerciseColumns.workoutSetId.value] as int,
      exerciseId: json[WorkoutSetExerciseColumns.exerciseId.value] as int,
      position: json[WorkoutSetExerciseColumns.position.value] as int,
      minReps: json[WorkoutSetExerciseColumns.minReps.value] as int,
      maxReps: json[WorkoutSetExerciseColumns.maxReps.value] as int?,
      toMaxReps: rawToMaxReps is bool ? rawToMaxReps : rawToMaxReps as int == 1,
      difficulty: rawDifficulty == null
          ? null
          : rawDifficulty is Map<String, dynamic>
          ? WorkoutSetExerciseDifficulty.fromMap(rawDifficulty)
          : WorkoutSetExerciseDifficulty.fromJson(rawDifficulty as String),
      createdBy: CreatedBy.fromValue(
        json[WorkoutSetExerciseColumns.createdBy.value] as String,
      ),
      createdAt: json[WorkoutSetExerciseColumns.createdAt.value] as int,
      updatedAt: json[WorkoutSetExerciseColumns.updatedAt.value] as int,
    );
  }

  factory WorkoutSetExercise.create({
    required int position,
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int exerciseId,
    required int minReps,
    int? maxReps,
    bool toMaxReps = false,
    WorkoutSetExerciseDifficulty? difficulty,
    CreatedBy createdBy = CreatedBy.user,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return WorkoutSetExercise(
      workoutId: workoutId,
      workoutVersion: workoutVersion,
      workoutSetId: workoutSetId,
      exerciseId: exerciseId,
      position: position,
      minReps: minReps,
      maxReps: maxReps,
      toMaxReps: toMaxReps,
      difficulty: difficulty,
      createdBy: createdBy,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  WorkoutSetExercise copyWith({
    Nullable<int>? id,
    int? workoutId,
    int? workoutVersion,
    int? workoutSetId,
    int? exerciseId,
    int? position,
    int? minReps,
    Nullable<int>? maxReps,
    bool? toMaxReps,
    Nullable<WorkoutSetExerciseDifficulty>? difficulty,
    CreatedBy? createdBy,
    int? createdAt,
    int? updatedAt,
  }) {
    return WorkoutSetExercise(
      id: id != null ? id.value : this.id,
      workoutId: workoutId ?? this.workoutId,
      workoutVersion: workoutVersion ?? this.workoutVersion,
      workoutSetId: workoutSetId ?? this.workoutSetId,
      exerciseId: exerciseId ?? this.exerciseId,
      position: position ?? this.position,
      minReps: minReps ?? this.minReps,
      maxReps: maxReps != null ? maxReps.value : this.maxReps,
      toMaxReps: toMaxReps ?? this.toMaxReps,
      difficulty: difficulty != null ? difficulty.value : this.difficulty,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    workoutId,
    workoutVersion,
    workoutSetId,
    exerciseId,
    position,
    minReps,
    maxReps,
    toMaxReps,
    difficulty,
    createdBy,
    createdAt,
    updatedAt,
  ];
}
