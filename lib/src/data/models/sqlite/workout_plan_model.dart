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
import '../../utils/json_data.dart';
import 'model.dart';

const String _table = 'workout_plans';

enum WorkoutPlanColumns with Columns {
  id("id"),
  name("name"),
  description("description"),
  picture("picture"),
  video("video"),
  difficulty("difficulty"),
  version("version"),
  totalWeeks("total_weeks"),
  totalDays("total_days"),
  totalWorkouts("total_workouts"),
  scheduleType("schedule_type"),
  isFavorite("is_favorite"),
  createdBy("created_by"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const WorkoutPlanColumns(this.value);
}

final class WorkoutPlan extends Equatable implements Model {
  @override
  final int? id;
  final String name;
  final String? description;
  final int version;
  final int totalWeeks;
  final int totalDays;
  final int totalWorkouts;
  final WorkoutPlanScheduleType scheduleType;
  final bool isFavorite;
  final PictureData? picture;
  final VideoData? video;
  final Difficulty difficulty;
  final CreatedBy createdBy;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const WorkoutPlan({
    this.id,
    required this.name,
    this.description,
    required this.version,
    required this.totalWeeks,
    required this.totalDays,
    required this.totalWorkouts,
    this.scheduleType = WorkoutPlanScheduleType.fixed,
    required this.isFavorite,
    this.picture,
    this.video,
    required this.difficulty,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${WorkoutPlanColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${WorkoutPlanColumns.name.value} TEXT NOT NULL,
    ${WorkoutPlanColumns.description.value} TEXT,
    ${WorkoutPlanColumns.picture.value} TEXT,
    ${WorkoutPlanColumns.video.value} TEXT,
    ${WorkoutPlanColumns.version.value} INTEGER NOT NULL,
    ${WorkoutPlanColumns.totalWeeks.value} INTEGER NOT NULL,
    ${WorkoutPlanColumns.totalDays.value} INTEGER NOT NULL,
    ${WorkoutPlanColumns.totalWorkouts.value} INTEGER NOT NULL,
    ${WorkoutPlanColumns.scheduleType.value} TEXT NOT NULL DEFAULT '${WorkoutPlanScheduleType.fixed.value}',
    ${WorkoutPlanColumns.isFavorite.value} INTEGER NOT NULL,
    ${WorkoutPlanColumns.difficulty.value} INTEGER NOT NULL,
    ${WorkoutPlanColumns.createdBy.value} TEXT NOT NULL,
    ${WorkoutPlanColumns.createdAt.value} INTEGER NOT NULL,
    ${WorkoutPlanColumns.updatedAt.value} INTEGER NOT NULL
  );
  
  CREATE UNIQUE INDEX IF NOT EXISTS unique_idx_workout_plans_name ON $_table (${WorkoutPlanColumns.name.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      WorkoutPlanColumns.id.value: id,
      WorkoutPlanColumns.name.value: name,
      WorkoutPlanColumns.description.value: description,
      WorkoutPlanColumns.version.value: version,
      WorkoutPlanColumns.totalWeeks.value: totalWeeks,
      WorkoutPlanColumns.totalDays.value: totalDays,
      WorkoutPlanColumns.totalWorkouts.value: totalWorkouts,
      WorkoutPlanColumns.scheduleType.value: scheduleType.value,
      WorkoutPlanColumns.isFavorite.value: isFavorite ? 1 : 0,
      WorkoutPlanColumns.picture.value: picture?.toJson(),
      WorkoutPlanColumns.video.value: video?.toJson(),
      WorkoutPlanColumns.difficulty.value: difficulty.value,
      WorkoutPlanColumns.createdBy.value: createdBy.value,
      WorkoutPlanColumns.createdAt.value: createdAt,
      WorkoutPlanColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      WorkoutPlanColumns.id.value: id,
      WorkoutPlanColumns.name.value: name,
      WorkoutPlanColumns.description.value: description,
      WorkoutPlanColumns.version.value: version,
      WorkoutPlanColumns.totalWeeks.value: totalWeeks,
      WorkoutPlanColumns.totalDays.value: totalDays,
      WorkoutPlanColumns.totalWorkouts.value: totalWorkouts,
      WorkoutPlanColumns.scheduleType.value: scheduleType.value,
      WorkoutPlanColumns.isFavorite.value: isFavorite,
      WorkoutPlanColumns.picture.value: picture?.toMap(),
      WorkoutPlanColumns.video.value: video?.toMap(),
      WorkoutPlanColumns.difficulty.value: difficulty.value,
      WorkoutPlanColumns.createdBy.value: createdBy.value,
      WorkoutPlanColumns.createdAt.value: createdAt,
      WorkoutPlanColumns.updatedAt.value: updatedAt,
    };
  }

  factory WorkoutPlan.fromMap(Map<String, Object?> map) {
    return WorkoutPlan(
      id: map[WorkoutPlanColumns.id.value] as int?,
      name: map[WorkoutPlanColumns.name.value] as String,
      description: map[WorkoutPlanColumns.description.value] as String?,
      version: map[WorkoutPlanColumns.version.value] as int? ?? 1,
      totalWeeks: map[WorkoutPlanColumns.totalWeeks.value] as int,
      totalDays: map[WorkoutPlanColumns.totalDays.value] as int,
      totalWorkouts: map[WorkoutPlanColumns.totalWorkouts.value] as int,
      scheduleType: map[WorkoutPlanColumns.scheduleType.value] != null
          ? WorkoutPlanScheduleType.fromValue(
              map[WorkoutPlanColumns.scheduleType.value] as String,
            )
          : WorkoutPlanScheduleType.fixed,
      isFavorite: map[WorkoutPlanColumns.isFavorite.value] as int == 1,
      picture: map[WorkoutPlanColumns.picture.value] != null
          ? PictureData.fromJson(
              map[WorkoutPlanColumns.picture.value] as String,
            )
          : null,
      video: map[WorkoutPlanColumns.video.value] != null
          ? VideoData.fromJson(map[WorkoutPlanColumns.video.value] as String)
          : null,
      difficulty: Difficulty.fromValue(
        map[WorkoutPlanColumns.difficulty.value] as int,
      ),
      createdBy: CreatedBy.fromValue(
        map[WorkoutPlanColumns.createdBy.value] as String,
      ),
      createdAt: map[WorkoutPlanColumns.createdAt.value] as int,
      updatedAt: map[WorkoutPlanColumns.updatedAt.value] as int,
    );
  }

  factory WorkoutPlan.fromJson(Map<String, dynamic> json) {
    final rawPicture = json[WorkoutPlanColumns.picture.value];
    final rawVideo = json[WorkoutPlanColumns.video.value];
    final rawIsFavorite = json[WorkoutPlanColumns.isFavorite.value];
    return WorkoutPlan(
      id: json[WorkoutPlanColumns.id.value] as int?,
      name: json[WorkoutPlanColumns.name.value] as String,
      description: json[WorkoutPlanColumns.description.value] as String?,
      version: json[WorkoutPlanColumns.version.value] as int? ?? 1,
      totalWeeks: json[WorkoutPlanColumns.totalWeeks.value] as int,
      totalDays: json[WorkoutPlanColumns.totalDays.value] as int,
      totalWorkouts: json[WorkoutPlanColumns.totalWorkouts.value] as int,
      scheduleType: json[WorkoutPlanColumns.scheduleType.value] != null
          ? WorkoutPlanScheduleType.fromValue(
              json[WorkoutPlanColumns.scheduleType.value] as String,
            )
          : WorkoutPlanScheduleType.fixed,
      isFavorite: rawIsFavorite is bool
          ? rawIsFavorite
          : rawIsFavorite as int == 1,
      picture: rawPicture == null
          ? null
          : rawPicture is Map<String, dynamic>
          ? PictureData.fromMap(rawPicture)
          : PictureData.fromJson(rawPicture as String),
      video: rawVideo == null
          ? null
          : rawVideo is Map<String, dynamic>
          ? VideoData.fromMap(rawVideo)
          : VideoData.fromJson(rawVideo as String),
      difficulty: Difficulty.fromValue(
        json[WorkoutPlanColumns.difficulty.value] as int,
      ),
      createdBy: CreatedBy.fromValue(
        json[WorkoutPlanColumns.createdBy.value] as String,
      ),
      createdAt: json[WorkoutPlanColumns.createdAt.value] as int,
      updatedAt: json[WorkoutPlanColumns.updatedAt.value] as int,
    );
  }

  factory WorkoutPlan.create({
    required String name,
    required Difficulty difficulty,
    String? description,
    PictureData? picture,
    VideoData? video,
    int version = 1,
    int totalWeeks = 0,
    int totalDays = 0,
    int totalWorkouts = 0,
    WorkoutPlanScheduleType scheduleType = WorkoutPlanScheduleType.fixed,
    CreatedBy createdBy = CreatedBy.user,
    bool isFavorite = false,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return WorkoutPlan(
      name: name,
      version: version,
      totalWeeks: totalWeeks,
      totalDays: totalDays,
      totalWorkouts: totalWorkouts,
      scheduleType: scheduleType,
      difficulty: difficulty,
      description: description,
      picture: picture,
      video: video,
      createdBy: createdBy,
      isFavorite: isFavorite,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  WorkoutPlan copyWith({
    Nullable<int>? id,
    String? name,
    Nullable<String>? description,
    int? version,
    int? totalWeeks,
    int? totalDays,
    int? totalWorkouts,
    WorkoutPlanScheduleType? scheduleType,
    Nullable<PictureData>? picture,
    Nullable<VideoData>? video,
    Difficulty? difficulty,
    CreatedBy? createdBy,
    bool? isFavorite,
    int? createdAt,
    int? updatedAt,
  }) {
    return WorkoutPlan(
      id: id != null ? id.value : this.id,
      name: name ?? this.name,
      description: description != null ? description.value : this.description,
      version: version ?? this.version,
      totalWeeks: totalWeeks ?? this.totalWeeks,
      totalDays: totalDays ?? this.totalDays,
      totalWorkouts: totalWorkouts ?? this.totalWorkouts,
      scheduleType: scheduleType ?? this.scheduleType,
      picture: picture != null ? picture.value : this.picture,
      video: video != null ? video.value : this.video,
      difficulty: difficulty ?? this.difficulty,
      createdBy: createdBy ?? this.createdBy,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    version,
    totalWeeks,
    totalDays,
    totalWorkouts,
    scheduleType,
    picture,
    video,
    difficulty,
    createdBy,
    isFavorite,
    createdAt,
    updatedAt,
  ];
}
