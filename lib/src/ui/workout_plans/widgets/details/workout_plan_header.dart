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

import '../../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../workout_plan_schedule_type_badge.dart';

class WorkoutPlanHeader extends StatelessWidget {
  final WorkoutPlanDto plan;
  final bool isEditAction;
  final VoidCallback actionButtonPress;

  const WorkoutPlanHeader({
    super.key,
    required this.plan,
    this.isEditAction = false,
    required this.actionButtonPress,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final boxSpacing = sizes.halfSpacing;

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CreatedByIcon(createdBy: plan.createdBy),
              Expanded(
                child: Wrap(
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.halfSpacing,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    DifficultyBadge(difficulty: plan.difficulty),
                    WorkoutPlanScheduleTypeBadge(
                      scheduleType: plan.scheduleType,
                    ),
                  ],
                ),
              ),
              if (isEditAction)
                AppEditIconButton(
                  key: const ValueKey('workout-plan-header-edit'),
                  onEdit: actionButtonPress,
                )
              else
                FavoriteIconButton(
                  key: const ValueKey('workout-plan-favorite'),
                  isFavorite: plan.isFavorite,
                  onFavoriteToggle: actionButtonPress,
                ),
            ],
          ),
          if (AppPicture.hasValidPicture(plan.picture)) ...[
            SizedBox(height: sizes.spacing),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: sizes.modalMaxWidth),
                child: AppPicture(picture: plan.picture!),
              ),
            ),
            SizedBox(height: sizes.spacing),
          ],
          Text(
            'Totals',
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: boxSpacing),
          Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.halfSpacing,
            children: [
              AppMetricTile(
                icon: Icons.calendar_month,
                iconColor: colors.textPrimary,
                label: 'Weeks',
                value: plan.totalWeeks.toString(),
              ),
              AppMetricTile(
                icon: Icons.calendar_today,
                iconColor: colors.textPrimary,
                label: 'Days',
                value: plan.totalDays.toString(),
              ),
              AppMetricTile(
                icon: Icons.fitness_center,
                iconColor: colors.textPrimary,
                label: 'Workouts',
                value: plan.totalWorkouts.toString(),
              ),
            ],
          ),
          if (plan.description != null && plan.description!.isNotEmpty) ...[
            SizedBox(height: sizes.spacing),
            Text(
              'Description',
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: boxSpacing),
            Wrap(
              spacing: boxSpacing,
              runSpacing: boxSpacing,
              children: [
                Text(
                  plan.description!,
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
