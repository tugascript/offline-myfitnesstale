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
import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/picture_dto.dart';
import 'package:myfitnesstale/src/data/repositories/core/dtos/video_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final planRepository = WorkoutPlanRepository.create();
  int seedCounter = 0;

  String uniqueName(String prefix) => '$prefix-${seedCounter++}';

  Future<int> createWorkout(Database db, {String? name}) {
    return db.insert(
      Workout.table,
      Workout.create(
        name: name ?? uniqueName('workout'),
        difficulty: Difficulty.beginner,
      ).toMap(),
    );
  }

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDown(() async {
    await testDatabase.clearWorkoutPlanTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  test('duplicates fixed multi-week plan with optional days/workouts and reuses existing workout IDs', () async {
    final db = await testDatabase.db;
    final workoutA = await createWorkout(db, name: 'Upper A');
    final workoutB = await createWorkout(db, name: 'Lower B');

    final sourcePlanId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'Strength Split',
        description: '4-week block',
        difficulty: Difficulty.intermediate,
        scheduleType: WorkoutPlanScheduleType.fixed,
        totalWeeks: 2,
        totalDays: 4,
        totalWorkouts: 4,
        isFavorite: true,
        createdBy: CreatedBy.system,
        version: 1,
      ).toMap(),
    );

    final weekId = await db.insert(
      WorkoutPlanWeek.table,
      WorkoutPlanWeek.create(
        workoutPlanId: sourcePlanId,
        planVersion: 1,
        startWeek: 1,
        endWeek: 2,
        phase: WorkoutPhase.hypertrophy,
        totalDays: 2,
        totalWorkouts: 2,
        scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    final day1Id = await db.insert(
      WorkoutPlanDay.table,
      WorkoutPlanDay.create(
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: weekId,
        planVersion: 1,
        day: 1,
        totalWorkouts: 1,
        isRestDay: false,
        isOptional: false,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    final day2Id = await db.insert(
      WorkoutPlanDay.table,
      WorkoutPlanDay.create(
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: weekId,
        planVersion: 1,
        day: 3,
        totalWorkouts: 1,
        isRestDay: false,
        isOptional: true,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    await db.insert(
      WorkoutPlanWorkout.table,
      WorkoutPlanWorkout.create(
        position: 1,
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: weekId,
        workoutPlanDayId: day1Id,
        planVersion: 1,
        workoutId: workoutA,
        timeOfDay: WorkoutTimeOfDay.morning,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    await db.insert(
      WorkoutPlanWorkout.table,
      WorkoutPlanWorkout.create(
        position: 1,
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: weekId,
        workoutPlanDayId: day2Id,
        planVersion: 1,
        workoutId: workoutB,
        isOptional: true,
        createdBy: CreatedBy.system,
      ).toMap(),
    );

    final workoutCountBefore = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM ${Workout.table}'),
    );

    final result = await planRepository.duplicateWorkoutPlan(sourcePlanId);
    expect(result.isOk(), isTrue);

    final dup = result.value;
    expect(dup.id, isNot(sourcePlanId));
    expect(dup.name, '(Duplicated) Strength Split');
    expect(dup.description, '4-week block');
    expect(dup.difficulty, Difficulty.intermediate);
    expect(dup.scheduleType, WorkoutPlanScheduleType.fixed);
    expect(dup.createdBy, CreatedBy.user);
    expect(dup.isFavorite, isFalse);
    expect(dup.currentVersion, 1);
    expect(dup.totalWeeks, 2);
    expect(dup.totalDays, 4);
    expect(dup.totalWorkouts, 4);
    expect(dup.weeks, hasLength(1));

    final dupWeek = dup.weeks!.first;
    expect(dupWeek.id, isNot(weekId));
    expect(dupWeek.phase, WorkoutPhase.hypertrophy);
    expect(dupWeek.scheduleMode, WorkoutPlanWeekScheduleMode.automatic);
    // Automatic mode pads rest days to 7 days
    expect(dupWeek.days, hasLength(7));
    final firstWorkoutDay = dupWeek.days.firstWhere(
      (d) => !d.isRestDay && !d.isOptional,
    );
    expect(firstWorkoutDay.planWorkouts!.first.workoutId, workoutA);
    expect(
      firstWorkoutDay.planWorkouts!.first.timeOfDay,
      WorkoutTimeOfDay.morning,
    );
    final optionalDay = dupWeek.days.firstWhere(
      (d) => !d.isRestDay && d.isOptional,
    );
    expect(optionalDay.planWorkouts!.first.workoutId, workoutB);
    expect(optionalDay.planWorkouts!.first.isOptional, isTrue);

    final workoutCountAfter = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM ${Workout.table}'),
    );
    expect(workoutCountAfter, workoutCountBefore);
  });

  test('duplicates moving schedule plan and multi-version source plan (latest version only, no records)', () async {
    final db = await testDatabase.db;
    final workoutV1 = await createWorkout(db);
    final workoutV2 = await createWorkout(db);

    final sourcePlanId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'Moving Plan',
        difficulty: Difficulty.advanced,
        scheduleType: WorkoutPlanScheduleType.moving,
        version: 2,
        totalWeeks: 1,
        totalDays: 1,
        totalWorkouts: 1,
      ).toMap(),
    );

    // Version 1 (historical)
    final v1WeekId = await db.insert(
      WorkoutPlanWeek.table,
      WorkoutPlanWeek.create(
        workoutPlanId: sourcePlanId,
        planVersion: 1,
        startWeek: 1,
        endWeek: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
      ).toMap(),
    );
    final v1DayId = await db.insert(
      WorkoutPlanDay.table,
      WorkoutPlanDay.create(
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: v1WeekId,
        planVersion: 1,
        day: 1,
        totalWorkouts: 1,
      ).toMap(),
    );
    await db.insert(
      WorkoutPlanWorkout.table,
      WorkoutPlanWorkout.create(
        position: 1,
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: v1WeekId,
        workoutPlanDayId: v1DayId,
        planVersion: 1,
        workoutId: workoutV1,
      ).toMap(),
    );

    // Version 2 (current)
    final v2WeekId = await db.insert(
      WorkoutPlanWeek.table,
      WorkoutPlanWeek.create(
        workoutPlanId: sourcePlanId,
        planVersion: 2,
        startWeek: 1,
        endWeek: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
        totalDays: 1,
        totalWorkouts: 1,
      ).toMap(),
    );
    final v2DayId = await db.insert(
      WorkoutPlanDay.table,
      WorkoutPlanDay.create(
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: v2WeekId,
        planVersion: 2,
        day: 1,
        totalWorkouts: 1,
      ).toMap(),
    );
    await db.insert(
      WorkoutPlanWorkout.table,
      WorkoutPlanWorkout.create(
        position: 1,
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: v2WeekId,
        workoutPlanDayId: v2DayId,
        planVersion: 2,
        workoutId: workoutV2,
      ).toMap(),
    );

    await db.insert(
      WorkoutPlanRecord.table,
      WorkoutPlanRecord.create(
        sourcePlanId,
        workoutPlanVersion: 1,
        startedAt: DateUtilities.getNowUtcUnix(),
      ).toMap(),
    );

    final result = await planRepository.duplicateWorkoutPlan(
      sourcePlanId,
      name: '  My Moving Copy  ',
    );
    expect(result.isOk(), isTrue);

    final dup = result.value;
    expect(dup.name, 'My Moving Copy');
    expect(dup.currentVersion, 1);
    expect(dup.scheduleType, WorkoutPlanScheduleType.moving);
    expect(dup.weeks, hasLength(1));
    expect(dup.weeks!.first.days, hasLength(1));
    expect(
      dup.weeks!.first.days.first.planWorkouts!.first.workoutId,
      workoutV2,
    );

    final dupRecords = await db.query(
      WorkoutPlanRecord.table,
      where: '${WorkoutPlanRecordColumns.workoutPlanId.value} = ?',
      whereArgs: [dup.id],
    );
    expect(dupRecords, isEmpty);
  });

  test('duplicates empty plan, auto-numbers default collisions, rejects custom collisions, and handles notFound', () async {
    final db = await testDatabase.db;
    final sourcePlanId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'Empty Plan',
        difficulty: Difficulty.beginner,
      ).toMap(),
    );

    final first = await planRepository.duplicateWorkoutPlan(sourcePlanId);
    expect(first.isOk(), isTrue);
    expect(first.value.name, '(Duplicated) Empty Plan');
    expect(first.value.weeks, isNull);

    final second = await planRepository.duplicateWorkoutPlan(
      sourcePlanId,
      name: '  ',
    );
    expect(second.isOk(), isTrue);
    expect(second.value.name, '(Duplicated 2) Empty Plan');

    final collision = await planRepository.duplicateWorkoutPlan(
      sourcePlanId,
      name: '(Duplicated) Empty Plan',
    );
    expect(collision.isErr(), isTrue);
    expect(collision.error.type, SingleErrorTypes.invalidInput);

    final missing = await planRepository.duplicateWorkoutPlan(999999);
    expect(missing.isErr(), isTrue);
    expect(missing.error.type, SingleErrorTypes.notFound);
  });

  test('duplicates manual-mode plan, empty-days week branch, and preserves source plan after duplicate deletion', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, name: 'Manual Workout');

    final sourcePlanId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'Manual Plan',
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.fixed,
        totalWeeks: 1,
        totalDays: 1,
        totalWorkouts: 1,
      ).toMap(),
    );
    final manualWeekId = await db.insert(
      WorkoutPlanWeek.table,
      WorkoutPlanWeek.create(
        workoutPlanId: sourcePlanId,
        planVersion: 1,
        startWeek: 1,
        endWeek: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.manual,
        totalDays: 1,
        totalWorkouts: 1,
      ).toMap(),
    );
    final manualDayId = await db.insert(
      WorkoutPlanDay.table,
      WorkoutPlanDay.create(
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: manualWeekId,
        planVersion: 1,
        day: 1,
        totalWorkouts: 1,
      ).toMap(),
    );
    await db.insert(
      WorkoutPlanWorkout.table,
      WorkoutPlanWorkout.create(
        position: 1,
        workoutPlanId: sourcePlanId,
        workoutPlanWeekId: manualWeekId,
        workoutPlanDayId: manualDayId,
        planVersion: 1,
        workoutId: workoutId,
      ).toMap(),
    );
    await db.insert(
      WorkoutPlanRecord.table,
      WorkoutPlanRecord.create(
        sourcePlanId,
        workoutPlanVersion: 1,
        startedAt: DateUtilities.getNowUtcUnix(),
      ).toMap(),
    );

    final manualDup = await planRepository.duplicateWorkoutPlan(sourcePlanId);
    expect(manualDup.isOk(), isTrue);
    expect(manualDup.value.weeks, hasLength(1));
    expect(
      manualDup.value.weeks!.first.scheduleMode,
      WorkoutPlanWeekScheduleMode.manual,
    );
    expect(manualDup.value.weeks!.first.days, hasLength(1));

    expect(
      (await planRepository.deleteWorkoutPlan(manualDup.value.id)).isOk(),
      isTrue,
    );
    expect((await planRepository.getWorkoutPlan(sourcePlanId)).isOk(), isTrue);
    final sourceRecords = await db.query(
      WorkoutPlanRecord.table,
      where: '${WorkoutPlanRecordColumns.workoutPlanId.value} = ?',
      whereArgs: [sourcePlanId],
    );
    expect(sourceRecords, hasLength(1));

    // Plan with weeks that have 0 days (clonedDays.isEmpty branch)
    final emptyDaysPlanId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'Weeks Only Plan',
        difficulty: Difficulty.beginner,
        totalWeeks: 1,
      ).toMap(),
    );
    await db.insert(
      WorkoutPlanWeek.table,
      WorkoutPlanWeek.create(
        workoutPlanId: emptyDaysPlanId,
        planVersion: 1,
        startWeek: 1,
        endWeek: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.manual,
      ).toMap(),
    );

    final emptyDaysDup = await planRepository.duplicateWorkoutPlan(
      emptyDaysPlanId,
    );
    expect(emptyDaysDup.isOk(), isTrue);
    expect(emptyDaysDup.value.weeks, hasLength(1));
    expect(emptyDaysDup.value.weeks!.first.days, isEmpty);
  });

  test('fills lowest unused suffix gap in O(1) and batch-clones multi-week plans accurately', () async {
    final db = await testDatabase.db;
    final workoutId = await createWorkout(db, name: 'Plan Workout');

    final sourcePlanId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: '8-Week Split',
        difficulty: Difficulty.intermediate,
        scheduleType: WorkoutPlanScheduleType.fixed,
        totalWeeks: 8,
        totalDays: 40,
        totalWorkouts: 80,
      ).toMap(),
    );

    for (int w = 1; w <= 8; w++) {
      final weekId = await db.insert(
        WorkoutPlanWeek.table,
        WorkoutPlanWeek.create(
          workoutPlanId: sourcePlanId,
          planVersion: 1,
          startWeek: w,
          endWeek: w,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          totalDays: 5,
          totalWorkouts: 10,
        ).toMap(),
      );
      for (int d = 1; d <= 5; d++) {
        final dayId = await db.insert(
          WorkoutPlanDay.table,
          WorkoutPlanDay.create(
            workoutPlanId: sourcePlanId,
            workoutPlanWeekId: weekId,
            planVersion: 1,
            day: d,
            totalWorkouts: 2,
          ).toMap(),
        );
        for (int p = 1; p <= 2; p++) {
          await db.insert(
            WorkoutPlanWorkout.table,
            WorkoutPlanWorkout.create(
              position: p,
              workoutPlanId: sourcePlanId,
              workoutPlanWeekId: weekId,
              workoutPlanDayId: dayId,
              planVersion: 1,
              workoutId: workoutId,
            ).toMap(),
          );
        }
      }
    }

    final d1 = await planRepository.duplicateWorkoutPlan(sourcePlanId);
    final d2 = await planRepository.duplicateWorkoutPlan(sourcePlanId);
    final d4 = await planRepository.duplicateWorkoutPlan(
      sourcePlanId,
      name: '(Duplicated 4) 8-Week Split',
    );
    expect(d1.value.name, '(Duplicated) 8-Week Split');
    expect(d2.value.name, '(Duplicated 2) 8-Week Split');
    expect(d4.value.name, '(Duplicated 4) 8-Week Split');

    final d3 = await planRepository.duplicateWorkoutPlan(sourcePlanId);
    expect(d3.isOk(), isTrue);
    expect(d3.value.name, '(Duplicated 3) 8-Week Split');
    expect(d3.value.weeks, hasLength(8));
    for (int w = 0; w < 8; w++) {
      final week = d3.value.weeks![w];
      expect(week.startWeek, w + 1);
      expect(week.days, hasLength(5));
      for (final day in week.days) {
        expect(day.planWorkouts, hasLength(2));
        expect(day.planWorkouts![0].position, 1);
        expect(day.planWorkouts![1].position, 2);
      }
    }
  });

  test(
    'rolls back transaction cleanly when plan schedule insert fails',
    () async {
      final db = await testDatabase.db;
      final workoutId = await createWorkout(db, name: 'Rollback Plan Workout');
      final sourcePlanId = await db.insert(
        WorkoutPlan.table,
        WorkoutPlan.create(
          name: 'Rollback Plan',
          difficulty: Difficulty.beginner,
          scheduleType: WorkoutPlanScheduleType.fixed,
          totalWeeks: 1,
          totalDays: 1,
          totalWorkouts: 1,
        ).toMap(),
      );
      final weekId = await db.insert(
        WorkoutPlanWeek.table,
        WorkoutPlanWeek.create(
          workoutPlanId: sourcePlanId,
          planVersion: 1,
          startWeek: 1,
          endWeek: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          totalDays: 1,
          totalWorkouts: 1,
        ).toMap(),
      );
      final dayId = await db.insert(
        WorkoutPlanDay.table,
        WorkoutPlanDay.create(
          workoutPlanId: sourcePlanId,
          workoutPlanWeekId: weekId,
          planVersion: 1,
          day: 1,
          totalWorkouts: 1,
        ).toMap(),
      );
      await db.insert(
        WorkoutPlanWorkout.table,
        WorkoutPlanWorkout.create(
          position: 1,
          workoutPlanId: sourcePlanId,
          workoutPlanWeekId: weekId,
          workoutPlanDayId: dayId,
          planVersion: 1,
          workoutId: workoutId,
        ).toMap(),
      );

      await db.execute('''
      CREATE TRIGGER fail_plan_workout_insert
      BEFORE INSERT ON ${WorkoutPlanWorkout.table}
      WHEN NEW.workout_plan_id != $sourcePlanId
      BEGIN
        SELECT RAISE(ABORT, 'simulated plan workout failure');
      END;
    ''');
      addTearDown(
        () => db.execute('DROP TRIGGER IF EXISTS fail_plan_workout_insert'),
      );

      final result = await planRepository.duplicateWorkoutPlan(sourcePlanId);
      expect(result.isErr(), isTrue);
      expect(result.error.type, SingleErrorTypes.operationFailure);

      expect(await db.query(WorkoutPlan.table), hasLength(1));
      expect(await db.query(WorkoutPlanWeek.table), hasLength(1));
      expect(await db.query(WorkoutPlanDay.table), hasLength(1));
      expect(await db.query(WorkoutPlanWorkout.table), hasLength(1));
    },
  );

  test(
    'duplicates plan with empty-workout days and preserves picture and video',
    () async {
      final db = await testDatabase.db;
      const picture = PictureData(
        storage: PictureStorage.files,
        uri: 'plans/plan.jpg',
      );
      const video = VideoData(
        platform: VideoPlatform.youtube,
        uri: 'https://youtube.com/watch?v=plan123',
      );
      final sourcePlanId = await db.insert(
        WorkoutPlan.table,
        WorkoutPlan.create(
          name: 'Media & Rest Plan',
          difficulty: Difficulty.beginner,
          scheduleType: WorkoutPlanScheduleType.fixed,
          picture: picture,
          video: video,
          totalWeeks: 1,
          totalDays: 1,
          totalWorkouts: 0,
        ).toMap(),
      );
      final weekId = await db.insert(
        WorkoutPlanWeek.table,
        WorkoutPlanWeek.create(
          workoutPlanId: sourcePlanId,
          planVersion: 1,
          startWeek: 1,
          endWeek: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          totalDays: 1,
          totalWorkouts: 0,
        ).toMap(),
      );
      await db.insert(
        WorkoutPlanDay.table,
        WorkoutPlanDay.create(
          workoutPlanId: sourcePlanId,
          workoutPlanWeekId: weekId,
          planVersion: 1,
          day: 1,
          isRestDay: true,
          totalWorkouts: 0,
        ).toMap(),
      );

      final dup = await planRepository.duplicateWorkoutPlan(sourcePlanId);
      expect(dup.isOk(), isTrue);
      expect(dup.value.picture, PictureDto.fromModel(picture));
      expect(dup.value.video, VideoDto.fromModel(video));
      expect(dup.value.weeks, hasLength(1));
      expect(dup.value.weeks!.first.days, hasLength(1));
      expect(dup.value.weeks!.first.days.first.isRestDay, isTrue);
      expect(dup.value.weeks!.first.days.first.planWorkouts, isNull);
    },
  );
}
