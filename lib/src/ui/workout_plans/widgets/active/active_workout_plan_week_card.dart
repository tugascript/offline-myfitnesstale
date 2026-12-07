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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import '../../../../data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import '../../../../data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import '../../../../data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import '../../../../data/repositories/workout_plans/dtos/workout_plan_workout_record_dto.dart';
import '../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/layout/app_outlined_button.dart';
import '../../view_models/workout_plan_record_cubit.dart';
import '../workout_phase_badge.dart';
import '../workout_plan_week_strip.dart';
import './active_workout_plan_day_tile.dart';

class ActiveWorkoutPlanWeekCard extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final bool isDarkTheme;
  final WorkoutPlanWeekDto week;
  final int weekNumber;
  final int currentWeekNum;
  final int relativeDayIndex;
  final WorkoutPlanRecordDto? workoutPlanRecord;

  const ActiveWorkoutPlanWeekCard({
    super.key,
    required this.sizes,
    required this.isDarkTheme,
    required this.week,
    required this.weekNumber,
    required this.currentWeekNum,
    required this.relativeDayIndex,
    required this.workoutPlanRecord,
  });

  @override
  State<ActiveWorkoutPlanWeekCard> createState() =>
      _ActiveWorkoutPlanWeekCardState();
}

class _ActiveWorkoutPlanWeekCardState extends State<ActiveWorkoutPlanWeekCard> {
  late bool _isExpanded;
  late int _selectedDay;

  ({int currentWeekNum, int relativeDayIndex}) get _effectiveProgress =>
      WorkoutPlanScheduleUtils.resolveEffectiveProgress(
        weeks: [widget.week],
        calendarWeekNum: widget.currentWeekNum,
        calendarDayNum: widget.relativeDayIndex,
        workoutPlanRecord: widget.workoutPlanRecord,
      );

  @override
  void initState() {
    super.initState();
    _isExpanded = _effectiveProgress.currentWeekNum == widget.weekNumber;
    _selectedDay = _initialSelectedDay();
  }

  List<WorkoutPlanDayDto> get _projectedDays =>
      WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: widget.week,
        weekNum: widget.weekNumber,
      );

  @override
  void didUpdateWidget(ActiveWorkoutPlanWeekCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentWeekNum != widget.currentWeekNum ||
        oldWidget.relativeDayIndex != widget.relativeDayIndex ||
        oldWidget.week != widget.week ||
        oldWidget.workoutPlanRecord != widget.workoutPlanRecord) {
      final byDay = {for (final d in _projectedDays) d.day: d};
      final effectiveDay = _effectiveProgress.relativeDayIndex;
      if (!byDay.containsKey(_selectedDay) && _selectedDay != effectiveDay) {
        setState(() {
          _selectedDay = _initialSelectedDay();
        });
      }
    }
  }

  int _initialSelectedDay() {
    final projectedDays = _projectedDays;
    final byDay = {for (final d in projectedDays) d.day: d};
    final effective = _effectiveProgress;
    final isCurrentWeek = effective.currentWeekNum == widget.weekNumber;
    if (isCurrentWeek && byDay.containsKey(effective.relativeDayIndex)) {
      return effective.relativeDayIndex;
    }
    for (int dayNum = 1; dayNum <= 7; dayNum++) {
      final day = byDay[dayNum];
      if (day != null && !day.isRestDay) {
        return dayNum;
      }
    }
    if (projectedDays.isNotEmpty) {
      return projectedDays.first.day;
    }
    return 1;
  }

  DayProgressStatus _getDayProgressStatus(int dayNum) {
    final effective = _effectiveProgress;
    if (effective.currentWeekNum > widget.weekNumber) {
      return DayProgressStatus.past;
    } else if (effective.currentWeekNum < widget.weekNumber) {
      return DayProgressStatus.future;
    } else {
      if (dayNum < effective.relativeDayIndex) {
        return DayProgressStatus.past;
      } else if (dayNum == effective.relativeDayIndex) {
        return DayProgressStatus.current;
      } else {
        return DayProgressStatus.future;
      }
    }
  }

  bool _isDayCompleted(WorkoutPlanDayDto? day) {
    if (day == null) return false;
    return WorkoutPlanScheduleUtils.isDayFinished(
      day: day,
      weekNum: widget.weekNumber,
      workoutPlanRecord: widget.workoutPlanRecord,
    );
  }

  bool _isDayMissed(WorkoutPlanDayDto? day, int dayNum) {
    if (day == null || !WorkoutPlanScheduleUtils.isDayRequired(day)) {
      return false;
    }
    final status = _getDayProgressStatus(dayNum);
    return status == DayProgressStatus.past && !_isDayCompleted(day);
  }

  @override
  Widget build(BuildContext context) {
    final weekText = 'Week ${widget.weekNumber}';
    final effective = _effectiveProgress;
    final projectedDays = _projectedDays;

    final isPastWeek = effective.currentWeekNum > widget.weekNumber;
    final isCurrentWeek = effective.currentWeekNum == widget.weekNumber;
    final isWeekCompleted = WorkoutPlanScheduleUtils.isWeekFinished(
      weeks: [widget.week],
      weekNum: widget.weekNumber,
      workoutPlanRecord: widget.workoutPlanRecord,
    );
    final canSkipWeek =
        isCurrentWeek &&
        !isWeekCompleted &&
        widget.workoutPlanRecord != null &&
        projectedDays.any(WorkoutPlanScheduleUtils.isDayRequired);

    Color headerColor;
    if (isPastWeek) {
      headerColor = isWeekCompleted
          ? Colors.green
          : widget.isDarkTheme
          ? Colors.orange.shade300
          : Colors.orange.shade700;
    } else if (isCurrentWeek) {
      headerColor = Theme.of(context).primaryColor;
    } else {
      headerColor = widget.isDarkTheme
          ? Colors.grey.shade500
          : Colors.grey.shade300;
    }

    final byDay = {for (final d in projectedDays) d.day: d};

    return Card(
      margin: EdgeInsets.only(bottom: widget.sizes.margins),
      shape: RoundedRectangleBorder(
        side: isCurrentWeek
            ? BorderSide(
                color: Theme.of(context).primaryColor.withValues(alpha: 0.5),
                width: 1,
              )
            : BorderSide.none,
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _isExpanded = !_isExpanded;
              });
            },
            child: Padding(
              padding: EdgeInsets.all(widget.sizes.padding),
              child: Row(
                children: [
                  Icon(
                    isWeekCompleted ? Icons.check_circle : Icons.date_range,
                    color: headerColor,
                  ),
                  SizedBox(width: widget.sizes.spacing / 2),
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: widget.sizes.spacing / 2,
                      runSpacing: widget.sizes.spacing / 4,
                      children: [
                        Text(
                          weekText,
                          style: TextStyle(
                            fontSize: widget.sizes.fontSize,
                            fontWeight: FontWeight.bold,
                            color: headerColor,
                          ),
                        ),
                        if (widget.week.phase != null)
                          WorkoutPhaseBadge(
                            sizes: widget.sizes,
                            phase: widget.week.phase!,
                          ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.calendar_today,
                              size: widget.sizes.smallFontSize * 1.2,
                              color: Colors.grey,
                            ),
                            Text(
                              ' ${widget.week.totalDays}',
                              style: TextStyle(
                                fontSize: widget.sizes.smallFontSize,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '🏋',
                              style: TextStyle(
                                fontSize: widget.sizes.smallFontSize * 1.2,
                              ),
                            ),
                            Text(
                              ' ${widget.week.totalWorkouts}',
                              style: TextStyle(
                                fontSize: widget.sizes.smallFontSize,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: Colors.grey,
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded)
            Padding(
              padding: EdgeInsets.fromLTRB(
                widget.sizes.padding,
                0,
                widget.sizes.padding,
                widget.sizes.padding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WorkoutPlanWeekStrip(
                    days: projectedDays,
                    selectedDay: _selectedDay,
                    onSelectDay: (dayNum) {
                      setState(() {
                        _selectedDay = dayNum;
                      });
                    },
                    sizes: widget.sizes,
                    isDarkTheme: widget.isDarkTheme,
                    getDayProgressStatus: _getDayProgressStatus,
                    isDayCompleted: (d) => _isDayCompleted(byDay[d]),
                    isDayMissed: (d) => _isDayMissed(byDay[d], d),
                  ),
                  if (canSkipWeek) ...[
                    SizedBox(height: widget.sizes.spacing),
                    AppOutlinedButton(
                      sizes: widget.sizes,
                      isLoading: false,
                      isDense: true,
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (_) => ConfirmationDialog(
                          title: 'Skip Week',
                          content:
                              'Skip all unfinished workouts for Week ${widget.weekNumber}? Completed workouts will be kept.',
                          confirmLabel: 'Skip Week',
                          onConfirm: () => _skipWeek(context),
                        ),
                      ),
                      label: 'Skip Week',
                      icon: Icons.skip_next,
                      color: Theme.of(context).colorScheme.secondary,
                    ),
                  ],
                  SizedBox(height: widget.sizes.spacing),
                  _buildSelectedDayPanel(context, byDay),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSelectedDayPanel(
    BuildContext context,
    Map<int, WorkoutPlanDayDto> byDay,
  ) {
    final selectedDay = byDay[_selectedDay];

    if (selectedDay == null) {
      return Container(
        padding: EdgeInsets.all(widget.sizes.padding),
        decoration: BoxDecoration(
          color: widget.isDarkTheme
              ? Colors.white.withValues(alpha: 0.03)
              : Colors.black.withValues(alpha: 0.03),
          border: Border.all(
            color: widget.isDarkTheme
                ? Colors.grey.shade800
                : Colors.grey.shade300,
          ),
          borderRadius: BorderRadius.zero,
        ),
        child: Center(
          child: Text(
            'No workout scheduled for Day $_selectedDay',
            style: TextStyle(
              fontSize: widget.sizes.fontSize,
              color: widget.isDarkTheme
                  ? Colors.grey.shade400
                  : Colors.grey.shade600,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      );
    }

    final status = _getDayProgressStatus(selectedDay.day);
    final workoutRecords = _recordsForDay(selectedDay.day);
    final planRecordId = widget.workoutPlanRecord?.id ?? 0;

    return ActiveWorkoutPlanDayTile(
      sizes: widget.sizes,
      day: selectedDay,
      isDarkTheme: widget.isDarkTheme,
      status: status,
      week: widget.weekNumber,
      workoutPlanRecordId: planRecordId,
      workoutRecords: workoutRecords,
      onSkipWorkout: planRecordId == 0
          ? null
          : (planWorkout) => _skipWorkout(
              context,
              day: selectedDay.day,
              planWorkout: planWorkout,
              existingRecords: workoutRecords,
            ),
      onSkipDay: planRecordId == 0
          ? null
          : () => _skipDay(
              context,
              day: selectedDay,
              existingRecords: workoutRecords,
            ),
    );
  }

  List<WorkoutPlanWorkoutRecordDto> _recordsForDay(int dayNum) {
    return widget.workoutPlanRecord?.weeks
            .where((recordWeek) => recordWeek.week == widget.weekNumber)
            .expand((recordWeek) => recordWeek.days)
            .where((recordDay) => recordDay.day == dayNum)
            .expand((recordDay) => recordDay.workouts)
            .toList() ??
        const [];
  }

  Future<void> _skipWorkout(
    BuildContext context, {
    required int day,
    required WorkoutPlanWorkoutDto planWorkout,
    required List<WorkoutPlanWorkoutRecordDto> existingRecords,
  }) async {
    final planRecordId = widget.workoutPlanRecord?.id;
    if (planRecordId == null) return;
    final existing = existingRecords
        .where((record) => record.position == planWorkout.position)
        .firstOrNull;
    await context.read<WorkoutPlanRecordCubit>().skipPlanWorkout(
      workoutPlanRecordId: planRecordId,
      week: widget.weekNumber,
      day: day,
      workoutPosition: planWorkout.position,
      workoutId: planWorkout.workoutId,
      existingWorkoutRecordId: existing?.workoutRecordId,
    );
  }

  Future<void> _skipDay(
    BuildContext context, {
    required WorkoutPlanDayDto day,
    required List<WorkoutPlanWorkoutRecordDto> existingRecords,
  }) async {
    final planRecordId = widget.workoutPlanRecord?.id;
    final requiredWorkouts = WorkoutPlanScheduleUtils.requiredWorkoutsForDay(
      day,
    );
    if (planRecordId == null || requiredWorkouts.isEmpty) {
      return;
    }
    await context.read<WorkoutPlanRecordCubit>().skipPlanDay(
      workoutPlanRecordId: planRecordId,
      week: widget.weekNumber,
      day: day.day,
      planWorkouts: requiredWorkouts,
      existingRecords: existingRecords,
    );
  }

  Future<void> _skipWeek(BuildContext context) async {
    final planRecordId = widget.workoutPlanRecord?.id;
    if (planRecordId == null) return;

    final workoutsByDay = <int, List<WorkoutPlanWorkoutDto>>{};
    final recordsByDay = <int, List<WorkoutPlanWorkoutRecordDto>>{};
    for (final day in _projectedDays) {
      final requiredWorkouts = WorkoutPlanScheduleUtils.requiredWorkoutsForDay(
        day,
      );
      if (requiredWorkouts.isEmpty) continue;
      workoutsByDay[day.day] = requiredWorkouts;
      recordsByDay[day.day] = _recordsForDay(day.day);
    }

    if (workoutsByDay.isEmpty) return;

    await context.read<WorkoutPlanRecordCubit>().skipPlanWeek(
      workoutPlanRecordId: planRecordId,
      week: widget.weekNumber,
      workoutsByDay: workoutsByDay,
      existingRecordsByDay: recordsByDay,
    );
  }
}
