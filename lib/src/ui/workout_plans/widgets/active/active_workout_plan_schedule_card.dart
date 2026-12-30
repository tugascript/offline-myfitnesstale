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
import '../../../../data/repositories/workout_plans/inputs/undo_skip_plan_slot_input.dart';
import '../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/workout_plan_record_cubit.dart';
import '../workout_plan_week_strip.dart';
import '../workout_plan_weeks_strip.dart';
import './active_plan_actions.dart';
import './active_plan_schedule_header.dart';
import './active_workout_plan_day_tile.dart';

class ActiveWorkoutPlanScheduleCard extends StatefulWidget {
  final List<WorkoutPlanWeekDto> weeks;
  final int currentWeekNum;
  final int relativeDayIndex;
  final WorkoutPlanRecordDto? workoutPlanRecord;
  final bool isLoading;
  final bool effectiveProgressResolved;

  const ActiveWorkoutPlanScheduleCard({
    super.key,
    required this.weeks,
    required this.currentWeekNum,
    required this.relativeDayIndex,
    required this.workoutPlanRecord,
    this.isLoading = false,
    this.effectiveProgressResolved = false,
  });

  @override
  State<ActiveWorkoutPlanScheduleCard> createState() =>
      _ActiveWorkoutPlanScheduleCardState();
}

class _ActiveWorkoutPlanScheduleCardState
    extends State<ActiveWorkoutPlanScheduleCard> {
  late int _selectedGroupIndex;
  late int _selectedWeek;
  final Map<int, int> _selectedDayByWeek = {};
  late final ScrollController _carouselController = ScrollController();
  double _lastWidth = 0;
  bool _initializedScroll = false;
  bool _mountNeighborWeeks = false;

  late ({int currentWeekNum, int relativeDayIndex}) _cachedEffectiveProgress;
  Map<int, List<WorkoutPlanDayDto>> _cachedProjectedDaysByWeek = const {};
  Map<(int, int), List<WorkoutPlanWorkoutRecordDto>> _cachedRecordsByWeekDay =
      const {};
  Map<int, bool> _cachedWeekCompleted = const {};
  Map<(int, int), bool> _cachedDayCompleted = const {};
  Map<int, int> _cachedWeekWorkoutCount = const {};

  ({int currentWeekNum, int relativeDayIndex}) get _effectiveProgress =>
      _cachedEffectiveProgress;

  void _rebuildRecordCache() {
    final map = <(int, int), List<WorkoutPlanWorkoutRecordDto>>{};
    final record = widget.workoutPlanRecord;
    if (record != null) {
      for (final recordWeek in record.weeks) {
        for (final recordDay in recordWeek.days) {
          if (recordDay.workouts.isNotEmpty) {
            map[(recordWeek.week, recordDay.day)] = recordDay.workouts;
          }
        }
      }
    }
    _cachedRecordsByWeekDay = map;
  }

  void _rebuildProgressAndProjectionCache() {
    _cachedEffectiveProgress = widget.effectiveProgressResolved
        ? (
            currentWeekNum: widget.currentWeekNum,
            relativeDayIndex: widget.relativeDayIndex,
          )
        : WorkoutPlanScheduleUtils.resolveEffectiveProgress(
            weeks: widget.weeks,
            calendarWeekNum: widget.currentWeekNum,
            calendarDayNum: widget.relativeDayIndex,
            workoutPlanRecord: widget.workoutPlanRecord,
          );
    if (widget.weeks.isEmpty) {
      _cachedProjectedDaysByWeek = const {};
      _cachedWeekCompleted = const {};
      _cachedDayCompleted = const {};
      _cachedWeekWorkoutCount = const {};
      return;
    }
    final safeIndex = _selectedGroupIndex.clamp(0, widget.weeks.length - 1);
    final group = widget.weeks[safeIndex];
    final projectedByWeek = <int, List<WorkoutPlanDayDto>>{};
    final weekCompleted = <int, bool>{};
    final dayCompleted = <(int, int), bool>{};
    final weekWorkoutCount = <int, int>{};
    for (int w = group.startWeek; w <= group.endWeek; w++) {
      final days = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: group,
        weekNum: w,
      );
      projectedByWeek[w] = days;
      weekCompleted[w] = WorkoutPlanScheduleUtils.isWeekFinished(
        weeks: widget.weeks,
        weekNum: w,
        workoutPlanRecord: widget.workoutPlanRecord,
      );
      weekWorkoutCount[w] = WorkoutPlanScheduleUtils.countScheduledWorkouts(
        days,
      );
      for (final day in days) {
        dayCompleted[(w, day.day)] = WorkoutPlanScheduleUtils.isDayFinished(
          day: day,
          weekNum: w,
          workoutPlanRecord: widget.workoutPlanRecord,
        );
      }
    }
    _cachedProjectedDaysByWeek = projectedByWeek;
    _cachedWeekCompleted = weekCompleted;
    _cachedDayCompleted = dayCompleted;
    _cachedWeekWorkoutCount = weekWorkoutCount;
  }

  @override
  void initState() {
    super.initState();
    _rebuildRecordCache();
    _cachedEffectiveProgress = widget.effectiveProgressResolved
        ? (
            currentWeekNum: widget.currentWeekNum,
            relativeDayIndex: widget.relativeDayIndex,
          )
        : WorkoutPlanScheduleUtils.resolveEffectiveProgress(
            weeks: widget.weeks,
            calendarWeekNum: widget.currentWeekNum,
            calendarDayNum: widget.relativeDayIndex,
            workoutPlanRecord: widget.workoutPlanRecord,
          );
    _selectedGroupIndex = _initialGroupIndex();
    _selectedWeek = _initialSelectedWeek(_selectedGroupIndex);
    _selectedDayByWeek[_selectedWeek] = _initialSelectedDay(
      _selectedGroupIndex,
      _selectedWeek,
    );
    _rebuildProgressAndProjectionCache();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_mountNeighborWeeks) {
        setState(() => _mountNeighborWeeks = true);
      }
    });
  }

  @override
  void dispose() {
    _carouselController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ActiveWorkoutPlanScheduleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentWeekNum != widget.currentWeekNum ||
        oldWidget.relativeDayIndex != widget.relativeDayIndex ||
        oldWidget.weeks != widget.weeks ||
        oldWidget.workoutPlanRecord != widget.workoutPlanRecord) {
      if (oldWidget.workoutPlanRecord != widget.workoutPlanRecord) {
        _rebuildRecordCache();
      }
      _rebuildProgressAndProjectionCache();
      final previousPage = (_carouselController.hasClients && _lastWidth > 0)
          ? (_carouselController.offset / _lastWidth).round()
          : null;
      if (_selectedGroupIndex >= widget.weeks.length) {
        _selectedGroupIndex = _initialGroupIndex();
      }
      final currentGroup = widget.weeks[_selectedGroupIndex];
      if (_selectedWeek < currentGroup.startWeek ||
          _selectedWeek > currentGroup.endWeek) {
        _selectedWeek = _initialSelectedWeek(_selectedGroupIndex);
      }
      if (!_selectedDayByWeek.containsKey(_selectedWeek)) {
        _selectedDayByWeek[_selectedWeek] = _initialSelectedDay(
          _selectedGroupIndex,
          _selectedWeek,
        );
      }
      if (_carouselController.hasClients && _lastWidth > 0) {
        final targetPage = (_selectedWeek - currentGroup.startWeek).clamp(
          0,
          currentGroup.endWeek - currentGroup.startWeek,
        );
        if (oldWidget.weeks != widget.weeks || targetPage != previousPage) {
          _carouselController.jumpTo(targetPage * _lastWidth);
        }
      }
    }
  }

  int _initialGroupIndex() {
    final effectiveWeek = _effectiveProgress.currentWeekNum;
    final matchIndex = widget.weeks.indexWhere(
      (w) => effectiveWeek >= w.startWeek && effectiveWeek <= w.endWeek,
    );
    return matchIndex != -1 ? matchIndex : 0;
  }

  int _initialSelectedWeek(int groupIndex) {
    if (widget.weeks.isEmpty) return 1;
    final group = widget.weeks[groupIndex.clamp(0, widget.weeks.length - 1)];
    final effectiveWeek = _effectiveProgress.currentWeekNum;
    if (effectiveWeek >= group.startWeek && effectiveWeek <= group.endWeek) {
      return effectiveWeek;
    }
    return group.startWeek;
  }

  int _initialSelectedDay(
    int groupIndex,
    int weekNum, {
    ({int currentWeekNum, int relativeDayIndex})? effective,
    List<WorkoutPlanDayDto>? projectedDays,
  }) {
    if (widget.weeks.isEmpty) return 1;
    final group = widget.weeks[groupIndex.clamp(0, widget.weeks.length - 1)];
    final days =
        projectedDays ??
        WorkoutPlanScheduleUtils.resolveDaysForWeek(
          week: group,
          weekNum: weekNum,
        );
    final byDay = {for (final d in days) d.day: d};
    final resolvedEffective = effective ?? _effectiveProgress;
    final isCurrentWeek = resolvedEffective.currentWeekNum == weekNum;

    if (isCurrentWeek &&
        byDay.containsKey(resolvedEffective.relativeDayIndex)) {
      return resolvedEffective.relativeDayIndex;
    }
    for (int dayNum = 1; dayNum <= 7; dayNum++) {
      final day = byDay[dayNum];
      if (day != null && !day.isRestDay) {
        return dayNum;
      }
    }
    if (days.isNotEmpty) {
      return days.first.day;
    }
    return 1;
  }

  DayProgressStatus _getDayProgressStatus(
    int dayNum,
    int weekNum,
    ({int currentWeekNum, int relativeDayIndex}) effective,
  ) {
    if (effective.currentWeekNum > weekNum) {
      return DayProgressStatus.past;
    } else if (effective.currentWeekNum < weekNum) {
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

  bool _isDayCompleted(WorkoutPlanDayDto? day, int weekNum) {
    if (day == null) return false;
    return _cachedDayCompleted[(weekNum, day.day)] ??
        WorkoutPlanScheduleUtils.isDayFinished(
          day: day,
          weekNum: weekNum,
          workoutPlanRecord: widget.workoutPlanRecord,
        );
  }

  bool _isDayMissed(
    WorkoutPlanDayDto? day,
    int weekNum,
    ({int currentWeekNum, int relativeDayIndex}) effective,
  ) {
    if (day == null || !WorkoutPlanScheduleUtils.isDayRequired(day)) {
      return false;
    }
    final status = _getDayProgressStatus(day.day, weekNum, effective);
    return status == DayProgressStatus.past && !_isDayCompleted(day, weekNum);
  }

  bool _isWeekCompleted(int weekNum) {
    return _cachedWeekCompleted[weekNum] ??
        WorkoutPlanScheduleUtils.isWeekFinished(
          weeks: widget.weeks,
          weekNum: weekNum,
          workoutPlanRecord: widget.workoutPlanRecord,
        );
  }

  void _jumpToToday(({int currentWeekNum, int relativeDayIndex}) effective) {
    final targetGroupIndex = _initialGroupIndex();
    final groupChanged = targetGroupIndex != _selectedGroupIndex;
    final group = widget.weeks[targetGroupIndex];
    final weekCount = group.endWeek >= group.startWeek
        ? (group.endWeek - group.startWeek + 1)
        : 0;
    final targetWeek = effective.currentWeekNum.clamp(
      group.startWeek,
      group.endWeek,
    );
    setState(() {
      _selectedGroupIndex = targetGroupIndex;
      _selectedWeek = targetWeek;
      _selectedDayByWeek[targetWeek] = effective.relativeDayIndex;
      if (groupChanged) {
        _initializedScroll = false;
        _lastWidth = 0;
      }
    });
    if (!groupChanged &&
        _carouselController.hasClients &&
        _lastWidth > 0 &&
        weekCount > 0) {
      final targetPage = (targetWeek - group.startWeek).clamp(0, weekCount - 1);
      _carouselController.animateTo(
        targetPage * _lastWidth,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.weeks.isEmpty) return const SizedBox.shrink();

    final sizes = context.appSizes;
    final theme = context.appTheme;
    final safeGroupIndex = _selectedGroupIndex.clamp(
      0,
      widget.weeks.length - 1,
    );
    final currentGroup = widget.weeks[safeGroupIndex];
    final weekCount = currentGroup.endWeek >= currentGroup.startWeek
        ? (currentGroup.endWeek - currentGroup.startWeek + 1)
        : 0;
    final effective = _effectiveProgress;
    final effectiveWeekNum = effective.currentWeekNum;
    final isCurrentWeek = effectiveWeekNum == _selectedWeek;
    final projectedDaysByWeek = _cachedProjectedDaysByWeek;
    final currentSelectedDay =
        _selectedDayByWeek[_selectedWeek] ??
        _initialSelectedDay(
          safeGroupIndex,
          _selectedWeek,
          effective: effective,
          projectedDays: projectedDaysByWeek[_selectedWeek],
        );
    final isViewingToday =
        _selectedWeek == effectiveWeekNum &&
        currentSelectedDay == effective.relativeDayIndex;

    return AppCard(
      margin: EdgeInsets.only(bottom: sizes.margins),
      borderColor: isCurrentWeek
          ? theme.primaryColor.withValues(alpha: 0.5)
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ActivePlanScheduleHeader(
            weekGroups: widget.weeks,
            selectedGroupIndex: safeGroupIndex,
            showJumpToToday: !isViewingToday,
            onJumpToToday: () => _jumpToToday(effective),
            onSelectGroup: (newIndex) {
              setState(() {
                _selectedGroupIndex = newIndex;
                _rebuildProgressAndProjectionCache();
                _selectedWeek = _initialSelectedWeek(newIndex);
                if (!_selectedDayByWeek.containsKey(_selectedWeek)) {
                  _selectedDayByWeek[_selectedWeek] = _initialSelectedDay(
                    _selectedGroupIndex,
                    _selectedWeek,
                    effective: effective,
                  );
                }
              });
              // Reposition after the new group's pages have been laid out.
              _initializedScroll = false;
              _lastWidth = 0;
            },
          ),
          if (weekCount > 1) ...[
            SizedBox(height: sizes.spacing),
            WorkoutPlanWeeksStrip(
              startWeek: currentGroup.startWeek,
              endWeek: currentGroup.endWeek,
              selectedWeek: _selectedWeek,
              onSelectWeek: (weekNum) {
                final targetPage = (weekNum - currentGroup.startWeek).clamp(
                  0,
                  weekCount - 1,
                );
                if (_carouselController.hasClients && _lastWidth > 0) {
                  _carouselController.animateTo(
                    targetPage * _lastWidth,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                  );
                }
                setState(() {
                  _selectedWeek = weekNum;
                  if (!_selectedDayByWeek.containsKey(weekNum)) {
                    _selectedDayByWeek[weekNum] = _initialSelectedDay(
                      _selectedGroupIndex,
                      weekNum,
                      effective: effective,
                      projectedDays: projectedDaysByWeek[weekNum],
                    );
                  }
                });
              },
              currentWeekNum: effectiveWeekNum,
              isWeekCompleted: _isWeekCompleted,
              getWeekWorkoutCount: (weekNum) {
                final cached = _cachedWeekWorkoutCount[weekNum];
                if (cached != null) return cached;
                return WorkoutPlanScheduleUtils.getScheduledWorkoutsCountForWeek(
                  week: currentGroup,
                  weekNum: weekNum,
                );
              },
            ),
          ],
          SizedBox(height: sizes.spacing),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              if (width <= 0) return const SizedBox.shrink();

              if (_lastWidth != width) {
                _lastWidth = width;
                if (_carouselController.hasClients) {
                  final targetPage = (_selectedWeek - currentGroup.startWeek)
                      .clamp(0, weekCount - 1);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || !_carouselController.hasClients) return;
                    _carouselController.jumpTo(targetPage * width);
                  });
                }
              }

              if (!_initializedScroll) {
                _initializedScroll = true;
                final targetPage = (_selectedWeek - currentGroup.startWeek)
                    .clamp(0, weekCount - 1);
                if (targetPage > 0) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || !_carouselController.hasClients) return;
                    _carouselController.jumpTo(targetPage * width);
                  });
                }
              }

              return NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (_selectedGroupIndex != safeGroupIndex) return false;
                  if (notification.depth == 0 &&
                      notification.metrics.axis == Axis.horizontal &&
                      width > 0) {
                    final page = (notification.metrics.pixels / width)
                        .round()
                        .clamp(0, weekCount - 1);
                    final newWeek = currentGroup.startWeek + page;
                    if (newWeek != _selectedWeek) {
                      setState(() {
                        _selectedWeek = newWeek;
                        if (!_selectedDayByWeek.containsKey(newWeek)) {
                          _selectedDayByWeek[newWeek] = _initialSelectedDay(
                            _selectedGroupIndex,
                            newWeek,
                            effective: effective,
                            projectedDays: projectedDaysByWeek[newWeek],
                          );
                        }
                      });
                    }
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  controller: _carouselController,
                  scrollDirection: Axis.horizontal,
                  physics: const PageScrollPhysics(),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < weekCount; i++)
                        SizedBox(
                          width: width,
                          child:
                              (_mountNeighborWeeks
                                  ? (currentGroup.startWeek + i - _selectedWeek)
                                            .abs() <=
                                        1
                                  : (currentGroup.startWeek + i) ==
                                        _selectedWeek)
                              ? IgnorePointer(
                                  ignoring:
                                      currentGroup.startWeek + i !=
                                      _selectedWeek,
                                  child: ExcludeSemantics(
                                    excluding:
                                        currentGroup.startWeek + i !=
                                        _selectedWeek,
                                    child: _buildWeekContent(
                                      context,
                                      currentGroup.startWeek + i,
                                      effective,
                                      projectedDaysByWeek[currentGroup
                                                  .startWeek +
                                              i] ??
                                          const [],
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildWeekContent(
    BuildContext context,
    int weekNum,
    ({int currentWeekNum, int relativeDayIndex}) effective,
    List<WorkoutPlanDayDto> projectedDays,
  ) {
    final sizes = context.appSizes;
    final byDay = {for (final d in projectedDays) d.day: d};
    final selectedDay =
        _selectedDayByWeek[weekNum] ??
        _initialSelectedDay(
          _selectedGroupIndex,
          weekNum,
          effective: effective,
          projectedDays: projectedDays,
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WorkoutPlanWeekStrip(
          days: projectedDays,
          selectedDay: selectedDay,
          onSelectDay: (dayNum) {
            setState(() {
              _selectedDayByWeek[weekNum] = dayNum;
            });
          },
          getDayProgressStatus: (d) =>
              _getDayProgressStatus(d, weekNum, effective),
          isDayCompleted: (d) => _isDayCompleted(byDay[d], weekNum),
          isDayMissed: (d) => _isDayMissed(byDay[d], weekNum, effective),
        ),
        SizedBox(height: sizes.spacing),
        _buildSelectedDayPanel(context, byDay, weekNum, selectedDay, effective),
      ],
    );
  }

  Widget _buildSelectedDayPanel(
    BuildContext context,
    Map<int, WorkoutPlanDayDto> byDay,
    int weekNum,
    int selectedDayNum,
    ({int currentWeekNum, int relativeDayIndex}) effective,
  ) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final selectedDay = byDay[selectedDayNum];

    if (selectedDay == null) {
      return Container(
        padding: EdgeInsets.all(sizes.padding),
        decoration: BoxDecoration(
          color: colors.surfaceVariant.withValues(alpha: 0.35),
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Center(
          child: Text(
            'No workout scheduled for Day $selectedDayNum',
            style: TextStyle(
              fontSize: sizes.fontSize,
              color: colors.textSubtle,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      );
    }

    final status = _getDayProgressStatus(selectedDay.day, weekNum, effective);
    final workoutRecords = _recordsForDay(weekNum, selectedDay.day);
    final planRecordId = widget.workoutPlanRecord?.id ?? 0;

    return ActiveWorkoutPlanDayTile(
      day: selectedDay,
      status: status,
      week: weekNum,
      workoutPlanRecordId: planRecordId,
      isLoading: widget.isLoading,
      allowBonusRecording: WorkoutPlanScheduleUtils.allowsBonusOptionalWorkouts(
        widget.workoutPlanRecord?.status,
      ),
      workoutRecords: workoutRecords,
      onSkipWorkout: planRecordId == 0
          ? null
          : (planWorkout) => _skipWorkout(
              weekNum: weekNum,
              day: selectedDay.day,
              planWorkout: planWorkout,
              existingRecords: workoutRecords,
            ),
      onSkipDay: planRecordId == 0
          ? null
          : () => _skipDay(
              weekNum: weekNum,
              day: selectedDay,
              existingRecords: workoutRecords,
            ),
    );
  }

  List<WorkoutPlanWorkoutRecordDto> _recordsForDay(int weekNum, int dayNum) =>
      _cachedRecordsByWeekDay[(weekNum, dayNum)] ?? const [];

  Future<void> _skipWorkout({
    required int weekNum,
    required int day,
    required WorkoutPlanWorkoutDto planWorkout,
    required List<WorkoutPlanWorkoutRecordDto> existingRecords,
  }) async {
    final planRecordId = widget.workoutPlanRecord?.id;
    if (planRecordId == null) return;
    final cubit = context.read<WorkoutPlanRecordCubit>();
    final showUndo = captureUndoSkipSnackBar(context, cubit: cubit);
    final beforeRecord = cubit.state.currentPlanRecord.currentPlanRecord;
    final existing = existingRecords
        .where((record) => record.position == planWorkout.position)
        .firstOrNull;
    final ok = await cubit.skipPlanWorkout(
      workoutPlanRecordId: planRecordId,
      week: weekNum,
      day: day,
      workoutPosition: planWorkout.position,
      workoutId: planWorkout.workoutId,
      existingWorkoutRecordId: existing?.workoutRecordId,
    );
    if (!ok) return;
    final afterRecord = cubit.state.currentPlanRecord.currentPlanRecord;
    if (beforeRecord == null ||
        beforeRecord.id != planRecordId ||
        afterRecord == null ||
        afterRecord.id != planRecordId) {
      return;
    }
    final undoSlots = UndoSkipPlanSlotInput.diffSkippedSlots(
      before: beforeRecord,
      after: afterRecord,
      week: weekNum,
      day: day,
      workoutPosition: planWorkout.position,
    );
    showUndo(
      message: 'Skipped ${planWorkout.workout?.name ?? 'workout'}',
      planRecordId: planRecordId,
      week: weekNum,
      slots: undoSlots,
    );
  }

  Future<void> _skipDay({
    required int weekNum,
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
    final cubit = context.read<WorkoutPlanRecordCubit>();
    final showUndo = captureUndoSkipSnackBar(context, cubit: cubit);
    final beforeRecord = cubit.state.currentPlanRecord.currentPlanRecord;
    final ok = await cubit.skipPlanDay(
      workoutPlanRecordId: planRecordId,
      week: weekNum,
      day: day.day,
      planWorkouts: requiredWorkouts,
      existingRecords: existingRecords,
    );
    if (!ok) return;
    final afterRecord = cubit.state.currentPlanRecord.currentPlanRecord;
    if (beforeRecord == null ||
        beforeRecord.id != planRecordId ||
        afterRecord == null ||
        afterRecord.id != planRecordId) {
      return;
    }
    final undoSlots = UndoSkipPlanSlotInput.diffSkippedSlots(
      before: beforeRecord,
      after: afterRecord,
      week: weekNum,
      day: day.day,
    );
    showUndo(
      message: 'Skipped Day ${day.day}',
      planRecordId: planRecordId,
      week: weekNum,
      slots: undoSlots,
    );
  }
}
