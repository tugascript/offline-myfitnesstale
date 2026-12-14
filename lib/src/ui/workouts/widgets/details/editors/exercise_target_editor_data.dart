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

import 'package:flutter/foundation.dart';

import '../../../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../../../data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';

final class ExerciseTargetEditorData {
  final int internalId;
  int? setNumber;
  int targetReps;
  int targetWeight;

  ExerciseTargetEditorData({
    this.setNumber,
    required this.targetReps,
    required this.targetWeight,
    int? internalId,
  }) : internalId = internalId ?? UniqueKey().hashCode;

  ExerciseTargetEditorData copy() {
    return ExerciseTargetEditorData(
      internalId: internalId,
      setNumber: setNumber,
      targetReps: targetReps,
      targetWeight: targetWeight,
    );
  }
}

int effectiveMaxSets(int minSets, int? maxSets) {
  final int resolved = (maxSets != null && maxSets >= minSets)
      ? maxSets
      : minSets;
  return resolved < 1 ? 1 : resolved;
}

({
  List<ExerciseTargetEditorData> mainTargets,
  List<WorkoutSetExerciseTargetInput> preservedOptionTargets,
})
splitExerciseTargets(
  List<WorkoutSetExerciseTargetDto>? targets,
  int? primaryExerciseId,
) {
  if (targets == null || targets.isEmpty || primaryExerciseId == null) {
    return (mainTargets: [], preservedOptionTargets: const []);
  }

  final mainTargets = <ExerciseTargetEditorData>[];
  final preservedOptionTargets = <WorkoutSetExerciseTargetInput>[];

  for (final target in targets) {
    if (target.exerciseId == primaryExerciseId) {
      mainTargets.add(
        ExerciseTargetEditorData(
          setNumber: target.setNumber,
          targetReps: target.targetReps,
          targetWeight: target.targetWeight,
        ),
      );
    } else {
      preservedOptionTargets.add(
        WorkoutSetExerciseTargetInput(
          exerciseId: target.exerciseId,
          setNumber: target.setNumber,
          targetReps: target.targetReps,
          targetWeight: target.targetWeight,
          effectiveFrom: target.effectiveFrom,
        ),
      );
    }
  }

  mainTargets.sort((a, b) {
    if (a.setNumber == null && b.setNumber == null) return 0;
    if (a.setNumber == null) return -1;
    if (b.setNumber == null) return 1;
    return a.setNumber!.compareTo(b.setNumber!);
  });

  return (
    mainTargets: mainTargets,
    preservedOptionTargets: preservedOptionTargets,
  );
}

({List<ExerciseTargetEditorData> targets, bool pruned}) pruneTargetsToMaxSets(
  List<ExerciseTargetEditorData> targets,
  int maxAllowedSets,
) {
  if (targets.isEmpty) {
    return (targets: targets, pruned: false);
  }

  final kept = <ExerciseTargetEditorData>[];
  bool pruned = false;

  for (final target in targets) {
    if (target.setNumber != null && target.setNumber! > maxAllowedSets) {
      pruned = true;
    } else {
      kept.add(target);
    }
  }

  return (targets: pruned ? kept : targets, pruned: pruned);
}

List<WorkoutSetExerciseTargetInput>? buildTargetsInput({
  required bool targetsModified,
  required List<ExerciseTargetEditorData> mainTargets,
  required List<WorkoutSetExerciseTargetInput> preservedOptionTargets,
  required Set<int> allowedOptionExerciseIds,
  required int maxAllowedSets,
}) {
  if (!targetsModified) {
    return null;
  }

  return [
    for (final target in mainTargets)
      if (target.setNumber == null || target.setNumber! <= maxAllowedSets)
        WorkoutSetExerciseTargetInput(
          exerciseId: null,
          setNumber: target.setNumber,
          targetReps: target.targetReps,
          targetWeight: target.targetWeight,
          effectiveFrom: null,
        ),
    for (final option in preservedOptionTargets)
      if (option.exerciseId != null &&
          allowedOptionExerciseIds.contains(option.exerciseId) &&
          (option.setNumber == null || option.setNumber! <= maxAllowedSets))
        option,
  ];
}
