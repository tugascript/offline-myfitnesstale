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

import '../../../models/sqlite/workout_plan_day_model.dart';
import '../../../models/sqlite/workout_plan_week_model.dart';
import '../../../models/sqlite/workout_plan_workout_model.dart';
import '../../../utils/enums.dart';
import '../dtos/workout_plan_day_dto.dart';
import '../dtos/workout_plan_record_dto.dart';
import '../dtos/workout_plan_week_dto.dart';
import '../dtos/workout_plan_workout_dto.dart';

typedef RequiredDaySummary = ({
  int day,
  bool isRestDay,
  bool isOptional,
  int requiredWorkoutsCount,
});

abstract final class WorkoutPlanScheduleUtils {
  static const int maxFixedDaysPerWeek = 7;
  static const int maxMovingCycleDays = 35;

  static int maxDaysForScheduleType(WorkoutPlanScheduleType scheduleType) {
    return scheduleType == WorkoutPlanScheduleType.moving
        ? maxMovingCycleDays
        : maxFixedDaysPerWeek;
  }

  static int maxDaysForScheduleMode(WorkoutPlanWeekScheduleMode scheduleMode) {
    return scheduleMode == WorkoutPlanWeekScheduleMode.moving
        ? maxMovingCycleDays
        : maxFixedDaysPerWeek;
  }

  static int maxDaysForWeekBlock({
    required WorkoutPlanWeekScheduleMode scheduleMode,
    required int startWeek,
    required int endWeek,
  }) {
    if (scheduleMode != WorkoutPlanWeekScheduleMode.moving) {
      return maxFixedDaysPerWeek;
    }
    final weekCount = endWeek >= startWeek ? (endWeek - startWeek + 1) : 1;
    final blockCalendarDays = weekCount * maxFixedDaysPerWeek;
    return blockCalendarDays < maxMovingCycleDays
        ? blockCalendarDays
        : maxMovingCycleDays;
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

    if (scheduleMode == WorkoutPlanWeekScheduleMode.moving) {
      return List<WorkoutPlanDayDto>.from(days)
        ..sort((a, b) => a.day.compareTo(b.day));
    }

    final capped = days.length > maxFixedDaysPerWeek
        ? days.take(maxFixedDaysPerWeek).toList()
        : days;
    switch (scheduleMode) {
      case WorkoutPlanWeekScheduleMode.moving:
        return capped;
      case WorkoutPlanWeekScheduleMode.manual:
        return capped;
      case WorkoutPlanWeekScheduleMode.automatic:
        return _addRestDaysAutomatic(capped);
      case WorkoutPlanWeekScheduleMode.hybrid:
        return _addRestDaysHybrid(capped);
    }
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
    if (week.scheduleMode != WorkoutPlanWeekScheduleMode.moving) {
      return week.days;
    }

    final sortedCycle = List<WorkoutPlanDayDto>.from(week.days)
      ..sort((a, b) => a.day.compareTo(b.day));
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

  /// Returns `true` when [workout] on [day] is optional (either the day itself
  /// or the workout is marked optional).
  static bool isWorkoutOptional(
    WorkoutPlanDayDto day,
    WorkoutPlanWorkoutDto workout,
  ) {
    return day.isOptional || workout.isOptional;
  }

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
    final workouts = day.planWorkouts;
    if (day.isRestDay || workouts == null || workouts.isEmpty) {
      return const [];
    }
    final requiredWorkouts = requiredWorkoutsForDay(day);
    return requiredWorkouts.isNotEmpty ? requiredWorkouts : workouts;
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
    final hasWorkouts =
        (day.planWorkouts?.isNotEmpty ?? false) || day.totalWorkouts > 0;
    if (!hasWorkouts) return false;
    if (day.isOptional) return true;
    final workouts = day.planWorkouts;
    if (workouts != null && workouts.isNotEmpty) {
      return workouts.every((w) => w.isOptional);
    }
    return false;
  }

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
    final weekCount = endWeek >= startWeek ? (endWeek - startWeek + 1) : 0;
    if (weekCount <= 0 || days.isEmpty) {
      return (totalDays: 0, totalWorkouts: 0);
    }

    if (scheduleMode != WorkoutPlanWeekScheduleMode.moving) {
      final singleWeek = computeTemplateRequiredTotals(days);
      return (
        totalDays: singleWeek.totalDays * weekCount,
        totalWorkouts: singleWeek.totalWorkouts * weekCount,
      );
    }

    final sortedCycle = List<RequiredDaySummary>.from(days)
      ..sort((a, b) => a.day.compareTo(b.day));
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
            requiredWorkoutsCount:
                (day.isRestDay || day.isOptional || day.id == null)
                ? 0
                : (requiredWorkoutsByDayId[day.id!] ?? 0),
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
      final int weekCount = week.endWeek >= week.startWeek
          ? (week.endWeek - week.startWeek + 1)
          : 0;
      final weekDays = daysByWeekId[week.id] ?? const <WorkoutPlanDay>[];
      if (weekDays.isEmpty &&
          week.scheduleMode != WorkoutPlanWeekScheduleMode.moving) {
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

  /// Returns the total scheduled workouts (required + optional) in calendar
  /// [weekNum] for [week].
  static int getScheduledWorkoutsCountForWeek({
    required WorkoutPlanWeekDto week,
    required int weekNum,
  }) {
    final projectedDays = resolveDaysForWeek(week: week, weekNum: weekNum);
    int total = 0;
    for (final day in projectedDays) {
      if (!day.isRestDay) {
        total += day.planWorkouts?.length ?? day.totalWorkouts;
      }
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

    if (scheduleMode == WorkoutPlanWeekScheduleMode.moving) {
      final effectiveStartWeek = startWeek ?? 1;
      final effectiveWeekNum = weekNum ?? effectiveStartWeek;
      if (effectiveWeekNum < effectiveStartWeek) {
        return null;
      }
      final sortedDays = List<T>.from(days)
        ..sort((a, b) => a.day.compareTo(b.day));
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
    final sortedDays = List<T>.from(days)
      ..sort((a, b) => a.day.compareTo(b.day));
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
  static bool isTerminalStatus(ProgressStatus status) {
    return status == ProgressStatus.completed ||
        status == ProgressStatus.skipped ||
        status == ProgressStatus.abandoned;
  }

  /// Returns `true` when [day] has scheduled workouts and either its day record
  /// or all required workout records (or all optional workout records if the
  /// day has no required workouts) in [weekNum] have a terminal status
  /// (`completed`, `skipped`, or `abandoned`).
  static bool isDayFinished({
    required WorkoutPlanDayDto day,
    required int weekNum,
    required WorkoutPlanRecordDto? workoutPlanRecord,
  }) {
    final planWorkouts = day.planWorkouts ?? const <WorkoutPlanWorkoutDto>[];
    if (day.isRestDay || planWorkouts.isEmpty) {
      return false;
    }

    final dayRecords =
        workoutPlanRecord?.weeks
            .where((rw) => rw.week == weekNum)
            .expand((rw) => rw.days)
            .where((rd) => rd.day == day.day)
            .toList() ??
        const [];

    if (dayRecords.any(
      (rd) => rd.completedAt != null || isTerminalStatus(rd.status),
    )) {
      return true;
    }

    final records = dayRecords.expand((rd) => rd.workouts).toList();
    final targetWorkouts = completionTargetWorkouts(day);

    return targetWorkouts.every(
      (pw) => records.any(
        (r) => r.position == pw.position && isTerminalStatus(r.status),
      ),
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
    final hasFinishedRecord =
        workoutPlanRecord?.weeks
            .where((rw) => rw.week == weekNum)
            .any(
              (rw) => rw.completedAt != null || isTerminalStatus(rw.status),
            ) ??
        false;
    if (hasFinishedRecord) {
      return true;
    }

    final group = weeks
        .where((w) => weekNum >= w.startWeek && weekNum <= w.endWeek)
        .firstOrNull;
    if (group == null) {
      return false;
    }

    final projectedDays = resolveDaysForWeek(week: group, weekNum: weekNum);
    final requiredDays = projectedDays.where(isDayRequired).toList();
    if (requiredDays.isEmpty && treatOptionalOnlyAsFinished) {
      return true;
    }
    final targetDays = requiredDays.isNotEmpty
        ? requiredDays
        : projectedDays
              .where(
                (d) => !d.isRestDay && (d.planWorkouts?.isNotEmpty ?? false),
              )
              .toList();
    if (targetDays.isEmpty) {
      return false;
    }

    return targetDays.every(
      (day) => isDayFinished(
        day: day,
        weekNum: weekNum,
        workoutPlanRecord: workoutPlanRecord,
      ),
    );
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
    int maxWeek = 0;
    for (final group in weeks) {
      if (group.endWeek > maxWeek) {
        maxWeek = group.endWeek;
      }
    }
    int finished = 0;
    for (int w = 1; w <= maxWeek; w++) {
      if (isWeekFinished(
        weeks: weeks,
        weekNum: w,
        workoutPlanRecord: workoutPlanRecord,
      )) {
        finished++;
      }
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

    final terminalSlots = <(int, int, int)>{};
    for (final weekRecord in workoutPlanRecord.weeks) {
      for (final dayRecord in weekRecord.days) {
        for (final workoutRecord in dayRecord.workouts) {
          if (isTerminalStatus(workoutRecord.status)) {
            terminalSlots.add((
              weekRecord.week,
              dayRecord.day,
              workoutRecord.position,
            ));
          }
        }
      }
    }

    for (final group in weeks) {
      for (int weekNum = group.startWeek; weekNum <= group.endWeek; weekNum++) {
        final projectedDays = resolveDaysForWeek(week: group, weekNum: weekNum);
        for (final day in projectedDays) {
          if (day.isRestDay) continue;
          final workouts = day.planWorkouts;
          if (workouts == null || workouts.isEmpty) continue;
          for (final pw in workouts) {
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

    int maxWeek = 0;
    bool hasAnyRequiredDays = false;
    for (final group in weeks) {
      if (group.endWeek > maxWeek) {
        maxWeek = group.endWeek;
      }
      if (!hasAnyRequiredDays && group.days.any(isDayRequired)) {
        hasAnyRequiredDays = true;
      }
    }
    if (maxWeek == 0 || calendarWeekNum > maxWeek) {
      return (
        currentWeekNum: calendarWeekNum,
        relativeDayIndex: calendarDayNum,
      );
    }

    int effectiveWeek = calendarWeekNum;
    bool foundUnfinishedWeek = false;
    for (int w = calendarWeekNum; w <= maxWeek; w++) {
      if (!isWeekFinished(
        weeks: weeks,
        weekNum: w,
        workoutPlanRecord: workoutPlanRecord,
        treatOptionalOnlyAsFinished: hasAnyRequiredDays,
      )) {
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

    final group = weeks
        .where(
          (w) => effectiveWeek >= w.startWeek && effectiveWeek <= w.endWeek,
        )
        .firstOrNull;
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
    final sortedRequiredDays = projectedDays.where(isDayRequired).toList()
      ..sort((a, b) => a.day.compareTo(b.day));
    final sortedWorkoutDays =
        projectedDays
            .where((d) => !d.isRestDay && (d.planWorkouts?.isNotEmpty ?? false))
            .toList()
          ..sort((a, b) => a.day.compareTo(b.day));

    WorkoutPlanDayDto? findNextUnfinishedDay({int afterDay = 0}) {
      bool isCandidate(WorkoutPlanDayDto day) =>
          day.day > afterDay &&
          !isDayFinished(
            day: day,
            weekNum: effectiveWeek,
            workoutPlanRecord: workoutPlanRecord,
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
        isDayFinished(
          day: todayPlanDay,
          weekNum: effectiveWeek,
          workoutPlanRecord: workoutPlanRecord,
        )) {
      final nextDay = findNextUnfinishedDay(afterDay: calendarDayNum);
      if (nextDay != null) {
        return (currentWeekNum: effectiveWeek, relativeDayIndex: nextDay.day);
      }
    }

    return (currentWeekNum: effectiveWeek, relativeDayIndex: calendarDayNum);
  }
}
