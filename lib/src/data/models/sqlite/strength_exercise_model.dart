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
import 'package:flutter/foundation.dart';

import '../../../utils/nullable.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../../utils/json_data.dart';
import 'exercise_details_model.dart';
import 'exercise_model.dart';
import 'model.dart';

const String _table = 'strength_exercises';

enum StrengthExerciseColumns with Columns {
  id("id"),
  exerciseId("exercise_id"),
  muscleGroup("muscle_group"),
  muscles("muscles"),
  weightProgress("weight_progress"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const StrengthExerciseColumns(this.value);
}

@immutable
final class StrengthExercise extends Equatable
    implements ExerciseDetailsModel<StrengthExerciseDetails> {
  @override
  final int? id;
  @override
  final int exerciseId;
  final MuscleGroup muscleGroup;
  final TargetMuscles muscles;
  final ExerciseWeightProgress weightProgress;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const StrengthExercise({
    this.id,
    required this.exerciseId,
    required this.muscleGroup,
    required this.muscles,
    required this.weightProgress,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      """
  CREATE TABLE IF NOT EXISTS $_table (
    ${StrengthExerciseColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${StrengthExerciseColumns.exerciseId.value} INTEGER NOT NULL,
    ${StrengthExerciseColumns.muscleGroup.value} TEXT NOT NULL,
    ${StrengthExerciseColumns.muscles.value} TEXT NOT NULL,
    ${StrengthExerciseColumns.weightProgress.value} TEXT NOT NULL DEFAULT '${ExerciseWeightProgress.positive.value}',
    ${StrengthExerciseColumns.createdAt.value} INTEGER NOT NULL,
    ${StrengthExerciseColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${StrengthExerciseColumns.exerciseId.value}) REFERENCES ${Exercise.table} (${ExerciseColumns.id.value})
      ON DELETE CASCADE
  );

  CREATE UNIQUE INDEX IF NOT EXISTS uidx_strength_exercises_exercise_id ON $_table (${StrengthExerciseColumns.exerciseId.value});
  CREATE INDEX IF NOT EXISTS idx_strength_exercises_muscle_group ON $_table (${StrengthExerciseColumns.muscleGroup.value});
  """;

  @override
  StrengthExerciseDetails toDetails() => StrengthExerciseDetails(
    muscleGroup: muscleGroup,
    muscles: muscles,
    weightProgress: weightProgress,
  );

  @override
  Map<String, Object?> toMap() => {
    StrengthExerciseColumns.id.value: id,
    StrengthExerciseColumns.exerciseId.value: exerciseId,
    StrengthExerciseColumns.muscleGroup.value: muscleGroup.value,
    StrengthExerciseColumns.muscles.value: muscles.toJson(),
    StrengthExerciseColumns.weightProgress.value: weightProgress.value,
    StrengthExerciseColumns.createdAt.value: createdAt,
    StrengthExerciseColumns.updatedAt.value: updatedAt,
  };

  @override
  Map<String, dynamic> toJson() => {
    StrengthExerciseColumns.id.value: id,
    StrengthExerciseColumns.exerciseId.value: exerciseId,
    StrengthExerciseColumns.muscleGroup.value: muscleGroup.value,
    StrengthExerciseColumns.muscles.value: muscles.toMap(),
    StrengthExerciseColumns.weightProgress.value: weightProgress.value,
    StrengthExerciseColumns.createdAt.value: createdAt,
    StrengthExerciseColumns.updatedAt.value: updatedAt,
  };

  factory StrengthExercise.fromMap(Map<String, Object?> map) {
    return StrengthExercise(
      id: map[StrengthExerciseColumns.id.value] as int?,
      exerciseId: map[StrengthExerciseColumns.exerciseId.value]! as int,
      muscleGroup: MuscleGroup.fromValue(
        map[StrengthExerciseColumns.muscleGroup.value]! as String,
      ),
      muscles: TargetMuscles.fromJson(
        map[StrengthExerciseColumns.muscles.value]! as String,
      ),
      weightProgress: ExerciseWeightProgress.fromValue(
        map[StrengthExerciseColumns.weightProgress.value] as String? ??
            ExerciseWeightProgress.positive.value,
      ),
      createdAt: map[StrengthExerciseColumns.createdAt.value]! as int,
      updatedAt: map[StrengthExerciseColumns.updatedAt.value]! as int,
    );
  }

  factory StrengthExercise.fromJson(Map<String, dynamic> json) {
    final rawMuscles = json[StrengthExerciseColumns.muscles.value];
    return StrengthExercise(
      id: json[StrengthExerciseColumns.id.value] as int?,
      exerciseId: json[StrengthExerciseColumns.exerciseId.value]! as int,
      muscleGroup: MuscleGroup.fromValue(
        json[StrengthExerciseColumns.muscleGroup.value]! as String,
      ),
      muscles: rawMuscles == null
          ? const TargetMuscles(primary: {}, secondary: {})
          : rawMuscles is Map<String, dynamic>
          ? TargetMuscles.fromMap(rawMuscles)
          : TargetMuscles.fromJson(rawMuscles as String),
      weightProgress: ExerciseWeightProgress.fromValue(
        json[StrengthExerciseColumns.weightProgress.value] as String? ??
            ExerciseWeightProgress.positive.value,
      ),
      createdAt: json[StrengthExerciseColumns.createdAt.value]! as int,
      updatedAt: json[StrengthExerciseColumns.updatedAt.value]! as int,
    );
  }

  factory StrengthExercise.create({
    required int exerciseId,
    required MuscleGroup muscleGroup,
    required TargetMuscles muscles,
    ExerciseWeightProgress weightProgress = ExerciseWeightProgress.positive,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return StrengthExercise(
      exerciseId: exerciseId,
      muscleGroup: muscleGroup,
      muscles: muscles,
      weightProgress: weightProgress,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory StrengthExercise.fromDetails({
    required int exerciseId,
    required StrengthExerciseDetails details,
  }) => StrengthExercise.create(
    exerciseId: exerciseId,
    muscleGroup: details.muscleGroup,
    muscles: details.muscles,
    weightProgress: details.weightProgress,
  );

  @override
  StrengthExercise copyWith({
    Nullable<int>? id,
    int? exerciseId,
    MuscleGroup? muscleGroup,
    TargetMuscles? muscles,
    ExerciseWeightProgress? weightProgress,
    int? createdAt,
    int? updatedAt,
  }) {
    return StrengthExercise(
      id: id != null ? id.value : this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      muscleGroup: muscleGroup ?? this.muscleGroup,
      muscles: muscles ?? this.muscles,
      weightProgress: weightProgress ?? this.weightProgress,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() =>
      'StrengthExercise{id: $id, exerciseId: $exerciseId, muscleGroup: ${muscleGroup.value}, muscles: $muscles, weightProgress: ${weightProgress.value}, createdAt: $createdAt, updatedAt: $updatedAt}';

  @override
  List<Object?> get props => [
    id,
    exerciseId,
    muscleGroup,
    muscles,
    weightProgress,
    createdAt,
    updatedAt,
  ];
}
