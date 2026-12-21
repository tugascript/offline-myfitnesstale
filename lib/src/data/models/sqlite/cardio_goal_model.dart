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

const String _table = 'cardio_goals';

enum CardioGoalColumns with Columns {
  id("id"),
  name("name"),
  mode("mode"),
  targetQuantity("target_quantity"),
  targetDurationSecs("target_duration_secs"),
  exerciseId("exercise_id"),
  status("status"),
  startDate("start_date"),
  completedAt("completed_at"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const CardioGoalColumns(this.value);
}

@immutable
final class CardioGoal extends Equatable implements Model {
  @override
  final int? id;
  final String? name;
  final CardioBaseMode mode;
  final int targetQuantity;
  final int targetDurationSecs;
  final int exerciseId;
  final ProgressStatus status;
  final int startDate;
  final int? completedAt;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const CardioGoal({
    this.id,
    this.name,
    required this.mode,
    required this.targetQuantity,
    required this.targetDurationSecs,
    required this.exerciseId,
    required this.status,
    required this.startDate,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${CardioGoalColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${CardioGoalColumns.name.value} TEXT,
    ${CardioGoalColumns.mode.value} TEXT NOT NULL,
    ${CardioGoalColumns.targetQuantity.value} INTEGER NOT NULL,
    ${CardioGoalColumns.targetDurationSecs.value} INTEGER NOT NULL,
    ${CardioGoalColumns.exerciseId.value} INTEGER NOT NULL,
    ${CardioGoalColumns.status.value} TEXT NOT NULL,
    ${CardioGoalColumns.startDate.value} INTEGER NOT NULL,
    ${CardioGoalColumns.completedAt.value} INTEGER,
    ${CardioGoalColumns.createdAt.value} INTEGER NOT NULL,
    ${CardioGoalColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${CardioGoalColumns.exerciseId.value}) REFERENCES ${Exercise.table} (${ExerciseColumns.id.value})
      ON DELETE CASCADE
  );

  CREATE INDEX IF NOT EXISTS idx_cardio_goals_exercise_status_start ON $_table (${CardioGoalColumns.exerciseId.value}, ${CardioGoalColumns.status.value}, ${CardioGoalColumns.startDate.value} DESC, ${CardioGoalColumns.createdAt.value} DESC, ${CardioGoalColumns.id.value} DESC);
  CREATE INDEX IF NOT EXISTS idx_cardio_goal_mode ON $_table (${CardioGoalColumns.mode.value});
  CREATE INDEX IF NOT EXISTS idx_cardio_goal_status ON $_table (${CardioGoalColumns.status.value});
  CREATE INDEX IF NOT EXISTS idx_cardio_goal_start_date ON $_table (${CardioGoalColumns.startDate.value});
  CREATE INDEX IF NOT EXISTS idx_cardio_goal_completed_at ON $_table (${CardioGoalColumns.completedAt.value});
''';

  @override
  Map<String, Object?> toMap() {
    return {
      CardioGoalColumns.id.value: id,
      CardioGoalColumns.name.value: name,
      CardioGoalColumns.mode.value: mode.value,
      CardioGoalColumns.targetQuantity.value: targetQuantity,
      CardioGoalColumns.targetDurationSecs.value: targetDurationSecs,
      CardioGoalColumns.exerciseId.value: exerciseId,
      CardioGoalColumns.status.value: status.value,
      CardioGoalColumns.startDate.value: startDate,
      CardioGoalColumns.completedAt.value: completedAt,
      CardioGoalColumns.createdAt.value: createdAt,
      CardioGoalColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory CardioGoal.fromMap(Map<String, Object?> map) {
    return CardioGoal(
      id: map[CardioGoalColumns.id.value] as int?,
      name: map[CardioGoalColumns.name.value] as String?,
      mode: CardioBaseMode.fromValue(
        map[CardioGoalColumns.mode.value] as String,
      ),
      targetQuantity: map[CardioGoalColumns.targetQuantity.value] as int,
      targetDurationSecs:
          map[CardioGoalColumns.targetDurationSecs.value] as int,
      exerciseId: map[CardioGoalColumns.exerciseId.value] as int,
      status: ProgressStatus.fromValue(
        map[CardioGoalColumns.status.value] as String,
      ),
      startDate: map[CardioGoalColumns.startDate.value] as int,
      completedAt: map[CardioGoalColumns.completedAt.value] as int?,
      createdAt: map[CardioGoalColumns.createdAt.value] as int,
      updatedAt: map[CardioGoalColumns.updatedAt.value] as int,
    );
  }

  factory CardioGoal.fromJson(Map<String, dynamic> json) =>
      CardioGoal.fromMap(json);

  factory CardioGoal.create({
    String? name,
    required CardioBaseMode mode,
    required int targetQuantity,
    required int targetDurationSecs,
    required int exerciseId,
    required int startDate,
    ProgressStatus status = ProgressStatus.inProgress,
    int? completedAt,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return CardioGoal(
      id: null,
      name: name,
      mode: mode,
      targetQuantity: targetQuantity,
      targetDurationSecs: targetDurationSecs,
      exerciseId: exerciseId,
      status: status,
      startDate: startDate,
      completedAt: completedAt,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  CardioGoal copyWith({
    Nullable<int>? id,
    Nullable<String>? name,
    CardioBaseMode? mode,
    int? targetQuantity,
    int? targetDurationSecs,
    int? exerciseId,
    ProgressStatus? status,
    int? startDate,
    Nullable<int>? completedAt,
    int? createdAt,
    int? updatedAt,
  }) {
    return CardioGoal(
      id: id != null ? id.value : this.id,
      name: name != null ? name.value : this.name,
      mode: mode ?? this.mode,
      targetQuantity: targetQuantity ?? this.targetQuantity,
      targetDurationSecs: targetDurationSecs ?? this.targetDurationSecs,
      exerciseId: exerciseId ?? this.exerciseId,
      status: status ?? this.status,
      startDate: startDate ?? this.startDate,
      completedAt: completedAt != null ? completedAt.value : this.completedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    mode,
    targetQuantity,
    targetDurationSecs,
    exerciseId,
    status,
    startDate,
    completedAt,
    createdAt,
    updatedAt,
  ];
}
