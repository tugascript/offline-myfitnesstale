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

import '../../../../data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import '../../../../data/utils/display_names.dart';
import '../../../../data/utils/enums.dart';
import '../../../../routing/routes.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

class WorkoutPlanWorkoutCard extends StatelessWidget {
  final WorkoutPlanWorkoutDto workoutPlanWorkout;
  final bool? isOptional;

  const WorkoutPlanWorkoutCard({
    super.key,
    required this.workoutPlanWorkout,
    this.isOptional,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final showOptional = isOptional ?? workoutPlanWorkout.isOptional;

    return ListTile(
      leading: Icon(
        workoutPlanWorkout.workout?.isCardio == true
            ? Icons.directions_run
            : Icons.fitness_center,
        color: colors.textMuted,
      ),
      title: Wrap(
        spacing: sizes.halfSpacing,
        runSpacing: sizes.quarterSpacing,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            workoutPlanWorkout.workout?.name ?? 'Unknown Workout',
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: sizes.fontSize,
              color: colors.textMuted,
            ),
          ),
          if (showOptional) const OptionalBadge(isCompact: true),
        ],
      ),
      subtitle: Padding(
        padding: EdgeInsets.symmetric(vertical: sizes.quarterPadding),
        child: _TimeOfDayInfo(
          timeOfDay: workoutPlanWorkout.timeOfDay,
          fontSize: sizes.smallFontSize,
          color: colors.textSubtle,
        ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () {
        context.push(
          Routes.workoutDetail.name.replaceFirst(
            ':id',
            workoutPlanWorkout.workoutId.toString(),
          ),
        );
      },
    );
  }
}

class _TimeOfDayInfo extends StatelessWidget {
  final WorkoutTimeOfDay? timeOfDay;
  final double fontSize;
  final Color? color;

  const _TimeOfDayInfo({
    required this.timeOfDay,
    required this.fontSize,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(_getTimeOfDayIcon(timeOfDay), size: fontSize * 1.2, color: color),
        Text(
          ' ${EnumDisplayNames.getTimeOfDayDisplayName(timeOfDay)}',
          style: TextStyle(fontSize: fontSize, color: color),
        ),
      ],
    );
  }

  IconData _getTimeOfDayIcon(WorkoutTimeOfDay? timeOfDay) {
    switch (timeOfDay) {
      case WorkoutTimeOfDay.morning:
        return Icons.wb_sunny_outlined;
      case WorkoutTimeOfDay.afternoon:
        return Icons.wb_sunny;
      case WorkoutTimeOfDay.evening:
        return Icons.cloud;
      case WorkoutTimeOfDay.night:
        return Icons.dark_mode_sharp;
      default:
        return Icons.access_time;
    }
  }
}
