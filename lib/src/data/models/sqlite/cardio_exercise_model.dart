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
import 'exercise_details_model.dart';
import 'exercise_model.dart';
import 'model.dart';

const String _table = 'cardio_exercises';

enum CardioExerciseColumns with Columns {
  id("id"),
  exerciseId("exercise_id"),
  defaultMode("default_mode"),
  unitType("unit_type"),
  unit("unit"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const CardioExerciseColumns(this.value);
}

@immutable
final class CardioExercise extends Equatable
    implements ExerciseDetailsModel<CardioExerciseDetails> {
  @override
  final int? id;
  @override
  final int exerciseId;
  final CardioBaseMode defaultMode;
  final CardioUnitType unitType;
  final String unit;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const CardioExercise({
    this.id,
    required this.exerciseId,
    required this.defaultMode,
    required this.unitType,
    required this.unit,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      """
  CREATE TABLE IF NOT EXISTS $_table (
    ${CardioExerciseColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${CardioExerciseColumns.exerciseId.value} INTEGER NOT NULL,
    ${CardioExerciseColumns.defaultMode.value} TEXT NOT NULL,
    ${CardioExerciseColumns.unitType.value} TEXT NOT NULL,
    ${CardioExerciseColumns.unit.value} TEXT NOT NULL,
    ${CardioExerciseColumns.createdAt.value} INTEGER NOT NULL,
    ${CardioExerciseColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${CardioExerciseColumns.exerciseId.value}) REFERENCES ${Exercise.table} (${ExerciseColumns.id.value})
      ON DELETE CASCADE
  );

  CREATE UNIQUE INDEX IF NOT EXISTS uidx_cardio_exercises_exercise_id ON $_table (${CardioExerciseColumns.exerciseId.value});
  CREATE INDEX IF NOT EXISTS idx_cardio_exercises_default_mode ON $_table (${CardioExerciseColumns.defaultMode.value});
  CREATE INDEX IF NOT EXISTS idx_cardio_exercises_unit_type ON $_table (${CardioExerciseColumns.unitType.value});
  """;

  @override
  CardioExerciseDetails toDetails() => CardioExerciseDetails(
    defaultMode: defaultMode,
    unitType: unitType,
    unit: unit,
  );

  @override
  Map<String, Object?> toMap() => {
    CardioExerciseColumns.id.value: id,
    CardioExerciseColumns.exerciseId.value: exerciseId,
    CardioExerciseColumns.defaultMode.value: defaultMode.value,
    CardioExerciseColumns.unitType.value: unitType.value,
    CardioExerciseColumns.unit.value: unit,
    CardioExerciseColumns.createdAt.value: createdAt,
    CardioExerciseColumns.updatedAt.value: updatedAt,
  };

  @override
  Map<String, dynamic> toJson() => toMap();

  factory CardioExercise.fromMap(Map<String, Object?> map) {
    return CardioExercise(
      id: map[CardioExerciseColumns.id.value] as int?,
      exerciseId: map[CardioExerciseColumns.exerciseId.value]! as int,
      defaultMode: CardioBaseMode.fromValue(
        map[CardioExerciseColumns.defaultMode.value]! as String,
      ),
      unitType: CardioUnitType.fromValue(
        map[CardioExerciseColumns.unitType.value]! as String,
      ),
      unit: map[CardioExerciseColumns.unit.value]! as String,
      createdAt: map[CardioExerciseColumns.createdAt.value]! as int,
      updatedAt: map[CardioExerciseColumns.updatedAt.value]! as int,
    );
  }

  factory CardioExercise.fromJson(Map<String, dynamic> json) =>
      CardioExercise.fromMap(json);

  factory CardioExercise.create({
    required int exerciseId,
    required CardioBaseMode defaultMode,
    required CardioUnitType unitType,
    required String unit,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return CardioExercise(
      exerciseId: exerciseId,
      defaultMode: defaultMode,
      unitType: unitType,
      unit: unit,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory CardioExercise.fromDetails({
    required int exerciseId,
    required CardioExerciseDetails details,
  }) => CardioExercise.create(
    exerciseId: exerciseId,
    defaultMode: details.defaultMode,
    unitType: details.unitType,
    unit: details.unit,
  );

  @override
  CardioExercise copyWith({
    Nullable<int>? id,
    int? exerciseId,
    CardioBaseMode? defaultMode,
    CardioUnitType? unitType,
    String? unit,
    int? createdAt,
    int? updatedAt,
  }) {
    return CardioExercise(
      id: id != null ? id.value : this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      defaultMode: defaultMode ?? this.defaultMode,
      unitType: unitType ?? this.unitType,
      unit: unit ?? this.unit,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() =>
      'CardioExercise{id: $id, exerciseId: $exerciseId, defaultMode: ${defaultMode.value}, unitType: ${unitType.value}, unit: $unit, createdAt: $createdAt, updatedAt: $updatedAt}';

  @override
  List<Object?> get props => [
    id,
    exerciseId,
    defaultMode,
    unitType,
    unit,
    createdAt,
    updatedAt,
  ];
}
