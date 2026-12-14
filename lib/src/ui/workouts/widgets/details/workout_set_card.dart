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

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../exercises/screens/exercise_detail_screen.dart';
import './editors/exercise_target_editor_data.dart';

class WorkoutSetCard extends StatelessWidget {
  final WorkoutSetDto set;
  final int setNumber;
  final bool isSelected;
  final Units units;

  const WorkoutSetCard({
    super.key,
    required this.set,
    required this.setNumber,
    this.isSelected = false,
    this.units = Units.metric,
  });

  String _formatRest() {
    final baseRest = Converters.formatDuration(set.recommendedRestSecs);
    if (set.maxRestSecs != null && set.maxRestSecs! > set.recommendedRestSecs) {
      return '$baseRest-${Converters.formatDuration(set.maxRestSecs!)}';
    }
    return baseRest;
  }

  String _formatRounds() {
    if (set.maxSets != null && set.maxSets! > set.minSets) {
      return '${set.minSets}–${set.maxSets}×';
    }
    return '${set.minSets}×';
  }

  String _formatReps(WorkoutSetExerciseDto exercise) {
    if (exercise.toMaxReps) {
      return '${exercise.minReps}-MAX reps';
    }
    if (exercise.maxReps != null && exercise.maxReps! > exercise.minReps) {
      return '${exercise.minReps}–${exercise.maxReps} reps';
    }
    return '${exercise.minReps} reps';
  }

  String _formatRoundsAndReps(WorkoutSetExerciseDto exercise) {
    final rounds = set.maxSets != null && set.maxSets! > set.minSets
        ? '${set.minSets}–${set.maxSets}'
        : '${set.minSets}';
    final reps = exercise.toMaxReps
        ? '${exercise.minReps}-MAX'
        : exercise.maxReps != null && exercise.maxReps! > exercise.minReps
        ? '${exercise.minReps}–${exercise.maxReps}'
        : '${exercise.minReps}';
    return '$rounds×$reps';
  }

  Widget _buildIconLabel(
    BuildContext context, {
    required IconData icon,
    required String text,
    Color? textColor,
    FontWeight? fontWeight,
  }) {
    final sizes = context.appSizes;
    final mutedColor = context.appTheme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: sizes.mediumSmallFontSize, color: mutedColor),
        Text(
          ' $text',
          style: TextStyle(
            fontSize: sizes.fontSize,
            fontWeight: fontWeight,
            color: textColor ?? mutedColor,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isStandardSingle =
        set.setType == WorkoutSetType.standard &&
        (set.exercises?.length ?? 0) == 1;

    if (isStandardSingle) {
      return _buildStandardSingleCard(context, set.exercises!.first);
    }

    return _buildStackedCard(context);
  }

  Widget _buildStandardSingleCard(
    BuildContext context,
    WorkoutSetExerciseDto exercise,
  ) {
    final theme = context.appTheme;
    final colors = theme.colorScheme;
    final sizes = context.appSizes;
    final mutedColor = colors.onSurfaceVariant;
    final roundsAndReps = _formatRoundsAndReps(exercise);
    final rest = _formatRest();
    final hasDifficulty = exercise.difficulty != null;
    final hasOptions = exercise.options != null && exercise.options!.isNotEmpty;
    final targetSummary = formatExerciseTargetsSummary(
      exercise.targets,
      primaryExerciseId: exercise.exerciseId,
      units: units,
    );

    return AppCard(
      borderColor: isSelected ? theme.primaryColor : null,
      borderWidth: 1.5,
      onTap: () {
        context.push(
          ExerciseDetailScreen.location(
            exercise.exerciseId,
            type: ExerciseType.strength,
          ),
        );
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AppDetailNumber(number: setNumber, large: true),
          SizedBox(width: sizes.spacing),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.quarterSpacing,
                  children: [
                    SetTypeBadge(setType: set.setType),
                    Text(
                      exercise.exercise?.name ?? 'Unknown Exercise',
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    _buildIconLabel(
                      context,
                      icon: Icons.repeat,
                      text: roundsAndReps,
                    ),
                    _buildIconLabel(
                      context,
                      icon: Icons.timer_outlined,
                      text: rest,
                    ),
                  ],
                ),
                if (hasDifficulty || hasOptions || targetSummary != null) ...[
                  SizedBox(height: sizes.quarterSpacing),
                  _SetExerciseSubtitle(
                    setExercise: exercise,
                    targetSummary: targetSummary,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: sizes.halfSpacing),
          Icon(
            Icons.chevron_right,
            size: sizes.compactIconSize,
            color: mutedColor,
          ),
        ],
      ),
    );
  }

  Widget _buildStackedCard(BuildContext context) {
    final theme = context.appTheme;
    final colors = theme.colorScheme;
    final sizes = context.appSizes;
    final mutedColor = colors.onSurfaceVariant;
    final rounds = _formatRounds();
    final rest = _formatRest();
    final exercises = set.exercises ?? const <WorkoutSetExerciseDto>[];
    final showStepLabels = exercises.length > 1;

    final isLettered =
        set.setType == WorkoutSetType.superSet ||
        set.setType == WorkoutSetType.giant ||
        set.setType == WorkoutSetType.circuit;

    return AppCard(
      borderColor: isSelected ? theme.primaryColor : null,
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AppDetailNumber(number: setNumber, large: true),
              SizedBox(width: sizes.spacing),
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.quarterSpacing,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: sizes.halfSpacing,
                      runSpacing: sizes.quarterSpacing,
                      children: [
                        SetTypeBadge(setType: set.setType),
                        _buildIconLabel(
                          context,
                          icon: Icons.repeat,
                          text: rounds,
                          textColor: colors.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ],
                    ),
                    _buildIconLabel(
                      context,
                      icon: Icons.timer_outlined,
                      text: rest,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppDivider(color: colors.outlineVariant.withValues(alpha: 0.5)),
          SizedBox(height: sizes.quarterSpacing),
          if (exercises.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: sizes.halfSpacing),
              child: Text(
                'No exercises in this block',
                style: TextStyle(
                  color: mutedColor,
                  fontStyle: FontStyle.italic,
                  fontSize: sizes.fontSize,
                ),
              ),
            )
          else
            ...exercises.asMap().entries.map((entry) {
              final exIndex = entry.key;
              final setExercise = entry.value;
              final label = showStepLabels
                  ? (isLettered
                        ? String.fromCharCode(65 + exIndex)
                        : '${exIndex + 1}')
                  : null;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (exIndex > 0)
                    Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: sizes.quarterSpacing,
                      ),
                      child: AppDivider(
                        color: colors.outlineVariant.withValues(alpha: 0.35),
                      ),
                    ),
                  _StackedExerciseRow(
                    label: label,
                    setExercise: setExercise,
                    repsText: _formatReps(setExercise),
                    units: units,
                  ),
                ],
              );
            }),
        ],
      ),
    );
  }
}

class _StackedExerciseRow extends StatelessWidget {
  final String? label;
  final WorkoutSetExerciseDto setExercise;
  final String repsText;
  final Units units;

  const _StackedExerciseRow({
    required this.label,
    required this.setExercise,
    required this.repsText,
    required this.units,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = theme.colorScheme;
    final sizes = context.appSizes;
    final mutedColor = colors.onSurfaceVariant;
    final hasDifficulty = setExercise.difficulty != null;
    final hasOptions =
        setExercise.options != null && setExercise.options!.isNotEmpty;
    final targetSummary = formatExerciseTargetsSummary(
      setExercise.targets,
      primaryExerciseId: setExercise.exerciseId,
      units: units,
    );

    return InkWell(
      onTap: () {
        context.push(
          ExerciseDetailScreen.location(
            setExercise.exerciseId,
            type: ExerciseType.strength,
          ),
        );
      },
      child: Padding(
        padding: EdgeInsets.symmetric(
          vertical: sizes.halfSpacing,
          horizontal: sizes.quarterSpacing,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (label != null) ...[
              Container(
                width: sizes.fontSize * 1.5,
                height: sizes.fontSize * 1.5,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Text(
                  label!,
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: sizes.halfSpacing,
                    runSpacing: sizes.quarterSpacing,
                    children: [
                      Text(
                        setExercise.exercise?.name ?? 'Unknown Exercise',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      Text(
                        repsText,
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w500,
                          color: mutedColor,
                        ),
                      ),
                    ],
                  ),
                  if (hasDifficulty || hasOptions || targetSummary != null) ...[
                    SizedBox(height: sizes.quarterSpacing),
                    _SetExerciseSubtitle(
                      setExercise: setExercise,
                      targetSummary: targetSummary,
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: sizes.halfSpacing),
            Icon(
              Icons.chevron_right,
              size: sizes.compactIconSize,
              color: mutedColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _SetExerciseSubtitle extends StatelessWidget {
  final WorkoutSetExerciseDto setExercise;
  final String? targetSummary;

  const _SetExerciseSubtitle({required this.setExercise, this.targetSummary});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final hasTargets = targetSummary != null;
    final hasDifficulty = setExercise.difficulty != null;
    final hasOptions =
        setExercise.options != null && setExercise.options!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasTargets) _buildTargets(context, targetSummary!),
        if (hasTargets && (hasDifficulty || hasOptions))
          SizedBox(height: sizes.quarterSpacing),
        if (hasDifficulty) _buildDifficulty(context),
        if (hasDifficulty && hasOptions) SizedBox(height: sizes.quarterSpacing),
        if (hasOptions) _buildOptions(context),
      ],
    );
  }

  Widget _buildTargets(BuildContext context, String summary) {
    final sizes = context.appSizes;
    final color = context.appColors.primaryEmphasis;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.track_changes,
          size: sizes.mediumSmallFontSize,
          color: color,
        ),
        SizedBox(width: sizes.quarterSpacing),
        Flexible(
          child: Text(
            summary,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDifficulty(BuildContext context) {
    final sizes = context.appSizes;
    final color = context.appColors.danger;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.bolt, size: sizes.mediumSmallFontSize, color: color),
        SizedBox(width: sizes.quarterSpacing),
        Flexible(
          child: Text(
            '${setExercise.difficulty!.value} ${setExercise.difficulty!.type.value}',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptions(BuildContext context) {
    final sizes = context.appSizes;
    final color = context.appTheme.colorScheme.onSurfaceVariant;
    final optionNames = setExercise.options!
        .map((option) => option.exercise?.name ?? 'Unknown')
        .join(', ');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: sizes.quarterSpacing / 2),
          child: Icon(
            Icons.swap_horiz,
            size: sizes.mediumSmallFontSize,
            color: color,
          ),
        ),
        SizedBox(width: sizes.quarterSpacing),
        Expanded(
          child: Text(
            optionNames,
            style: TextStyle(fontSize: sizes.smallFontSize, color: color),
          ),
        ),
      ],
    );
  }
}
