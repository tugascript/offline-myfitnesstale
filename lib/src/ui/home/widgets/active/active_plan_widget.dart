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

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../workout_plans/view_models/states/workout_plan_record_state.dart';
import '../../../workout_plans/view_models/workout_plan_record_cubit.dart';
import './active_plan_frame.dart';
import './empty_active_plan.dart';

class ActivePlanWidget extends StatefulWidget {
  final bool showTitle;
  final DateTime Function()? clock;

  const ActivePlanWidget({super.key, this.showTitle = true, this.clock});

  @override
  State<ActivePlanWidget> createState() => _ActivePlanWidgetState();
}

class _ActivePlanWidgetState extends State<ActivePlanWidget>
    with WidgetsBindingObserver {
  Timer? _rolloverTimer;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshIfDayChangedAndSchedule();
    });
  }

  @override
  void dispose() {
    _rolloverTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _refreshIfDayChangedAndSchedule(forceRefresh: true);
    }
  }

  void _refreshIfDayChangedAndSchedule({bool forceRefresh = false}) {
    final cubit = context.read<WorkoutPlanRecordCubit>();
    final current = cubit.state.currentPlanRecord;
    final record = current.currentPlanRecord;
    if (record == null) {
      _rolloverTimer?.cancel();
      return;
    }

    final now = _now();
    final snapshotAt = current.snapshotAt;
    final dayChanged =
        snapshotAt == null ||
        WorkoutPlanScheduleUtils.calendarPosition(
              record.startedAt,
              now: snapshotAt,
            ) !=
            WorkoutPlanScheduleUtils.calendarPosition(
              record.startedAt,
              now: now,
            );
    if (forceRefresh || dayChanged) {
      cubit.getTodaysWorkout();
    }
    _scheduleNextRollover(record.startedAt, now);
  }

  void _scheduleNextRollover(DateTime startedAt, DateTime now) {
    _rolloverTimer?.cancel();
    final delay = WorkoutPlanScheduleUtils.durationUntilNextPlanDay(
      startedAt,
      now: now,
    );
    _rolloverTimer = Timer(delay, () {
      if (!mounted) return;
      _refreshIfDayChangedAndSchedule(forceRefresh: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
      listenWhen: (previous, current) {
        final prevRecord = previous.currentPlanRecord.currentPlanRecord;
        final currRecord = current.currentPlanRecord.currentPlanRecord;
        return prevRecord?.id != currRecord?.id ||
            prevRecord?.startedAt != currRecord?.startedAt;
      },
      listener: (context, state) {
        _refreshIfDayChangedAndSchedule();
      },
      buildWhen: (previous, current) =>
          previous.currentPlanRecord != current.currentPlanRecord,
      builder: (context, state) {
        final appColors = context.appColors;
        final currentPlanRecord = state.currentPlanRecord;

        if (currentPlanRecord.workoutPlan == null) {
          return EmptyActivePlan(showTitle: widget.showTitle);
        }

        final plan = currentPlanRecord.workoutPlan!;
        final record = currentPlanRecord.currentPlanRecord;
        final now = currentPlanRecord.snapshotAt ?? _now();
        final cadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
          weeks: plan.weeks,
          record: record,
          now: now,
        );
        final isBannerForToday =
            (record != null &&
                currentPlanRecord.selectedWorkoutWeek != null &&
                currentPlanRecord.selectedWorkoutDay != null)
            ? WorkoutPlanScheduleUtils.calendarPosition(
                    record.startedAt,
                    now: now,
                  ) ==
                  (
                    week: currentPlanRecord.selectedWorkoutWeek!,
                    day: currentPlanRecord.selectedWorkoutDay!,
                  )
            : (cadence == null || cadence.isBannerForCalendarToday);
        final rawProgress = currentPlanRecord.totalWorkouts == 0
            ? 0.0
            : currentPlanRecord.completedWorkouts /
                  currentPlanRecord.totalWorkouts;
        final progressFraction = rawProgress.clamp(0.0, 1.0).toDouble();

        return ActivePlanFrame(
          title: 'Active Workout Plan',
          showTitle: widget.showTitle,
          child: InkWell(
            onTap: () {
              context.push(
                '/workout-plans/${plan.id}/active?preserveBonus=true',
              );
            },
            child: Padding(
              padding: EdgeInsets.all(sizes.padding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: sizes.subtitleFontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      DifficultyBadge(difficulty: plan.difficulty),
                    ],
                  ),
                  SizedBox(height: sizes.spacing),
                  // Progress Bar
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'Progress',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: sizes.fontSize,
                                fontWeight: FontWeight.w600,
                                color: appColors.textSubtle,
                              ),
                            ),
                          ),
                          Text(
                            '${(progressFraction * 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: sizes.fontSize,
                              fontWeight: FontWeight.w600,
                              color: appColors.textSubtle,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      AppSegmentedGauge(
                        value: progressFraction,
                        segments: 12,
                        color: appColors.primaryEmphasis,
                        trackColor: appColors.surfaceVariant,
                        semanticsLabel: 'Workout plan progress',
                        semanticsValue:
                            '${(progressFraction * 100).toStringAsFixed(0)}%',
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      Text(
                        '${currentPlanRecord.completedWorkouts} of ${currentPlanRecord.totalWorkouts} workouts',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: appColors.textSubtle,
                        ),
                      ),
                    ],
                  ),
                  if (cadence != null) ...[
                    SizedBox(height: sizes.spacing),
                    Text(
                      'Week ${cadence.weekNum}',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        fontWeight: FontWeight.w600,
                        color: appColors.textSubtle,
                      ),
                    ),
                    SizedBox(height: sizes.quarterSpacing),
                    AppCadenceGrid(
                      cells: [
                        for (final day in cadence.days)
                          _toCadenceCell(
                            weekNum: cadence.weekNum,
                            day: day,
                            isCalendarToday: cadence.isCalendarToday,
                          ),
                      ],
                    ),
                  ],
                  if (currentPlanRecord.todaysWorkouts.isNotEmpty) ...[
                    SizedBox(height: sizes.spacing),
                    Container(
                      padding: EdgeInsets.all(sizes.padding),
                      decoration: BoxDecoration(
                        color: appColors.surfaceVariant,
                        border: Border(
                          left: BorderSide(
                            color: appColors.primaryEmphasis,
                            width: sizes.accentBarWidth,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          WorkoutVisualThumbnail(
                            workout: currentPlanRecord.todaysWorkouts.first,
                          ),
                          SizedBox(width: sizes.spacing),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isBannerForToday
                                      ? "Today's Workout"
                                      : 'Next Workout',
                                  style: TextStyle(
                                    fontSize: sizes.smallFontSize,
                                    color: appColors.textMuted,
                                  ),
                                ),
                                Text(
                                  currentPlanRecord.todaysWorkouts.first.name,
                                  style: TextStyle(
                                    fontSize: sizes.fontSize,
                                    fontWeight: FontWeight.w600,
                                    color: appColors.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          AppIconButton(
                            icon: Icons.play_arrow,
                            color: appColors.primaryEmphasis,
                            iconSize: sizes.fontSize * 2,
                            onPressed: () {
                              context.push(
                                '/workout-plans/${plan.id}/active?preserveBonus=true',
                              );
                            },
                            tooltip: 'Start Workout',
                          ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: sizes.spacing),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AppTextButton(
                        onPressed: () {
                          context.push('/workout-plans/${plan.id}');
                        },
                        icon: Icons.arrow_forward,
                        label: 'View Plan Details',
                        isDense: true,
                        uppercase: false,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static AppCadenceCell _toCadenceCell({
    required int weekNum,
    required WorkoutPlanDayCadence day,
    required bool isCalendarToday,
  }) {
    final cellState = switch (day.state) {
      WorkoutPlanDayCadenceState.completed => AppCadenceCellState.completed,
      WorkoutPlanDayCadenceState.missed => AppCadenceCellState.missed,
      WorkoutPlanDayCadenceState.scheduled => AppCadenceCellState.scheduled,
      WorkoutPlanDayCadenceState.optional => AppCadenceCellState.optional,
      WorkoutPlanDayCadenceState.rest => AppCadenceCellState.rest,
      WorkoutPlanDayCadenceState.empty => AppCadenceCellState.empty,
    };
    final dayRole = day.isToday
        ? (isCalendarToday ? 'today, ' : 'up next, ')
        : '';
    return AppCadenceCell(
      label: 'D${day.dayNum}',
      state: cellState,
      isToday: day.isToday,
      semanticsLabel:
          'Week $weekNum Day ${day.dayNum}, $dayRole${cellState.semanticLabel}',
    );
  }
}
