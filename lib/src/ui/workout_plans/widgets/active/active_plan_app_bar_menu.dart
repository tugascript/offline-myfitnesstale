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

import '../../../../data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import '../../../../data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import '../../../../data/repositories/workout_plans/dtos/workout_plan_workout_record_dto.dart';
import '../../../../data/repositories/workout_plans/inputs/undo_skip_plan_slot_input.dart';
import '../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/states/workout_plan_record_state.dart';
import '../../view_models/workout_plan_record_cubit.dart';

enum _ActivePlanMenuAction { skipWeek, delete }

class ActivePlanAppBarMenu extends StatelessWidget {
  final CurrentWorkoutPlanRecordState state;
  final bool isLoading;
  final VoidCallback? onDelete;
  final Key deleteItemKey;

  const ActivePlanAppBarMenu({
    super.key,
    required this.state,
    required this.isLoading,
    this.onDelete,
    this.deleteItemKey = const ValueKey('active-workout-plan-record-delete'),
  });

  int _resolveCurrentWeekNum() {
    final plan = state.workoutPlan;
    final record = state.currentPlanRecord;
    if (plan == null || record == null) return 1;
    final daysSinceStart = DateTime.now().difference(record.startedAt).inDays;
    final calendarWeekNum = (daysSinceStart / 7).floor() + 1;
    final calendarDayNum = (daysSinceStart % 7) + 1;
    return WorkoutPlanScheduleUtils.resolveEffectiveProgress(
      weeks: plan.weeks ?? const [],
      calendarWeekNum: calendarWeekNum,
      calendarDayNum: calendarDayNum,
      workoutPlanRecord: record,
    ).currentWeekNum;
  }

  WorkoutPlanWeekDto? _findWeekGroup(int weekNum) {
    final weeks = state.workoutPlan?.weeks;
    if (weeks == null) return null;
    for (final group in weeks) {
      if (weekNum >= group.startWeek && weekNum <= group.endWeek) {
        return group;
      }
    }
    return null;
  }

  bool _canSkipWeek(int weekNum) {
    final plan = state.workoutPlan;
    final record = state.currentPlanRecord;
    if (plan == null || record == null) return false;
    final weeks = plan.weeks ?? const [];
    if (weeks.isEmpty) return false;
    if (WorkoutPlanScheduleUtils.isWeekFinished(
      weeks: weeks,
      weekNum: weekNum,
      workoutPlanRecord: record,
    )) {
      return false;
    }
    final group = _findWeekGroup(weekNum);
    if (group == null) return false;
    final projectedDays = WorkoutPlanScheduleUtils.resolveDaysForWeek(
      week: group,
      weekNum: weekNum,
    );
    return projectedDays.any(WorkoutPlanScheduleUtils.isDayRequired);
  }

  Future<void> _confirmAndSkipWeek(BuildContext context, int weekNum) async {
    final record = state.currentPlanRecord;
    final group = _findWeekGroup(weekNum);
    if (record == null || group == null) return;

    final projectedDays = WorkoutPlanScheduleUtils.resolveDaysForWeek(
      week: group,
      weekNum: weekNum,
    );
    final workoutsByDay = <int, List<WorkoutPlanWorkoutDto>>{};
    final recordsByDay = <int, List<WorkoutPlanWorkoutRecordDto>>{};

    final recordWeek = record.weeks.where((w) => w.week == weekNum).firstOrNull;
    for (final day in projectedDays) {
      final requiredWorkouts = WorkoutPlanScheduleUtils.requiredWorkoutsForDay(
        day,
      );
      if (requiredWorkouts.isEmpty) continue;
      workoutsByDay[day.day] = requiredWorkouts;
      final existingDay = recordWeek?.days
          .where((d) => d.day == day.day)
          .firstOrNull;
      recordsByDay[day.day] = existingDay?.workouts ?? const [];
    }
    if (workoutsByDay.isEmpty) return;

    final cubit = context.read<WorkoutPlanRecordCubit>();
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Skip Week $weekNum',
      icon: Icons.skip_next,
      content:
          'Skip all unfinished workouts for Week $weekNum? Completed workouts will be kept. You can undo right after.',
      confirmLabel: 'Skip Week',
      isDestructive: true,
      onConfirm: () {},
    );
    if (confirmed != true || !context.mounted) return;

    final beforeRecord = cubit.state.currentPlanRecord.currentPlanRecord;
    final ok = await cubit.skipPlanWeek(
      workoutPlanRecordId: record.id,
      week: weekNum,
      workoutsByDay: workoutsByDay,
      existingRecordsByDay: recordsByDay,
    );
    if (!ok || !context.mounted) return;

    final afterRecord = cubit.state.currentPlanRecord.currentPlanRecord;
    final undoSlots = UndoSkipPlanSlotInput.diffSkippedSlots(
      before: beforeRecord,
      after: afterRecord,
      week: weekNum,
    );
    if (undoSlots.isEmpty) return;

    AppSnackBar.showInfo(
      context,
      'Skipped Week $weekNum',
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          cubit.undoSkipPlanSlots(
            workoutPlanRecordId: record.id,
            week: weekNum,
            slots: undoSlots,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final currentWeekNum = _resolveCurrentWeekNum();
    final canSkipWeek = _canSkipWeek(currentWeekNum);
    final hasActions = canSkipWeek || onDelete != null;

    return PopupMenuButton<_ActivePlanMenuAction>(
      icon: Icon(Icons.more_vert, size: sizes.iconSm),
      tooltip: 'Plan actions',
      enabled: !isLoading && hasActions,
      onSelected: (action) {
        switch (action) {
          case _ActivePlanMenuAction.skipWeek:
            _confirmAndSkipWeek(context, currentWeekNum);
          case _ActivePlanMenuAction.delete:
            onDelete?.call();
        }
      },
      itemBuilder: (_) => [
        if (canSkipWeek)
          PopupMenuItem(
            key: const ValueKey('active-plan-skip-week'),
            value: _ActivePlanMenuAction.skipWeek,
            child: Text('Skip Week $currentWeekNum'),
          ),
        if (onDelete != null)
          PopupMenuItem(
            key: deleteItemKey,
            value: _ActivePlanMenuAction.delete,
            child: Text(
              'Delete Plan Record',
              style: TextStyle(color: colors.danger),
            ),
          ),
      ],
    );
  }
}
