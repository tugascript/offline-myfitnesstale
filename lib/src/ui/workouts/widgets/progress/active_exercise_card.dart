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

import '../../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../common/common.dart';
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
  final WorkoutSetType? setType;
  final bool canChangeExercise;
  final bool isLoading;
  final VoidCallback? onChangeExercise;
  final String? targetText;
  final bool showTargetBadge;
  final PictureDto? picture;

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
    this.setType,
    this.canChangeExercise = false,
    this.isLoading = false,
    this.onChangeExercise,
    this.targetText,
    this.showTargetBadge = true,
    this.picture,
  });

  String _formatRepsLabel() {
    if (toMaxReps) return '$minReps–MAX reps';
    if (maxReps != null && maxReps != minReps) {
      return '$minReps–$maxReps reps';
    }
    return '$minReps reps';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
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
                  if (setType != null && setType != WorkoutSetType.standard)
                    SetTypeBadge(setType: setType!, isCompact: true),
                  Text(
                    'Set $currentSet of $minSets${maxSets != null ? '-$maxSets' : ''}',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
              if (exercises > 1)
                Text(
                  'Exercise $currentExercise of $exercises',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.textMuted,
                  ),
                ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          if (AppPicture.hasValidPicture(picture) &&
              picture!.storage != PictureStorage.network) ...[
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: sizes.mediaMaxHeight * 0.55,
              ),
              child: AppPicture(
                picture: picture!,
                compactFallback: true,
                cacheHeight: 240,
                allowNetwork: false,
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              Text(
                exerciseName,
                style: TextStyle(
                  fontSize: sizes.titleFontSize,
                  color: colors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (canChangeExercise && onChangeExercise != null)
                AppTextButton(
                  isLoading: isLoading,
                  isDense: true,
                  isSecondary: true,
                  icon: Icons.swap_horiz,
                  label: 'Change exercise',
                  onPressed: onChangeExercise,
                ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.quarterSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _PrescriptionItem(icon: Icons.repeat, label: _formatRepsLabel()),
              if (recommendedRestSecs > 0)
                _PrescriptionItem(
                  icon: Icons.timer_outlined,
                  label:
                      'Rest ${Formatters.formatDuration(recommendedRestSecs)}${maxRestSecs != null ? '–${Formatters.formatDuration(maxRestSecs!)}' : ''}',
                ),
              if (difficulty != null)
                _PrescriptionItem(
                  icon: Icons.bolt,
                  label:
                      difficulty!.type == WorkoutSetExerciseDifficultyType.rmp
                      ? '${difficulty!.value}% ${difficulty!.type.value}'
                      : '${difficulty!.value} ${difficulty!.type.value}',
                ),
            ],
          ),
          if (showTargetBadge && targetText != null) ...[
            SizedBox(height: sizes.halfSpacing),
            Align(
              alignment: Alignment.centerLeft,
              child: AppBadge(
                label: 'Target: $targetText',
                icon: Icons.track_changes,
                color: colors.primaryEmphasis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PrescriptionItem extends StatelessWidget {
  final IconData icon;
  final String label;

  const _PrescriptionItem({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: sizes.iconXs, color: colors.textSubtle),
        SizedBox(width: sizes.quarterSpacing),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
