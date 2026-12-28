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

import '../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../data/utils/enums.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import './workout_plan_schedule_type_badge.dart';

class WorkoutPlanCard extends StatelessWidget {
  final WorkoutPlanDto plan;
  final VoidCallback onTap;

  const WorkoutPlanCard({super.key, required this.plan, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final picture = plan.picture;
    final showThumbnail =
        AppPicture.hasValidPicture(picture) &&
        picture!.storage != PictureStorage.network;

    final header = Text(
      plan.name,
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
                icon: Icons.calendar_view_week,
                iconColor: colors.textPrimary,
                label: 'Total Weeks',
                value: plan.totalWeeks.toString(),
              ),
              AppMetricTile(
                icon: Icons.today,
                iconColor: colors.textPrimary,
                label: 'Total Days',
                value: plan.totalDays.toString(),
              ),
              AppMetricTile(
                icon: Icons.fitness_center,
                iconColor: colors.textPrimary,
                label: 'Total Workouts',
                value: plan.totalWorkouts.toString(),
              ),
            ],
          ),
        ),
        SizedBox(height: sizes.spacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Wrap(
                spacing: sizes.halfSpacing,
                runSpacing: sizes.halfSpacing,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DifficultyBadge(difficulty: plan.difficulty),
                  WorkoutPlanScheduleTypeBadge(scheduleType: plan.scheduleType),
                ],
              ),
            ),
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
