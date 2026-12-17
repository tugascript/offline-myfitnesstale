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

import '../../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';

enum ActiveTargetMatchStatus { onTarget, exceeded, below }

final class ActiveTargetEvaluation {
  final ActiveTargetMatchStatus status;
  final String statusLabel;
  final bool matchesExactly;

  const ActiveTargetEvaluation({
    required this.status,
    required this.statusLabel,
    required this.matchesExactly,
  });
}

String _formatWeightDelta(int deltaGrams, Units units) {
  final absGrams = deltaGrams.abs();
  final unitLabel = units == Units.imperial ? 'lb' : 'kg';
  final display = units == Units.imperial
      ? Converters.gramsToLbs(absGrams)
      : Converters.gramsToKg(absGrams);
  return '${Formatters.formatWeight(display)} $unitLabel';
}

ActiveTargetEvaluation evaluateStrengthTarget({
  required ResolvedWorkoutSetExerciseTarget target,
  required int weightGrams,
  required int reps,
  required ExerciseWeightProgress weightProgress,
  required Units units,
}) {
  final repDelta = reps - target.targetReps;
  final targetWeight = target.targetWeight;

  if (targetWeight == null) {
    if (repDelta == 0) {
      return const ActiveTargetEvaluation(
        status: ActiveTargetMatchStatus.onTarget,
        statusLabel: 'On target',
        matchesExactly: true,
      );
    }
    if (repDelta > 0) {
      return ActiveTargetEvaluation(
        status: ActiveTargetMatchStatus.exceeded,
        statusLabel: '+$repDelta reps',
        matchesExactly: false,
      );
    }
    return ActiveTargetEvaluation(
      status: ActiveTargetMatchStatus.below,
      statusLabel: '$repDelta reps',
      matchesExactly: false,
    );
  }

  final weightDelta = weightGrams - targetWeight;
  final matchesExactly = weightDelta == 0 && repDelta == 0;
  if (matchesExactly) {
    return const ActiveTargetEvaluation(
      status: ActiveTargetMatchStatus.onTarget,
      statusLabel: 'On target',
      matchesExactly: true,
    );
  }

  if (weightProgress == ExerciseWeightProgress.negative) {
    // Assisted exercise: less assistance weight is stronger performance.
    if (weightDelta > 0) {
      return ActiveTargetEvaluation(
        status: ActiveTargetMatchStatus.below,
        statusLabel: '+${_formatWeightDelta(weightDelta, units)}',
        matchesExactly: false,
      );
    }
    if (repDelta < 0) {
      return ActiveTargetEvaluation(
        status: ActiveTargetMatchStatus.below,
        statusLabel: '$repDelta reps',
        matchesExactly: false,
      );
    }
    if (weightDelta < 0) {
      return ActiveTargetEvaluation(
        status: ActiveTargetMatchStatus.exceeded,
        statusLabel: '-${_formatWeightDelta(weightDelta, units)}',
        matchesExactly: false,
      );
    }
    return ActiveTargetEvaluation(
      status: ActiveTargetMatchStatus.exceeded,
      statusLabel: '+$repDelta reps',
      matchesExactly: false,
    );
  }

  if (weightDelta < 0) {
    return ActiveTargetEvaluation(
      status: ActiveTargetMatchStatus.below,
      statusLabel: '-${_formatWeightDelta(weightDelta, units)}',
      matchesExactly: false,
    );
  }
  if (repDelta < 0) {
    return ActiveTargetEvaluation(
      status: ActiveTargetMatchStatus.below,
      statusLabel: '$repDelta reps',
      matchesExactly: false,
    );
  }
  if (weightDelta > 0) {
    return ActiveTargetEvaluation(
      status: ActiveTargetMatchStatus.exceeded,
      statusLabel: '+${_formatWeightDelta(weightDelta, units)}',
      matchesExactly: false,
    );
  }
  return ActiveTargetEvaluation(
    status: ActiveTargetMatchStatus.exceeded,
    statusLabel: '+$repDelta reps',
    matchesExactly: false,
  );
}

ActiveTargetEvaluation evaluateCardioTarget({
  required int targetQuantity,
  required int currentQuantity,
  required CardioBaseMode mode,
  String? unit,
}) {
  final delta = currentQuantity - targetQuantity;
  if (delta == 0) {
    return const ActiveTargetEvaluation(
      status: ActiveTargetMatchStatus.onTarget,
      statusLabel: 'On target',
      matchesExactly: true,
    );
  }
  if (mode == CardioBaseMode.time) {
    final formatted = Converters.formatDuration(delta.abs());
    return ActiveTargetEvaluation(
      status: delta > 0
          ? ActiveTargetMatchStatus.exceeded
          : ActiveTargetMatchStatus.below,
      statusLabel: delta > 0 ? '+$formatted' : '-$formatted',
      matchesExactly: false,
    );
  }
  final trimmedUnit = unit?.trim();
  final suffix = trimmedUnit != null && trimmedUnit.isNotEmpty
      ? ' $trimmedUnit'
      : '';
  return ActiveTargetEvaluation(
    status: delta > 0
        ? ActiveTargetMatchStatus.exceeded
        : ActiveTargetMatchStatus.below,
    statusLabel: delta > 0 ? '+$delta$suffix' : '$delta$suffix',
    matchesExactly: false,
  );
}
