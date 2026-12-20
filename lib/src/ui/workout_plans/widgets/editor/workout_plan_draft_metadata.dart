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
import '../../../common/common.dart';

String newUnpublishedPlanScope() =>
    'plan:new:${DateTime.now().microsecondsSinceEpoch}';

String existingPlanScope(int planId) => 'plan:$planId';

String planModeScope(int planId) => 'plan-mode:$planId';

String? normalizePlanOptionalText(String? value) =>
    normalizeOptionalText(value);

Map<String, Object?>? planInputToDraftMetadata(
  WorkoutPlanInput? input, {
  bool? advanced,
}) {
  if (input == null) return null;
  return {
    'name': input.name,
    'difficulty': input.difficulty.name,
    'isFavorite': input.isFavorite,
    'description': input.description.value,
    'scheduleType': input.scheduleType.name,
    'advanced': ?advanced,
  };
}

Map<String, Object?> planDtoToDraftMetadata(WorkoutPlanDto plan) => {
  'name': plan.name,
  'difficulty': plan.difficulty.name,
  'isFavorite': plan.isFavorite,
  'description': normalizePlanOptionalText(plan.description),
  'scheduleType': plan.scheduleType.name,
};

bool? tryPlanAdvancedFromDraftMetadata(Map<String, dynamic>? map) {
  final raw = map?['advanced'];
  return raw is bool ? raw : null;
}

WorkoutPlanInput? tryPlanInputFromDraftMetadata(Map<String, dynamic> map) {
  final rawName = map['name'];
  final rawIsFavorite = map['isFavorite'];
  final difficulty = enumByName(Difficulty.values, map['difficulty']);
  final scheduleType = enumByName(
    WorkoutPlanScheduleType.values,
    map['scheduleType'],
  );
  final rawDescription = map['description'];
  if (rawName is! String ||
      rawName.trim().isEmpty ||
      rawIsFavorite is! bool ||
      difficulty == null ||
      scheduleType == null ||
      (rawDescription != null && rawDescription is! String)) {
    return null;
  }
  return WorkoutPlanInput(
    name: rawName,
    isFavorite: rawIsFavorite,
    difficulty: difficulty,
    scheduleType: scheduleType,
    description: Nullable(normalizePlanOptionalText(rawDescription as String?)),
  );
}

WorkoutPlanInput planInputFromDraftMetadata(Map<String, dynamic> map) {
  final parsed = tryPlanInputFromDraftMetadata(map);
  if (parsed == null) {
    throw const FormatException('Invalid workout plan draft metadata');
  }
  return parsed;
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
