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

import '../../../data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import '../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../core/design_system/design_system.dart';
import 'active/active_workout_plan_day_tile.dart';

class WorkoutPlanWeekStrip extends StatelessWidget {
  final List<WorkoutPlanDayDto> days;
  final int selectedDay;
  final ValueChanged<int> onSelectDay;
  final DayProgressStatus? Function(int dayNum)? getDayProgressStatus;
  final bool Function(int dayNum)? isDayCompleted;
  final bool Function(int dayNum)? isDayMissed;

  const WorkoutPlanWeekStrip({
    super.key,
    required this.days,
    required this.selectedDay,
    required this.onSelectDay,
    this.getDayProgressStatus,
    this.isDayCompleted,
    this.isDayMissed,
  });

  String _daySemanticLabel({
    required int dayNum,
    required WorkoutPlanDayDto? day,
    required bool completed,
    required bool missed,
    required bool isOptional,
  }) {
    if (day == null) {
      return 'Day $dayNum, not scheduled';
    }
    if (day.isRestDay) {
      return 'Day $dayNum, rest day';
    }
    if (completed) {
      return 'Day $dayNum, completed workout';
    }
    if (missed) {
      return 'Day $dayNum, missed workout';
    }
    if (isOptional) {
      return 'Day $dayNum, optional, ${day.totalWorkouts} workouts';
    }
    return 'Day $dayNum, ${day.totalWorkouts} workouts';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final byDay = {for (final d in days) d.day: d};

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(7, (i) {
        final dayNum = i + 1;
        final day = byDay[dayNum];
        final isSelected = dayNum == selectedDay;
        final status = getDayProgressStatus?.call(dayNum);
        final completed = isDayCompleted?.call(dayNum) ?? false;
        final missed = isDayMissed?.call(dayNum) ?? false;
        final isToday = status == DayProgressStatus.current;
        final isOptional =
            day != null && WorkoutPlanScheduleUtils.isDayOptional(day);

        final labelColor = (isSelected || isToday)
            ? theme.primaryColor
            : colors.textSubtle;

        final semanticLabel = _daySemanticLabel(
          dayNum: dayNum,
          day: day,
          completed: completed,
          missed: missed,
          isOptional: isOptional,
        );

        return Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: sizes.spacing / 6),
            child: Semantics(
              label: semanticLabel,
              selected: isSelected,
              button: true,
              child: InkWell(
                onTap: () => onSelectDay(dayNum),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'D$dayNum',
                          style: TextStyle(
                            fontSize: sizes.smallFontSize,
                            fontWeight: isSelected || isToday
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: labelColor,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: sizes.halfSpacing),
                    _WeekDayCell(
                      day: day,
                      isSelected: isSelected,
                      status: status,
                      isCompleted: completed,
                      isMissed: missed,
                      isOptional: isOptional,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _WeekDayCell extends StatelessWidget {
  final WorkoutPlanDayDto? day;
  final bool isSelected;
  final DayProgressStatus? status;
  final bool isCompleted;
  final bool isMissed;
  final bool isOptional;

  const _WeekDayCell({
    required this.day,
    required this.isSelected,
    required this.status,
    required this.isCompleted,
    required this.isMissed,
    required this.isOptional,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final isToday = status == DayProgressStatus.current;
    final isWorkoutDay = day != null && !day!.isRestDay;
    final isRestDay = day != null && day!.isRestDay;
    final isEmpty = day == null;

    Color backgroundColor;
    Border border;

    if (isSelected) {
      backgroundColor = theme.primaryColor.withValues(alpha: 0.2);
      border = Border.all(color: theme.primaryColor, width: 2);
    } else if (isToday) {
      backgroundColor = theme.primaryColor.withValues(alpha: 0.1);
      border = Border.all(color: theme.primaryColor, width: 2);
    } else if (isCompleted) {
      backgroundColor = colors.success.withValues(alpha: 0.15);
      border = Border.all(
        color: colors.success.withValues(alpha: 0.7),
        width: 1.5,
      );
    } else if (isMissed) {
      backgroundColor = colors.warning.withValues(alpha: 0.15);
      border = Border.all(
        color: colors.warning.withValues(alpha: 0.7),
        width: 1.5,
      );
    } else if (isOptional) {
      backgroundColor = theme.colorScheme.secondary.withValues(alpha: 0.08);
      border = Border.all(
        color: theme.colorScheme.secondary.withValues(alpha: 0.45),
        width: 1,
      );
    } else if (isWorkoutDay) {
      backgroundColor = theme.primaryColor.withValues(alpha: 0.08);
      border = Border.all(
        color: theme.primaryColor.withValues(alpha: 0.35),
        width: 1,
      );
    } else if (isRestDay) {
      backgroundColor = colors.surfaceVariant.withValues(alpha: 0.35);
      border = Border.all(color: colors.borderSubtle, width: 1);
    } else {
      backgroundColor = Colors.transparent;
      border = Border.all(
        color: colors.borderSubtle.withValues(alpha: 0.5),
        width: 1,
      );
    }

    Widget cellContent;
    if (isEmpty) {
      cellContent = Text(
        '—',
        style: TextStyle(
          color: colors.textSubtle,
          fontSize: sizes.fontSize,
          fontWeight: FontWeight.bold,
        ),
      );
    } else if (isRestDay) {
      cellContent = Icon(
        Icons.snooze,
        size: sizes.iconSm,
        color: isSelected ? theme.primaryColor : colors.textSubtle,
      );
    } else if (isCompleted) {
      cellContent = Icon(
        Icons.check_circle,
        size: sizes.iconMd,
        color: colors.success,
      );
    } else {
      final totalWorkouts = day?.totalWorkouts ?? 0;
      final Color contentColor;
      if (isSelected || isToday) {
        contentColor = theme.primaryColor;
      } else if (isOptional) {
        contentColor = theme.colorScheme.secondary;
      } else {
        contentColor = colors.textMuted;
      }

      cellContent = FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: sizes.spacing / 8),
          child: AppMetricTile(
            icon: Icons.fitness_center,
            iconColor: contentColor,
            value: totalWorkouts.toString(),
            valueColor: contentColor,
            compact: true,
          ),
        ),
      );
    }

    return Container(
      height: sizes.buttonSize,
      decoration: BoxDecoration(color: backgroundColor, border: border),
      alignment: Alignment.center,
      child: cellContent,
    );
  }
}
