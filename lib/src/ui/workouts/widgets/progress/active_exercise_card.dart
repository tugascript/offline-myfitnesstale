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

import 'package:material_ui/material_ui.dart';

import '../../../../data/utils/json_data.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';

class ActiveExerciseCard extends StatelessWidget {
  final int minSets;
  final int? maxSets;
  final int currentSet;
  final int exercises;
  final int currentExercise;
  final int minReps;
  final int? maxReps;
  final bool toMaxReps;
  final String exerciseName;
  final int recommendedRestSecs;
  final int? maxRestSecs;
  final WorkoutSetExerciseDifficulty? difficulty;
  final bool canChangeExercise;
  final bool isLoading;
  final VoidCallback? onChangeExercise;
  final String? targetText;

  const ActiveExerciseCard({
    super.key,
    required this.minSets,
    required this.maxSets,
    required this.currentSet,
    required this.exercises,
    required this.currentExercise,
    required this.minReps,
    required this.maxReps,
    required this.toMaxReps,
    required this.exerciseName,
    required this.recommendedRestSecs,
    required this.maxRestSecs,
    required this.difficulty,
    this.canChangeExercise = false,
    this.isLoading = false,
    this.onChangeExercise,
    this.targetText,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: sizes.spacing,
              runSpacing: sizes.quarterSpacing,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.repeat, size: sizes.iconSm),
                    Flexible(
                      child: Text(
                        ' Set $currentSet of $minSets${maxSets != null ? '-$maxSets' : ''}',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fitness_center, size: sizes.iconSm),
                    Flexible(
                      child: Text(
                        ' Exercise $currentExercise of $exercises',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$minReps${toMaxReps
                    ? '-MAX '
                    : maxReps != null
                    ? '-$maxReps '
                    : ' '}x ',
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.w600,
                  color: colors.textSubtle,
                ),
              ),
              Flexible(
                child: Text(
                  exerciseName,
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ),
            ],
          ),
          if (targetText != null) ...[
            SizedBox(height: sizes.halfSpacing),
            Center(
              child: AppBadge(
                label: 'Target: $targetText',
                icon: Icons.track_changes,
                color: colors.primaryEmphasis,
              ),
            ),
          ],
          if (canChangeExercise && onChangeExercise != null) ...[
            SizedBox(height: sizes.halfSpacing),
            Center(
              child: AppTextButton(
                isLoading: isLoading,
                isDense: true,
                isSecondary: true,
                icon: Icons.swap_horiz,
                label: 'Change exercise',
                onPressed: onChangeExercise,
              ),
            ),
          ],
          SizedBox(height: sizes.spacing),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: sizes.spacing,
              runSpacing: sizes.quarterSpacing,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer,
                      size: sizes.iconSm,
                      color: theme.colorScheme.onSurface,
                    ),
                    Flexible(
                      child: Text(
                        ' Rest: ${Formatters.formatDuration(recommendedRestSecs)}${maxRestSecs != null ? '-${Formatters.formatDuration(maxRestSecs!)}' : ''}',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                if (difficulty != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt, size: sizes.iconSm),
                      Flexible(
                        child: Text(
                          ' Difficulty: ${difficulty!.value} ${difficulty!.type.value}',
                          style: TextStyle(
                            fontSize: sizes.fontSize,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
