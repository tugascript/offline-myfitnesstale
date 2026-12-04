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
import 'model.dart';
import 'workout_record_model.dart';
import 'workout_set_model.dart';

const String _table = 'workout_set_records';

enum WorkoutSetRecordColumns with Columns {
  id("id"),
  workoutSetId("workout_set_id"),
  workoutRecordId("workout_record_id"),
  setNumber("set_number"),
  totalRestSecs("total_rest_secs"),
  startedAt("started_at"),
  completedAt("completed_at"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const WorkoutSetRecordColumns(this.value);
}

final class WorkoutSetRecord extends Equatable implements Model {
  @override
  final int? id;
  final int workoutSetId;
  final int workoutRecordId;
  final int setNumber;
  final int startedAt;
  final int? totalRestSecs;
  final int? completedAt;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const WorkoutSetRecord({
    this.id,
    required this.workoutSetId,
    required this.workoutRecordId,
    required this.setNumber,
    required this.startedAt,
    this.totalRestSecs,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${WorkoutSetRecordColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${WorkoutSetRecordColumns.workoutSetId.value} INTEGER NOT NULL,
    ${WorkoutSetRecordColumns.workoutRecordId.value} INTEGER NOT NULL,
    ${WorkoutSetRecordColumns.setNumber.value} INTEGER NOT NULL,
    ${WorkoutSetRecordColumns.totalRestSecs.value} INTEGER,
    ${WorkoutSetRecordColumns.startedAt.value} INTEGER NOT NULL,
    ${WorkoutSetRecordColumns.completedAt.value} INTEGER,
    ${WorkoutSetRecordColumns.createdAt.value} INTEGER NOT NULL,
    ${WorkoutSetRecordColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${WorkoutSetRecordColumns.workoutSetId.value}) REFERENCES ${WorkoutSet.table} (id)
      ON DELETE CASCADE,
    FOREIGN KEY (${WorkoutSetRecordColumns.workoutRecordId.value}) REFERENCES ${WorkoutRecord.table} (id)
      ON DELETE CASCADE
  );
  
  CREATE INDEX IF NOT EXISTS idx_workout_set_progress_set_id ON $_table (${WorkoutSetRecordColumns.workoutSetId.value});
  CREATE INDEX IF NOT EXISTS idx_workout_set_progress_progress_id ON $_table (${WorkoutSetRecordColumns.workoutRecordId.value});
  CREATE INDEX IF NOT EXISTS idx_workout_set_progress_set_id_number ON $_table (${WorkoutSetRecordColumns.workoutSetId.value}, ${WorkoutSetRecordColumns.setNumber.value});
  CREATE INDEX IF NOT EXISTS idx_workout_set_progress_set_id_record_id_set_number ON $_table (${WorkoutSetRecordColumns.workoutSetId.value}, ${WorkoutSetRecordColumns.workoutRecordId.value}, ${WorkoutSetRecordColumns.setNumber.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      WorkoutSetRecordColumns.id.value: id,
      WorkoutSetRecordColumns.workoutSetId.value: workoutSetId,
      WorkoutSetRecordColumns.workoutRecordId.value: workoutRecordId,
      WorkoutSetRecordColumns.setNumber.value: setNumber,
      WorkoutSetRecordColumns.totalRestSecs.value: totalRestSecs,
      WorkoutSetRecordColumns.startedAt.value: startedAt,
      WorkoutSetRecordColumns.completedAt.value: completedAt,
      WorkoutSetRecordColumns.createdAt.value: createdAt,
      WorkoutSetRecordColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory WorkoutSetRecord.fromMap(Map<String, Object?> map) {
    return WorkoutSetRecord(
      id: map[WorkoutSetRecordColumns.id.value] as int?,
      workoutSetId: map[WorkoutSetRecordColumns.workoutSetId.value] as int,
      workoutRecordId:
          map[WorkoutSetRecordColumns.workoutRecordId.value] as int,
      setNumber: map[WorkoutSetRecordColumns.setNumber.value] as int,
      totalRestSecs: map[WorkoutSetRecordColumns.totalRestSecs.value] as int?,
      startedAt: map[WorkoutSetRecordColumns.startedAt.value] as int,
      completedAt: map[WorkoutSetRecordColumns.completedAt.value] as int?,
      createdAt: map[WorkoutSetRecordColumns.createdAt.value] as int,
      updatedAt: map[WorkoutSetRecordColumns.updatedAt.value] as int,
    );
  }

  factory WorkoutSetRecord.fromJson(Map<String, dynamic> json) =>
      WorkoutSetRecord.fromMap(json);

  factory WorkoutSetRecord.create({
    required int workoutSetId,
    required int workoutRecordId,
    required int setNumber,
    required int startedAt,
    int? totalRestSecs,
    int? completedAt,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return WorkoutSetRecord(
      workoutSetId: workoutSetId,
      workoutRecordId: workoutRecordId,
      setNumber: setNumber,
      startedAt: startedAt,
      totalRestSecs: totalRestSecs,
      completedAt: completedAt,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  WorkoutSetRecord copyWith({
    Nullable<int>? id,
    int? workoutSetId,
    int? workoutRecordId,
    int? setNumber,
    Nullable<int>? totalRestSecs,
    int? startedAt,
    Nullable<int>? completedAt,
    int? createdAt,
    int? updatedAt,
  }) {
    return WorkoutSetRecord(
      id: id != null ? id.value : this.id,
      workoutSetId: workoutSetId ?? this.workoutSetId,
      workoutRecordId: workoutRecordId ?? this.workoutRecordId,
      setNumber: setNumber ?? this.setNumber,
      totalRestSecs: totalRestSecs != null
          ? totalRestSecs.value
          : this.totalRestSecs,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt != null ? completedAt.value : this.completedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() {
    return 'WorkoutSetRecord{id: $id, workoutSetId: $workoutSetId, workoutRecordId: $workoutRecordId, setNumber: $setNumber, totalRestSecs: $totalRestSecs, startedAt: $startedAt, completedAt: $completedAt, createdAt: $createdAt, updatedAt: $updatedAt}';
  }

  @override
  List<Object?> get props => [
    id,
    workoutSetId,
    workoutRecordId,
    setNumber,
    startedAt,
    totalRestSecs,
    completedAt,
    createdAt,
    updatedAt,
  ];
}
