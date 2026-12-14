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
import 'exercise_model.dart';
import 'model.dart';
import 'workout_model.dart';
import 'workout_set_exercise_model.dart';
import 'workout_set_model.dart';

const String _table = 'workout_set_exercise_targets';

enum WorkoutSetExerciseTargetColumns with Columns {
  id("id"),
  workoutId("workout_id"),
  workoutVersion("workout_version"),
  workoutSetId("workout_set_id"),
  workoutSetExerciseId("workout_set_exercise_id"),
  exerciseId("exercise_id"),
  setNumber("set_number"),
  targetReps("target_reps"),
  targetWeight("target_weight"),
  effectiveFrom("effective_from"),
  createdBy("created_by"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const WorkoutSetExerciseTargetColumns(this.value);
}

final class WorkoutSetExerciseTarget extends Equatable implements Model {
  @override
  final int? id;
  final int workoutId;
  final int workoutVersion;
  final int workoutSetId;
  final int workoutSetExerciseId;
  final int exerciseId;
  final int? setNumber;
  final int? targetReps;
  final int? targetWeight;
  final int effectiveFrom;
  final CreatedBy createdBy;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const WorkoutSetExerciseTarget({
    this.id,
    required this.workoutId,
    required this.workoutVersion,
    required this.workoutSetId,
    required this.workoutSetExerciseId,
    required this.exerciseId,
    this.setNumber,
    required this.targetReps,
    required this.targetWeight,
    required this.effectiveFrom,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  }) : assert(
         (targetReps == null) == (targetWeight == null),
         'targetReps and targetWeight must both be null (cleared) or both non-null',
       );

  bool get isCleared => targetReps == null && targetWeight == null;

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${WorkoutSetExerciseTargetColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${WorkoutSetExerciseTargetColumns.workoutId.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseTargetColumns.workoutVersion.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseTargetColumns.workoutSetId.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseTargetColumns.exerciseId.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseTargetColumns.setNumber.value} INTEGER CHECK (${WorkoutSetExerciseTargetColumns.setNumber.value} IS NULL OR ${WorkoutSetExerciseTargetColumns.setNumber.value} >= 1),
    ${WorkoutSetExerciseTargetColumns.targetReps.value} INTEGER,
    ${WorkoutSetExerciseTargetColumns.targetWeight.value} INTEGER,
    ${WorkoutSetExerciseTargetColumns.effectiveFrom.value} INTEGER NOT NULL CHECK (${WorkoutSetExerciseTargetColumns.effectiveFrom.value} >= 0),
    ${WorkoutSetExerciseTargetColumns.createdBy.value} TEXT NOT NULL,
    ${WorkoutSetExerciseTargetColumns.createdAt.value} INTEGER NOT NULL,
    ${WorkoutSetExerciseTargetColumns.updatedAt.value} INTEGER NOT NULL,
    CHECK (
      (${WorkoutSetExerciseTargetColumns.targetReps.value} IS NULL AND ${WorkoutSetExerciseTargetColumns.targetWeight.value} IS NULL)
      OR (${WorkoutSetExerciseTargetColumns.targetReps.value} IS NOT NULL AND ${WorkoutSetExerciseTargetColumns.targetReps.value} > 0
          AND ${WorkoutSetExerciseTargetColumns.targetWeight.value} IS NOT NULL AND ${WorkoutSetExerciseTargetColumns.targetWeight.value} >= 0)
    ),
    FOREIGN KEY (${WorkoutSetExerciseTargetColumns.workoutId.value}) REFERENCES ${Workout.table} (${WorkoutColumns.id.value})
      ON DELETE CASCADE,
    FOREIGN KEY (${WorkoutSetExerciseTargetColumns.workoutSetId.value}) REFERENCES ${WorkoutSet.table} (${WorkoutSetColumns.id.value})
      ON DELETE CASCADE,
    FOREIGN KEY (${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value}) REFERENCES ${WorkoutSetExercise.table} (${WorkoutSetExerciseColumns.id.value})
      ON DELETE CASCADE,
    FOREIGN KEY (${WorkoutSetExerciseTargetColumns.exerciseId.value}) REFERENCES ${Exercise.table} (${ExerciseColumns.id.value})
      ON DELETE CASCADE
  );

  CREATE UNIQUE INDEX IF NOT EXISTS uidx_workout_set_exercise_targets_default
    ON $_table (${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value}, ${WorkoutSetExerciseTargetColumns.exerciseId.value}, ${WorkoutSetExerciseTargetColumns.effectiveFrom.value})
    WHERE ${WorkoutSetExerciseTargetColumns.setNumber.value} IS NULL;
  CREATE UNIQUE INDEX IF NOT EXISTS uidx_workout_set_exercise_targets_set_number
    ON $_table (${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value}, ${WorkoutSetExerciseTargetColumns.exerciseId.value}, ${WorkoutSetExerciseTargetColumns.setNumber.value}, ${WorkoutSetExerciseTargetColumns.effectiveFrom.value})
    WHERE ${WorkoutSetExerciseTargetColumns.setNumber.value} IS NOT NULL;
  CREATE INDEX IF NOT EXISTS idx_workout_set_exercise_targets_workout_id_version_scope
    ON $_table (${WorkoutSetExerciseTargetColumns.workoutId.value}, ${WorkoutSetExerciseTargetColumns.workoutVersion.value}, ${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value}, ${WorkoutSetExerciseTargetColumns.exerciseId.value}, ${WorkoutSetExerciseTargetColumns.setNumber.value}, ${WorkoutSetExerciseTargetColumns.effectiveFrom.value});
  CREATE INDEX IF NOT EXISTS idx_workout_set_exercise_targets_set_id
    ON $_table (${WorkoutSetExerciseTargetColumns.workoutSetId.value});
  CREATE INDEX IF NOT EXISTS idx_workout_set_exercise_targets_set_exercise_effective_from
    ON $_table (${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value}, ${WorkoutSetExerciseTargetColumns.effectiveFrom.value});
  CREATE INDEX IF NOT EXISTS idx_workout_set_exercise_targets_exercise_id
    ON $_table (${WorkoutSetExerciseTargetColumns.exerciseId.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      WorkoutSetExerciseTargetColumns.id.value: id,
      WorkoutSetExerciseTargetColumns.workoutId.value: workoutId,
      WorkoutSetExerciseTargetColumns.workoutVersion.value: workoutVersion,
      WorkoutSetExerciseTargetColumns.workoutSetId.value: workoutSetId,
      WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value:
          workoutSetExerciseId,
      WorkoutSetExerciseTargetColumns.exerciseId.value: exerciseId,
      WorkoutSetExerciseTargetColumns.setNumber.value: setNumber,
      WorkoutSetExerciseTargetColumns.targetReps.value: targetReps,
      WorkoutSetExerciseTargetColumns.targetWeight.value: targetWeight,
      WorkoutSetExerciseTargetColumns.effectiveFrom.value: effectiveFrom,
      WorkoutSetExerciseTargetColumns.createdBy.value: createdBy.value,
      WorkoutSetExerciseTargetColumns.createdAt.value: createdAt,
      WorkoutSetExerciseTargetColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory WorkoutSetExerciseTarget.fromMap(Map<String, Object?> map) {
    final targetReps =
        map[WorkoutSetExerciseTargetColumns.targetReps.value] as int?;
    final targetWeight =
        map[WorkoutSetExerciseTargetColumns.targetWeight.value] as int?;
    if ((targetReps == null) != (targetWeight == null)) {
      throw const FormatException(
        'targetReps and targetWeight must both be null or both non-null',
      );
    }
    if (targetReps != null && targetReps <= 0) {
      throw const FormatException('targetReps must be greater than 0');
    }
    if (targetWeight != null && targetWeight < 0) {
      throw const FormatException('targetWeight cannot be negative');
    }
    return WorkoutSetExerciseTarget(
      id: map[WorkoutSetExerciseTargetColumns.id.value] as int?,
      workoutId: map[WorkoutSetExerciseTargetColumns.workoutId.value] as int,
      workoutVersion:
          map[WorkoutSetExerciseTargetColumns.workoutVersion.value] as int,
      workoutSetId:
          map[WorkoutSetExerciseTargetColumns.workoutSetId.value] as int,
      workoutSetExerciseId:
          map[WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value]
              as int,
      exerciseId: map[WorkoutSetExerciseTargetColumns.exerciseId.value] as int,
      setNumber: map[WorkoutSetExerciseTargetColumns.setNumber.value] as int?,
      targetReps: targetReps,
      targetWeight: targetWeight,
      effectiveFrom:
          map[WorkoutSetExerciseTargetColumns.effectiveFrom.value] as int,
      createdBy: CreatedBy.fromValue(
        map[WorkoutSetExerciseTargetColumns.createdBy.value] as String,
      ),
      createdAt: map[WorkoutSetExerciseTargetColumns.createdAt.value] as int,
      updatedAt: map[WorkoutSetExerciseTargetColumns.updatedAt.value] as int,
    );
  }

  factory WorkoutSetExerciseTarget.fromJson(Map<String, dynamic> json) =>
      WorkoutSetExerciseTarget.fromMap(json);

  factory WorkoutSetExerciseTarget.create({
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required int exerciseId,
    int? setNumber,
    required int targetReps,
    required int targetWeight,
    int? effectiveFrom,
    CreatedBy createdBy = CreatedBy.user,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return WorkoutSetExerciseTarget(
      workoutId: workoutId,
      workoutVersion: workoutVersion,
      workoutSetId: workoutSetId,
      workoutSetExerciseId: workoutSetExerciseId,
      exerciseId: exerciseId,
      setNumber: setNumber,
      targetReps: targetReps,
      targetWeight: targetWeight,
      effectiveFrom: effectiveFrom ?? now,
      createdBy: createdBy,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory WorkoutSetExerciseTarget.clear({
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required int exerciseId,
    int? setNumber,
    int? effectiveFrom,
    CreatedBy createdBy = CreatedBy.user,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return WorkoutSetExerciseTarget(
      workoutId: workoutId,
      workoutVersion: workoutVersion,
      workoutSetId: workoutSetId,
      workoutSetExerciseId: workoutSetExerciseId,
      exerciseId: exerciseId,
      setNumber: setNumber,
      targetReps: null,
      targetWeight: null,
      effectiveFrom: effectiveFrom ?? now,
      createdBy: createdBy,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  WorkoutSetExerciseTarget copyWith({
    Nullable<int>? id,
    int? workoutId,
    int? workoutVersion,
    int? workoutSetId,
    int? workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
    Nullable<int>? targetReps,
    Nullable<int>? targetWeight,
    int? effectiveFrom,
    CreatedBy? createdBy,
    int? createdAt,
    int? updatedAt,
  }) {
    return WorkoutSetExerciseTarget(
      id: id != null ? id.value : this.id,
      workoutId: workoutId ?? this.workoutId,
      workoutVersion: workoutVersion ?? this.workoutVersion,
      workoutSetId: workoutSetId ?? this.workoutSetId,
      workoutSetExerciseId: workoutSetExerciseId ?? this.workoutSetExerciseId,
      exerciseId: exerciseId ?? this.exerciseId,
      setNumber: setNumber != null ? setNumber.value : this.setNumber,
      targetReps: targetReps != null ? targetReps.value : this.targetReps,
      targetWeight: targetWeight != null
          ? targetWeight.value
          : this.targetWeight,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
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
    workoutSetExerciseId,
    exerciseId,
    setNumber,
    targetReps,
    targetWeight,
    effectiveFrom,
    createdBy,
    createdAt,
    updatedAt,
  ];
}
