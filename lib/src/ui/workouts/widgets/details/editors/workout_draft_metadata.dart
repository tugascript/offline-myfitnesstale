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

String newUnpublishedWorkoutScope() =>
    'workout:new:${DateTime.now().microsecondsSinceEpoch}';

String existingWorkoutScope(int workoutId) => 'workout:$workoutId';

String? normalizeOptionalText(String? value) =>
    value == null || value.isEmpty ? null : value;

Map<String, Object?>? workoutInputToDraftMetadata(WorkoutInput? input) {
  if (input == null) return null;
  return {
    'name': input.name,
    'difficulty': input.difficulty.name,
    'isFavorite': input.isFavorite,
    'description': input.description.value,
    'editorType': input.editorType.name,
  };
}

WorkoutInput workoutInputFromDraftMetadata(
  Map<String, dynamic> map, {
  WorkoutDto? base,
}) {
  return WorkoutInput(
    name: map['name'] as String,
    isFavorite: map['isFavorite'] as bool,
    difficulty: Difficulty.values.byName(map['difficulty'] as String),
    editorType: EditorType.values.byName(map['editorType'] as String),
    description: Nullable(normalizeOptionalText(map['description'] as String?)),
    picture: Nullable(
      base?.picture != null
          ? PictureData(uri: base!.picture!.uri, storage: base.picture!.storage)
          : null,
    ),
    video: Nullable(
      base?.video != null
          ? VideoData(uri: base!.video!.uri, platform: base.video!.platform)
          : null,
    ),
    phase: Nullable(base?.phase),
  );
}

bool isWorkoutMetadataUnchanged(
  WorkoutDto saved, {
  required String name,
  required bool isFavorite,
  required Difficulty difficulty,
  required EditorType editorType,
  String? description,
}) {
  return name == saved.name &&
      isFavorite == saved.isFavorite &&
      difficulty == saved.difficulty &&
      editorType == saved.editorType &&
      normalizeOptionalText(description) ==
          normalizeOptionalText(saved.description);
}
