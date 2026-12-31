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
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_editor_data.dart';
import 'package:myfitnesstale/src/ui/workout_plans/widgets/editor/weeks/workout_plan_editor_rules.dart';

void main() {
  WorkoutPlanWeekEditorData makeWeek({
    required int startWeek,
    required int endWeek,
    WorkoutPhase? phase,
    List<WorkoutPlanDayEditorData> days = const [],
  }) => WorkoutPlanWeekEditorData(
    startWeek: startWeek,
    endWeek: endWeek,
    phase: phase,
    days: days,
  );

  test('fingerprintOfPlanWeeks is canonical across block/day ordering and DTO conversion', () {
    const dto = WorkoutPlanWeekDto(
      id: 1,
      planVersion: 1,
      startWeek: 1,
      endWeek: 2,
      totalDays: 2,
      totalWorkouts: 1,
      scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      phase: WorkoutPhase.hypertrophy,
      days: [
        WorkoutPlanDayDto(
          id: 2,
          planVersion: 1,
          day: 3,
          totalWorkouts: 0,
          isRestDay: true,
        ),
        WorkoutPlanDayDto(
          id: 1,
          planVersion: 1,
          day: 1,
          totalWorkouts: 1,
          isRestDay: false,
          planWorkouts: [
            WorkoutPlanWorkoutDto(
              id: 1,
              planVersion: 1,
              position: 1,
              workoutId: 42,
              timeOfDay: WorkoutTimeOfDay.morning,
            ),
          ],
        ),
      ],
    );

    final fromDto = WorkoutPlanWeekEditorData.fromDto(dto);
    final reordered = makeWeek(
      startWeek: 1,
      endWeek: 2,
      phase: WorkoutPhase.hypertrophy,
      days: [fromDto.days[1], fromDto.days[0]],
    );

    expect(
      fingerprintOfPlanWeeks([fromDto]),
      fingerprintOfPlanWeeks([reordered]),
    );
    expect(
      fingerprintOfPlanWeeks([fromDto, makeWeek(startWeek: 3, endWeek: 3)]),
      fingerprintOfPlanWeeks([makeWeek(startWeek: 3, endWeek: 3), reordered]),
    );
  });

  test('isIncompleteFor and requiresAdvanced follow fixed vs moving and workout rules', () {
    final empty = makeWeek(startWeek: 1, endWeek: 1);
    expect(empty.isIncompleteFor(false), isFalse);
    expect(empty.isIncompleteFor(true), isTrue);

    final unselectedWorkout = makeWeek(
      startWeek: 1,
      endWeek: 1,
      days: [
        WorkoutPlanDayEditorData(
          day: 1,
          isRestDay: false,
          workouts: [WorkoutPlanWorkoutEditorData()],
        ),
      ],
    );
    expect(unselectedWorkout.isIncompleteFor(false), isTrue);

    final multiWorkout = makeWeek(
      startWeek: 1,
      endWeek: 1,
      days: [
        WorkoutPlanDayEditorData(
          day: 1,
          isRestDay: false,
          workouts: [
            WorkoutPlanWorkoutEditorData(workoutId: 1),
            WorkoutPlanWorkoutEditorData(workoutId: 2),
          ],
        ),
      ],
    );
    expect(multiWorkout.isIncompleteFor(false), isFalse);
    expect(multiWorkout.requiresAdvanced, isTrue);

    final optionalWorkoutOnRequiredDay = makeWeek(
      startWeek: 1,
      endWeek: 1,
      days: [
        WorkoutPlanDayEditorData(
          day: 1,
          isRestDay: false,
          isOptional: false,
          workouts: [
            WorkoutPlanWorkoutEditorData(workoutId: 1, isOptional: true),
          ],
        ),
      ],
    );
    expect(optionalWorkoutOnRequiredDay.requiresAdvanced, isTrue);
  });

  test('validatePlanWeeks checks contiguity, range, moving emptiness, and day rules', () {
    expect(
      validatePlanWeeks([], WorkoutPlanScheduleType.fixed),
      'At least one week block is required',
    );
    expect(
      validatePlanWeeks([
        makeWeek(startWeek: 1, endWeek: 13),
      ], WorkoutPlanScheduleType.fixed),
      'Invalid week range. Each block must span 1 to 12 weeks',
    );
    expect(
      validatePlanWeeks([
        makeWeek(startWeek: 1, endWeek: 1),
        makeWeek(startWeek: 3, endWeek: 3),
      ], WorkoutPlanScheduleType.fixed),
      'Week blocks must be contiguous and cannot overlap or leave gaps',
    );
    expect(
      validatePlanWeeks([
        makeWeek(startWeek: 1, endWeek: 1),
      ], WorkoutPlanScheduleType.moving),
      'A moving-days cycle must have at least 1 day',
    );
    expect(
      validatePlanWeeks([
        makeWeek(startWeek: 2, endWeek: 2),
      ], WorkoutPlanScheduleType.fixed),
      'Week blocks must start at Week 1',
    );
    expect(
      validatePlanWeeks([
        makeWeek(startWeek: 1, endWeek: 1),
      ], WorkoutPlanScheduleType.fixed),
      isNull,
    );
  });

  test(
    'toPlanWeekBatchInputs pads fixed rest days when fillFixedRestDays is true',
    () {
      final inputs = toPlanWeekBatchInputs([
        makeWeek(
          startWeek: 1,
          endWeek: 1,
          days: [
            WorkoutPlanDayEditorData(
              day: 2,
              isRestDay: false,
              workouts: [WorkoutPlanWorkoutEditorData(workoutId: 7)],
            ),
          ],
        ),
      ], scheduleType: WorkoutPlanScheduleType.fixed);

      expect(inputs.single.scheduleMode, WorkoutPlanWeekScheduleMode.manual);
      expect(inputs.single.days.length, 7);
      expect(inputs.single.days[0].isRestDay, isTrue);
      expect(inputs.single.days[1].isRestDay, isFalse);
      expect(inputs.single.days[1].workouts.single.workoutId, 7);
    },
  );

  test('summary formats days as Day N without weekday names', () {
    final week = makeWeek(
      startWeek: 1,
      endWeek: 1,
      days: [
        WorkoutPlanDayEditorData(
          day: 1,
          isRestDay: false,
          workouts: [
            WorkoutPlanWorkoutEditorData(workoutId: 1, workoutName: 'Push A'),
            WorkoutPlanWorkoutEditorData(workoutId: 2, workoutName: 'Core'),
          ],
        ),
        WorkoutPlanDayEditorData(
          day: 3,
          isRestDay: false,
          workouts: [
            WorkoutPlanWorkoutEditorData(workoutId: 3, workoutName: 'Pull A'),
          ],
        ),
        WorkoutPlanDayEditorData(day: 2, isRestDay: true, workouts: const []),
      ],
    );

    final text = week.summary();
    expect(text, contains('Day 1: Push A (+1)'));
    expect(text, contains('Day 3: Pull A'));
    expect(text, isNot(contains('Mon')));
    expect(text, isNot(contains('Wed')));
  });

  test(
    'day isValidForSubmit, isIncomplete, and validationError stay in lockstep',
    () {
      final validRest = WorkoutPlanDayEditorData(
        day: 1,
        isRestDay: true,
        workouts: const [],
      );
      expect(validRest.isValidForSubmit, isTrue);
      expect(validRest.isIncomplete, isFalse);
      expect(validRest.validationError, isNull);

      final optionalRest = WorkoutPlanDayEditorData(
        day: 1,
        isRestDay: true,
        isOptional: true,
        workouts: const [],
      );
      expect(optionalRest.isValidForSubmit, isFalse);
      expect(optionalRest.isIncomplete, isTrue);
      expect(optionalRest.validationError, 'Rest days cannot be optional');

      final restWithWorkouts = WorkoutPlanDayEditorData(
        day: 1,
        isRestDay: true,
        workouts: [WorkoutPlanWorkoutEditorData(workoutId: 1)],
      );
      expect(restWithWorkouts.isValidForSubmit, isFalse);
      expect(restWithWorkouts.isIncomplete, isTrue);
      expect(
        restWithWorkouts.validationError,
        'Rest days cannot have workouts',
      );

      final emptyDay = WorkoutPlanDayEditorData(
        day: 1,
        isRestDay: false,
        workouts: const [],
      );
      expect(emptyDay.isValidForSubmit, isFalse);
      expect(emptyDay.isIncomplete, isTrue);
      expect(emptyDay.validationError, 'Choose a workout or mark as Rest Day');

      final unselectedWorkout = WorkoutPlanDayEditorData(
        day: 1,
        isRestDay: false,
        workouts: [WorkoutPlanWorkoutEditorData()],
      );
      expect(unselectedWorkout.isValidForSubmit, isFalse);
      expect(unselectedWorkout.isIncomplete, isTrue);
      expect(
        unselectedWorkout.validationError,
        'Choose a workout or mark as Rest Day',
      );

      final validThree = WorkoutPlanDayEditorData(
        day: 1,
        isRestDay: false,
        workouts: [
          WorkoutPlanWorkoutEditorData(workoutId: 1),
          WorkoutPlanWorkoutEditorData(workoutId: 2),
          WorkoutPlanWorkoutEditorData(workoutId: 3),
        ],
      );
      expect(validThree.isValidForSubmit, isTrue);
      expect(validThree.isIncomplete, isFalse);
      expect(validThree.validationError, isNull);

      final fourWorkouts = WorkoutPlanDayEditorData(
        day: 1,
        isRestDay: false,
        workouts: [
          WorkoutPlanWorkoutEditorData(workoutId: 1),
          WorkoutPlanWorkoutEditorData(workoutId: 2),
          WorkoutPlanWorkoutEditorData(workoutId: 3),
          WorkoutPlanWorkoutEditorData(workoutId: 4),
        ],
      );
      expect(fourWorkouts.isValidForSubmit, isFalse);
      expect(fourWorkouts.isIncomplete, isTrue);
      expect(fourWorkouts.validationError, 'A day can have at most 3 workouts');

      final overLimitWeek = makeWeek(
        startWeek: 1,
        endWeek: 1,
        days: [fourWorkouts],
      );
      expect(
        overLimitWeek.errorMessage,
        'Check days with more than 3 workouts',
      );

      final badRestWeek = makeWeek(
        startWeek: 1,
        endWeek: 1,
        days: [optionalRest],
      );
      expect(badRestWeek.errorMessage, 'Check rest day settings');
    },
  );
}
