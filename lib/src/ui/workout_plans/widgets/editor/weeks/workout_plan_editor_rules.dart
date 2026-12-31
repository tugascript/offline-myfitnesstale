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

import '../../../../../data/repositories/workout_plans/inputs/workout_plan_day_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_week_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_workout_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../../../data/utils/enums.dart';
import 'workout_plan_editor_data.dart';

const int maxWorkoutsPerPlanDay = 3;

/// Pure validation and formatting rules for a plan day draft.
extension WorkoutPlanDayEditorRules on WorkoutPlanDayEditorData {
  bool get isValidForSubmit => validationError == null;

  bool get isIncomplete => !isValidForSubmit;

  String? get validationError {
    if (isRestDay) {
      if (isOptional) return 'Rest days cannot be optional';
      if (workouts.isNotEmpty) return 'Rest days cannot have workouts';
      return null;
    }
    if (workouts.length > maxWorkoutsPerPlanDay) {
      return 'A day can have at most $maxWorkoutsPerPlanDay workouts';
    }
    if (workouts.isEmpty || workouts.any((w) => w.workoutId == null)) {
      return 'Choose a workout or mark as Rest Day';
    }
    return null;
  }
}

/// Pure validation, formatting, and fingerprinting rules for a plan week block.
extension WorkoutPlanWeekEditorRules on WorkoutPlanWeekEditorData {
  bool isIncompleteFor(bool isMoving) =>
      (isMoving && days.isEmpty) || days.any((d) => d.isIncomplete);

  String get errorMessage {
    if (days.isEmpty) return 'Add at least one day to this block';
    if (days.any(
      (d) => !d.isRestDay && d.workouts.length > maxWorkoutsPerPlanDay,
    )) {
      return 'Check days with more than $maxWorkoutsPerPlanDay workouts';
    }
    if (days.any(
      (d) => d.isRestDay && (d.isOptional || d.workouts.isNotEmpty),
    )) {
      return 'Check rest day settings';
    }
    return 'Check days without a workout';
  }

  bool get requiresAdvanced => days.any(
    (d) =>
        d.workouts.length > 1 ||
        (!d.isOptional && d.workouts.any((v) => v.isOptional)),
  );

  String get label =>
      startWeek == endWeek ? 'Week $startWeek' : 'Weeks $startWeek–$endWeek';

  String summary() {
    if (days.isEmpty) return 'No days scheduled yet';
    final trainingDays = days.where((d) => !d.isRestDay).toList()
      ..sort((a, b) => a.day.compareTo(b.day));
    final restCount = days.length - trainingDays.length;
    final counts = [
      if (trainingDays.isNotEmpty)
        '${trainingDays.length} training ${trainingDays.length == 1 ? 'day' : 'days'}',
      if (restCount > 0)
        '$restCount ${restCount == 1 ? 'rest day' : 'rest days'}',
    ].join(' · ');
    if (trainingDays.isEmpty) return counts;

    final preview = trainingDays
        .take(3)
        .map((d) {
          final dayLabel = 'Day ${d.day}';
          final workoutName =
              d.workouts.firstOrNull?.workoutName ?? 'Unselected';
          final extra = d.workouts.length > 1
              ? ' (+${d.workouts.length - 1})'
              : '';
          return '$dayLabel: $workoutName$extra';
        })
        .join(' · ');
    final more = trainingDays.length > 3
        ? ' · +${trainingDays.length - 3} more'
        : '';
    return '$counts\n$preview$more';
  }

  void writeFingerprint(StringBuffer buffer) {
    buffer
      ..write(startWeek)
      ..write('-')
      ..write(endWeek)
      ..write('|')
      ..write(phase?.value ?? '')
      ..write('|');
    final sortedDays = List<WorkoutPlanDayEditorData>.of(days)
      ..sort((a, b) => a.day.compareTo(b.day));
    for (int di = 0; di < sortedDays.length; di++) {
      if (di > 0) buffer.write(';');
      final day = sortedDays[di];
      buffer
        ..write(day.day)
        ..write('|')
        ..write(day.isRestDay ? 1 : 0)
        ..write('|')
        ..write(day.isOptional ? 1 : 0)
        ..write('|');
      for (int ki = 0; ki < day.workouts.length; ki++) {
        if (ki > 0) buffer.write(',');
        final workout = day.workouts[ki];
        buffer
          ..write(workout.workoutId ?? 0)
          ..write(':')
          ..write(workout.timeOfDay?.value ?? '')
          ..write(':')
          ..write(workout.isOptional ? 1 : 0);
      }
    }
  }
}

/// Canonical fingerprint of a plan's week blocks, independent of block/day order.
String fingerprintOfPlanWeeks(Iterable<WorkoutPlanWeekEditorData> weeks) {
  final sortedWeeks = List<WorkoutPlanWeekEditorData>.of(weeks)
    ..sort((a, b) => a.startWeek.compareTo(b.startWeek));
  final buffer = StringBuffer();
  for (int wi = 0; wi < sortedWeeks.length; wi++) {
    if (wi > 0) buffer.write('||');
    sortedWeeks[wi].writeFingerprint(buffer);
  }
  return buffer.toString();
}

/// Validates plan week blocks and returns the first user-facing error, or null.
String? validatePlanWeeks(
  List<WorkoutPlanWeekEditorData> weeks,
  WorkoutPlanScheduleType scheduleType,
) {
  if (weeks.isEmpty) {
    return 'At least one week block is required';
  }

  final sortedWeeks = List<WorkoutPlanWeekEditorData>.of(weeks)
    ..sort((a, b) => a.startWeek.compareTo(b.startWeek));
  if (sortedWeeks.first.startWeek != 1) {
    return 'Week blocks must start at Week 1';
  }
  final isMoving = scheduleType.isMoving;

  for (int i = 0; i < sortedWeeks.length; i++) {
    final week = sortedWeeks[i];

    if (week.startWeek < 1 ||
        week.endWeek < week.startWeek ||
        week.endWeek > week.startWeek + 11) {
      return 'Invalid week range. Each block must span 1 to 12 weeks';
    }

    if (i > 0 && week.startWeek != sortedWeeks[i - 1].endWeek + 1) {
      return 'Week blocks must be contiguous and cannot overlap or leave gaps';
    }

    final maxDays = WorkoutPlanScheduleUtils.maxDaysForPlanBlock(
      scheduleType: scheduleType,
      startWeek: week.startWeek,
      endWeek: week.endWeek,
    );

    if (isMoving && week.days.isEmpty) {
      return 'A moving-days cycle must have at least 1 day';
    }

    if (week.days.length > maxDays) {
      return 'A ${isMoving ? 'moving-days cycle' : 'week'} can have at most $maxDays days';
    }

    final seenDays = <int>{};
    for (final day in week.days) {
      if (day.day < 1 || day.day > maxDays) {
        return 'Day must be between 1 and $maxDays';
      }
      if (!seenDays.add(day.day)) {
        return 'Day numbers must be unique within a week';
      }
      if (day.isRestDay && day.isOptional) {
        return 'Rest days cannot be optional';
      }
      if (day.isRestDay && day.workouts.isNotEmpty) {
        return 'Rest days cannot have workouts';
      }
      if (!day.isRestDay &&
          (day.workouts.isEmpty ||
              day.workouts.length > maxWorkoutsPerPlanDay)) {
        return 'Workout days must include between 1 and $maxWorkoutsPerPlanDay workouts';
      }
      if (!day.isRestDay && day.workouts.any((w) => w.workoutId == null)) {
        return 'All workouts must be selected before saving';
      }
    }
  }

  return null;
}

WorkoutPlanWeekScheduleMode _resolveScheduleMode(
  WorkoutPlanWeekEditorData week,
  WorkoutPlanScheduleType scheduleType,
) {
  if (scheduleType.isMoving) {
    return WorkoutPlanWeekScheduleMode.moving;
  }
  if (week.days.isNotEmpty) {
    return WorkoutPlanWeekScheduleMode.manual;
  }
  return WorkoutPlanWeekScheduleMode.automatic;
}

WorkoutPlanDayBatchCreateInput _toDayBatchInput(WorkoutPlanDayEditorData day) {
  return WorkoutPlanDayBatchCreateInput(
    day: day.day,
    isRestDay: day.isRestDay,
    isOptional: day.isRestDay ? false : day.isOptional,
    workouts: day.workouts
        .map(
          (workout) => WorkoutPlanWorkoutBatchCreateInput(
            workoutId: workout.workoutId!,
            timeOfDay: workout.timeOfDay,
            isOptional: WorkoutPlanScheduleUtils.effectiveOptional(
              isDayOptional: day.isOptional,
              isWorkoutOptional: workout.isOptional,
            ),
          ),
        )
        .toList(),
  );
}

/// Converts week block drafts into sorted repository batch create inputs.
List<WorkoutPlanWeekBatchCreateInput> toPlanWeekBatchInputs(
  List<WorkoutPlanWeekEditorData> weeks, {
  required WorkoutPlanScheduleType scheduleType,
}) {
  final sortedWeeks = List<WorkoutPlanWeekEditorData>.of(weeks)
    ..sort((a, b) => a.startWeek.compareTo(b.startWeek));

  return sortedWeeks.map((week) {
    final sortedDays = List<WorkoutPlanDayEditorData>.of(week.days)
      ..sort((a, b) => a.day.compareTo(b.day));

    final List<WorkoutPlanDayBatchCreateInput> dayInputs;
    if (!scheduleType.isMoving && sortedDays.isNotEmpty) {
      final daysByNumber = {for (final d in sortedDays) d.day: d};
      dayInputs = [
        for (int d = 1; d <= WorkoutPlanScheduleUtils.maxFixedDaysPerWeek; d++)
          daysByNumber[d] != null
              ? _toDayBatchInput(daysByNumber[d]!)
              : WorkoutPlanDayBatchCreateInput(
                  day: d,
                  isRestDay: true,
                  isOptional: false,
                  workouts: const [],
                ),
      ];
    } else {
      dayInputs = [for (final day in sortedDays) _toDayBatchInput(day)];
    }

    return WorkoutPlanWeekBatchCreateInput(
      startWeek: week.startWeek,
      endWeek: week.endWeek,
      phase: week.phase,
      scheduleMode: _resolveScheduleMode(week, scheduleType),
      days: dayInputs,
    );
  }).toList();
}
