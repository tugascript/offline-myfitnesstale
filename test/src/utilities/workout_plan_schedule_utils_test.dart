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
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_day_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

void main() {
  group('WorkoutPlanScheduleUtils.addRestDays', () {
    WorkoutPlanDayDto makeDay(int day) => WorkoutPlanDayDto(
      id: day,
      planVersion: 1,
      day: day,
      totalWorkouts: 1,
      isRestDay: false,
    );

    test('automatic 1-day plan places workout on Day 1 and rests on 2..7', () {
      final days = [makeDay(1)];
      final result = WorkoutPlanScheduleUtils.addRestDays(
        WorkoutPlanWeekScheduleMode.automatic,
        days,
      );

      expect(result.length, 7);
      expect(result[0].day, 1);
      expect(result[0].isRestDay, isFalse);
      for (int i = 1; i < 7; i++) {
        expect(result[i].day, i + 1);
        expect(result[i].isRestDay, isTrue);
      }
    });

    test('automatic 2-day plan places workouts on Day 1 and Day 4', () {
      final days = [makeDay(1), makeDay(2)];
      final result = WorkoutPlanScheduleUtils.addRestDays(
        WorkoutPlanWeekScheduleMode.automatic,
        days,
      );

      expect(result.length, 7);
      expect(result[0].day, 1);
      expect(result[0].isRestDay, isFalse);
      expect(result[1].day, 2);
      expect(result[1].isRestDay, isTrue);
      expect(result[2].day, 3);
      expect(result[2].isRestDay, isTrue);
      expect(result[3].day, 4);
      expect(result[3].isRestDay, isFalse);
      expect(result[4].day, 5);
      expect(result[4].isRestDay, isTrue);
      expect(result[5].day, 6);
      expect(result[5].isRestDay, isTrue);
      expect(result[6].day, 7);
      expect(result[6].isRestDay, isTrue);
    });

    test('automatic 3-day plan places workouts on Days 1, 3, 5', () {
      final days = [makeDay(1), makeDay(2), makeDay(3)];
      final result = WorkoutPlanScheduleUtils.addRestDays(
        WorkoutPlanWeekScheduleMode.automatic,
        days,
      );

      expect(result.length, 7);
      expect(result[0].day, 1);
      expect(result[0].isRestDay, isFalse);
      expect(result[1].day, 2);
      expect(result[1].isRestDay, isTrue);
      expect(result[2].day, 3);
      expect(result[2].isRestDay, isFalse);
      expect(result[3].day, 4);
      expect(result[3].isRestDay, isTrue);
      expect(result[4].day, 5);
      expect(result[4].isRestDay, isFalse);
      expect(result[5].day, 6);
      expect(result[5].isRestDay, isTrue);
      expect(result[6].day, 7);
      expect(result[6].isRestDay, isTrue);
    });

    test('automatic 4-day plan places workouts on Days 1, 2, 4, 5', () {
      final days = [makeDay(1), makeDay(2), makeDay(3), makeDay(4)];
      final result = WorkoutPlanScheduleUtils.addRestDays(
        WorkoutPlanWeekScheduleMode.automatic,
        days,
      );

      expect(result.length, 7);
      expect(result[0].day, 1);
      expect(result[0].isRestDay, isFalse);
      expect(result[1].day, 2);
      expect(result[1].isRestDay, isFalse);
      expect(result[2].day, 3);
      expect(result[2].isRestDay, isTrue);
      expect(result[3].day, 4);
      expect(result[3].isRestDay, isFalse);
      expect(result[4].day, 5);
      expect(result[4].isRestDay, isFalse);
      expect(result[5].day, 6);
      expect(result[5].isRestDay, isTrue);
      expect(result[6].day, 7);
      expect(result[6].isRestDay, isTrue);
    });
  });

  group('WorkoutPlanScheduleUtils.resolveTemplateDay', () {
    WorkoutPlanDay makeModelDay({required int id, required int day}) =>
        WorkoutPlanDay.create(
          workoutPlanId: 1,
          workoutPlanWeekId: 10,
          planVersion: 1,
          day: day,
          totalWorkouts: 1,
          isRestDay: false,
          createdBy: CreatedBy.user,
        ).copyWith(id: Nullable(id));

    test('resolves automatic 3-day plan template days correctly', () {
      final day1 = makeModelDay(id: 101, day: 1);
      final day2 = makeModelDay(id: 102, day: 2);
      final day3 = makeModelDay(id: 103, day: 3);
      final days = [day1, day2, day3];

      // Calendar Day 1 -> day1 (stored day 1)
      final resolvedDay1 = WorkoutPlanScheduleUtils.resolveTemplateDay(
        scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
        days: days,
        weekDay: 1,
      );
      expect(resolvedDay1?.id, 101);

      // Calendar Day 2 -> rest day (null)
      final resolvedDay2 = WorkoutPlanScheduleUtils.resolveTemplateDay(
        scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
        days: days,
        weekDay: 2,
      );
      expect(resolvedDay2, isNull);

      // Calendar Day 3 -> day2 (stored day 2)
      final resolvedDay3 = WorkoutPlanScheduleUtils.resolveTemplateDay(
        scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
        days: days,
        weekDay: 3,
      );
      expect(resolvedDay3?.id, 102);

      // Calendar Day 4 -> rest day (null)
      final resolvedDay4 = WorkoutPlanScheduleUtils.resolveTemplateDay(
        scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
        days: days,
        weekDay: 4,
      );
      expect(resolvedDay4, isNull);

      // Calendar Day 5 -> day3 (stored day 3)
      final resolvedDay5 = WorkoutPlanScheduleUtils.resolveTemplateDay(
        scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
        days: days,
        weekDay: 5,
      );
      expect(resolvedDay5?.id, 103);

      // Calendar Days 6, 7 -> rest days (null)
      expect(
        WorkoutPlanScheduleUtils.resolveTemplateDay(
          scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
          days: days,
          weekDay: 6,
        ),
        isNull,
      );
      expect(
        WorkoutPlanScheduleUtils.resolveTemplateDay(
          scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
          days: days,
          weekDay: 7,
        ),
        isNull,
      );
    });

    test('resolves automatic 2-day plan template days correctly', () {
      final day1 = makeModelDay(id: 201, day: 1);
      final day2 = makeModelDay(id: 202, day: 2);
      final days = [day1, day2];

      // Calendar Day 1 -> day1
      expect(
        WorkoutPlanScheduleUtils.resolveTemplateDay(
          scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
          days: days,
          weekDay: 1,
        )?.id,
        201,
      );

      // Calendar Day 4 -> day2
      expect(
        WorkoutPlanScheduleUtils.resolveTemplateDay(
          scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
          days: days,
          weekDay: 4,
        )?.id,
        202,
      );

      // Calendar Days 2, 3, 5, 6, 7 are rest days
      for (final restDay in [2, 3, 5, 6, 7]) {
        expect(
          WorkoutPlanScheduleUtils.resolveTemplateDay(
            scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
            days: days,
            weekDay: restDay,
          ),
          isNull,
        );
      }
    });

    test('resolves manual schedule mode by matching day.day directly', () {
      final day1 = makeModelDay(id: 301, day: 2);
      final day2 = makeModelDay(id: 302, day: 5);
      final days = [day1, day2];

      expect(
        WorkoutPlanScheduleUtils.resolveTemplateDay(
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: days,
          weekDay: 2,
        )?.id,
        301,
      );
      expect(
        WorkoutPlanScheduleUtils.resolveTemplateDay(
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: days,
          weekDay: 5,
        )?.id,
        302,
      );
      expect(
        WorkoutPlanScheduleUtils.resolveTemplateDay(
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: days,
          weekDay: 1,
        ),
        isNull,
      );
    });
  });

  group('WorkoutPlanScheduleUtils.resolveEffectiveProgress', () {
    const planWorkout = WorkoutPlanWorkoutDto(
      id: 1,
      planVersion: 1,
      position: 1,
      workoutId: 10,
    );

    WorkoutPlanDayDto workoutDay(int day) => WorkoutPlanDayDto(
      id: day,
      planVersion: 1,
      day: day,
      totalWorkouts: 1,
      isRestDay: false,
      planWorkouts: const [planWorkout],
    );

    WorkoutPlanDayRecordDto skippedDayRecord({
      required int week,
      required int day,
    }) => WorkoutPlanDayRecordDto(
      id: week * 10 + day,
      workoutPlanRecordId: 1,
      workoutPlanWeekRecordId: week,
      workoutPlanDayId: day,
      week: week,
      day: day,
      currentWorkoutPosition: 1,
      status: ProgressStatus.skipped,
      completedAt: DateTime.utc(2026, 1, 1),
      workouts: [
        WorkoutPlanWorkoutRecordDto(
          id: week * 100 + day,
          workoutPlanRecordId: 1,
          workoutPlanWeekRecordId: week,
          workoutPlanDayRecordId: week * 10 + day,
          workoutPlanWorkoutId: 1,
          workoutRecordId: 50 + day,
          position: 1,
          startedAt: DateTime.utc(2026, 1, 1),
          status: ProgressStatus.skipped,
        ),
      ],
    );

    test('advances to Week 2 Day 1 when Week 1 is skipped', () {
      final weeks = [
        WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 2,
          totalDays: 2,
          totalWorkouts: 2,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [workoutDay(1), workoutDay(2)],
        ),
      ];
      final record = WorkoutPlanRecordDto.empty().copyWith(
        id: 1,
        weeks: [
          WorkoutPlanWeekRecordDto(
            id: 1,
            workoutPlanRecordId: 1,
            workoutPlanWeekId: 1,
            week: 1,
            status: ProgressStatus.skipped,
            completedAt: DateTime.utc(2026, 1, 1),
            days: [
              skippedDayRecord(week: 1, day: 1),
              skippedDayRecord(week: 1, day: 2),
            ],
          ),
        ],
      );

      final progress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
        weeks: weeks,
        calendarWeekNum: 1,
        calendarDayNum: 3,
        workoutPlanRecord: record,
      );

      expect(progress.currentWeekNum, 2);
      expect(progress.relativeDayIndex, 1);
    });

    test('advances to next scheduled workout day when Day 1 is skipped', () {
      final weeks = [
        WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 2,
          totalDays: 2,
          totalWorkouts: 2,
          scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
          days: [
            workoutDay(1),
            WorkoutPlanDayDto.autoRestDay(2),
            workoutDay(3),
          ],
        ),
      ];
      final record = WorkoutPlanRecordDto.empty().copyWith(
        id: 1,
        weeks: [
          WorkoutPlanWeekRecordDto(
            id: 1,
            workoutPlanRecordId: 1,
            workoutPlanWeekId: 1,
            week: 1,
            status: ProgressStatus.inProgress,
            days: [skippedDayRecord(week: 1, day: 1)],
          ),
        ],
      );

      final progress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
        weeks: weeks,
        calendarWeekNum: 1,
        calendarDayNum: 1,
        workoutPlanRecord: record,
      );

      expect(progress.currentWeekNum, 1);
      expect(progress.relativeDayIndex, 3);
    });

    test('stays on rest day when today is a scheduled rest day', () {
      final weeks = [
        WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 1,
          totalDays: 1,
          totalWorkouts: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
          days: [workoutDay(1), WorkoutPlanDayDto.autoRestDay(2)],
        ),
      ];
      final record = WorkoutPlanRecordDto.empty().copyWith(id: 1);

      final progress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
        weeks: weeks,
        calendarWeekNum: 1,
        calendarDayNum: 2,
        workoutPlanRecord: record,
      );

      expect(progress.currentWeekNum, 1);
      expect(progress.relativeDayIndex, 2);
    });

    test('advances to Week 2 Day 1 when Week 1 is abandoned', () {
      final weeks = [
        WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 2,
          totalDays: 2,
          totalWorkouts: 2,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [workoutDay(1), workoutDay(2)],
        ),
      ];
      final record = WorkoutPlanRecordDto.empty().copyWith(
        id: 1,
        weeks: [
          WorkoutPlanWeekRecordDto(
            id: 1,
            workoutPlanRecordId: 1,
            workoutPlanWeekId: 1,
            week: 1,
            status: ProgressStatus.abandoned,
          ),
        ],
      );

      final progress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
        weeks: weeks,
        calendarWeekNum: 1,
        calendarDayNum: 1,
        workoutPlanRecord: record,
      );

      expect(progress.currentWeekNum, 2);
      expect(progress.relativeDayIndex, 1);
    });

    test('advances to next workout day when Day 1 is abandoned', () {
      final weeks = [
        WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 2,
          totalDays: 2,
          totalWorkouts: 2,
          scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
          days: [
            workoutDay(1),
            WorkoutPlanDayDto.autoRestDay(2),
            workoutDay(3),
          ],
        ),
      ];
      final record = WorkoutPlanRecordDto.empty().copyWith(
        id: 1,
        weeks: [
          WorkoutPlanWeekRecordDto(
            id: 1,
            workoutPlanRecordId: 1,
            workoutPlanWeekId: 1,
            week: 1,
            status: ProgressStatus.inProgress,
            days: [
              WorkoutPlanDayRecordDto(
                id: 11,
                workoutPlanRecordId: 1,
                workoutPlanWeekRecordId: 1,
                workoutPlanDayId: 1,
                week: 1,
                day: 1,
                currentWorkoutPosition: 1,
                status: ProgressStatus.abandoned,
              ),
            ],
          ),
        ],
      );

      final progress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
        weeks: weeks,
        calendarWeekNum: 1,
        calendarDayNum: 1,
        workoutPlanRecord: record,
      );

      expect(progress.currentWeekNum, 1);
      expect(progress.relativeDayIndex, 3);
    });

    test('does not advance past Day 1 or Week 1 when inProgress', () {
      final weeks = [
        WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 2,
          totalDays: 2,
          totalWorkouts: 2,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [workoutDay(1), workoutDay(2)],
        ),
      ];
      final record = WorkoutPlanRecordDto.empty().copyWith(
        id: 1,
        weeks: [
          WorkoutPlanWeekRecordDto(
            id: 1,
            workoutPlanRecordId: 1,
            workoutPlanWeekId: 1,
            week: 1,
            status: ProgressStatus.inProgress,
            days: [
              WorkoutPlanDayRecordDto(
                id: 11,
                workoutPlanRecordId: 1,
                workoutPlanWeekRecordId: 1,
                workoutPlanDayId: 1,
                week: 1,
                day: 1,
                currentWorkoutPosition: 1,
                status: ProgressStatus.inProgress,
              ),
            ],
          ),
        ],
      );

      final progress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
        weeks: weeks,
        calendarWeekNum: 1,
        calendarDayNum: 1,
        workoutPlanRecord: record,
      );

      expect(progress.currentWeekNum, 1);
      expect(progress.relativeDayIndex, 1);
    });
  });

  group('Moving days & optionality in WorkoutPlanScheduleUtils', () {
    WorkoutPlanDayDto cycleDay({
      required int id,
      required int day,
      bool isRestDay = false,
      bool isOptional = false,
      List<WorkoutPlanWorkoutDto>? workouts,
    }) {
      final list = isRestDay
          ? const <WorkoutPlanWorkoutDto>[]
          : (workouts ??
                [
                  WorkoutPlanWorkoutDto(
                    id: id * 10,
                    planVersion: 1,
                    position: 1,
                    workoutId: id * 100,
                    isOptional: isOptional,
                  ),
                ]);
      return WorkoutPlanDayDto(
        id: id,
        planVersion: 1,
        day: day,
        totalWorkouts: list.length,
        isRestDay: isRestDay,
        isOptional: isOptional,
        planWorkouts: list,
      );
    }

    test('addRestDays returns moving cycle days unpadded and sorted', () {
      final days = [for (int i = 10; i >= 1; i--) cycleDay(id: i, day: i)];
      final result = WorkoutPlanScheduleUtils.addRestDays(
        WorkoutPlanWeekScheduleMode.moving,
        days,
      );

      expect(result.length, 10);
      expect(result.map((d) => d.day).toList(), [
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
      ]);
    });

    test('resolveDaysForWeek projects 6-day cycle across Weeks 1-4 (3/2/2/3 strength)', () {
      // S1(1), C1(2), R(3), S2(4), C2(5), R(6)
      final weekBlock = WorkoutPlanWeekDto(
        id: 1,
        planVersion: 1,
        startWeek: 1,
        endWeek: 4,
        totalDays: 4,
        totalWorkouts: 4,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        days: [
          cycleDay(id: 1, day: 1), // S1
          cycleDay(id: 2, day: 2), // C1
          cycleDay(id: 3, day: 3, isRestDay: true), // R
          cycleDay(id: 4, day: 4), // S2
          cycleDay(id: 5, day: 5), // C2
          cycleDay(id: 6, day: 6, isRestDay: true), // R
        ],
      );

      final w1 = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: weekBlock,
        weekNum: 1,
      );
      final w2 = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: weekBlock,
        weekNum: 2,
      );
      final w3 = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: weekBlock,
        weekNum: 3,
      );
      final w4 = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: weekBlock,
        weekNum: 4,
      );

      expect(w1.map((d) => d.id).toList(), [1, 2, 3, 4, 5, 6, 1]);
      expect(w1.map((d) => d.day).toList(), [1, 2, 3, 4, 5, 6, 7]);
      expect(w2.map((d) => d.id).toList(), [2, 3, 4, 5, 6, 1, 2]);
      expect(w3.map((d) => d.id).toList(), [3, 4, 5, 6, 1, 2, 3]);
      expect(w4.map((d) => d.id).toList(), [4, 5, 6, 1, 2, 3, 4]);

      int strengthCount(List<WorkoutPlanDayDto> days) =>
          days.where((d) => d.id == 1 || d.id == 4).length;
      expect(strengthCount(w1), 3);
      expect(strengthCount(w2), 2);
      expect(strengthCount(w3), 2);
      expect(strengthCount(w4), 3);
    });

    test('resolveTemplateDay resolves moving day by (weekNum, weekDay)', () {
      final days = [
        for (int i = 1; i <= 6; i++)
          WorkoutPlanDay.create(
            workoutPlanId: 1,
            workoutPlanWeekId: 10,
            planVersion: 1,
            day: i,
            totalWorkouts: i % 3 == 0 ? 0 : 1,
            isRestDay: i % 3 == 0,
          ).copyWith(id: Nullable(100 + i)),
      ];

      // Week 2, Day 6 => offset = 7 + 5 = 12 => 12 % 6 = 0 => day 1 (id 101)
      final resolved = WorkoutPlanScheduleUtils.resolveTemplateDay(
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        days: days,
        weekDay: 6,
        weekNum: 2,
        startWeek: 1,
      );
      expect(resolved?.id, 101);
    });

    test('computeBlockRequiredTotals counts projected moving days and excludes optionals', () {
      // 6-day cycle over 4 weeks = 28 days => 4 full cycles (16 workout days) +
      // first 4 days [S1, C1, R, S2] (3 workout days) = 19 required days/workouts.
      final totals = WorkoutPlanScheduleUtils.computeBlockRequiredTotals(
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        startWeek: 1,
        endWeek: 4,
        days: const [
          (
            day: 1,
            isRestDay: false,
            isOptional: false,
            requiredWorkoutsCount: 1,
          ),
          (
            day: 2,
            isRestDay: false,
            isOptional: false,
            requiredWorkoutsCount: 1,
          ),
          (
            day: 3,
            isRestDay: true,
            isOptional: false,
            requiredWorkoutsCount: 0,
          ),
          (
            day: 4,
            isRestDay: false,
            isOptional: false,
            requiredWorkoutsCount: 1,
          ),
          (
            day: 5,
            isRestDay: false,
            isOptional: false,
            requiredWorkoutsCount: 1,
          ),
          (
            day: 6,
            isRestDay: true,
            isOptional: false,
            requiredWorkoutsCount: 0,
          ),
        ],
      );
      expect(totals.totalDays, 19);
      expect(totals.totalWorkouts, 19);

      // Same cycle with day 5 marked optional (appears 4 times in 28 days -> 15)
      final withOptional = WorkoutPlanScheduleUtils.computeBlockRequiredTotals(
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        startWeek: 1,
        endWeek: 4,
        days: const [
          (
            day: 1,
            isRestDay: false,
            isOptional: false,
            requiredWorkoutsCount: 1,
          ),
          (
            day: 2,
            isRestDay: false,
            isOptional: false,
            requiredWorkoutsCount: 1,
          ),
          (
            day: 3,
            isRestDay: true,
            isOptional: false,
            requiredWorkoutsCount: 0,
          ),
          (
            day: 4,
            isRestDay: false,
            isOptional: false,
            requiredWorkoutsCount: 1,
          ),
          (
            day: 5,
            isRestDay: false,
            isOptional: true,
            requiredWorkoutsCount: 0,
          ),
          (
            day: 6,
            isRestDay: true,
            isOptional: false,
            requiredWorkoutsCount: 0,
          ),
        ],
      );
      expect(withOptional.totalDays, 15);
      expect(withOptional.totalWorkouts, 15);
    });

    test(
      'optional days and optional workouts do not block day or week completion',
      () {
        final requiredPlusOptionalDay = cycleDay(
          id: 1,
          day: 1,
          workouts: const [
            WorkoutPlanWorkoutDto(
              id: 11,
              planVersion: 1,
              position: 1,
              workoutId: 100,
              isOptional: false,
            ),
            WorkoutPlanWorkoutDto(
              id: 12,
              planVersion: 1,
              position: 2,
              workoutId: 101,
              isOptional: true,
            ),
          ],
        );
        final optionalDay = cycleDay(id: 2, day: 2, isOptional: true);

        expect(
          WorkoutPlanScheduleUtils.isDayRequired(requiredPlusOptionalDay),
          isTrue,
        );
        expect(WorkoutPlanScheduleUtils.isDayRequired(optionalDay), isFalse);
        expect(WorkoutPlanScheduleUtils.isDayOptional(optionalDay), isTrue);

        final week = WorkoutPlanWeekDto(
          id: 1,
          planVersion: 1,
          startWeek: 1,
          endWeek: 1,
          totalDays: 1,
          totalWorkouts: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [requiredPlusOptionalDay, optionalDay],
        );

        // Completing only position 1 (the required workout) finishes day 1 and week 1
        final record = WorkoutPlanRecordDto.empty().copyWith(
          id: 1,
          weeks: [
            WorkoutPlanWeekRecordDto(
              id: 1,
              workoutPlanRecordId: 1,
              workoutPlanWeekId: 1,
              week: 1,
              status: ProgressStatus.inProgress,
              days: [
                WorkoutPlanDayRecordDto(
                  id: 10,
                  workoutPlanRecordId: 1,
                  workoutPlanWeekRecordId: 1,
                  workoutPlanDayId: 1,
                  week: 1,
                  day: 1,
                  currentWorkoutPosition: 1,
                  status: ProgressStatus.inProgress,
                  workouts: [
                    WorkoutPlanWorkoutRecordDto(
                      id: 100,
                      workoutPlanRecordId: 1,
                      workoutPlanWeekRecordId: 1,
                      workoutPlanDayRecordId: 10,
                      workoutPlanWorkoutId: 11,
                      workoutRecordId: 500,
                      position: 1,
                      startedAt: DateTime.utc(2026, 1, 1),
                      status: ProgressStatus.completed,
                      completedAt: DateTime.utc(2026, 1, 1),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );

        expect(
          WorkoutPlanScheduleUtils.isDayFinished(
            day: requiredPlusOptionalDay,
            weekNum: 1,
            workoutPlanRecord: record,
          ),
          isTrue,
        );
        expect(
          WorkoutPlanScheduleUtils.isDayFinished(
            day: optionalDay,
            weekNum: 1,
            workoutPlanRecord: record,
          ),
          isFalse,
        );
        expect(
          WorkoutPlanScheduleUtils.isWeekFinished(
            weeks: [week],
            weekNum: 1,
            workoutPlanRecord: record,
          ),
          isTrue,
        );
      },
    );

    test(
      'isDayRequired handles unhydrated days consistently with isDayOptional',
      () {
        const requiredUnhydrated = WorkoutPlanDayDto(
          id: 1,
          planVersion: 1,
          day: 1,
          totalWorkouts: 2,
          isRestDay: false,
          isOptional: false,
        );
        const optionalUnhydrated = WorkoutPlanDayDto(
          id: 2,
          planVersion: 1,
          day: 2,
          totalWorkouts: 2,
          isRestDay: false,
          isOptional: true,
        );
        const restDay = WorkoutPlanDayDto(
          id: 3,
          planVersion: 1,
          day: 3,
          totalWorkouts: 0,
          isRestDay: true,
        );

        expect(
          WorkoutPlanScheduleUtils.isDayRequired(requiredUnhydrated),
          isTrue,
        );
        expect(
          WorkoutPlanScheduleUtils.isDayOptional(requiredUnhydrated),
          isFalse,
        );
        expect(
          WorkoutPlanScheduleUtils.isDayRequired(optionalUnhydrated),
          isFalse,
        );
        expect(
          WorkoutPlanScheduleUtils.isDayOptional(optionalUnhydrated),
          isTrue,
        );
        expect(WorkoutPlanScheduleUtils.isDayRequired(restDay), isFalse);
      },
    );

    test('moving cycle supports startWeek > 1 and boundary cycle lengths (1, 7, 35)', () {
      // Block starting at week 3 with 5-day cycle
      final blockStart3 = WorkoutPlanWeekDto(
        id: 10,
        planVersion: 1,
        startWeek: 3,
        endWeek: 4,
        totalDays: 5,
        totalWorkouts: 5,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        days: [for (int d = 1; d <= 5; d++) cycleDay(id: d, day: d)],
      );
      final w3 = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: blockStart3,
        weekNum: 3,
      );
      final w4 = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: blockStart3,
        weekNum: 4,
      );
      expect(w3.map((d) => d.id).toList(), [1, 2, 3, 4, 5, 1, 2]);
      expect(w4.map((d) => d.id).toList(), [3, 4, 5, 1, 2, 3, 4]);

      // Cycle length 1 repeats every day
      final singleDayWeek = WorkoutPlanWeekDto(
        id: 11,
        planVersion: 1,
        startWeek: 1,
        endWeek: 2,
        totalDays: 1,
        totalWorkouts: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        days: [cycleDay(id: 1, day: 1)],
      );
      final singleProjected = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: singleDayWeek,
        weekNum: 2,
      );
      expect(singleProjected.map((d) => d.id).toList(), List.filled(7, 1));

      // Cycle length 35 projects all 35 unique days across Weeks 1..5
      final fiveWeekCycle = WorkoutPlanWeekDto(
        id: 12,
        planVersion: 1,
        startWeek: 1,
        endWeek: 5,
        totalDays: 35,
        totalWorkouts: 35,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        days: [for (int d = 1; d <= 35; d++) cycleDay(id: d, day: d)],
      );
      final w5 = WorkoutPlanScheduleUtils.resolveDaysForWeek(
        week: fiveWeekCycle,
        weekNum: 5,
      );
      expect(w5.map((d) => d.id).toList(), [29, 30, 31, 32, 33, 34, 35]);
    });

    test('resolveEffectiveProgress advances past optional-only week to later required week and countFinishedWeeks counts finished weeks', () {
      final week1 = WorkoutPlanWeekDto(
        id: 21,
        planVersion: 1,
        startWeek: 1,
        endWeek: 1,
        totalDays: 1,
        totalWorkouts: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        days: [cycleDay(id: 1, day: 1)],
      );
      final week2Optional = WorkoutPlanWeekDto(
        id: 22,
        planVersion: 1,
        startWeek: 2,
        endWeek: 2,
        totalDays: 0,
        totalWorkouts: 0,
        scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        days: [cycleDay(id: 2, day: 1, isOptional: true)],
      );
      final week3Required = WorkoutPlanWeekDto(
        id: 23,
        planVersion: 1,
        startWeek: 3,
        endWeek: 3,
        totalDays: 1,
        totalWorkouts: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        days: [cycleDay(id: 3, day: 1)],
      );

      final afterWeek1Record = WorkoutPlanRecordDto.empty().copyWith(
        id: 1,
        weeks: [
          WorkoutPlanWeekRecordDto(
            id: 1,
            workoutPlanRecordId: 1,
            workoutPlanWeekId: 21,
            week: 1,
            status: ProgressStatus.completed,
            completedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
      );

      final progress = WorkoutPlanScheduleUtils.resolveEffectiveProgress(
        weeks: [week1, week2Optional, week3Required],
        calendarWeekNum: 1,
        calendarDayNum: 1,
        workoutPlanRecord: afterWeek1Record,
      );
      expect(progress.currentWeekNum, 3);
      expect(progress.relativeDayIndex, 1);

      final oneWeekCompletedWithBonus = WorkoutPlanWeekDto(
        id: 24,
        planVersion: 1,
        startWeek: 1,
        endWeek: 1,
        totalDays: 1,
        totalWorkouts: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        days: [
          cycleDay(id: 4, day: 1),
          cycleDay(id: 5, day: 2, isOptional: true),
        ],
      );
      final completedDay1Record = WorkoutPlanRecordDto.empty().copyWith(
        id: 2,
        status: ProgressStatus.completed,
        completedAt: Nullable(DateTime.utc(2026, 1, 1)),
        weeks: [
          WorkoutPlanWeekRecordDto(
            id: 2,
            workoutPlanRecordId: 2,
            workoutPlanWeekId: 24,
            week: 1,
            status: ProgressStatus.completed,
            completedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
      );
      expect(
        WorkoutPlanScheduleUtils.countFinishedWeeks(
          weeks: [oneWeekCompletedWithBonus],
          workoutPlanRecord: completedDay1Record,
        ),
        1,
      );

      // Completed 2-week plan with an untouched optional-only Week 2 counts both weeks.
      final completedTwoWeekWithOptional = WorkoutPlanRecordDto.empty()
          .copyWith(
            id: 3,
            status: ProgressStatus.completed,
            completedAt: Nullable(DateTime.utc(2026, 1, 2)),
            weeks: [
              WorkoutPlanWeekRecordDto(
                id: 3,
                workoutPlanRecordId: 3,
                workoutPlanWeekId: 21,
                week: 1,
                status: ProgressStatus.completed,
                completedAt: DateTime.utc(2026, 1, 1),
              ),
            ],
          );
      expect(
        WorkoutPlanScheduleUtils.countFinishedWeeks(
          weeks: [week1, week2Optional],
          workoutPlanRecord: completedTwoWeekWithOptional,
        ),
        2,
      );

      // In-progress 3-week plan does NOT count future unreached optional-only Week 2.
      final inProgressPlanRecord = WorkoutPlanRecordDto.empty().copyWith(
        id: 4,
        status: ProgressStatus.inProgress,
      );
      expect(
        WorkoutPlanScheduleUtils.countFinishedWeeks(
          weeks: [week1, week2Optional, week3Required],
          workoutPlanRecord: inProgressPlanRecord,
        ),
        0,
      );

      // Completed 3-week plan with untouched optional-only Week 2 counts all 3 weeks.
      final completedThreeWeekWithOptional = WorkoutPlanRecordDto.empty()
          .copyWith(
            id: 5,
            status: ProgressStatus.completed,
            completedAt: Nullable(DateTime.utc(2026, 1, 3)),
            weeks: [
              WorkoutPlanWeekRecordDto(
                id: 5,
                workoutPlanRecordId: 5,
                workoutPlanWeekId: 21,
                week: 1,
                status: ProgressStatus.completed,
                completedAt: DateTime.utc(2026, 1, 1),
              ),
              WorkoutPlanWeekRecordDto(
                id: 6,
                workoutPlanRecordId: 5,
                workoutPlanWeekId: 23,
                week: 3,
                status: ProgressStatus.completed,
                completedAt: DateTime.utc(2026, 1, 3),
              ),
            ],
          );
      expect(
        WorkoutPlanScheduleUtils.countFinishedWeeks(
          weeks: [week1, week2Optional, week3Required],
          workoutPlanRecord: completedThreeWeekWithOptional,
        ),
        3,
      );

      // In-progress 3-week plan after Week 1 is finished counts passed optional-only Week 2.
      expect(
        WorkoutPlanScheduleUtils.countFinishedWeeks(
          weeks: [week1, week2Optional, week3Required],
          workoutPlanRecord: afterWeek1Record,
        ),
        2,
      );

      // Passed optional-only Week 2 counts while future unreached optional-only Week 4 does not.
      final week4Optional = WorkoutPlanWeekDto(
        id: 25,
        planVersion: 1,
        startWeek: 4,
        endWeek: 4,
        totalDays: 0,
        totalWorkouts: 0,
        scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        days: [cycleDay(id: 6, day: 1, isOptional: true)],
      );
      expect(
        WorkoutPlanScheduleUtils.countFinishedWeeks(
          weeks: [week1, week2Optional, week3Required, week4Optional],
          workoutPlanRecord: afterWeek1Record,
        ),
        2,
      );
    });
  });
}
