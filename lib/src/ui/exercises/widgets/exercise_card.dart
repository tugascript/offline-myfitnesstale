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

import '../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/exercise_details.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import './cardio_exercise_badge.dart';

class ExerciseCard extends StatelessWidget {
  final ExerciseDto exercise;
  final VoidCallback onTap;

  const ExerciseCard({super.key, required this.exercise, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final Widget detailBadge = switch (exercise.details) {
      StrengthExerciseDetails(:final muscleGroup) => MuscleGroupBadge(
        muscleGroup: muscleGroup,
      ),
      final CardioExerciseDetails cardioDetails => CardioExerciseBadge(
        details: cardioDetails,
      ),
    };

    final picture = exercise.picture;
    final showThumbnail =
        AppPicture.hasValidPicture(picture) &&
        picture!.storage != PictureStorage.network;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          exercise.name,
          style: TextStyle(
            fontSize: sizes.subtitleFontSize,
            fontWeight: FontWeight.bold,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        SizedBox(height: sizes.spacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: sizes.spacing,
                runSpacing: sizes.halfSpacing,
                children: [
                  DifficultyBadge(
                    difficulty: exercise.difficulty,
                    isCompact: true,
                  ),
                  detailBadge,
                ],
              ),
            ),
            SizedBox(width: sizes.spacing),
            Icon(
              Icons.arrow_forward_ios,
              size: sizes.iconSm,
              color: colors.textSubtle,
            ),
          ],
        ),
      ],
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
              Expanded(child: content),
            ],
          )
        else
          content,
      ],
    );
  }
}
