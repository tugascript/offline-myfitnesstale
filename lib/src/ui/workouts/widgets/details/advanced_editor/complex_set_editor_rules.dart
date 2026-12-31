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

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../core/utils/converters.dart';
import './complex_set_editor_data.dart';

/// Unique primary exercise extracted from selected workout set groups for
/// clone-and-swap mapping.
final class CloneSourceExercise extends Equatable {
  final int exerciseId;
  final String name;
  final MuscleGroup? muscleGroup;

  const CloneSourceExercise({
    required this.exerciseId,
    required this.name,
    this.muscleGroup,
  });

  @override
  List<Object?> get props => [exerciseId, name, muscleGroup];
}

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

Iterable<ComplexSetExerciseEditorData> _effectiveSteps(
  ComplexSetEditorData group,
) => group.setType.sharesSingleExercise
    ? group.exercises.take(1)
    : group.exercises;

void _stripSelfAlternatives(ComplexSetExerciseEditorData step) {
  if (step.exerciseId == null || step.alternativeExercises.isEmpty) return;
  step.alternativeExercises = step.alternativeExercises
      .where((alt) => alt.id != step.exerciseId)
      .toSet();
}

ComplexSetEditorData _normalizeTemplateForClone(ComplexSetEditorData template) {
  final copy = template.copy(clearIds: true);
  syncSharedExercise(copy);
  for (final step in copy.exercises) {
    _stripSelfAlternatives(step);
  }
  return copy;
}

void _applyExerciseToStep(
  ComplexSetExerciseEditorData step,
  ExerciseDto exercise, {
  required bool clearTargetsAndAlternatives,
}) {
  step.exerciseId = exercise.id;
  step.exerciseName = exercise.name;
  step.exerciseMuscleGroup = exercise
      .getDetails<StrengthExerciseDetails>()
      ?.muscleGroup;
  if (clearTargetsAndAlternatives) {
    step.alternativeExercises = {};
    step.targets = [];
  } else {
    _stripSelfAlternatives(step);
  }
  step.targetsModified = true;
}

List<ComplexSetEditorData> _applyReplacementMap(
  List<ComplexSetEditorData> templateGroups,
  Map<int, ExerciseDto> replacementsBySourceId,
) {
  final normalized = cloneGroupsWithSameExercises(templateGroups);
  for (final copy in normalized) {
    for (final step in copy.exercises) {
      final originalId = step.exerciseId;
      final replacement = originalId == null
          ? null
          : replacementsBySourceId[originalId];
      if (replacement != null) {
        _applyExerciseToStep(
          step,
          replacement,
          clearTargetsAndAlternatives: replacement.id != originalId,
        );
      }
    }
    syncSharedExercise(copy);
  }
  return normalized;
}

/// Returns `true` when [groups] is non-empty and every group has at least one
/// step with an assigned primary exercise (checking step 1 for shared-exercise
/// types after normalization, and every step otherwise).
bool canCloneToDifferentExercises(List<ComplexSetEditorData> groups) =>
    groups.isNotEmpty &&
    groups.every(
      (group) =>
          group.exercises.isNotEmpty &&
          _effectiveSteps(group).every((step) => step.exerciseId != null),
    );

/// Extracts unique primary exercises from [groups] in first-seen order without
/// copying, matching shared-exercise normalization and backfilling non-null
/// name/muscle group metadata when available.
List<CloneSourceExercise> extractCloneSourceExercises(
  List<ComplexSetEditorData> groups,
) {
  final seen = <int, ({String? name, MuscleGroup? muscleGroup})>{};
  for (final group in groups) {
    for (final step in _effectiveSteps(group)) {
      final id = step.exerciseId;
      if (id == null) continue;
      final trimmedName = step.exerciseName?.trim();
      final stepName = (trimmedName != null && trimmedName.isNotEmpty)
          ? trimmedName
          : null;
      final existing = seen[id];
      seen[id] = (
        name: existing?.name ?? stepName,
        muscleGroup: existing?.muscleGroup ?? step.exerciseMuscleGroup,
      );
    }
  }
  return [
    for (final entry in seen.entries)
      CloneSourceExercise(
        exerciseId: entry.key,
        name: entry.value.name ?? 'Exercise #${entry.key}',
        muscleGroup: entry.value.muscleGroup,
      ),
  ];
}

/// Clones [templateGroups] keeping the same exercises, targets (with
/// `targetsModified = true`), and sanitized alternatives while clearing IDs.
List<ComplexSetEditorData> cloneGroupsWithSameExercises(
  List<ComplexSetEditorData> templateGroups,
) {
  return [
    for (final template in templateGroups) _normalizeTemplateForClone(template),
  ];
}

/// Clones single-source [templateGroups] once per strength exercise in
/// [exercises]. Keeps targets and sanitized alternatives when an exercise ID
/// matches the original step; clears them when the exercise changed.
List<ComplexSetEditorData> cloneGroupsForExercises({
  required List<ComplexSetEditorData> templateGroups,
  required List<ExerciseDto> exercises,
}) {
  if (!canCloneToDifferentExercises(templateGroups)) {
    throw ArgumentError(
      'All template groups must have assigned exercises to clone.',
    );
  }
  final sources = extractCloneSourceExercises(templateGroups);
  if (sources.length != 1) {
    throw ArgumentError(
      'Template groups must share exactly one unique source exercise.',
    );
  }
  if (exercises.any((e) => e.type != ExerciseType.strength)) {
    throw ArgumentError('Target exercises must be strength exercises.');
  }
  final sourceId = sources.single.exerciseId;
  return [
    for (final exercise in exercises)
      ..._applyReplacementMap(templateGroups, {sourceId: exercise}),
  ];
}

/// Clones [templateGroups] applying [replacementsBySourceId] once per step
/// against each step's original `exerciseId` (preventing swap/chain
/// corruption). Clears targets and alternatives only on changed slots.
List<ComplexSetEditorData> cloneGroupsWithExerciseMapping({
  required List<ComplexSetEditorData> templateGroups,
  required Map<int, ExerciseDto> replacementsBySourceId,
}) {
  if (!canCloneToDifferentExercises(templateGroups)) {
    throw ArgumentError(
      'All template groups must have assigned exercises to clone.',
    );
  }
  if (replacementsBySourceId.values.any(
    (e) => e.type != ExerciseType.strength,
  )) {
    throw ArgumentError('Target exercises must be strength exercises.');
  }
  return _applyReplacementMap(templateGroups, replacementsBySourceId);
}

const double _firstDropPercent = 20.0;
const double _secondDropPercent = 15.0;
const double _subsequentDropPercent = 10.0;

/// Returns default drop-set reduction percentages of exact length [dropCount].
List<double> defaultDropPercents(int dropCount) {
  if (dropCount <= 0) return const [];
  return [
    for (int i = 0; i < dropCount; i++)
      i == 0
          ? _firstDropPercent
          : i == 1
          ? _secondDropPercent
          : _subsequentDropPercent,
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

  double floorToGrid(double value) {
    if (value <= 0) return 0.0;
    return isImperial
        ? (value + 1e-9).floorToDouble()
        : ((value * 2.0) + 1e-9).floor() / 2.0;
  }

  int toGrams(double displayValue) {
    if (displayValue <= 0) return 0;
    return isImperial
        ? Converters.lbsToGrams(displayValue)
        : Converters.kgToGrams(displayValue);
  }

  var currentDisplay = workingDisplay;
  var previousDisplay = workingDisplay;
  var previousGrams = safeWorking;
  var cumulativePct = 0.0;

  for (final rawPct in dropPercents) {
    final pct = rawPct.isFinite ? rawPct.clamp(0.0, 100.0) : 0.0;
    if (pct == 0.0 && compounding) {
      result.add(previousGrams);
      continue;
    }
    final double nextRaw;
    if (compounding) {
      nextRaw = currentDisplay * (100.0 - pct) / 100.0;
    } else {
      cumulativePct = (cumulativePct + pct).clamp(0.0, 100.0);
      if (cumulativePct == 0.0) {
        result.add(safeWorking);
        continue;
      }
      nextRaw = workingDisplay * (100.0 - cumulativePct) / 100.0;
    }
    var rounded = roundToGrid(nextRaw);
    var grams = toGrams(rounded);
    if (grams > previousGrams) {
      rounded = floorToGrid(previousDisplay);
      grams = toGrams(rounded);
      if (grams > previousGrams) {
        grams = previousGrams;
      }
    }
    currentDisplay = rounded;
    previousDisplay = rounded;
    previousGrams = grams;
    result.add(grams);
  }

  return result;
}
