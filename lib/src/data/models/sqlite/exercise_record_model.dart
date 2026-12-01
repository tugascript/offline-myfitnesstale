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
import '../../utils/json_data.dart';
import 'exercise_model.dart';
import 'model.dart';

const String _table = 'exercise_records';

enum ExerciseRecordColumns with Columns {
  id("id"),
  exerciseId("exercise_id"),
  type("type"),
  details("details"),
  picture("picture"),
  video("video"),
  recordDate("record_date"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const ExerciseRecordColumns(this.value);
}

@immutable
final class ExerciseRecord extends Equatable implements Model {
  @override
  final int? id;
  final int exerciseId;
  final ExerciseType type;
  final ExerciseRecordDetails details;
  final PictureData? picture;
  final VideoData? video;
  final int recordDate;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const ExerciseRecord({
    this.id,
    required this.exerciseId,
    required this.type,
    required this.details,
    this.picture,
    this.video,
    required this.recordDate,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      """
  CREATE TABLE IF NOT EXISTS $_table (
    ${ExerciseRecordColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${ExerciseRecordColumns.exerciseId.value} INTEGER NOT NULL,
    ${ExerciseRecordColumns.type.value} TEXT NOT NULL DEFAULT '${ExerciseType.strength.value}',
    ${ExerciseRecordColumns.details.value} TEXT NOT NULL,
    ${ExerciseRecordColumns.picture.value} TEXT,
    ${ExerciseRecordColumns.video.value} TEXT,
    ${ExerciseRecordColumns.recordDate.value} INTEGER NOT NULL,
    ${ExerciseRecordColumns.createdAt.value} INTEGER NOT NULL,
    ${ExerciseRecordColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${ExerciseRecordColumns.exerciseId.value}) REFERENCES ${Exercise.table} (id)
      ON DELETE CASCADE
  );
  
  CREATE INDEX IF NOT EXISTS idx_exercise_records_exercise_id ON $_table (${ExerciseRecordColumns.exerciseId.value});
  CREATE INDEX IF NOT EXISTS idx_exercise_records_type ON $_table (${ExerciseRecordColumns.type.value});
  """;

  @override
  Map<String, Object?> toMap() {
    return {
      ExerciseRecordColumns.id.value: id,
      ExerciseRecordColumns.exerciseId.value: exerciseId,
      ExerciseRecordColumns.type.value: type.value,
      ExerciseRecordColumns.details.value: details.toJson(),
      ExerciseRecordColumns.picture.value: picture?.toJson(),
      ExerciseRecordColumns.video.value: video?.toJson(),
      ExerciseRecordColumns.recordDate.value: recordDate,
      ExerciseRecordColumns.createdAt.value: createdAt,
      ExerciseRecordColumns.updatedAt.value: updatedAt,
    };
  }

  factory ExerciseRecord.fromMap(Map<String, Object?> map) {
    final ExerciseType type = ExerciseType.fromValue(
      map[ExerciseRecordColumns.type.value] as String? ??
          ExerciseType.strength.value,
    );

    return ExerciseRecord(
      id: map[ExerciseRecordColumns.id.value] as int?,
      exerciseId: map[ExerciseRecordColumns.exerciseId.value] as int,
      type: type,
      details: ExerciseRecordDetails.fromJson(
        type,
        map[ExerciseRecordColumns.details.value] as String,
      ),
      picture: map[ExerciseRecordColumns.picture.value] != null
          ? PictureData.fromJson(
              map[ExerciseRecordColumns.picture.value] as String,
            )
          : null,
      video: map[ExerciseRecordColumns.video.value] != null
          ? VideoData.fromJson(map[ExerciseRecordColumns.video.value] as String)
          : null,
      recordDate: map[ExerciseRecordColumns.recordDate.value] as int,
      createdAt: map[ExerciseRecordColumns.createdAt.value] as int,
      updatedAt: map[ExerciseRecordColumns.updatedAt.value] as int,
    );
  }

  factory ExerciseRecord.create({
    required int exerciseId,
    required ExerciseRecordDetails details,
    required int recordDate,
    PictureData? picture,
    VideoData? video,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return ExerciseRecord(
      exerciseId: exerciseId,
      type: details.type,
      details: details,
      picture: picture,
      video: video,
      recordDate: recordDate,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  ExerciseRecord copyWith({
    Nullable<int>? id,
    int? exerciseId,
    ExerciseRecordDetails? details,
    Nullable<PictureData>? picture,
    Nullable<VideoData>? video,
    int? recordDate,
    int? createdAt,
    int? updatedAt,
  }) {
    final ExerciseRecordDetails nextDetails = details ?? this.details;
    return ExerciseRecord(
      id: id != null ? id.value : this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      type: nextDetails.type,
      details: nextDetails,
      picture: picture != null ? picture.value : this.picture,
      video: video != null ? video.value : this.video,
      recordDate: recordDate ?? this.recordDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() {
    return 'ExerciseRecord{id: $id, exerciseId: $exerciseId, type: ${type.value}, details: $details, picture: $picture, video: $video, recordDate: $recordDate, createdAt: $createdAt, updatedAt: $updatedAt}';
  }

  @override
  List<Object?> get props => [
    id,
    exerciseId,
    type,
    details,
    picture,
    video,
    recordDate,
    createdAt,
    updatedAt,
  ];
}
