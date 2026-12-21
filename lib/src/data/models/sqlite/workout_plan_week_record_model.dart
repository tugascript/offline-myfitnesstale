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
import 'model.dart';

const String _table = 'workout_plan_week_records';

enum WorkoutPlanWeekRecordColumns with Columns {
  id("id"),
  workoutPlanRecordId("workout_plan_record_id"),
  workoutPlanWeekId("workout_plan_week_id"),
  week("week"),
  status("status"),
  currentDay("current_day"),
  completedAt("completed_at"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const WorkoutPlanWeekRecordColumns(this.value);
}

final class WorkoutPlanWeekRecord extends Equatable implements Model {
  @override
  final int? id;
  final int workoutPlanRecordId;
  final int workoutPlanWeekId;
  final int week;
  final ProgressStatus status;
  final int currentDay;
  final int? completedAt;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const WorkoutPlanWeekRecord({
    this.id,
    required this.workoutPlanRecordId,
    required this.workoutPlanWeekId,
    required this.week,
    required this.status,
    required this.currentDay,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${WorkoutPlanWeekRecordColumns.id.value} INTEGER PRIMARY KEY,
    ${WorkoutPlanWeekRecordColumns.workoutPlanRecordId.value} INTEGER NOT NULL,
    ${WorkoutPlanWeekRecordColumns.workoutPlanWeekId.value} INTEGER NOT NULL,
    ${WorkoutPlanWeekRecordColumns.week.value} INTEGER NOT NULL,
    ${WorkoutPlanWeekRecordColumns.status.value} TEXT NOT NULL,
    ${WorkoutPlanWeekRecordColumns.currentDay.value} INTEGER NOT NULL,
    ${WorkoutPlanWeekRecordColumns.completedAt.value} INTEGER,
    ${WorkoutPlanWeekRecordColumns.createdAt.value} INTEGER NOT NULL,
    ${WorkoutPlanWeekRecordColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${WorkoutPlanWeekRecordColumns.workoutPlanWeekId.value}) REFERENCES workout_plan_weeks (id) 
      ON DELETE CASCADE,
    FOREIGN KEY (${WorkoutPlanWeekRecordColumns.workoutPlanRecordId.value}) REFERENCES workout_plan_records (id)
      ON DELETE CASCADE
  );

  CREATE INDEX IF NOT EXISTS idx_workout_plan_week_records_record_week ON $_table (${WorkoutPlanWeekRecordColumns.workoutPlanRecordId.value}, ${WorkoutPlanWeekRecordColumns.week.value});
  CREATE INDEX IF NOT EXISTS idx_workout_plan_week_records_week_id ON $_table (${WorkoutPlanWeekRecordColumns.workoutPlanWeekId.value});
''';

  @override
  Map<String, Object?> toMap() {
    return {
      WorkoutPlanWeekRecordColumns.id.value: id,
      WorkoutPlanWeekRecordColumns.workoutPlanRecordId.value:
          workoutPlanRecordId,
      WorkoutPlanWeekRecordColumns.workoutPlanWeekId.value: workoutPlanWeekId,
      WorkoutPlanWeekRecordColumns.week.value: week,
      WorkoutPlanWeekRecordColumns.status.value: status.value,
      WorkoutPlanWeekRecordColumns.currentDay.value: currentDay,
      WorkoutPlanWeekRecordColumns.completedAt.value: completedAt,
      WorkoutPlanWeekRecordColumns.createdAt.value: createdAt,
      WorkoutPlanWeekRecordColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory WorkoutPlanWeekRecord.fromMap(Map<String, Object?> map) {
    return WorkoutPlanWeekRecord(
      id: map[WorkoutPlanWeekRecordColumns.id.value] as int?,
      workoutPlanRecordId:
          map[WorkoutPlanWeekRecordColumns.workoutPlanRecordId.value]! as int,
      workoutPlanWeekId:
          map[WorkoutPlanWeekRecordColumns.workoutPlanWeekId.value]! as int,
      week: map[WorkoutPlanWeekRecordColumns.week.value]! as int,
      status: ProgressStatus.fromValue(
        map[WorkoutPlanWeekRecordColumns.status.value]! as String,
      ),
      currentDay: map[WorkoutPlanWeekRecordColumns.currentDay.value]! as int,
      completedAt: map[WorkoutPlanWeekRecordColumns.completedAt.value] as int?,
      createdAt: map[WorkoutPlanWeekRecordColumns.createdAt.value]! as int,
      updatedAt: map[WorkoutPlanWeekRecordColumns.updatedAt.value]! as int,
    );
  }

  factory WorkoutPlanWeekRecord.fromJson(Map<String, dynamic> json) =>
      WorkoutPlanWeekRecord.fromMap(json);

  factory WorkoutPlanWeekRecord.create({
    required int workoutPlanRecordId,
    required int workoutPlanWeekId,
    required int week,
    ProgressStatus? status,
    int? currentDay,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return WorkoutPlanWeekRecord(
      workoutPlanRecordId: workoutPlanRecordId,
      workoutPlanWeekId: workoutPlanWeekId,
      week: week,
      status: status ?? ProgressStatus.inProgress,
      currentDay: currentDay ?? 1,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  WorkoutPlanWeekRecord copyWith({
    Nullable<int>? id,
    int? workoutPlanRecordId,
    int? workoutPlanWeekId,
    int? week,
    ProgressStatus? status,
    int? currentDay,
    Nullable<int>? completedAt,
    int? createdAt,
    int? updatedAt,
  }) {
    return WorkoutPlanWeekRecord(
      id: id != null ? id.value : this.id,
      workoutPlanRecordId: workoutPlanRecordId ?? this.workoutPlanRecordId,
      workoutPlanWeekId: workoutPlanWeekId ?? this.workoutPlanWeekId,
      week: week ?? this.week,
      status: status ?? this.status,
      currentDay: currentDay ?? this.currentDay,
      completedAt: completedAt != null ? completedAt.value : this.completedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    workoutPlanRecordId,
    workoutPlanWeekId,
    week,
    status,
    currentDay,
    completedAt,
    createdAt,
    updatedAt,
  ];
}
