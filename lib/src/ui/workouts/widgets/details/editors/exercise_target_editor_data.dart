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

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../../../data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/utils/converters.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../home/view_models/profile_cubit.dart';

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
    if (target.isCleared) continue;
    if (target.exerciseId == primaryExerciseId) {
      mainTargets.add(
        ExerciseTargetEditorData(
          setNumber: target.setNumber,
          targetReps: target.targetReps!,
          targetWeight: target.targetWeight!,
        ),
      );
    } else {
      preservedOptionTargets.add(
        WorkoutSetExerciseTargetInput(
          exerciseId: target.exerciseId,
          setNumber: target.setNumber,
          targetReps: target.targetReps!,
          targetWeight: target.targetWeight!,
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

String? formatExerciseTargetsSummary(
  List<WorkoutSetExerciseTargetDto>? targets, {
  required int primaryExerciseId,
  required Units units,
}) {
  if (targets == null || targets.isEmpty) {
    return null;
  }

  WorkoutSetExerciseTargetDto? defaultTarget;
  final overrideTargets = <WorkoutSetExerciseTargetDto>[];
  for (final target in targets) {
    if (target.isCleared || target.exerciseId != primaryExerciseId) {
      continue;
    }
    if (target.setNumber == null && defaultTarget == null) {
      defaultTarget = target;
    } else if (target.setNumber != null) {
      overrideTargets.add(target);
    }
  }

  if (defaultTarget == null && overrideTargets.isEmpty) {
    return null;
  }

  String formatSingle(WorkoutSetExerciseTargetDto target) {
    final unitLabel = units == Units.imperial ? 'lb' : 'kg';
    final displayWeight = units == Units.imperial
        ? Converters.gramsToLbs(target.targetWeight!)
        : Converters.gramsToKg(target.targetWeight!);
    final weightStr = Formatters.formatWeight(displayWeight);
    return '$weightStr $unitLabel × ${target.targetReps!}';
  }

  if (defaultTarget != null) {
    final base = formatSingle(defaultTarget);
    if (overrideTargets.isEmpty) {
      return base;
    }
    final count = overrideTargets.length;
    return '$base (+$count ${count == 1 ? 'override' : 'overrides'})';
  }

  if (overrideTargets.length == 1) {
    final only = overrideTargets.first;
    return 'Set ${only.setNumber}: ${formatSingle(only)}';
  }

  return '${overrideTargets.length} set targets';
}

Units resolveProfileUnits(BuildContext context) {
  try {
    return context.select<ProfileCubit, Units>(
      (cubit) => cubit.state.system?.units ?? Units.metric,
    );
  } on ProviderNotFoundException {
    return Units.metric;
  }
}

String formatResolvedTarget(
  ResolvedWorkoutSetExerciseTarget target, {
  required Units units,
}) {
  final targetWeight = target.targetWeight;
  if (targetWeight == null) {
    return '${target.targetReps} reps';
  }
  final unitLabel = units == Units.imperial ? 'lb' : 'kg';
  final displayWeight = units == Units.imperial
      ? Converters.gramsToLbs(targetWeight)
      : Converters.gramsToKg(targetWeight);
  final weightStr = Formatters.formatWeight(displayWeight);
  return '$weightStr $unitLabel × ${target.targetReps}';
}

bool isTargetMet({
  required ResolvedWorkoutSetExerciseTarget target,
  required int actualWeightGrams,
  required int actualReps,
  required ExerciseWeightProgress weightProgress,
}) {
  if (actualReps < target.targetReps) return false;
  final targetWeight = target.targetWeight;
  if (targetWeight == null) return true;
  return weightProgress == ExerciseWeightProgress.negative
      ? actualWeightGrams <= targetWeight
      : actualWeightGrams >= targetWeight;
}
