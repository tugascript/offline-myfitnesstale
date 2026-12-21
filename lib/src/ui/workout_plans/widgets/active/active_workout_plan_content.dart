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

import '../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/states/workout_plan_record_state.dart';
import 'active_plan_progress_summary.dart';
import 'active_workout_plan_dummy_data.dart';
import 'active_workout_plan_schedule_card.dart';

class ActiveWorkoutPlanContent extends StatelessWidget {
  final CurrentWorkoutPlanRecordState state;
  final bool isLoading;

  const ActiveWorkoutPlanContent({
    super.key,
    required this.state,
    required this.isLoading,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final showSkeleton = isLoading && state.workoutPlan == null;
    final displayState = showSkeleton
        ? ActiveWorkoutPlanDummyData.dummyState
        : state;

    final plan = displayState.workoutPlan;
    if (plan == null) {
      return const SizedBox.shrink();
    }

    final record = displayState.currentPlanRecord;
    int calendarWeekNum = 1;
    int calendarDayNum = 1;

    if (record != null) {
      final position = WorkoutPlanScheduleUtils.calendarPosition(
        record.startedAt,
      );
      calendarWeekNum = position.week;
      calendarDayNum = position.day;
    }

    final effectiveProgress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
      weeks: plan.weeks ?? const [],
      calendarWeekNum: calendarWeekNum,
      calendarDayNum: calendarDayNum,
      workoutPlanRecord: record,
    );

    final double progressPercentage = displayState.totalWorkouts > 0
        ? (displayState.completedWorkouts / displayState.totalWorkouts) * 100
        : 0;

    final scrollView = CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: ActivePlanProgressSummary(
            planName: plan.name,
            description: plan.description,
            completedWorkouts: displayState.completedWorkouts,
            totalWorkouts: displayState.totalWorkouts,
            progressPercentage: progressPercentage,
            completedWeeks: WorkoutPlanScheduleUtils.countFinishedWeeks(
              weeks: plan.weeks ?? const [],
              workoutPlanRecord: record,
            ).clamp(0, plan.totalWeeks),
            totalWeeks: plan.totalWeeks,
          ),
        ),
        if (plan.weeks != null && plan.weeks!.isNotEmpty) ...[
          SliverToBoxAdapter(child: SizedBox(height: sizes.spacing)),
          SliverToBoxAdapter(
            child: ActiveWorkoutPlanScheduleCard(
              weeks: plan.weeks!,
              currentWeekNum: effectiveProgress.currentWeekNum,
              relativeDayIndex: effectiveProgress.relativeDayIndex,
              workoutPlanRecord: record,
              isLoading: isLoading,
              effectiveProgressResolved: true,
            ),
          ),
        ],
        SliverPadding(padding: EdgeInsets.only(bottom: sizes.doubleSpacing)),
      ],
    );

    return showSkeleton
        ? AppSkeleton(enabled: true, child: scrollView)
        : scrollView;
  }
}
