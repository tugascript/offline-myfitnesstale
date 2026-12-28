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

import '../../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/json_data.dart';
import '../../../../../utils/nullable.dart';
import '../../../../common/common.dart';

String newUnpublishedWorkoutScope() =>
    'workout:new:${DateTime.now().microsecondsSinceEpoch}';

String existingWorkoutScope(int workoutId) => 'workout:$workoutId';

Map<String, Object?>? workoutInputToDraftMetadata(WorkoutInput? input) {
  if (input == null) return null;
  return {
    'name': input.name,
    'difficulty': input.difficulty.name,
    'isFavorite': input.isFavorite,
    'description': input.description.value,
    'editorType': input.editorType.name,
    'picture': input.picture.value?.toMap(),
  };
}

Map<String, Object?> workoutDtoToDraftMetadata(WorkoutDto workout) => {
  'name': workout.name,
  'difficulty': workout.difficulty.name,
  'isFavorite': workout.isFavorite,
  'description': normalizeOptionalText(workout.description),
  'editorType': workout.editorType.name,
  'picture': workout.picture != null
      ? PictureData(
          uri: workout.picture!.uri,
          storage: workout.picture!.storage,
        ).toMap()
      : null,
};

WorkoutInput? tryWorkoutInputFromDraftMetadata(
  Map<String, dynamic> map, {
  WorkoutDto? base,
}) {
  final rawName = map['name'];
  final rawIsFavorite = map['isFavorite'];
  final difficulty = enumByName(Difficulty.values, map['difficulty']);
  final editorType = enumByName(EditorType.values, map['editorType']);
  final rawDescription = map['description'];
  if (rawName is! String ||
      rawName.trim().isEmpty ||
      rawIsFavorite is! bool ||
      difficulty == null ||
      editorType == null ||
      (rawDescription != null && rawDescription is! String)) {
    return null;
  }
  final PictureData? resolvedPicture;
  if (map.containsKey('picture')) {
    final rawPicture = map['picture'];
    if (rawPicture is Map<String, dynamic>) {
      resolvedPicture = PictureData.fromMap(rawPicture);
    } else if (rawPicture is Map) {
      resolvedPicture = PictureData.fromMap(
        Map<String, dynamic>.from(rawPicture),
      );
    } else {
      resolvedPicture = null;
    }
  } else {
    resolvedPicture = base?.picture != null
        ? PictureData(uri: base!.picture!.uri, storage: base.picture!.storage)
        : null;
  }
  return WorkoutInput(
    name: rawName,
    isFavorite: rawIsFavorite,
    difficulty: difficulty,
    editorType: editorType,
    description: Nullable(normalizeOptionalText(rawDescription as String?)),
    picture: Nullable(resolvedPicture),
    video: Nullable(
      base?.video != null
          ? VideoData(uri: base!.video!.uri, platform: base.video!.platform)
          : null,
    ),
    phase: Nullable(base?.phase),
  );
}

WorkoutInput workoutInputFromDraftMetadata(
  Map<String, dynamic> map, {
  WorkoutDto? base,
}) {
  final parsed = tryWorkoutInputFromDraftMetadata(map, base: base);
  if (parsed == null) {
    throw const FormatException('Invalid workout draft metadata');
  }
  return parsed;
}

bool isWorkoutMetadataUnchanged(
  WorkoutDto saved, {
  required String name,
  required bool isFavorite,
  required Difficulty difficulty,
  required EditorType editorType,
  String? description,
  bool comparePicture = false,
  PictureData? picture,
}) {
  final baseMatch =
      name == saved.name &&
      isFavorite == saved.isFavorite &&
      difficulty == saved.difficulty &&
      editorType == saved.editorType &&
      normalizeOptionalText(description) ==
          normalizeOptionalText(saved.description);
  if (!baseMatch) return false;
  if (!comparePicture) return true;
  final savedPic = saved.picture != null
      ? PictureData(uri: saved.picture!.uri, storage: saved.picture!.storage)
      : null;
  return picture == savedPic;
}
