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
import '../../utils/exercise_record_details.dart';
import 'exercise_record_details_model.dart';
import 'exercise_record_model.dart';
import 'model.dart';

const String _table = 'cardio_exercise_records';

enum CardioExerciseRecordColumns with Columns {
  id("id"),
  exerciseRecordId("exercise_record_id"),
  mode("mode"),
  quantity("quantity"),
  durationSecs("duration_secs"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const CardioExerciseRecordColumns(this.value);
}

@immutable
final class CardioExerciseRecord extends Equatable
    implements ExerciseRecordDetailsModel<CardioExerciseRecordDetails> {
  @override
  final int? id;
  @override
  final int exerciseRecordId;
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const CardioExerciseRecord({
    this.id,
    required this.exerciseRecordId,
    required this.mode,
    required this.quantity,
    required this.durationSecs,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      """
  CREATE TABLE IF NOT EXISTS $_table (
    ${CardioExerciseRecordColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${CardioExerciseRecordColumns.exerciseRecordId.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.mode.value} TEXT NOT NULL,
    ${CardioExerciseRecordColumns.quantity.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.durationSecs.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.createdAt.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${CardioExerciseRecordColumns.exerciseRecordId.value}) REFERENCES ${ExerciseRecord.table} (${ExerciseRecordColumns.id.value})
      ON DELETE CASCADE
  );

  CREATE UNIQUE INDEX IF NOT EXISTS uidx_cardio_exercise_records_exercise_record_id ON $_table (${CardioExerciseRecordColumns.exerciseRecordId.value});
  CREATE INDEX IF NOT EXISTS idx_cardio_exercise_records_mode ON $_table (${CardioExerciseRecordColumns.mode.value});
  """;

  @override
  CardioExerciseRecordDetails toDetails() => CardioExerciseRecordDetails(
    mode: mode,
    quantity: quantity,
    durationSecs: durationSecs,
  );

  @override
  Map<String, Object?> toMap() => {
    CardioExerciseRecordColumns.id.value: id,
    CardioExerciseRecordColumns.exerciseRecordId.value: exerciseRecordId,
    CardioExerciseRecordColumns.mode.value: mode.value,
    CardioExerciseRecordColumns.quantity.value: quantity,
    CardioExerciseRecordColumns.durationSecs.value: durationSecs,
    CardioExerciseRecordColumns.createdAt.value: createdAt,
    CardioExerciseRecordColumns.updatedAt.value: updatedAt,
  };

  factory CardioExerciseRecord.fromMap(Map<String, Object?> map) {
    return CardioExerciseRecord(
      id: map[CardioExerciseRecordColumns.id.value] as int?,
      exerciseRecordId:
          map[CardioExerciseRecordColumns.exerciseRecordId.value]! as int,
      mode: CardioBaseMode.fromValue(
        map[CardioExerciseRecordColumns.mode.value]! as String,
      ),
      quantity: map[CardioExerciseRecordColumns.quantity.value]! as int,
      durationSecs: map[CardioExerciseRecordColumns.durationSecs.value]! as int,
      createdAt: map[CardioExerciseRecordColumns.createdAt.value]! as int,
      updatedAt: map[CardioExerciseRecordColumns.updatedAt.value]! as int,
    );
  }

  factory CardioExerciseRecord.create({
    required int exerciseRecordId,
    required CardioBaseMode mode,
    required int quantity,
    required int durationSecs,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return CardioExerciseRecord(
      exerciseRecordId: exerciseRecordId,
      mode: mode,
      quantity: quantity,
      durationSecs: durationSecs,
      createdAt: now,
      updatedAt: now,
    );
  }

  factory CardioExerciseRecord.fromDetails({
    required int exerciseRecordId,
    required CardioExerciseRecordDetails details,
  }) => CardioExerciseRecord.create(
    exerciseRecordId: exerciseRecordId,
    mode: details.mode,
    quantity: details.quantity,
    durationSecs: details.durationSecs,
  );

  @override
  CardioExerciseRecord copyWith({
    Nullable<int>? id,
    int? exerciseRecordId,
    CardioBaseMode? mode,
    int? quantity,
    int? durationSecs,
    int? createdAt,
    int? updatedAt,
  }) {
    return CardioExerciseRecord(
      id: id != null ? id.value : this.id,
      exerciseRecordId: exerciseRecordId ?? this.exerciseRecordId,
      mode: mode ?? this.mode,
      quantity: quantity ?? this.quantity,
      durationSecs: durationSecs ?? this.durationSecs,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() =>
      'CardioExerciseRecord{id: $id, exerciseRecordId: $exerciseRecordId, mode: ${mode.value}, quantity: $quantity, durationSecs: $durationSecs, createdAt: $createdAt, updatedAt: $updatedAt}';

  @override
  List<Object?> get props => [
    id,
    exerciseRecordId,
    mode,
    quantity,
    durationSecs,
    createdAt,
    updatedAt,
  ];
}
