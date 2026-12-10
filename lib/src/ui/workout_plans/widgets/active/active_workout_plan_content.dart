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
import '../plan_statistics_widget.dart';
import './active_workout_plan_dummy_data.dart';
import './active_workout_plan_schedule_card.dart';
import 'active_workout_description.dart';

class ActiveWorkoutPlanContent extends StatelessWidget {
  final CurrentWorkoutPlanRecordState state;
  final bool isLoading;
  final VoidCallback? onDelete;
  final Key deleteButtonKey;

  const ActiveWorkoutPlanContent({
    super.key,
    required this.state,
    required this.isLoading,
    this.onDelete,
    this.deleteButtonKey = const ValueKey('current-workout-plan-record-delete'),
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    // If we are loading and don't have a plan yet, use dummy data for the skeleton.
    final displayState = (isLoading && state.workoutPlan == null)
        ? ActiveWorkoutPlanDummyData.dummyState
        : state;

    final plan = displayState.workoutPlan;
    if (plan == null) {
      return const SizedBox.shrink();
    }

    // Calculate current week and day indices based on startedAt
    final record = displayState.currentPlanRecord;
    int calendarWeekNum = 1;
    int calendarDayNum = 1;

    if (record != null) {
      final now = DateTime.now();
      final difference = now.difference(record.startedAt);
      final daysSinceStart = difference.inDays;

      calendarWeekNum = (daysSinceStart / 7).floor() + 1;
      calendarDayNum = (daysSinceStart % 7) + 1;
    }

    final effectiveProgress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
      weeks: plan.weeks ?? const [],
      calendarWeekNum: calendarWeekNum,
      calendarDayNum: calendarDayNum,
      workoutPlanRecord: record,
    );
    final currentWeekNum = effectiveProgress.currentWeekNum;
    final relativeDayIndex = effectiveProgress.relativeDayIndex;

    // Calculate progress percentage
    double progressPercentage = 0;
    if (displayState.totalWorkouts > 0) {
      progressPercentage =
          (displayState.completedWorkouts / displayState.totalWorkouts) * 100;
    }

    return AppSkeleton(
      enabled: isLoading,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        plan.name,
                        style: TextStyle(
                          fontSize: sizes.titleFontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (onDelete != null && !isLoading && record != null) ...[
                      SizedBox(width: sizes.halfSpacing),
                      AppDeleteIconButton(
                        key: deleteButtonKey,
                        isLoading: isLoading,
                        onDelete: onDelete!,
                      ),
                    ],
                  ],
                ),
                if (plan.description != null &&
                    plan.description!.isNotEmpty) ...[
                  SizedBox(height: sizes.spacing),
                  ActiveWorkoutDescription(description: plan.description!),
                ],
                SizedBox(height: sizes.doubleSpacing),
                PlanStatisticsWidget(
                  completedWorkouts: displayState.completedWorkouts,
                  totalWorkouts: displayState.totalWorkouts,
                  progressPercentage: progressPercentage,
                  completedWeeks: WorkoutPlanScheduleUtils.countFinishedWeeks(
                    weeks: plan.weeks ?? const [],
                    workoutPlanRecord: record,
                  ).clamp(0, plan.totalWeeks),
                  totalWeeks: plan.totalWeeks,
                ),
                SizedBox(height: sizes.doubleSpacing),
                Text(
                  'Schedule',
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                    color: colors.textMuted,
                  ),
                ),
                SizedBox(height: sizes.spacing),
              ],
            ),
          ),
          if (plan.weeks != null && plan.weeks!.isNotEmpty)
            SliverToBoxAdapter(
              child: ActiveWorkoutPlanScheduleCard(
                weeks: plan.weeks!,
                currentWeekNum: currentWeekNum,
                relativeDayIndex: relativeDayIndex,
                workoutPlanRecord: record,
              ),
            ),
          SliverPadding(padding: EdgeInsets.only(bottom: sizes.doubleSpacing)),
        ],
      ),
    );
  }
}
