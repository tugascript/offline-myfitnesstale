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

import '../../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../../data/repositories/workout_plans/inputs/workout_plan_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';

String newUnpublishedPlanScope() =>
    'plan:new:${DateTime.now().microsecondsSinceEpoch}';

String existingPlanScope(int planId) => 'plan:$planId';

String? normalizePlanOptionalText(String? value) =>
    value == null || value.isEmpty ? null : value;

Map<String, Object?>? planInputToDraftMetadata(WorkoutPlanInput? input) {
  if (input == null) return null;
  return {
    'name': input.name,
    'difficulty': input.difficulty.name,
    'isFavorite': input.isFavorite,
    'description': input.description.value,
    'scheduleType': input.scheduleType.name,
  };
}

WorkoutPlanInput planInputFromDraftMetadata(Map<String, dynamic> map) {
  return WorkoutPlanInput(
    name: map['name'] as String,
    isFavorite: map['isFavorite'] as bool,
    difficulty: Difficulty.values.byName(map['difficulty'] as String),
    scheduleType: WorkoutPlanScheduleType.values.byName(
      map['scheduleType'] as String,
    ),
    description: Nullable(
      normalizePlanOptionalText(map['description'] as String?),
    ),
  );
}

bool isPlanMetadataUnchanged(
  WorkoutPlanDto saved, {
  required String name,
  required bool isFavorite,
  required Difficulty difficulty,
  required WorkoutPlanScheduleType scheduleType,
  String? description,
}) {
  return name == saved.name &&
      isFavorite == saved.isFavorite &&
      difficulty == saved.difficulty &&
      scheduleType == saved.scheduleType &&
      normalizePlanOptionalText(description) ==
          normalizePlanOptionalText(saved.description);
}
