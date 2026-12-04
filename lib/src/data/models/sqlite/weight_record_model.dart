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
import 'weight_goal_model.dart';

const String _table = 'weight_records';

enum WeightRecordColumns with Columns {
  id("id"),
  weight("weight"),
  fatPercentage("fat_percentage"),
  pictureUri("picture_uri"),
  recordDate("record_date"),
  weightGoalId("weight_goal_id"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const WeightRecordColumns(this.value);
}

final class WeightRecord extends Equatable implements Model {
  @override
  final int? id;
  final int weight;
  final int? fatPercentage;
  final int recordDate;
  final String? pictureUri;
  final int? weightGoalId;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const WeightRecord({
    this.id,
    required this.weight,
    this.fatPercentage,
    this.pictureUri,
    required this.recordDate,
    this.weightGoalId,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${WeightRecordColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${WeightRecordColumns.weight.value} INTEGER NOT NULL,
    ${WeightRecordColumns.fatPercentage.value} INTEGER,
    ${WeightRecordColumns.pictureUri.value} TEXT,
    ${WeightRecordColumns.recordDate.value} INTEGER NOT NULL,
    ${WeightRecordColumns.weightGoalId.value} INTEGER,
    ${WeightRecordColumns.createdAt.value} INTEGER NOT NULL,
    ${WeightRecordColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${WeightRecordColumns.weightGoalId.value}) REFERENCES ${WeightGoal.table} (${WeightGoalColumns.id.value})
      ON DELETE SET NULL
  );

  CREATE INDEX IF NOT EXISTS idx_weight_record_date ON $_table (${WeightRecordColumns.recordDate.value});
  CREATE INDEX IF NOT EXISTS idx_weight_record_weight_goal_id ON $_table (${WeightRecordColumns.weightGoalId.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      WeightRecordColumns.id.value: id,
      WeightRecordColumns.weight.value: weight,
      WeightRecordColumns.fatPercentage.value: fatPercentage,
      WeightRecordColumns.pictureUri.value: pictureUri,
      WeightRecordColumns.recordDate.value: recordDate,
      WeightRecordColumns.weightGoalId.value: weightGoalId,
      WeightRecordColumns.createdAt.value: createdAt,
      WeightRecordColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory WeightRecord.fromMap(Map<String, Object?> map) {
    return WeightRecord(
      id: map[WeightRecordColumns.id.value] as int?,
      weight: map[WeightRecordColumns.weight.value] as int,
      fatPercentage: map[WeightRecordColumns.fatPercentage.value] as int?,
      pictureUri: map[WeightRecordColumns.pictureUri.value] as String?,
      recordDate: map[WeightRecordColumns.recordDate.value] as int,
      weightGoalId: map[WeightRecordColumns.weightGoalId.value] as int?,
      createdAt: map[WeightRecordColumns.createdAt.value] as int,
      updatedAt: map[WeightRecordColumns.updatedAt.value] as int,
    );
  }

  factory WeightRecord.fromJson(Map<String, dynamic> json) =>
      WeightRecord.fromMap(json);

  factory WeightRecord.create({
    required int weight,
    required int recordDate,
    int? fatPercentage,
    String? pictureUri,
    int? weightGoalId,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return WeightRecord(
      weight: weight,
      fatPercentage: fatPercentage,
      recordDate: recordDate,
      pictureUri: pictureUri,
      weightGoalId: weightGoalId,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  WeightRecord copyWith({
    Nullable<int>? id,
    int? weight,
    Nullable<int>? fatPercentage,
    int? recordDate,
    Nullable<String>? pictureUri,
    Nullable<int>? weightGoalId,
    int? createdAt,
    int? updatedAt,
  }) {
    return WeightRecord(
      id: id != null ? id.value : this.id,
      weight: weight ?? this.weight,
      fatPercentage: fatPercentage != null
          ? fatPercentage.value
          : this.fatPercentage,
      recordDate: recordDate ?? this.recordDate,
      pictureUri: pictureUri != null ? pictureUri.value : this.pictureUri,
      weightGoalId: weightGoalId != null
          ? weightGoalId.value
          : this.weightGoalId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    weight,
    fatPercentage,
    recordDate,
    pictureUri,
    weightGoalId,
    createdAt,
    updatedAt,
  ];
}
