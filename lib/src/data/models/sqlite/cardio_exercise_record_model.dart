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
import 'exercise_model.dart';
import 'model.dart';

const String _table = 'cardio_exercise_records';

enum CardioExerciseRecordColumns with Columns {
  id("id"),
  exerciseId("exercise_id"),
  mode("mode"),
  quantity("quantity"),
  durationSecs("duration_secs"),
  rpe("rpe"),
  recordDate("record_date"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const CardioExerciseRecordColumns(this.value);
}

@immutable
final class CardioExerciseRecord extends Equatable implements Model {
  @override
  final int? id;
  final int exerciseId;
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;
  final int? rpe;
  final int recordDate;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const CardioExerciseRecord({
    this.id,
    required this.exerciseId,
    required this.mode,
    required this.quantity,
    required this.durationSecs,
    this.rpe,
    required this.recordDate,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      """
  CREATE TABLE IF NOT EXISTS $_table (
    ${CardioExerciseRecordColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${CardioExerciseRecordColumns.exerciseId.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.mode.value} TEXT NOT NULL,
    ${CardioExerciseRecordColumns.quantity.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.durationSecs.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.rpe.value} INTEGER,
    ${CardioExerciseRecordColumns.recordDate.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.createdAt.value} INTEGER NOT NULL,
    ${CardioExerciseRecordColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${CardioExerciseRecordColumns.exerciseId.value}) REFERENCES ${Exercise.table} (${ExerciseColumns.id.value})
      ON DELETE CASCADE
  );

  CREATE INDEX IF NOT EXISTS idx_cardio_exercise_records_exercise_date_id ON $_table (${CardioExerciseRecordColumns.exerciseId.value}, ${CardioExerciseRecordColumns.recordDate.value} DESC, ${CardioExerciseRecordColumns.id.value} DESC);
  CREATE INDEX IF NOT EXISTS idx_cardio_exercise_records_date_id ON $_table (${CardioExerciseRecordColumns.recordDate.value} DESC, ${CardioExerciseRecordColumns.id.value} DESC);
  """;

  @override
  Map<String, Object?> toMap() {
    return {
      CardioExerciseRecordColumns.id.value: id,
      CardioExerciseRecordColumns.exerciseId.value: exerciseId,
      CardioExerciseRecordColumns.mode.value: mode.value,
      CardioExerciseRecordColumns.quantity.value: quantity,
      CardioExerciseRecordColumns.durationSecs.value: durationSecs,
      CardioExerciseRecordColumns.rpe.value: rpe,
      CardioExerciseRecordColumns.recordDate.value: recordDate,
      CardioExerciseRecordColumns.createdAt.value: createdAt,
      CardioExerciseRecordColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory CardioExerciseRecord.fromMap(Map<String, Object?> map) {
    return CardioExerciseRecord(
      id: map[CardioExerciseRecordColumns.id.value] as int?,
      exerciseId: map[CardioExerciseRecordColumns.exerciseId.value] as int,
      mode: CardioBaseMode.fromValue(
        map[CardioExerciseRecordColumns.mode.value] as String,
      ),
      quantity: map[CardioExerciseRecordColumns.quantity.value] as int,
      durationSecs: map[CardioExerciseRecordColumns.durationSecs.value] as int,
      rpe: map[CardioExerciseRecordColumns.rpe.value] as int?,
      recordDate: map[CardioExerciseRecordColumns.recordDate.value] as int,
      createdAt: map[CardioExerciseRecordColumns.createdAt.value] as int,
      updatedAt: map[CardioExerciseRecordColumns.updatedAt.value] as int,
    );
  }

  factory CardioExerciseRecord.fromJson(Map<String, dynamic> json) =>
      CardioExerciseRecord.fromMap(json);

  factory CardioExerciseRecord.create({
    required int exerciseId,
    required CardioBaseMode mode,
    required int quantity,
    required int durationSecs,
    int? rpe,
    required int recordDate,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return CardioExerciseRecord(
      exerciseId: exerciseId,
      mode: mode,
      quantity: quantity,
      durationSecs: durationSecs,
      rpe: rpe,
      recordDate: recordDate,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  CardioExerciseRecord copyWith({
    Nullable<int>? id,
    int? exerciseId,
    CardioBaseMode? mode,
    int? quantity,
    int? durationSecs,
    Nullable<int>? rpe,
    int? recordDate,
    int? createdAt,
    int? updatedAt,
  }) {
    return CardioExerciseRecord(
      id: id != null ? id.value : this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      mode: mode ?? this.mode,
      quantity: quantity ?? this.quantity,
      durationSecs: durationSecs ?? this.durationSecs,
      rpe: rpe != null ? rpe.value : this.rpe,
      recordDate: recordDate ?? this.recordDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() {
    return 'CardioExerciseRecord{id: $id, exerciseId: $exerciseId, mode: ${mode.value}, quantity: $quantity, durationSecs: $durationSecs, rpe: $rpe, recordDate: $recordDate, createdAt: $createdAt, updatedAt: $updatedAt}';
  }

  @override
  List<Object?> get props => [
    id,
    exerciseId,
    mode,
    quantity,
    durationSecs,
    rpe,
    recordDate,
    createdAt,
    updatedAt,
  ];
}
