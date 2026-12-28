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

import '../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

class WorkoutHeaderCard extends StatelessWidget {
  final WorkoutDto workoutDto;
  final IconData? actionButtonIcon;
  final String? actionButtonTooltip;
  final VoidCallback actionButtonPress;

  const WorkoutHeaderCard({
    super.key,
    required this.workoutDto,
    this.actionButtonIcon,
    this.actionButtonTooltip,
    required this.actionButtonPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CreatedByIcon(createdBy: workoutDto.createdBy),
              Expanded(
                child: Wrap(
                  spacing: sizes.spacing,
                  runSpacing: sizes.halfSpacing,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DifficultyBadge(difficulty: workoutDto.difficulty),
                    Text(
                      'Version ${workoutDto.version}',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (actionButtonIcon == null)
                FavoriteIconButton(
                  key: const ValueKey('workout-favorite'),
                  isFavorite: workoutDto.isFavorite,
                  onFavoriteToggle: actionButtonPress,
                )
              else
                AppIconButton(
                  key: const ValueKey('workout-header-edit'),
                  icon: actionButtonIcon!,
                  color: theme.colorScheme.onSurface,
                  tooltip: actionButtonTooltip ?? 'Edit workout',
                  onPressed: actionButtonPress,
                ),
            ],
          ),
          if (AppPicture.hasValidPicture(workoutDto.picture)) ...[
            SizedBox(height: sizes.spacing),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sizes.modalMaxWidth),
                child: AppPicture(picture: workoutDto.picture!),
              ),
            ),
            SizedBox(height: sizes.spacing),
          ],
          Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.halfSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (workoutDto.isCardio)
                AppChip(
                  label: 'Cardio',
                  icon: Icons.directions_run,
                  color: theme.colorScheme.onSurface,
                  backgroundColor: theme.colorScheme.secondary.withValues(
                    alpha: 0.2,
                  ),
                  isCompact: true,
                ),
              AppMetricTile(
                leading: Icon(Icons.repeat, size: sizes.iconSm),
                label: workoutDto.isCardio ? 'Total Rounds' : 'Total Sets',
                value: workoutDto.totalSets.toString(),
              ),
              if (!workoutDto.isCardio)
                AppMetricTile(
                  leading: Icon(Icons.repeat_one, size: sizes.iconSm),
                  label: 'Total Reps',
                  value: workoutDto.totalReps.toString(),
                ),
            ],
          ),
          if (!workoutDto.isCardio) ...[
            SizedBox(height: sizes.spacing),
            MusclesCarousel(
              muscleGroups: workoutDto.muscleGroups,
              muscles: workoutDto.muscles,
            ),
          ],
          if (workoutDto.description != null &&
              workoutDto.description!.isNotEmpty) ...[
            SizedBox(height: sizes.spacing),
            Text(
              'Description',
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
            Wrap(
              spacing: sizes.halfSpacing,
              runSpacing: sizes.halfSpacing,
              children: [
                Text(
                  workoutDto.description!,
                  style: TextStyle(fontSize: sizes.fontSize),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
