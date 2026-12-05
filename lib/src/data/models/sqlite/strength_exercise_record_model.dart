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
import '../../utils/exercise_record_details.dart';
import '../../utils/max_strength_calculator.dart';
import 'exercise_record_details_model.dart';
import 'exercise_record_model.dart';
import 'model.dart';

const String _table = 'strength_exercise_records';

enum StrengthExerciseRecordColumns with Columns {
  id("id"),
  exerciseRecordId("exercise_record_id"),
  weight("weight"),
  reps("reps"),
  maxStrength("max_strength"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const StrengthExerciseRecordColumns(this.value);
}

@immutable
final class StrengthExerciseRecord extends Equatable
    implements ExerciseRecordDetailsModel<StrengthExerciseRecordDetails> {
  @override
  final int? id;
  @override
  final int exerciseRecordId;
  final int weight;
  final int reps;
  final int maxStrength;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const StrengthExerciseRecord({
    this.id,
    required this.exerciseRecordId,
    required this.weight,
    required this.reps,
    required this.maxStrength,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      """
  CREATE TABLE IF NOT EXISTS $_table (
    ${StrengthExerciseRecordColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${StrengthExerciseRecordColumns.exerciseRecordId.value} INTEGER NOT NULL,
    ${StrengthExerciseRecordColumns.weight.value} INTEGER NOT NULL,
    ${StrengthExerciseRecordColumns.reps.value} INTEGER NOT NULL,
    ${StrengthExerciseRecordColumns.maxStrength.value} INTEGER NOT NULL,
    ${StrengthExerciseRecordColumns.createdAt.value} INTEGER NOT NULL,
    ${StrengthExerciseRecordColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${StrengthExerciseRecordColumns.exerciseRecordId.value}) REFERENCES ${ExerciseRecord.table} (${ExerciseRecordColumns.id.value})
      ON DELETE CASCADE
  );

  CREATE UNIQUE INDEX IF NOT EXISTS uidx_strength_exercise_records_exercise_record_id ON $_table (${StrengthExerciseRecordColumns.exerciseRecordId.value});
  """;

  @override
  StrengthExerciseRecordDetails toDetails() => StrengthExerciseRecordDetails(
    weight: weight,
    reps: reps,
    maxStrength: maxStrength,
  );

  @override
  Map<String, Object?> toMap() => {
    StrengthExerciseRecordColumns.id.value: id,
    StrengthExerciseRecordColumns.exerciseRecordId.value: exerciseRecordId,
    StrengthExerciseRecordColumns.weight.value: weight,
    StrengthExerciseRecordColumns.reps.value: reps,
    StrengthExerciseRecordColumns.maxStrength.value: maxStrength,
    StrengthExerciseRecordColumns.createdAt.value: createdAt,
    StrengthExerciseRecordColumns.updatedAt.value: updatedAt,
  };

  factory StrengthExerciseRecord.fromMap(Map<String, Object?> map) {
    return StrengthExerciseRecord(
      id: map[StrengthExerciseRecordColumns.id.value] as int?,
      exerciseRecordId:
          map[StrengthExerciseRecordColumns.exerciseRecordId.value]! as int,
      weight: map[StrengthExerciseRecordColumns.weight.value]! as int,
      reps: map[StrengthExerciseRecordColumns.reps.value]! as int,
      maxStrength: map[StrengthExerciseRecordColumns.maxStrength.value]! as int,
      createdAt: map[StrengthExerciseRecordColumns.createdAt.value]! as int,
      updatedAt: map[StrengthExerciseRecordColumns.updatedAt.value]! as int,
    );
  }

  factory StrengthExerciseRecord.create({
    required int exerciseRecordId,
    required int weight,
    required int reps,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return StrengthExerciseRecord(
      exerciseRecordId: exerciseRecordId,
      weight: weight,
      reps: reps,
      maxStrength: MaxStrengthCalculator.calculateMaxStrength(reps, weight),
      createdAt: now,
      updatedAt: now,
    );
  }

  factory StrengthExerciseRecord.fromDetails({
    required int exerciseRecordId,
    required StrengthExerciseRecordDetails details,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return StrengthExerciseRecord(
      exerciseRecordId: exerciseRecordId,
      weight: details.weight,
      reps: details.reps,
      maxStrength: details.maxStrength,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  StrengthExerciseRecord copyWith({
    Nullable<int>? id,
    int? exerciseRecordId,
    int? weight,
    int? reps,
    int? createdAt,
    int? updatedAt,
  }) {
    final int nextWeight = weight ?? this.weight;
    final int nextReps = reps ?? this.reps;
    return StrengthExerciseRecord(
      id: id != null ? id.value : this.id,
      exerciseRecordId: exerciseRecordId ?? this.exerciseRecordId,
      weight: nextWeight,
      reps: nextReps,
      maxStrength: MaxStrengthCalculator.calculateMaxStrength(
        nextReps,
        nextWeight,
      ),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() =>
      'StrengthExerciseRecord{id: $id, exerciseRecordId: $exerciseRecordId, weight: $weight, reps: $reps, maxStrength: $maxStrength, createdAt: $createdAt, updatedAt: $updatedAt}';

  @override
  List<Object?> get props => [
    id,
    exerciseRecordId,
    weight,
    reps,
    maxStrength,
    createdAt,
    updatedAt,
  ];
}
