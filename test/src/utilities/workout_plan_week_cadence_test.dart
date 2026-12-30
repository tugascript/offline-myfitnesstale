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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';

WorkoutPlanDayDto _workoutDay({
  required int day,
  bool isOptional = false,
  int workoutId = 1,
}) => WorkoutPlanDayDto(
  id: day,
  planVersion: 1,
  day: day,
  isRestDay: false,
  isOptional: isOptional,
  totalWorkouts: 1,
  planWorkouts: [
    WorkoutPlanWorkoutDto(
      id: day * 10,
      planVersion: 1,
      workoutId: workoutId,
      position: 0,
      isOptional: isOptional,
    ),
  ],
);

WorkoutPlanDayDto _restDay(int day) => WorkoutPlanDayDto(
  id: day,
  planVersion: 1,
  day: day,
  isRestDay: true,
  totalWorkouts: 0,
  planWorkouts: const [],
);

void main() {
  final start = DateTime(2026, 1, 1);

  test('returns null when weeks is null or empty', () {
    expect(
      WorkoutPlanScheduleUtils.resolveWeekCadence(weeks: null, record: null),
      isNull,
    );
    expect(
      WorkoutPlanScheduleUtils.resolveWeekCadence(
        weeks: const [],
        record: null,
      ),
      isNull,
    );
  });

  test('classifies empty, rest, completed, missed, optional, scheduled', () {
    final week = WorkoutPlanWeekDto(
      id: 1,
      planVersion: 1,
      startWeek: 1,
      endWeek: 1,
      totalDays: 7,
      totalWorkouts: 5,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      days: [
        _workoutDay(day: 1),
        _workoutDay(day: 2, isOptional: true),
        _workoutDay(day: 3),
        _restDay(4),
        _workoutDay(day: 5),
        const WorkoutPlanDayDto(
          id: 6,
          planVersion: 1,
          day: 6,
          isRestDay: false,
          totalWorkouts: 3, // stale count with empty planWorkouts
          planWorkouts: [],
        ),
        _workoutDay(day: 7, isOptional: true),
      ],
    );

    final record = WorkoutPlanRecordDto(
      id: 1,
      workoutPlanId: 1,
      workoutPlanVersion: 1,
      currentWeek: 1,
      currentDay: 5,
      currentWorkoutPosition: 0,
      startedAt: start,
      status: ProgressStatus.inProgress,
      weeks: [
        WorkoutPlanWeekRecordDto(
          id: 1,
          workoutPlanRecordId: 1,
          workoutPlanWeekId: 1,
          week: 1,
          status: ProgressStatus.inProgress,
          days: [
            WorkoutPlanDayRecordDto(
              id: 1,
              workoutPlanRecordId: 1,
              workoutPlanWeekRecordId: 1,
              workoutPlanDayId: 1,
              week: 1,
              day: 1,
              currentWorkoutPosition: 0,
              status: ProgressStatus.completed,
              completedAt: start.add(const Duration(hours: 2)),
              workouts: [
                WorkoutPlanWorkoutRecordDto(
                  id: 1,
                  workoutPlanRecordId: 1,
                  workoutPlanWeekRecordId: 1,
                  workoutPlanDayRecordId: 1,
                  workoutPlanWorkoutId: 10,
                  workoutRecordId: 1,
                  position: 0,
                  startedAt: start,
                  status: ProgressStatus.completed,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    // Calendar day 5 (4 elapsed days)
    final cadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week],
      record: record,
      now: start.add(const Duration(days: 4, hours: 1)),
    )!;

    expect(cadence.weekNum, 1);
    expect(cadence.isBannerForCalendarToday, isTrue);
    expect(cadence.days.map((d) => d.state).toList(), [
      WorkoutPlanDayCadenceState.completed,
      WorkoutPlanDayCadenceState.optional, // past optional is NOT missed
      WorkoutPlanDayCadenceState.missed,
      WorkoutPlanDayCadenceState.rest,
      WorkoutPlanDayCadenceState.scheduled,
      WorkoutPlanDayCadenceState.empty,
      WorkoutPlanDayCadenceState.optional,
    ]);
    expect(cadence.days[4].isToday, isTrue);
  });

  test('sets isBannerForCalendarToday false on rest day and overrun without StateError', () {
    final week = WorkoutPlanWeekDto(
      id: 1,
      planVersion: 1,
      startWeek: 1,
      endWeek: 1,
      totalDays: 2,
      totalWorkouts: 1,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      days: [_workoutDay(day: 1), _restDay(2)],
    );
    final record = WorkoutPlanRecordDto(
      id: 1,
      workoutPlanId: 1,
      workoutPlanVersion: 1,
      currentWeek: 1,
      currentDay: 1,
      currentWorkoutPosition: 0,
      startedAt: start,
      status: ProgressStatus.inProgress,
      weeks: const [],
    );

    final restCadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week],
      record: record,
      now: start.add(const Duration(days: 1, hours: 1)),
    )!;
    expect(restCadence.isBannerForCalendarToday, isFalse);

    final overrunCadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week],
      record: record,
      now: start.add(const Duration(days: 20)),
    )!;
    expect(overrunCadence.weekNum, 1);
    expect(overrunCadence.isCalendarToday, isFalse);
    expect(overrunCadence.isBannerForCalendarToday, isFalse);
    expect(overrunCadence.days.any((d) => d.isToday), isFalse);
  });

  test('handles record == null cleanly on day 1', () {
    final week = WorkoutPlanWeekDto(
      id: 1,
      planVersion: 1,
      startWeek: 1,
      endWeek: 1,
      totalDays: 1,
      totalWorkouts: 1,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      days: [_workoutDay(day: 1)],
    );
    final cadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week],
      record: null,
    )!;
    expect(cadence.weekNum, 1);
    expect(cadence.isCalendarToday, isTrue);
    expect(cadence.isBannerForCalendarToday, isTrue);
    expect(cadence.days.first.isToday, isTrue);
    expect(cadence.days.first.state, WorkoutPlanDayCadenceState.scheduled);
  });

  test('marks isCalendarToday false when completing today advances within week or to Week 2', () {
    final week1 = WorkoutPlanWeekDto(
      id: 1,
      planVersion: 1,
      startWeek: 1,
      endWeek: 1,
      totalDays: 2,
      totalWorkouts: 2,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      days: [_workoutDay(day: 1), _workoutDay(day: 2)],
    );
    final week2 = WorkoutPlanWeekDto(
      id: 2,
      planVersion: 1,
      startWeek: 2,
      endWeek: 2,
      totalDays: 1,
      totalWorkouts: 1,
      scheduleMode: WorkoutPlanWeekScheduleMode.moving,
      days: [_workoutDay(day: 1)],
    );

    WorkoutPlanDayRecordDto doneDay(int week, int day, int id) =>
        WorkoutPlanDayRecordDto(
          id: id,
          workoutPlanRecordId: 1,
          workoutPlanWeekRecordId: week,
          workoutPlanDayId: id,
          week: week,
          day: day,
          currentWorkoutPosition: 0,
          status: ProgressStatus.completed,
          completedAt: start.add(const Duration(hours: 1)),
          workouts: [
            WorkoutPlanWorkoutRecordDto(
              id: id,
              workoutPlanRecordId: 1,
              workoutPlanWeekRecordId: week,
              workoutPlanDayRecordId: id,
              workoutPlanWorkoutId: day * 10,
              workoutRecordId: id,
              position: 0,
              startedAt: start,
              status: ProgressStatus.completed,
            ),
          ],
        );

    final sameWeekAdvanced = WorkoutPlanRecordDto(
      id: 1,
      workoutPlanId: 1,
      workoutPlanVersion: 1,
      currentWeek: 1,
      currentDay: 1,
      currentWorkoutPosition: 0,
      startedAt: start,
      status: ProgressStatus.inProgress,
      weeks: [
        WorkoutPlanWeekRecordDto(
          id: 1,
          workoutPlanRecordId: 1,
          workoutPlanWeekId: 1,
          week: 1,
          status: ProgressStatus.inProgress,
          days: [doneDay(1, 1, 1)],
        ),
      ],
    );
    final c1 = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week1, week2],
      record: sameWeekAdvanced,
      now: start.add(const Duration(hours: 2)),
    )!;
    expect(c1.weekNum, 1);
    expect(c1.isCalendarToday, isFalse);
    expect(c1.isBannerForCalendarToday, isFalse);
    expect(c1.days[1].isToday, isTrue);

    final nextWeekAdvanced = sameWeekAdvanced.copyWith(
      weeks: [
        WorkoutPlanWeekRecordDto(
          id: 1,
          workoutPlanRecordId: 1,
          workoutPlanWeekId: 1,
          week: 1,
          status: ProgressStatus.completed,
          completedAt: start.add(const Duration(hours: 2)),
          days: [doneDay(1, 1, 1), doneDay(1, 2, 2)],
        ),
      ],
    );
    final c2 = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week1, week2],
      record: nextWeekAdvanced,
      now: start.add(const Duration(hours: 2)),
    )!;
    expect(c2.weekNum, 2);
    expect(c2.isCalendarToday, isFalse);
    expect(c2.isBannerForCalendarToday, isFalse);
    expect(c2.days[0].isToday, isTrue);
  });

  test(
    'classifies unhydrated planWorkouts == null finished day as completed',
    () {
      const shallowDay = WorkoutPlanDayDto(
        id: 1,
        planVersion: 1,
        day: 1,
        isRestDay: false,
        totalWorkouts: 1,
        planWorkouts: null,
      );
      final week = const WorkoutPlanWeekDto(
        id: 1,
        planVersion: 1,
        startWeek: 1,
        endWeek: 1,
        totalDays: 1,
        totalWorkouts: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        days: [shallowDay],
      );
      final record = WorkoutPlanRecordDto(
        id: 1,
        workoutPlanId: 1,
        workoutPlanVersion: 1,
        currentWeek: 1,
        currentDay: 1,
        currentWorkoutPosition: 0,
        startedAt: start,
        status: ProgressStatus.inProgress,
        weeks: [
          WorkoutPlanWeekRecordDto(
            id: 1,
            workoutPlanRecordId: 1,
            workoutPlanWeekId: 1,
            week: 1,
            status: ProgressStatus.inProgress,
            days: [
              WorkoutPlanDayRecordDto(
                id: 1,
                workoutPlanRecordId: 1,
                workoutPlanWeekRecordId: 1,
                workoutPlanDayId: 1,
                week: 1,
                day: 1,
                currentWorkoutPosition: 0,
                status: ProgressStatus.completed,
                completedAt: start.add(const Duration(hours: 1)),
              ),
            ],
          ),
        ],
      );
      final cadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
        weeks: [week],
        record: record,
        now: start.add(const Duration(days: 2)),
      )!;
      expect(cadence.days.first.state, WorkoutPlanDayCadenceState.completed);
    },
  );

  test('keeps isBannerForCalendarToday true when completed today has leftover optional workout', () {
    const mixedDay = WorkoutPlanDayDto(
      id: 1,
      planVersion: 1,
      day: 1,
      isRestDay: false,
      totalWorkouts: 2,
      planWorkouts: [
        WorkoutPlanWorkoutDto(
          id: 10,
          planVersion: 1,
          workoutId: 1,
          position: 0,
          isOptional: false,
        ),
        WorkoutPlanWorkoutDto(
          id: 11,
          planVersion: 1,
          workoutId: 2,
          position: 1,
          isOptional: true,
        ),
      ],
    );
    final week = WorkoutPlanWeekDto(
      id: 1,
      planVersion: 1,
      startWeek: 1,
      endWeek: 1,
      totalDays: 1,
      totalWorkouts: 1,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      days: [mixedDay],
    );
    final record = WorkoutPlanRecordDto(
      id: 1,
      workoutPlanId: 1,
      workoutPlanVersion: 1,
      currentWeek: 1,
      currentDay: 1,
      currentWorkoutPosition: 0,
      startedAt: start,
      status: ProgressStatus.inProgress,
      weeks: [
        WorkoutPlanWeekRecordDto(
          id: 1,
          workoutPlanRecordId: 1,
          workoutPlanWeekId: 1,
          week: 1,
          status: ProgressStatus.inProgress,
          days: [
            WorkoutPlanDayRecordDto(
              id: 1,
              workoutPlanRecordId: 1,
              workoutPlanWeekRecordId: 1,
              workoutPlanDayId: 1,
              week: 1,
              day: 1,
              currentWorkoutPosition: 0,
              status: ProgressStatus.completed,
              completedAt: start.add(const Duration(hours: 1)),
              workouts: [
                WorkoutPlanWorkoutRecordDto(
                  id: 1,
                  workoutPlanRecordId: 1,
                  workoutPlanWeekRecordId: 1,
                  workoutPlanDayRecordId: 1,
                  workoutPlanWorkoutId: 10,
                  workoutRecordId: 1,
                  position: 0,
                  startedAt: start,
                  status: ProgressStatus.completed,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    final cadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week],
      record: record,
      now: start.add(const Duration(hours: 2)),
    )!;
    expect(cadence.isCalendarToday, isTrue);
    expect(cadence.days.first.state, WorkoutPlanDayCadenceState.completed);
    expect(cadence.isBannerForCalendarToday, isTrue);
  });

  test('keeps isBannerForCalendarToday true when today required workout is abandoned', () {
    final week = WorkoutPlanWeekDto(
      id: 1,
      planVersion: 1,
      startWeek: 1,
      endWeek: 1,
      totalDays: 1,
      totalWorkouts: 1,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      days: [_workoutDay(day: 1)],
    );
    final record = WorkoutPlanRecordDto(
      id: 1,
      workoutPlanId: 1,
      workoutPlanVersion: 1,
      currentWeek: 1,
      currentDay: 1,
      currentWorkoutPosition: 0,
      startedAt: start,
      status: ProgressStatus.inProgress,
      weeks: [
        WorkoutPlanWeekRecordDto(
          id: 1,
          workoutPlanRecordId: 1,
          workoutPlanWeekId: 1,
          week: 1,
          status: ProgressStatus.inProgress,
          days: [
            WorkoutPlanDayRecordDto(
              id: 1,
              workoutPlanRecordId: 1,
              workoutPlanWeekRecordId: 1,
              workoutPlanDayId: 1,
              week: 1,
              day: 1,
              currentWorkoutPosition: 0,
              status: ProgressStatus.abandoned,
              completedAt: start.add(const Duration(hours: 1)),
              workouts: [
                WorkoutPlanWorkoutRecordDto(
                  id: 1,
                  workoutPlanRecordId: 1,
                  workoutPlanWeekRecordId: 1,
                  workoutPlanDayRecordId: 1,
                  workoutPlanWorkoutId: 10,
                  workoutRecordId: 1,
                  position: 0,
                  startedAt: start,
                  status: ProgressStatus.abandoned,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    final cadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week],
      record: record,
      now: start.add(const Duration(hours: 2)),
    )!;
    expect(cadence.isCalendarToday, isTrue);
    expect(cadence.days.first.state, WorkoutPlanDayCadenceState.completed);
    expect(cadence.isBannerForCalendarToday, isTrue);
  });

  test('sets isBannerForCalendarToday false when today is fully resolved and later optional remains', () {
    final week = WorkoutPlanWeekDto(
      id: 1,
      planVersion: 1,
      startWeek: 1,
      endWeek: 1,
      totalDays: 2,
      totalWorkouts: 1,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      days: [
        _workoutDay(day: 1),
        _restDay(2),
        _workoutDay(day: 3, isOptional: true),
      ],
    );
    final record = WorkoutPlanRecordDto(
      id: 1,
      workoutPlanId: 1,
      workoutPlanVersion: 1,
      currentWeek: 1,
      currentDay: 1,
      currentWorkoutPosition: 0,
      startedAt: start,
      status: ProgressStatus.inProgress,
      weeks: [
        WorkoutPlanWeekRecordDto(
          id: 1,
          workoutPlanRecordId: 1,
          workoutPlanWeekId: 1,
          week: 1,
          status: ProgressStatus.completed,
          completedAt: start.add(const Duration(hours: 1)),
          days: [
            WorkoutPlanDayRecordDto(
              id: 1,
              workoutPlanRecordId: 1,
              workoutPlanWeekRecordId: 1,
              workoutPlanDayId: 1,
              week: 1,
              day: 1,
              currentWorkoutPosition: 0,
              status: ProgressStatus.completed,
              completedAt: start.add(const Duration(hours: 1)),
              workouts: [
                WorkoutPlanWorkoutRecordDto(
                  id: 1,
                  workoutPlanRecordId: 1,
                  workoutPlanWeekRecordId: 1,
                  workoutPlanDayRecordId: 1,
                  workoutPlanWorkoutId: 10,
                  workoutRecordId: 1,
                  position: 0,
                  startedAt: start,
                  status: ProgressStatus.completed,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    final cadence = WorkoutPlanScheduleUtils.resolveWeekCadence(
      weeks: [week],
      record: record,
      now: start.add(const Duration(hours: 2)),
    )!;
    expect(cadence.isCalendarToday, isTrue);
    expect(cadence.days.first.state, WorkoutPlanDayCadenceState.completed);
    expect(cadence.isBannerForCalendarToday, isFalse);
  });
}
