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

import 'dart:convert';

import 'package:equatable/equatable.dart';

import '../../../utils/nullable.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/json_data.dart';
import 'model.dart';

const String _table = 'workouts';

enum WorkoutColumns with Columns {
  id("id"),
  name("name"),
  description("description"),
  picture("picture"),
  video("video"),
  phase("phase"),
  muscleGroups("muscle_groups"),
  muscles("muscles"),
  isFavorite("is_favorite"),
  difficulty("difficulty"),
  version("version"),
  totalSets("total_sets"),
  totalReps("total_reps"),
  editorType("editor_type"),
  createdBy("created_by"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const WorkoutColumns(this.value);
}

final class Workout extends Equatable implements Model {
  @override
  final int? id;
  final String name;
  final String? description;
  final PictureData? picture;
  final VideoData? video;
  final WorkoutPhase? phase;
  final Set<MuscleGroup> muscleGroups;
  final TargetMuscles muscles;
  final bool isFavorite;
  final Difficulty difficulty;
  final int version;
  final int totalSets;
  final int totalReps;
  final EditorType editorType;
  final CreatedBy createdBy;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const Workout({
    this.id,
    required this.name,
    this.description,
    this.picture,
    this.video,
    this.phase,
    required this.muscleGroups,
    required this.muscles,
    required this.isFavorite,
    required this.difficulty,
    required this.version,
    required this.totalSets,
    required this.totalReps,
    required this.editorType,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${WorkoutColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${WorkoutColumns.name.value} TEXT NOT NULL,
    ${WorkoutColumns.description.value} TEXT,
    ${WorkoutColumns.picture.value} TEXT,
    ${WorkoutColumns.video.value} TEXT,
    ${WorkoutColumns.phase.value} TEXT,
    ${WorkoutColumns.muscleGroups.value} TEXT NOT NULL,
    ${WorkoutColumns.muscles.value} TEXT NOT NULL,
    ${WorkoutColumns.isFavorite.value} INTEGER NOT NULL,
    ${WorkoutColumns.difficulty.value} INTEGER NOT NULL,
    ${WorkoutColumns.version.value} INTEGER NOT NULL,
    ${WorkoutColumns.totalSets.value} INTEGER NOT NULL,
    ${WorkoutColumns.totalReps.value} INTEGER NOT NULL,
    ${WorkoutColumns.editorType.value} TEXT NOT NULL,
    ${WorkoutColumns.createdBy.value} TEXT NOT NULL,
    ${WorkoutColumns.createdAt.value} INTEGER NOT NULL,
    ${WorkoutColumns.updatedAt.value} INTEGER NOT NULL
  );
  
  CREATE INDEX IF NOT EXISTS idx_workouts_name_nocase ON $_table (${WorkoutColumns.name.value} COLLATE NOCASE);
  CREATE UNIQUE INDEX IF NOT EXISTS unique_idx_workouts_name_version ON $_table (${WorkoutColumns.name.value}, ${WorkoutColumns.version.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      WorkoutColumns.id.value: id,
      WorkoutColumns.name.value: name,
      WorkoutColumns.description.value: description,
      WorkoutColumns.picture.value: picture?.toJson(),
      WorkoutColumns.video.value: video?.toJson(),
      WorkoutColumns.muscleGroups.value: jsonEncode(
        muscleGroups.map((g) => g.value).toList(),
      ),
      WorkoutColumns.muscles.value: muscles.toJson(),
      WorkoutColumns.isFavorite.value: isFavorite ? 1 : 0,
      WorkoutColumns.difficulty.value: difficulty.value,
      WorkoutColumns.phase.value: phase?.value,
      WorkoutColumns.version.value: version,
      WorkoutColumns.totalSets.value: totalSets,
      WorkoutColumns.totalReps.value: totalReps,
      WorkoutColumns.editorType.value: editorType.value,
      WorkoutColumns.createdBy.value: createdBy.value,
      WorkoutColumns.createdAt.value: createdAt,
      WorkoutColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      WorkoutColumns.id.value: id,
      WorkoutColumns.name.value: name,
      WorkoutColumns.description.value: description,
      WorkoutColumns.picture.value: picture?.toMap(),
      WorkoutColumns.video.value: video?.toMap(),
      WorkoutColumns.muscleGroups.value: muscleGroups
          .map((g) => g.value)
          .toList(),
      WorkoutColumns.muscles.value: muscles.toMap(),
      WorkoutColumns.isFavorite.value: isFavorite,
      WorkoutColumns.difficulty.value: difficulty.value,
      WorkoutColumns.phase.value: phase?.value,
      WorkoutColumns.version.value: version,
      WorkoutColumns.totalSets.value: totalSets,
      WorkoutColumns.totalReps.value: totalReps,
      WorkoutColumns.editorType.value: editorType.value,
      WorkoutColumns.createdBy.value: createdBy.value,
      WorkoutColumns.createdAt.value: createdAt,
      WorkoutColumns.updatedAt.value: updatedAt,
    };
  }

  factory Workout.fromMap(Map<String, Object?> map) {
    return Workout(
      id: map[WorkoutColumns.id.value] as int?,
      name: map[WorkoutColumns.name.value] as String,
      description: map[WorkoutColumns.description.value] as String?,
      picture: map[WorkoutColumns.picture.value] != null
          ? PictureData.fromJson(map[WorkoutColumns.picture.value] as String)
          : null,
      video: map[WorkoutColumns.video.value] != null
          ? VideoData.fromJson(map[WorkoutColumns.video.value] as String)
          : null,
      muscleGroups: (map[WorkoutColumns.muscleGroups.value] != null
          ? (jsonDecode(map[WorkoutColumns.muscleGroups.value] as String)
                    as List<dynamic>)
                .map((g) => MuscleGroup.fromValue(g as String))
                .toSet()
          : <MuscleGroup>{}),
      muscles: TargetMuscles.fromJson(
        map[WorkoutColumns.muscles.value] as String? ??
            '{"primary":[],"secondary":[]}',
      ),
      isFavorite: map[WorkoutColumns.isFavorite.value] == 1,
      difficulty: Difficulty.fromValue(
        map[WorkoutColumns.difficulty.value] as int,
      ),
      phase: map[WorkoutColumns.phase.value] != null
          ? WorkoutPhase.fromValue(map[WorkoutColumns.phase.value] as String)
          : null,
      version: map[WorkoutColumns.version.value] as int,
      totalSets: map[WorkoutColumns.totalSets.value] as int,
      totalReps: map[WorkoutColumns.totalReps.value] as int,
      editorType: EditorType.fromValue(
        map[WorkoutColumns.editorType.value] as String,
      ),
      createdBy: CreatedBy.fromValue(
        map[WorkoutColumns.createdBy.value] as String,
      ),
      createdAt: map[WorkoutColumns.createdAt.value] as int,
      updatedAt: map[WorkoutColumns.updatedAt.value] as int,
    );
  }

  factory Workout.fromJson(Map<String, dynamic> json) {
    final rawPicture = json[WorkoutColumns.picture.value];
    final rawVideo = json[WorkoutColumns.video.value];
    final rawMuscleGroups = json[WorkoutColumns.muscleGroups.value];
    final rawMuscles = json[WorkoutColumns.muscles.value];
    final rawIsFavorite = json[WorkoutColumns.isFavorite.value];
    final rawPhase = json[WorkoutColumns.phase.value];
    return Workout(
      id: json[WorkoutColumns.id.value] as int?,
      name: json[WorkoutColumns.name.value] as String,
      description: json[WorkoutColumns.description.value] as String?,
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
      muscleGroups: rawMuscleGroups is List<dynamic>
          ? rawMuscleGroups
                .map((g) => MuscleGroup.fromValue(g as String))
                .toSet()
          : rawMuscleGroups is String
          ? (jsonDecode(rawMuscleGroups) as List<dynamic>)
                .map((g) => MuscleGroup.fromValue(g as String))
                .toSet()
          : <MuscleGroup>{},
      muscles: rawMuscles == null
          ? const TargetMuscles(primary: {}, secondary: {})
          : rawMuscles is Map<String, dynamic>
          ? TargetMuscles.fromMap(rawMuscles)
          : TargetMuscles.fromJson(rawMuscles as String),
      isFavorite: rawIsFavorite is bool
          ? rawIsFavorite
          : rawIsFavorite as int == 1,
      difficulty: Difficulty.fromValue(
        json[WorkoutColumns.difficulty.value] as int,
      ),
      phase: rawPhase != null
          ? WorkoutPhase.fromValue(rawPhase as String)
          : null,
      version: json[WorkoutColumns.version.value] as int,
      totalSets: json[WorkoutColumns.totalSets.value] as int,
      totalReps: json[WorkoutColumns.totalReps.value] as int,
      editorType: EditorType.fromValue(
        json[WorkoutColumns.editorType.value] as String,
      ),
      createdBy: CreatedBy.fromValue(
        json[WorkoutColumns.createdBy.value] as String,
      ),
      createdAt: json[WorkoutColumns.createdAt.value] as int,
      updatedAt: json[WorkoutColumns.updatedAt.value] as int,
    );
  }

  factory Workout.create({
    required String name,
    required Difficulty difficulty,
    Set<MuscleGroup> muscleGroups = const <MuscleGroup>{},
    TargetMuscles muscles = const TargetMuscles(
      primary: <Muscle>{},
      secondary: <Muscle>{},
    ),
    String? description,
    PictureData? picture,
    VideoData? video,
    WorkoutPhase? phase,
    int totalSets = 0,
    int totalReps = 0,
    bool isFavorite = false,
    CreatedBy createdBy = CreatedBy.user,
    EditorType editorType = EditorType.basic,
    int version = 1,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return Workout(
      name: name,
      description: description,
      picture: picture,
      video: video,
      difficulty: difficulty,
      muscleGroups: muscleGroups,
      muscles: muscles,
      phase: phase,
      isFavorite: isFavorite,
      version: version,
      totalSets: totalSets,
      totalReps: totalReps,
      createdBy: createdBy,
      editorType: editorType,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Workout copyWith({
    Nullable<int>? id,
    String? name,
    Nullable<String>? description,
    Nullable<PictureData>? picture,
    Nullable<VideoData>? video,
    Set<MuscleGroup>? muscleGroups,
    TargetMuscles? muscles,
    Difficulty? difficulty,
    CreatedBy? createdBy,
    Nullable<WorkoutPhase>? phase,
    int? totalSets,
    int? totalReps,
    bool? isFavorite,
    int? version,
    int? createdAt,
    int? updatedAt,
    EditorType? editorType,
  }) {
    return Workout(
      id: id != null ? id.value : this.id,
      name: name ?? this.name,
      description: description != null ? description.value : this.description,
      picture: picture != null ? picture.value : this.picture,
      video: video != null ? video.value : this.video,
      difficulty: difficulty ?? this.difficulty,
      muscleGroups: muscleGroups ?? this.muscleGroups,
      muscles: muscles ?? this.muscles,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      phase: phase != null ? phase.value : this.phase,
      totalSets: totalSets ?? this.totalSets,
      totalReps: totalReps ?? this.totalReps,
      isFavorite: isFavorite ?? this.isFavorite,
      editorType: editorType ?? this.editorType,
      version: version ?? this.version,
    );
  }

  @override
  String toString() {
    return 'Workout{id: $id, name: $name, description: $description, picture: $picture, video: $video, createdBy: $createdBy, createdAt: $createdAt, updatedAt: $updatedAt, phase: $phase, totalSets: $totalSets, totalReps: $totalReps, isFavorite: $isFavorite, editorType: $editorType, version: $version  }';
  }

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    picture,
    video,
    phase,
    muscleGroups,
    muscles,
    isFavorite,
    difficulty,
    version,
    totalSets,
    totalReps,
    editorType,
    createdBy,
    createdAt,
    updatedAt,
  ];
}
