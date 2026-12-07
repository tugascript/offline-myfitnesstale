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
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/base_details_header.dart';
import '../../../core/widgets/difficulty_badge.dart';
import '../workout_plan_tag_badge.dart';

class WorkoutPlanHeader extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final WorkoutPlanDto plan;
  final Widget? actionButtonIcon;
  final VoidCallback actionButtonPress;

  const WorkoutPlanHeader({
    super.key,
    required this.sizes,
    required this.plan,
    this.actionButtonIcon,
    required this.actionButtonPress,
  });

  @override
  Widget build(BuildContext context) {
    final boxSpacing = sizes.spacing / 2;
    return BaseDetailsHeader(
      padding: sizes.padding,
      children: [
        Row(
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: sizes.spacing),
              child: Icon(
                plan.createdBy == CreatedBy.user ? Icons.person : Icons.public,
                color: plan.createdBy == CreatedBy.user
                    ? Colors.blue
                    : Colors.grey,
              ),
            ),
            Expanded(
              child: Wrap(
                spacing: sizes.halfSpacing,
                runSpacing: sizes.halfSpacing,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  DifficultyBadge(
                    spacing: sizes.spacing,
                    difficulty: plan.difficulty,
                    fontSize: sizes.smallFontSize,
                    fontWeight: FontWeight.w600,
                  ),
                  if (plan.scheduleType == WorkoutPlanScheduleType.moving)
                    WorkoutPlanTagBadge(
                      label:
                          EnumDisplayNames.getWorkoutPlanScheduleTypeDisplayName(
                            plan.scheduleType,
                          ),
                      sizes: sizes,
                    ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey(
                actionButtonIcon == null
                    ? 'workout-plan-favorite'
                    : 'workout-plan-header-edit',
              ),
              icon:
                  actionButtonIcon ??
                  Icon(
                    plan.isFavorite ? Icons.favorite : Icons.favorite_border,
                    color: plan.isFavorite ? Colors.red : null,
                  ),
              onPressed: actionButtonPress,
              tooltip: plan.isFavorite
                  ? 'Remove from favorites'
                  : 'Add to favorites',
            ),
          ],
        ),
        Text(
          'Totals',
          style: TextStyle(
            fontSize: sizes.subtitleFontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: boxSpacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _TotalString(
              sizes: sizes,
              icon: Icons.calendar_month,
              name: 'Weeks',
              total: plan.totalWeeks,
            ),
            _TotalString(
              sizes: sizes,
              icon: Icons.calendar_today,
              name: 'Days',
              total: plan.totalDays,
            ),
            Row(
              children: [
                Text("🏋️", style: TextStyle(fontSize: sizes.fontSize * 1.2)),
                SizedBox(width: sizes.spacing / 2),
                Text(
                  " Workouts: ",
                  style: TextStyle(
                    fontSize: sizes.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  plan.totalWorkouts.toString(),
                  style: TextStyle(fontSize: sizes.fontSize),
                ),
              ],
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
    );
  }
}

class _TotalString extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final IconData icon;
  final String name;
  final int total;

  const _TotalString({
    required this.sizes,
    required this.icon,
    required this.name,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: sizes.fontSize * 1.2),
        SizedBox(width: sizes.spacing / 2),
        Text(
          " $name: ",
          style: TextStyle(
            fontSize: sizes.fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(total.toString(), style: TextStyle(fontSize: sizes.fontSize)),
      ],
    );
  }
}
