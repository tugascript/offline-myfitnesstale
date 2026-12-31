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

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../core/utils/converters.dart';
import './complex_set_editor_data.dart';

/// Synchronizes exercise identity and alternatives from step 1 onto all
/// subsequent steps when [setData.setType] shares a single exercise (drop /
/// pyramid sets), clearing stale targets on any step whose exercise changed.
void syncSharedExercise(ComplexSetEditorData setData) {
  if (!setData.setType.sharesSingleExercise || setData.exercises.length <= 1) {
    return;
  }
  final first = setData.exercises.first;
  for (int i = 1; i < setData.exercises.length; i++) {
    final step = setData.exercises[i];
    if (step.exerciseId != null &&
        step.exerciseId != first.exerciseId &&
        step.targets.isNotEmpty) {
      step.targets = [];
      step.targetsModified = true;
    }
    step.exerciseId = first.exerciseId;
    step.exerciseName = first.exerciseName;
    step.exerciseMuscleGroup = first.exerciseMuscleGroup;
    step.alternativeExercises = Set<AlternativeExerciseData>.from(
      first.alternativeExercises,
    );
  }
}

/// Returns `true` when [group] is a valid single-exercise group (`standard`
/// with exactly 1 assigned exercise, or `drop`/`pyramid` where every step
/// shares the same non-null primary exercise).
bool isCloneableSingleExerciseGroup(ComplexSetEditorData group) {
  if (group.exercises.isEmpty) return false;
  final firstId = group.exercises.first.exerciseId;
  if (firstId == null) return false;
  if (group.setType == WorkoutSetType.standard) {
    return group.exercises.length == 1;
  }
  if (group.setType.sharesSingleExercise) {
    return group.exercises.every((step) => step.exerciseId == firstId);
  }
  return false;
}

/// Clones [templateGroups] once per strength exercise in [exercises], clearing
/// database/internal IDs, exercise-specific targets, and alternatives on every
/// step unconditionally.
List<ComplexSetEditorData> cloneGroupsForExercises({
  required List<ComplexSetEditorData> templateGroups,
  required List<ExerciseDto> exercises,
}) {
  if (templateGroups.any((g) => !isCloneableSingleExerciseGroup(g))) {
    throw ArgumentError(
      'All template groups must be valid single-exercise groups.',
    );
  }
  if (exercises.any((e) => e.type != ExerciseType.strength)) {
    throw ArgumentError('Target exercises must be strength exercises.');
  }
  final cloned = <ComplexSetEditorData>[];
  for (final exercise in exercises) {
    final muscleGroup = exercise
        .getDetails<StrengthExerciseDetails>()
        ?.muscleGroup;
    for (final template in templateGroups) {
      final copy = template.copy(clearIds: true);
      for (final step in copy.exercises) {
        step.exerciseId = exercise.id;
        step.exerciseName = exercise.name;
        step.exerciseMuscleGroup = muscleGroup;
        step.alternativeExercises = {};
        step.targets = [];
        step.targetsModified = true;
      }
      cloned.add(copy);
    }
  }
  return cloned;
}

/// Returns the contiguous range of indices around [anchorIndex] whose groups
/// are cloneable single-exercise groups sharing the same primary `exerciseId`.
List<int> findAdjacentSameExerciseGroupIndices(
  List<ComplexSetEditorData> groups,
  int anchorIndex,
) {
  if (anchorIndex < 0 || anchorIndex >= groups.length) {
    return const [];
  }
  final anchor = groups[anchorIndex];
  if (!isCloneableSingleExerciseGroup(anchor)) {
    return const [];
  }
  final exerciseId = anchor.exercises.first.exerciseId;
  var start = anchorIndex;
  while (start > 0) {
    final prev = groups[start - 1];
    if (!isCloneableSingleExerciseGroup(prev) ||
        prev.exercises.first.exerciseId != exerciseId) {
      break;
    }
    start--;
  }
  var end = anchorIndex;
  while (end + 1 < groups.length) {
    final next = groups[end + 1];
    if (!isCloneableSingleExerciseGroup(next) ||
        next.exercises.first.exerciseId != exerciseId) {
      break;
    }
    end++;
  }
  return [for (int i = start; i <= end; i++) i];
}

/// Returns default drop-set reduction percentages of exact length [dropCount].
List<double> defaultDropPercents(int dropCount) {
  if (dropCount <= 0) return const [];
  return [
    for (int i = 0; i < dropCount; i++)
      i == 0
          ? 20.0
          : i == 1
          ? 15.0
          : 10.0,
  ];
}

/// Computes target weights in grams for a drop set: index 0 is the clamped
/// exact [workingWeightGrams], followed by one rounded weight per entry in
/// [dropPercents] (`0.5 kg` metric / `1.0 lb` imperial).
///
/// When [compounding] is `true`, each drop reduces the previous step's weight.
/// When `false`, drop percentages accumulate cumulatively off the working set.
List<int> computeDropWeightsGrams({
  required int workingWeightGrams,
  required List<double> dropPercents,
  required Units units,
  required bool compounding,
}) {
  final safeWorking = workingWeightGrams < 0 ? 0 : workingWeightGrams;
  final result = <int>[safeWorking];
  if (dropPercents.isEmpty) {
    return result;
  }

  final isImperial = units == Units.imperial;
  final workingDisplay = isImperial
      ? (Converters.gramsToLbs(safeWorking) * 100).round() / 100.0
      : Converters.gramsToKg(safeWorking);

  double roundToGrid(double value) {
    if (value <= 0) return 0.0;
    return isImperial
        ? (value + 1e-9).roundToDouble()
        : ((value * 2.0) + 1e-9).round() / 2.0;
  }

  int toGrams(double displayValue) {
    if (displayValue <= 0) return 0;
    return isImperial
        ? Converters.lbsToGrams(displayValue)
        : Converters.kgToGrams(displayValue);
  }

  var currentDisplay = workingDisplay;
  var cumulativePct = 0.0;

  for (final rawPct in dropPercents) {
    final pct = rawPct.isFinite ? rawPct.clamp(0.0, 100.0) : 0.0;
    final double nextRaw;
    if (compounding) {
      nextRaw = currentDisplay * (100.0 - pct) / 100.0;
    } else {
      cumulativePct = (cumulativePct + pct).clamp(0.0, 100.0);
      nextRaw = workingDisplay * (100.0 - cumulativePct) / 100.0;
    }
    final rounded = roundToGrid(nextRaw);
    currentDisplay = rounded;
    result.add(toGrams(rounded));
  }

  return result;
}
