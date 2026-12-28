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

import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../data/utils/enums.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';

class WorkoutCard extends StatelessWidget {
  final WorkoutDto workout;
  final VoidCallback onTap;

  const WorkoutCard({super.key, required this.workout, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    final picture = workout.picture;
    final showThumbnail =
        AppPicture.hasValidPicture(picture) &&
        picture!.storage != PictureStorage.network;

    final header = Text(
      workout.name,
      style: TextStyle(
        fontSize: sizes.subtitleFontSize,
        fontWeight: FontWeight.bold,
      ),
    );

    return AppCard.listItem(
      onTap: onTap,
      children: [
        if (showThumbnail)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AppThumbnailFrame(
                size: sizes.compactThumbnailSize,
                child: AppPicture(
                  picture: picture,
                  aspectRatio: 1.0,
                  showBorder: false,
                  compactFallback: true,
                  cacheHeight: 160,
                  allowNetwork: false,
                ),
              ),
              SizedBox(width: sizes.spacing),
              Expanded(child: header),
            ],
          )
        else
          header,
        SizedBox(height: sizes.spacing),
        Padding(
          padding: EdgeInsets.only(right: sizes.padding),
          child: Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.spacing,
            children: [
              AppMetricTile(
                leading: Icon(Icons.repeat, size: sizes.iconSm),
                label: workout.isCardio ? 'Total Rounds' : 'Total Sets',
                value: workout.totalSets.toString(),
              ),
              if (!workout.isCardio)
                AppMetricTile(
                  leading: Icon(Icons.repeat_one, size: sizes.iconSm),
                  label: 'Total Reps',
                  value: workout.totalReps.toString(),
                ),
            ],
          ),
        ),
        SizedBox(height: sizes.spacing),
        if (workout.isCardio)
          Wrap(
            spacing: sizes.thirdPadding,
            children: [
              AppChip(
                label: 'Cardio',
                icon: Icons.directions_run,
                color: theme.colorScheme.onSurface,
                backgroundColor: theme.colorScheme.secondary.withValues(
                  alpha: 0.2,
                ),
                isCompact: true,
              ),
            ],
          )
        else
          Wrap(
            spacing: sizes.thirdPadding,
            children: workout.muscleGroups
                .map((mg) => MuscleGroupBadge(muscleGroup: mg))
                .toList(),
          ),
        SizedBox(height: sizes.spacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: DifficultyBadge(difficulty: workout.difficulty)),
            Icon(
              Icons.arrow_forward_ios,
              size: sizes.iconSm,
              color: colors.textSubtle,
            ),
          ],
        ),
      ],
    );
  }
}
