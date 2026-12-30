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

import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import '../../../models/sqlite/workout_plan_day_model.dart';
import '../../../models/sqlite/workout_plan_week_model.dart';
import '../../../models/sqlite/workout_plan_workout_model.dart';
import '../../../utils/enums.dart';
import '../dtos/workout_plan_day_dto.dart';
import '../dtos/workout_plan_record_dto.dart';
import '../dtos/workout_plan_week_dto.dart';
import '../dtos/workout_plan_workout_dto.dart';
import '../dtos/workout_plan_workout_record_dto.dart';

typedef RequiredDaySummary = ({
  int day,
  bool isRestDay,
  bool isOptional,
  int requiredWorkoutsCount,
});

typedef TemplateTreeIndex = ({
  Map<int, WorkoutPlanDay> dayById,
  Map<int, List<WorkoutPlanDay>> daysByWeekId,
  Map<int, List<WorkoutPlanWorkout>> workoutsByDayId,
});

enum WorkoutPlanDayCadenceState {
  completed,
  missed,
  scheduled,
  optional,
  rest,
  empty,
}

final class WorkoutPlanDayCadence extends Equatable {
  final int dayNum;
  final WorkoutPlanDayCadenceState state;
  final bool isToday;

  const WorkoutPlanDayCadence({
    required this.dayNum,
    required this.state,
    required this.isToday,
  });

  @override
  List<Object?> get props => [dayNum, state, isToday];
}

final class WorkoutPlanWeekCadence extends Equatable {
  final int weekNum;
  final List<WorkoutPlanDayCadence> days;
  final bool isCalendarToday;
  final bool isBannerForCalendarToday;

  const WorkoutPlanWeekCadence({
    required this.weekNum,
    required this.days,
    required this.isCalendarToday,
    required this.isBannerForCalendarToday,
  });

  @override
  List<Object?> get props => [
    weekNum,
    days,
    isCalendarToday,
    isBannerForCalendarToday,
  ];
}

abstract final class WorkoutPlanScheduleUtils {
  static const int maxFixedDaysPerWeek = 7;
  static const int maxMovingCycleDays = 35;

  /// Computes the 1-based `(week, day)` calendar position relative to
  /// [startedAt], clamping negative elapsed days (clock/timezone skew) to 0.
  static ({int week, int day}) calendarPosition(
    DateTime startedAt, {
    DateTime? now,
  }) {
    final daysSinceStart = math.max(
      0,
      (now ?? DateTime.now()).difference(startedAt).inDays,
    );
    return (week: (daysSinceStart ~/ 7) + 1, day: (daysSinceStart % 7) + 1);
  }

  /// Returns the duration until the next elapsed 24-hour plan day boundary
  /// after [now] relative to [startedAt].
  static Duration durationUntilNextPlanDay(
    DateTime startedAt, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final elapsed = current.difference(startedAt);
    if (elapsed.isNegative) {
      return -elapsed;
    }
    final nextDay = elapsed.inDays + 1;
    return startedAt.add(Duration(days: nextDay)).difference(current);
  }

  static int _weekCount(int startWeek, int endWeek) =>
      endWeek >= startWeek ? endWeek - startWeek + 1 : 0;

  static int maxDaysForWeekBlock({
    required WorkoutPlanWeekScheduleMode scheduleMode,
    required int startWeek,
    required int endWeek,
  }) {
    if (!scheduleMode.isMoving) {
      return maxFixedDaysPerWeek;
    }
    final weekCount = math.max(1, _weekCount(startWeek, endWeek));
    return math.min(weekCount * maxFixedDaysPerWeek, maxMovingCycleDays);
  }

  static int maxDaysForPlanBlock({
    required WorkoutPlanScheduleType scheduleType,
    required int startWeek,
    required int endWeek,
  }) {
    return maxDaysForWeekBlock(
      scheduleMode: scheduleType.isMoving
          ? WorkoutPlanWeekScheduleMode.moving
          : WorkoutPlanWeekScheduleMode.manual,
      startWeek: startWeek,
      endWeek: endWeek,
    );
  }

  static List<T> _sortedByDay<T>(List<T> items, int Function(T) dayOf) {
    var isSorted = true;
    for (int i = 1; i < items.length; i++) {
      if (dayOf(items[i - 1]) > dayOf(items[i])) {
        isSorted = false;
        break;
      }
    }
    if (isSorted) return items;
    return List<T>.from(items)..sort((a, b) => dayOf(a).compareTo(dayOf(b)));
  }

  /// Distributes and pads [days] with rest days according to the week's [scheduleMode].
  ///
  /// For [WorkoutPlanWeekScheduleMode.moving], returns the raw sorted cycle days
  /// unchanged without truncating to 7 or inserting automatic rest days.
  static List<WorkoutPlanDayDto> addRestDays(
    WorkoutPlanWeekScheduleMode scheduleMode,
    List<WorkoutPlanDayDto> days,
  ) {
    if (days.isEmpty) {
      return [];
    }

    return switch (scheduleMode) {
      WorkoutPlanWeekScheduleMode.moving => _sortedByDay(days, (d) => d.day),
      WorkoutPlanWeekScheduleMode.manual =>
        days.take(maxFixedDaysPerWeek).toList(),
      WorkoutPlanWeekScheduleMode.automatic => _addRestDaysAutomatic(
        days.take(maxFixedDaysPerWeek).toList(),
      ),
      WorkoutPlanWeekScheduleMode.hybrid => _addRestDaysHybrid(
        days.take(maxFixedDaysPerWeek).toList(),
      ),
    };
  }

  static T _cycleDayAt<T>(
    List<T> sortedCycle,
    int startWeek,
    int weekNum,
    int weekDay,
  ) {
    final dayOffset =
        (weekNum - startWeek) * maxFixedDaysPerWeek + (weekDay - 1);
    return sortedCycle[dayOffset % sortedCycle.length];
  }

  /// Projects [week]'s template days onto the 7 calendar days (`D1..D7`) for a
  /// specific calendar [weekNum] within `[week.startWeek, week.endWeek]`.
  static List<WorkoutPlanDayDto> resolveDaysForWeek({
    required WorkoutPlanWeekDto week,
    required int weekNum,
  }) {
    if (week.days.isEmpty) {
      return const [];
    }
    if (!week.scheduleMode.isMoving) {
      return week.days;
    }

    final sortedCycle = _sortedByDay(week.days, (d) => d.day);
    final effectiveWeek = weekNum < week.startWeek ? week.startWeek : weekNum;

    return List<WorkoutPlanDayDto>.generate(maxFixedDaysPerWeek, (index) {
      final weekDay = index + 1;
      final template = _cycleDayAt(
        sortedCycle,
        week.startWeek,
        effectiveWeek,
        weekDay,
      );
      return template.copyWith(day: weekDay);
    });
  }

  /// Returns `true` when either the parent day or the workout itself is optional.
  static bool effectiveOptional({
    required bool isDayOptional,
    required bool isWorkoutOptional,
  }) => isDayOptional || isWorkoutOptional;

  /// Returns `true` when [workout] on [day] is optional (either the day itself
  /// or the workout is marked optional).
  static bool isWorkoutOptional(
    WorkoutPlanDayDto day,
    WorkoutPlanWorkoutDto workout,
  ) {
    return effectiveOptional(
      isDayOptional: day.isOptional,
      isWorkoutOptional: workout.isOptional,
    );
  }

  static bool _hasScheduledWorkouts(WorkoutPlanDayDto day) =>
      !day.isRestDay && (day.planWorkouts?.isNotEmpty ?? false);

  static List<T> requiredOrAll<T>(List<T> requiredItems, List<T> allItems) =>
      requiredItems.isNotEmpty ? requiredItems : allItems;

  /// Returns the required workouts scheduled on [day] (empty for rest days,
  /// optional days, or days where all workouts are optional).
  static List<WorkoutPlanWorkoutDto> requiredWorkoutsForDay(
    WorkoutPlanDayDto day,
  ) {
    if (day.isRestDay || day.isOptional) {
      return const [];
    }
    final workouts = day.planWorkouts;
    if (workouts == null || workouts.isEmpty) {
      return const [];
    }
    return workouts.where((w) => !w.isOptional).toList();
  }

  /// Returns the target workouts used to evaluate completion for [day]:
  /// required workouts if any exist, otherwise all scheduled workouts on [day].
  static List<WorkoutPlanWorkoutDto> completionTargetWorkouts(
    WorkoutPlanDayDto day,
  ) {
    if (!_hasScheduledWorkouts(day)) {
      return const [];
    }
    return requiredOrAll(requiredWorkoutsForDay(day), day.planWorkouts!);
  }

  static bool _countsAsRequired(RequiredDaySummary day) {
    return !day.isRestDay && !day.isOptional && day.requiredWorkoutsCount > 0;
  }

  /// Returns `true` when [day] contains at least one required workout.
  static bool isDayRequired(WorkoutPlanDayDto day) {
    if (day.isRestDay || day.isOptional) {
      return false;
    }
    final workouts = day.planWorkouts;
    if (workouts != null) {
      return workouts.any((w) => !w.isOptional);
    }
    return day.totalWorkouts > 0;
  }

  /// Returns `true` when [day] is a non-rest workout day with no required
  /// workouts (either marked optional at day level or every workout is optional).
  static bool isDayOptional(WorkoutPlanDayDto day) {
    if (day.isRestDay) return false;
    final workouts = day.planWorkouts;
    if (workouts == null || workouts.isEmpty) {
      return day.isOptional && day.totalWorkouts > 0;
    }
    return day.isOptional || workouts.every((w) => w.isOptional);
  }

  /// Builds a [RequiredDaySummary] from day and workout optionality flags.
  static RequiredDaySummary summarizeDay({
    required int day,
    required bool isRestDay,
    required bool isOptional,
    required Iterable<bool> workoutOptionalFlags,
  }) => (
    day: day,
    isRestDay: isRestDay,
    isOptional: isOptional,
    requiredWorkoutsCount: (isRestDay || isOptional)
        ? 0
        : workoutOptionalFlags.where((optional) => !optional).length,
  );

  /// Computes required workout-day and workout totals for a single template
  /// cycle (per week for fixed modes, per cycle for moving mode).
  static ({int totalDays, int totalWorkouts}) computeTemplateRequiredTotals(
    Iterable<RequiredDaySummary> days,
  ) {
    int totalDays = 0;
    int totalWorkouts = 0;
    for (final day in days) {
      if (_countsAsRequired(day)) {
        totalDays++;
        totalWorkouts += day.requiredWorkoutsCount;
      }
    }
    return (totalDays: totalDays, totalWorkouts: totalWorkouts);
  }

  /// Computes exact required workout-day and workout totals across all calendar
  /// weeks `[startWeek, endWeek]` of a week block, accounting for moving-day
  /// cycle wrap-around and optionality.
  static ({int totalDays, int totalWorkouts}) computeBlockRequiredTotals({
    required WorkoutPlanWeekScheduleMode scheduleMode,
    required int startWeek,
    required int endWeek,
    required List<RequiredDaySummary> days,
  }) {
    final weekCount = _weekCount(startWeek, endWeek);
    if (weekCount <= 0 || days.isEmpty) {
      return (totalDays: 0, totalWorkouts: 0);
    }

    if (!scheduleMode.isMoving) {
      final singleWeek = computeTemplateRequiredTotals(days);
      return (
        totalDays: singleWeek.totalDays * weekCount,
        totalWorkouts: singleWeek.totalWorkouts * weekCount,
      );
    }

    final sortedCycle = _sortedByDay(days, (d) => d.day);
    int totalDays = 0;
    int totalWorkouts = 0;
    for (int weekNum = startWeek; weekNum <= endWeek; weekNum++) {
      for (int weekDay = 1; weekDay <= maxFixedDaysPerWeek; weekDay++) {
        final template = _cycleDayAt(sortedCycle, startWeek, weekNum, weekDay);
        if (_countsAsRequired(template)) {
          totalDays++;
          totalWorkouts += template.requiredWorkoutsCount;
        }
      }
    }
    return (totalDays: totalDays, totalWorkouts: totalWorkouts);
  }

  /// Computes both single-template and full-block required totals for a week block.
  static ({
    ({int totalDays, int totalWorkouts}) templateTotals,
    ({int totalDays, int totalWorkouts}) blockTotals,
  })
  computeWeekTotals({
    required WorkoutPlanWeekScheduleMode scheduleMode,
    required int startWeek,
    required int endWeek,
    required List<RequiredDaySummary> daySummaries,
  }) {
    return (
      templateTotals: computeTemplateRequiredTotals(daySummaries),
      blockTotals: computeBlockRequiredTotals(
        scheduleMode: scheduleMode,
        startWeek: startWeek,
        endWeek: endWeek,
        days: daySummaries,
      ),
    );
  }

  /// Builds [RequiredDaySummary] entries from SQLite day and workout models.
  static List<RequiredDaySummary> buildRequiredDaySummaries(
    Iterable<WorkoutPlanDay> days,
    Iterable<WorkoutPlanWorkout> planWorkouts,
  ) {
    final requiredWorkoutsByDayId = <int, int>{};
    for (final workout in planWorkouts) {
      if (!workout.isOptional) {
        requiredWorkoutsByDayId.update(
          workout.workoutPlanDayId,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
    }
    return days
        .map<RequiredDaySummary>(
          (day) => (
            day: day.day,
            isRestDay: day.isRestDay,
            isOptional: day.isOptional,
            requiredWorkoutsCount: (day.isRestDay || day.isOptional)
                ? 0
                : (requiredWorkoutsByDayId[day.id] ?? 0),
          ),
        )
        .toList();
  }

  /// Computes exact required week, day, and workout totals across all blocks of
  /// a plan version from its SQLite week, day, and workout rows.
  static ({int totalWeeks, int totalDays, int totalWorkouts})
  computeVersionRequiredTotals({
    required Iterable<WorkoutPlanWeek> weeks,
    required Iterable<WorkoutPlanDay> days,
    required Iterable<WorkoutPlanWorkout> planWorkouts,
  }) {
    final daysByWeekId = <int, List<WorkoutPlanDay>>{};
    for (final day in days) {
      daysByWeekId.putIfAbsent(day.workoutPlanWeekId, () => []).add(day);
    }
    final workoutsByWeekId = <int, List<WorkoutPlanWorkout>>{};
    for (final workout in planWorkouts) {
      workoutsByWeekId
          .putIfAbsent(workout.workoutPlanWeekId, () => [])
          .add(workout);
    }

    int totalWeeks = 0;
    int totalDays = 0;
    int totalWorkouts = 0;
    for (final week in weeks) {
      if (week.endWeek > totalWeeks) {
        totalWeeks = week.endWeek;
      }
      final int weekCount = _weekCount(week.startWeek, week.endWeek);
      final weekDays = daysByWeekId[week.id] ?? const <WorkoutPlanDay>[];
      if (weekDays.isEmpty && !week.scheduleMode.isMoving) {
        totalDays += week.totalDays * weekCount;
        totalWorkouts += week.totalWorkouts * weekCount;
        continue;
      }
      final summaries = buildRequiredDaySummaries(
        weekDays,
        workoutsByWeekId[week.id] ?? const <WorkoutPlanWorkout>[],
      );
      final blockTotals = computeBlockRequiredTotals(
        scheduleMode: week.scheduleMode,
        startWeek: week.startWeek,
        endWeek: week.endWeek,
        days: summaries,
      );
      totalDays += blockTotals.totalDays;
      totalWorkouts += blockTotals.totalWorkouts;
    }

    return (
      totalWeeks: totalWeeks,
      totalDays: totalDays,
      totalWorkouts: totalWorkouts,
    );
  }

  static int _dayWorkoutCount(WorkoutPlanDayDto day) =>
      day.isRestDay ? 0 : (day.planWorkouts?.length ?? day.totalWorkouts);

  /// Returns the total scheduled workouts across [days].
  static int countScheduledWorkouts(Iterable<WorkoutPlanDayDto> days) {
    int total = 0;
    for (final day in days) {
      total += _dayWorkoutCount(day);
    }
    return total;
  }

  /// Returns the total scheduled workouts (required + optional) in calendar
  /// [weekNum] for [week].
  static int getScheduledWorkoutsCountForWeek({
    required WorkoutPlanWeekDto week,
    required int weekNum,
  }) {
    if (week.days.isEmpty) {
      return 0;
    }
    if (!week.scheduleMode.isMoving) {
      return countScheduledWorkouts(week.days);
    }

    final sortedCycle = _sortedByDay(week.days, (d) => d.day);
    final effectiveWeek = weekNum < week.startWeek ? week.startWeek : weekNum;
    int total = 0;
    for (int weekDay = 1; weekDay <= maxFixedDaysPerWeek; weekDay++) {
      final day = _cycleDayAt(
        sortedCycle,
        week.startWeek,
        effectiveWeek,
        weekDay,
      );
      total += _dayWorkoutCount(day);
    }
    return total;
  }

  static List<WorkoutPlanDayDto> _addRestDaysAutomatic(
    List<WorkoutPlanDayDto> days,
  ) {
    switch (days.length) {
      case 1:
        return [
          days[0],
          for (int i = 0; i < 6; i++) WorkoutPlanDayDto.autoRestDay(i + 2),
        ];
      case 2:
        return [
          days[0],
          for (int i = 2; i < 4; i++) WorkoutPlanDayDto.autoRestDay(i),
          days[1].copyWith(day: 4),
          for (int i = 5; i <= 7; i++) WorkoutPlanDayDto.autoRestDay(i),
        ];
      case 3:
        return [
          days[0],
          WorkoutPlanDayDto.autoRestDay(2),
          days[1].copyWith(day: 3),
          WorkoutPlanDayDto.autoRestDay(4),
          days[2].copyWith(day: 5),
          for (int i = 6; i <= 7; i++) WorkoutPlanDayDto.autoRestDay(i),
        ];
      case 4:
        return [
          days[0],
          days[1],
          WorkoutPlanDayDto.autoRestDay(3),
          days[2].copyWith(day: 4),
          days[3].copyWith(day: 5),
          for (int i = 6; i <= 7; i++) WorkoutPlanDayDto.autoRestDay(i),
        ];
      case 5:
        return [
          ...days,
          for (int i = 6; i <= 7; i++) WorkoutPlanDayDto.autoRestDay(i),
        ];
      case 6:
        return [...days, WorkoutPlanDayDto.autoRestDay(7)];
      case 7:
      default:
        return days;
    }
  }

  static List<WorkoutPlanDayDto> _addRestDaysHybrid(
    List<WorkoutPlanDayDto> days,
  ) {
    final int nextDay = days.length + 1;
    if (nextDay > 7) {
      return days;
    }

    return [
      ...days,
      for (int i = nextDay; i <= 7; i++) WorkoutPlanDayDto.autoRestDay(i),
    ];
  }

  /// Calculates the 1-based calendar weekday (1 to 7) for a day at [dayIndex]
  /// in a list of [totalDays] non-rest days, given the [scheduleMode] and the
  /// [storedDay] stored in the database.
  static int getScheduledDayNumber({
    required WorkoutPlanWeekScheduleMode scheduleMode,
    required int dayIndex,
    required int totalDays,
    required int storedDay,
  }) {
    switch (scheduleMode) {
      case WorkoutPlanWeekScheduleMode.manual:
      case WorkoutPlanWeekScheduleMode.hybrid:
      case WorkoutPlanWeekScheduleMode.moving:
        return storedDay;
      case WorkoutPlanWeekScheduleMode.automatic:
        switch (totalDays) {
          case 1:
            return 1;
          case 2:
            return dayIndex == 0 ? 1 : 4;
          case 3:
            if (dayIndex == 0) return 1;
            if (dayIndex == 1) return 3;
            return 5;
          case 4:
            if (dayIndex == 0) return 1;
            if (dayIndex == 1) return 2;
            if (dayIndex == 2) return 4;
            return 5;
          default:
            return dayIndex + 1;
        }
    }
  }

  /// Finds the template [WorkoutPlanDay] that corresponds to the given
  /// calendar [weekDay] (1 to 7) and, for moving-day schedules, calendar
  /// [weekNum] relative to the week block's [startWeek].
  ///
  /// For [WorkoutPlanWeekScheduleMode.automatic], [days] are mapped to their
  /// spaced calendar days (e.g. Days 1, 3, 5 for a 3-day plan).
  /// For [WorkoutPlanWeekScheduleMode.moving], [days] repeat sequentially
  /// across calendar days starting from [startWeek] Day 1.
  /// If [weekDay] represents an automatic rest day or no matching template day
  /// exists, returns `null`.
  static T? resolveTemplateDay<T extends WorkoutPlanDay>({
    required WorkoutPlanWeekScheduleMode scheduleMode,
    required List<T> days,
    required int weekDay,
    int? weekNum,
    int? startWeek,
  }) {
    if (days.isEmpty || weekDay < 1 || weekDay > 7) {
      return null;
    }

    if (scheduleMode.isMoving) {
      final effectiveStartWeek = startWeek ?? 1;
      final effectiveWeekNum = weekNum ?? effectiveStartWeek;
      if (effectiveWeekNum < effectiveStartWeek) {
        return null;
      }
      final sortedDays = _sortedByDay(days, (d) => d.day);
      return _cycleDayAt(
        sortedDays,
        effectiveStartWeek,
        effectiveWeekNum,
        weekDay,
      );
    }

    if (scheduleMode == WorkoutPlanWeekScheduleMode.manual ||
        scheduleMode == WorkoutPlanWeekScheduleMode.hybrid) {
      for (final day in days) {
        if (day.day == weekDay) {
          return day;
        }
      }
      return null;
    }

    // For automatic mode:
    final sortedDays = _sortedByDay(days, (d) => d.day);
    final int totalDays = sortedDays.length;

    for (int i = 0; i < sortedDays.length; i++) {
      final scheduledDay = getScheduledDayNumber(
        scheduleMode: scheduleMode,
        dayIndex: i,
        totalDays: totalDays,
        storedDay: sortedDays[i].day,
      );
      if (scheduledDay == weekDay) {
        return sortedDays[i];
      }
    }

    return null;
  }

  /// Returns `true` when [status] represents a finished outcome (`completed`,
  /// `skipped`, or `abandoned`).
  static bool isTerminalStatus(ProgressStatus status) => status.isFinished;

  /// Returns `true` when [status] represents a finished plan that still allows
  /// recording bonus optional workouts (`completed` or `skipped`).
  static bool allowsBonusOptionalWorkouts(ProgressStatus? status) =>
      status?.isResolved ?? false;

  static int _lastWeek(Iterable<WorkoutPlanWeekDto> weeks) =>
      weeks.fold(0, (maxWeek, w) => math.max(maxWeek, w.endWeek));

  static WorkoutPlanWeekDto? _blockFor(
    List<WorkoutPlanWeekDto> weeks,
    int weekNum,
  ) => weeks
      .where((w) => weekNum >= w.startWeek && weekNum <= w.endWeek)
      .firstOrNull;

  static bool _hasAnyRequiredDays(List<WorkoutPlanWeekDto> weeks) =>
      weeks.any((w) => w.days.any(isDayRequired));

  /// Returns the subset of [planWorkouts] that are required and not yet
  /// resolved (`completed` or `skipped`) in [byPosition].
  static List<WorkoutPlanWorkoutDto> pendingRequiredWorkouts(
    List<WorkoutPlanWorkoutDto> planWorkouts,
    Map<int, WorkoutPlanWorkoutRecordDto> byPosition,
  ) {
    return [
      for (final planWorkout in planWorkouts)
        if (!planWorkout.isOptional &&
            !(byPosition[planWorkout.position]?.status.isResolved ?? false))
          planWorkout,
    ];
  }

  /// Indexes template [days] and [workouts] by ID, week ID, and day ID.
  static TemplateTreeIndex indexTemplateTree({
    required Iterable<WorkoutPlanDay> days,
    required Iterable<WorkoutPlanWorkout> workouts,
  }) {
    final dayById = <int, WorkoutPlanDay>{};
    final daysByWeekId = <int, List<WorkoutPlanDay>>{};
    for (final td in days) {
      if (td.id != null) {
        dayById[td.id!] = td;
      }
      daysByWeekId.putIfAbsent(td.workoutPlanWeekId, () => []).add(td);
    }
    final workoutsByDayId = <int, List<WorkoutPlanWorkout>>{};
    for (final tw in workouts) {
      workoutsByDayId.putIfAbsent(tw.workoutPlanDayId, () => []).add(tw);
    }
    return (
      dayById: dayById,
      daysByWeekId: daysByWeekId,
      workoutsByDayId: workoutsByDayId,
    );
  }

  /// Resolves all scheduled `(week, day, position)` slots in [calendarWeek]
  /// for [block] in a single pass, partitioned into `required` and `optional`.
  static ({List<(int, int, int)> required, List<(int, int, int)> optional})
  scheduledSlotsForWeek({
    required WorkoutPlanWeek block,
    required int calendarWeek,
    required Map<int, List<WorkoutPlanDay>> templateDaysByWeekId,
    required Map<int, List<WorkoutPlanWorkout>> templateWorkoutsByDayId,
  }) {
    final blockDays = templateDaysByWeekId[block.id] ?? const [];
    if (blockDays.isEmpty) {
      return (required: const [], optional: const []);
    }
    final requiredSlots = <(int, int, int)>[];
    final optionalSlots = <(int, int, int)>[];
    for (
      int calendarDay = 1;
      calendarDay <= maxFixedDaysPerWeek;
      calendarDay++
    ) {
      final resolvedDay = resolveTemplateDay(
        scheduleMode: block.scheduleMode,
        days: blockDays,
        weekDay: calendarDay,
        weekNum: calendarWeek,
        startWeek: block.startWeek,
      );
      if (resolvedDay == null ||
          resolvedDay.isRestDay ||
          resolvedDay.id == null) {
        continue;
      }
      final dayWorkouts = templateWorkoutsByDayId[resolvedDay.id!] ?? const [];
      for (final tw in dayWorkouts) {
        final slot = (calendarWeek, calendarDay, tw.position);
        if (effectiveOptional(
          isDayOptional: resolvedDay.isOptional,
          isWorkoutOptional: tw.isOptional,
        )) {
          optionalSlots.add(slot);
        } else {
          requiredSlots.add(slot);
        }
      }
    }
    return (required: requiredSlots, optional: optionalSlots);
  }

  /// Computes the aggregate terminal status (`skipped` if all slots are
  /// skipped, otherwise `completed`) when every slot in [targetSlots] is
  /// resolved in [statusBySlot], or `null` if any target slot is unresolved.
  static ProgressStatus? resolveTerminalStatus(
    List<(int, int, int)> targetSlots,
    Map<(int, int, int), ProgressStatus> statusBySlot,
  ) {
    if (targetSlots.isEmpty) return null;
    var allSkipped = true;
    for (final slot in targetSlots) {
      final st = statusBySlot[slot];
      if (st == null || !st.isResolved) {
        return null;
      }
      if (st != ProgressStatus.skipped) {
        allSkipped = false;
      }
    }
    return allSkipped ? ProgressStatus.skipped : ProgressStatus.completed;
  }

  /// Computes the next `(status, completedAt)` update for a day, week, or plan
  /// record given [terminalStatus], or `null` when no persistence update is
  /// needed.
  static ({ProgressStatus status, int? completedAt})? nextCompletionState({
    required ProgressStatus? terminalStatus,
    required ProgressStatus currentStatus,
    required int? completedAt,
    required int now,
  }) {
    if (terminalStatus != null) {
      if (currentStatus == terminalStatus && completedAt != null) {
        return null;
      }
      return (status: terminalStatus, completedAt: completedAt ?? now);
    }
    if (currentStatus != ProgressStatus.inProgress || completedAt != null) {
      return (status: ProgressStatus.inProgress, completedAt: null);
    }
    return null;
  }

  static Set<(int, int, int)> _finishedSlotKeys(WorkoutPlanRecordDto record) =>
      {
        for (final weekRecord in record.weeks)
          for (final dayRecord in weekRecord.days)
            for (final workoutRecord in dayRecord.workouts)
              if (isTerminalStatus(workoutRecord.status))
                (weekRecord.week, dayRecord.day, workoutRecord.position),
      };

  /// Returns `true` when [recordDto] still has at least one scheduled optional
  /// workout across the SQLite template [weeks], [days], and [workouts] without
  /// a finished workout-record status.
  static bool hasUnfinishedOptionalTemplateSlots({
    required Iterable<WorkoutPlanWeek> weeks,
    required Iterable<WorkoutPlanDay> days,
    required Iterable<WorkoutPlanWorkout> workouts,
    required WorkoutPlanRecordDto recordDto,
  }) {
    final finishedSlots = _finishedSlotKeys(recordDto);

    final index = indexTemplateTree(days: days, workouts: workouts);
    for (final block in weeks) {
      for (int w = block.startWeek; w <= block.endWeek; w++) {
        final weekSlots = scheduledSlotsForWeek(
          block: block,
          calendarWeek: w,
          templateDaysByWeekId: index.daysByWeekId,
          templateWorkoutsByDayId: index.workoutsByDayId,
        );
        for (final slot in weekSlots.optional) {
          if (!finishedSlots.contains(slot)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /// Returns `true` when [day] has scheduled workouts and either its day record
  /// or all required workout records (or all optional workout records if the
  /// day has no required workouts) in [weekNum] have a terminal status
  /// (`completed`, `skipped`, or `abandoned`).
  static bool isDayFinished({
    required WorkoutPlanDayDto day,
    required int weekNum,
    required WorkoutPlanRecordDto? workoutPlanRecord,
  }) => _isDayFinishedIndexed(
    day: day,
    weekNum: weekNum,
    index: _RecordIndex.fromRecord(workoutPlanRecord),
  );

  static bool _isDayFinishedIndexed({
    required WorkoutPlanDayDto day,
    required int weekNum,
    required _RecordIndex index,
  }) {
    if (!_hasScheduledWorkouts(day)) {
      return false;
    }
    if (index.finishedDays.contains((weekNum, day.day))) {
      return true;
    }
    final targetWorkouts = completionTargetWorkouts(day);
    return targetWorkouts.every(
      (pw) => index.finishedSlots.contains((weekNum, day.day, pw.position)),
    );
  }

  /// Returns `true` when [weekNum] is marked completed/skipped/abandoned in
  /// [workoutPlanRecord] or all required workout days in the matching week
  /// projection are finished.
  static bool isWeekFinished({
    required List<WorkoutPlanWeekDto> weeks,
    required int weekNum,
    required WorkoutPlanRecordDto? workoutPlanRecord,
    bool treatOptionalOnlyAsFinished = false,
  }) {
    final status = _classifyWeek(
      weeks: weeks,
      weekNum: weekNum,
      index: _RecordIndex.fromRecord(workoutPlanRecord),
    );
    return status.explicit ||
        (treatOptionalOnlyAsFinished && status.optionalOnly);
  }

  static ({bool explicit, bool optionalOnly}) _classifyWeek({
    required List<WorkoutPlanWeekDto> weeks,
    required int weekNum,
    required _RecordIndex index,
  }) {
    if (index.finishedWeeks.contains(weekNum)) {
      return (explicit: true, optionalOnly: false);
    }
    final group = _blockFor(weeks, weekNum);
    if (group == null) {
      return (explicit: false, optionalOnly: false);
    }
    final projectedDays = resolveDaysForWeek(week: group, weekNum: weekNum);
    final requiredDays = projectedDays.where(isDayRequired).toList();
    if (requiredDays.isEmpty) {
      final scheduledDays = projectedDays.where(_hasScheduledWorkouts).toList();
      final allOptionalFinished =
          scheduledDays.isNotEmpty &&
          scheduledDays.every(
            (day) =>
                _isDayFinishedIndexed(day: day, weekNum: weekNum, index: index),
          );
      return (explicit: allOptionalFinished, optionalOnly: true);
    }
    final allRequiredFinished = requiredDays.every(
      (day) => _isDayFinishedIndexed(day: day, weekNum: weekNum, index: index),
    );
    return (explicit: allRequiredFinished, optionalOnly: false);
  }

  /// Counts how many calendar weeks from week `1` through the last week in
  /// [weeks] are finished in [workoutPlanRecord].
  static int countFinishedWeeks({
    required List<WorkoutPlanWeekDto> weeks,
    required WorkoutPlanRecordDto? workoutPlanRecord,
  }) {
    if (weeks.isEmpty || workoutPlanRecord == null) {
      return 0;
    }
    final maxWeek = _lastWeek(weeks);
    final hasAnyRequiredDays = _hasAnyRequiredDays(weeks);
    final index = _RecordIndex.fromRecord(workoutPlanRecord);
    final statuses = List<({bool explicit, bool optionalOnly})>.generate(
      maxWeek + 1,
      (w) => w > 0
          ? _classifyWeek(weeks: weeks, weekNum: w, index: index)
          : (explicit: false, optionalOnly: false),
    );
    int lastExplicitlyFinishedWeek = 0;
    for (int w = maxWeek; w >= 1; w--) {
      if (statuses[w].explicit) {
        lastExplicitlyFinishedWeek = w;
        break;
      }
    }

    int finished = 0;
    var passedPrefix = true;
    var hasExplicitlyFinished = false;
    for (int w = 1; w <= maxWeek; w++) {
      final status = statuses[w];
      if (status.explicit) {
        finished++;
        hasExplicitlyFinished = true;
        continue;
      }
      if (hasAnyRequiredDays && status.optionalOnly) {
        final isPassed =
            workoutPlanRecord.status.isFinished ||
            w < lastExplicitlyFinishedWeek ||
            (passedPrefix && hasExplicitlyFinished);
        if (isPassed) {
          finished++;
          continue;
        }
      }
      passedPrefix = false;
    }
    return finished;
  }

  /// Returns `true` when [workoutPlanRecord] still has at least one scheduled
  /// optional workout across [weeks] without a terminal workout-record status.
  static bool hasUnfinishedOptionalWorkouts({
    required List<WorkoutPlanWeekDto>? weeks,
    required WorkoutPlanRecordDto? workoutPlanRecord,
  }) {
    if (weeks == null || weeks.isEmpty || workoutPlanRecord == null) {
      return false;
    }

    final terminalSlots = _finishedSlotKeys(workoutPlanRecord);

    for (final group in weeks) {
      for (int weekNum = group.startWeek; weekNum <= group.endWeek; weekNum++) {
        final projectedDays = resolveDaysForWeek(week: group, weekNum: weekNum);
        for (final day in projectedDays) {
          if (!_hasScheduledWorkouts(day)) continue;
          for (final pw in day.planWorkouts!) {
            if (isWorkoutOptional(day, pw) &&
                !terminalSlots.contains((weekNum, day.day, pw.position))) {
              return true;
            }
          }
        }
      }
    }
    return false;
  }

  /// Computes the effective current week and day numbers by advancing past
  /// completed/skipped weeks and finished workout days.
  static ({int currentWeekNum, int relativeDayIndex}) resolveEffectiveProgress({
    required List<WorkoutPlanWeekDto> weeks,
    required int calendarWeekNum,
    required int calendarDayNum,
    required WorkoutPlanRecordDto? workoutPlanRecord,
  }) {
    if (weeks.isEmpty || workoutPlanRecord == null) {
      return (
        currentWeekNum: calendarWeekNum,
        relativeDayIndex: calendarDayNum,
      );
    }

    final index = _RecordIndex.fromRecord(workoutPlanRecord);
    return _resolveEffectiveProgressIndexed(
      weeks: weeks,
      calendarWeekNum: calendarWeekNum,
      calendarDayNum: calendarDayNum,
      index: index,
    );
  }

  static ({int currentWeekNum, int relativeDayIndex})
  _resolveEffectiveProgressIndexed({
    required List<WorkoutPlanWeekDto> weeks,
    required int calendarWeekNum,
    required int calendarDayNum,
    required _RecordIndex index,
  }) {
    final maxWeek = _lastWeek(weeks);
    if (maxWeek == 0 || calendarWeekNum > maxWeek) {
      return (
        currentWeekNum: calendarWeekNum,
        relativeDayIndex: calendarDayNum,
      );
    }
    final hasAnyRequiredDays = _hasAnyRequiredDays(weeks);

    int effectiveWeek = calendarWeekNum;
    bool foundUnfinishedWeek = false;
    for (int w = calendarWeekNum; w <= maxWeek; w++) {
      final status = _classifyWeek(weeks: weeks, weekNum: w, index: index);
      final isFinished =
          status.explicit || (hasAnyRequiredDays && status.optionalOnly);
      if (!isFinished) {
        effectiveWeek = w;
        foundUnfinishedWeek = true;
        break;
      }
    }

    if (!foundUnfinishedWeek) {
      return (
        currentWeekNum: calendarWeekNum,
        relativeDayIndex: calendarDayNum,
      );
    }

    final group = _blockFor(weeks, effectiveWeek);
    if (group == null) {
      return (
        currentWeekNum: effectiveWeek,
        relativeDayIndex: effectiveWeek > calendarWeekNum ? 1 : calendarDayNum,
      );
    }

    final projectedDays = resolveDaysForWeek(
      week: group,
      weekNum: effectiveWeek,
    );
    final sortedRequiredDays = _sortedByDay(
      projectedDays.where(isDayRequired).toList(),
      (d) => d.day,
    );
    final sortedWorkoutDays = _sortedByDay(
      projectedDays.where(_hasScheduledWorkouts).toList(),
      (d) => d.day,
    );

    WorkoutPlanDayDto? findNextUnfinishedDay({int afterDay = 0}) {
      bool isCandidate(WorkoutPlanDayDto day) =>
          day.day > afterDay &&
          !_isDayFinishedIndexed(
            day: day,
            weekNum: effectiveWeek,
            index: index,
          );
      return sortedRequiredDays.where(isCandidate).firstOrNull ??
          sortedWorkoutDays.where(isCandidate).firstOrNull;
    }

    if (effectiveWeek > calendarWeekNum) {
      final fallbackDay = sortedWorkoutDays.isNotEmpty
          ? sortedWorkoutDays.first.day
          : (projectedDays.isNotEmpty ? projectedDays.first.day : 1);
      return (
        currentWeekNum: effectiveWeek,
        relativeDayIndex: findNextUnfinishedDay()?.day ?? fallbackDay,
      );
    }

    final todayPlanDay = projectedDays
        .where((d) => d.day == calendarDayNum)
        .firstOrNull;
    if (todayPlanDay != null &&
        _isDayFinishedIndexed(
          day: todayPlanDay,
          weekNum: effectiveWeek,
          index: index,
        )) {
      final nextDay = findNextUnfinishedDay(afterDay: calendarDayNum);
      if (nextDay != null) {
        return (currentWeekNum: effectiveWeek, relativeDayIndex: nextDay.day);
      }
    }

    return (currentWeekNum: effectiveWeek, relativeDayIndex: calendarDayNum);
  }

  /// Resolves the 7-day cadence view for the active week matching
  /// `ActiveWorkoutPlanScheduleCard`'s group/week selection and day precedence,
  /// constructing [_RecordIndex] exactly once.
  static WorkoutPlanWeekCadence? resolveWeekCadence({
    required List<WorkoutPlanWeekDto>? weeks,
    required WorkoutPlanRecordDto? record,
    DateTime? now,
  }) {
    if (weeks == null || weeks.isEmpty) {
      return null;
    }

    final index = _RecordIndex.fromRecord(record);
    final (week: calendarWeekNum, day: calendarDayNum) = record != null
        ? calendarPosition(record.startedAt, now: now)
        : (week: 1, day: 1);

    final effective = record == null
        ? (currentWeekNum: calendarWeekNum, relativeDayIndex: calendarDayNum)
        : _resolveEffectiveProgressIndexed(
            weeks: weeks,
            calendarWeekNum: calendarWeekNum,
            calendarDayNum: calendarDayNum,
            index: index,
          );

    final matchedBlock = _blockFor(weeks, effective.currentWeekNum);
    final group = matchedBlock ?? weeks.first;
    final displayedWeekNum = matchedBlock != null
        ? effective.currentWeekNum
        : group.startWeek;

    final projected = resolveDaysForWeek(
      week: group,
      weekNum: displayedWeekNum,
    );
    final byDay = {for (final d in projected) d.day: d};

    final days = [
      for (int dayNum = 1; dayNum <= maxFixedDaysPerWeek; dayNum++)
        WorkoutPlanDayCadence(
          dayNum: dayNum,
          state: _classifyCadenceDay(
            day: byDay[dayNum],
            displayedWeekNum: displayedWeekNum,
            effective: effective,
            index: index,
          ),
          isToday:
              displayedWeekNum == effective.currentWeekNum &&
              dayNum == effective.relativeDayIndex,
        ),
    ];

    final todayCell = days.where((d) => d.isToday).firstOrNull;
    final isCalendarToday =
        todayCell != null &&
        effective.currentWeekNum == calendarWeekNum &&
        effective.relativeDayIndex == calendarDayNum;
    final todayDay = byDay[calendarDayNum];
    final hasCurrentDayBannerWorkout =
        isCalendarToday &&
        todayCell.state == WorkoutPlanDayCadenceState.completed &&
        todayDay != null &&
        _hasUnresolvedBannerWorkoutOnDay(
          day: todayDay,
          weekNum: calendarWeekNum,
          record: record,
        );
    final isBannerForCalendarToday =
        isCalendarToday &&
        todayCell.state != WorkoutPlanDayCadenceState.rest &&
        todayCell.state != WorkoutPlanDayCadenceState.empty &&
        (todayCell.state != WorkoutPlanDayCadenceState.completed ||
            hasCurrentDayBannerWorkout);

    return WorkoutPlanWeekCadence(
      weekNum: displayedWeekNum,
      days: days,
      isCalendarToday: isCalendarToday,
      isBannerForCalendarToday: isBannerForCalendarToday,
    );
  }

  static bool _hasUnresolvedBannerWorkoutOnDay({
    required WorkoutPlanDayDto day,
    required int weekNum,
    required WorkoutPlanRecordDto? record,
  }) {
    if (day.isRestDay) return false;
    final planWorkouts = day.planWorkouts;
    if (planWorkouts == null || planWorkouts.isEmpty) return false;
    final resolvedPositions = <int>{};
    if (record != null) {
      for (final weekRecord in record.weeks) {
        if (weekRecord.week != weekNum) continue;
        for (final dayRecord in weekRecord.days) {
          if (dayRecord.day != day.day) continue;
          for (final workoutRecord in dayRecord.workouts) {
            if (workoutRecord.status.isResolved) {
              resolvedPositions.add(workoutRecord.position);
            }
          }
        }
      }
    }
    return planWorkouts.any((pw) => !resolvedPositions.contains(pw.position));
  }

  static WorkoutPlanDayCadenceState _classifyCadenceDay({
    required WorkoutPlanDayDto? day,
    required int displayedWeekNum,
    required ({int currentWeekNum, int relativeDayIndex}) effective,
    required _RecordIndex index,
  }) {
    if (day == null) return WorkoutPlanDayCadenceState.empty;
    if (day.isRestDay) return WorkoutPlanDayCadenceState.rest;
    if (_dayWorkoutCount(day) == 0) return WorkoutPlanDayCadenceState.empty;
    if (index.finishedDays.contains((displayedWeekNum, day.day)) ||
        _isDayFinishedIndexed(
          day: day,
          weekNum: displayedWeekNum,
          index: index,
        )) {
      return WorkoutPlanDayCadenceState.completed;
    }
    final isPast =
        displayedWeekNum < effective.currentWeekNum ||
        (displayedWeekNum == effective.currentWeekNum &&
            day.day < effective.relativeDayIndex);
    if (isDayRequired(day) && isPast) {
      return WorkoutPlanDayCadenceState.missed;
    }
    return isDayOptional(day)
        ? WorkoutPlanDayCadenceState.optional
        : WorkoutPlanDayCadenceState.scheduled;
  }
}

final class _RecordIndex {
  final Set<int> finishedWeeks;
  final Set<(int, int)> finishedDays;
  final Set<(int, int, int)> finishedSlots;

  const _RecordIndex._({
    required this.finishedWeeks,
    required this.finishedDays,
    required this.finishedSlots,
  });

  factory _RecordIndex.fromRecord(WorkoutPlanRecordDto? record) {
    if (record == null) {
      return const _RecordIndex._(
        finishedWeeks: {},
        finishedDays: {},
        finishedSlots: {},
      );
    }
    final finishedWeeks = <int>{};
    final finishedDays = <(int, int)>{};
    final finishedSlots = <(int, int, int)>{};
    for (final rw in record.weeks) {
      if (rw.completedAt != null ||
          WorkoutPlanScheduleUtils.isTerminalStatus(rw.status)) {
        finishedWeeks.add(rw.week);
      }
      for (final rd in rw.days) {
        if (rd.completedAt != null ||
            WorkoutPlanScheduleUtils.isTerminalStatus(rd.status)) {
          finishedDays.add((rw.week, rd.day));
        }
        for (final workout in rd.workouts) {
          if (WorkoutPlanScheduleUtils.isTerminalStatus(workout.status)) {
            finishedSlots.add((rw.week, rd.day, workout.position));
          }
        }
      }
    }
    return _RecordIndex._(
      finishedWeeks: finishedWeeks,
      finishedDays: finishedDays,
      finishedSlots: finishedSlots,
    );
  }
}
