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
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_day_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_week_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_workout_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_workout_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/workout_plans/view_models/workout_plan_record_cubit.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final planRepo = WorkoutPlanRepository.create();
  final recordRepo = WorkoutPlanRecordRepository.create();
  int seedCounter = 0;

  String uniqueName(String prefix) => '$prefix-${seedCounter++}';

  Future<int> insertWorkout(Database db, String label) async {
    final workout = Workout.create(
      name: uniqueName(label),
      difficulty: Difficulty.beginner,
    );
    return db.insert(Workout.table, workout.toMap());
  }

  Future<int> insertWorkoutRecord(Database db, int workoutId) async {
    final record = WorkoutRecord.create(
      version: 1,
      workoutId: workoutId,
      startedAt: 1700000000,
      status: ProgressStatus.completed,
    );
    return db.insert(WorkoutRecord.table, record.toMap());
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

  test('moving-days execution resolves rotated template days across weeks and tracks completion', () async {
    final db = await testDatabase.db;
    final wS1 = await insertWorkout(db, 'strength-1');
    final wC1 = await insertWorkout(db, 'cardio-1');
    final wS2 = await insertWorkout(db, 'strength-2');
    final wC2 = await insertWorkout(db, 'cardio-2');

    final planResult = await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('moving-exec'),
        difficulty: Difficulty.intermediate,
        scheduleType: WorkoutPlanScheduleType.moving,
      ),
    );
    final planId = planResult.value.id;

    // 6-day cycle [S1, C1, R, S2, C2, R] over 2 weeks (14 days):
    // W1: D1=S1, D2=C1, D3=R, D4=S2, D5=C2, D6=R, D7=S1 (5 workouts)
    // W2: D1=C1, D2=R, D3=S2, D4=C2, D5=R, D6=S1, D7=C1 (5 workouts) -> total 10.
    final versionResult = await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 2,
          scheduleMode: WorkoutPlanWeekScheduleMode.moving,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wS1)],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wC1)],
            ),
            const WorkoutPlanDayBatchCreateInput(
              day: 3,
              isRestDay: true,
              workouts: [],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 4,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wS2)],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 5,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wC2)],
            ),
            const WorkoutPlanDayBatchCreateInput(
              day: 6,
              isRestDay: true,
              workouts: [],
            ),
          ],
        ),
      ],
    );
    expect(versionResult.isOk(), isTrue);
    final templateDays = versionResult.value.weeks!.single.days;

    final planRecord = (await recordRepo.createWorkoutPlanRecord(
      WorkoutPlanRecordInput(workoutPlanId: planId),
    )).value;

    final totalCount = await recordRepo.getTotalWorkoutsCount(
      planId,
      workoutPlanVersion: 1,
    );
    expect(totalCount.value, 10);

    // Log Week 2 Day 6 -> offset = 7 + 5 = 12 -> 12 % 6 = 0 -> template Day 1 (S1)!
    final wRec = await insertWorkoutRecord(db, wS1);
    final logResult = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: wRec,
        week: 2,
        weekDay: 6,
        workoutPosition: 1,
        status: ProgressStatus.completed,
      ),
    );
    expect(logResult.isOk(), isTrue);

    final w2Day6 = logResult.value.weeks
        .singleWhere((w) => w.week == 2)
        .days
        .singleWhere((d) => d.day == 6);
    expect(w2Day6.workoutPlanDayId, templateDays[0].id);
    expect(w2Day6.status, ProgressStatus.completed);

    final completedCount = await recordRepo.getCompletedWorkoutsCount(
      planRecord.id,
    );
    expect(completedCount.value, 1);

    // Complete all remaining 9 projected occurrences across Weeks 1..2 -> plan finishes at 100%
    final remainingSlots = <(int, int, int)>[
      (1, 1, wS1),
      (1, 2, wC1),
      (1, 4, wS2),
      (1, 5, wC2),
      (1, 7, wS1),
      (2, 1, wC1),
      (2, 3, wS2),
      (2, 4, wC2),
      (2, 7, wC1),
    ];
    late var finalRecord = logResult.value;
    for (final (weekNum, dayNum, wId) in remainingSlots) {
      final recId = await insertWorkoutRecord(db, wId);
      final res = await recordRepo.upsertWorkoutPlanWorkoutRecord(
        WorkoutPlanWorkoutRecordInput(
          workoutPlanRecordId: planRecord.id,
          workoutRecordId: recId,
          week: weekNum,
          weekDay: dayNum,
          workoutPosition: 1,
          status: ProgressStatus.completed,
        ),
      );
      expect(res.isOk(), isTrue);
      finalRecord = res.value;
    }

    expect(finalRecord.status, ProgressStatus.completed);
    expect(
      finalRecord.weeks.every((w) => w.status == ProgressStatus.completed),
      isTrue,
    );
    expect(
      (await recordRepo.getCompletedWorkoutsCount(planRecord.id)).value,
      10,
    );
    expect(
      (await recordRepo.getPlanProgressPercentage(
        planRecord.id,
        planId,
        1,
      )).value,
      100.0,
    );
  });

  test('optional days and optional workouts do not block completion or inflate progress', () async {
    final db = await testDatabase.db;
    final wReq = await insertWorkout(db, 'required-workout');
    final wOpt = await insertWorkout(db, 'optional-workout');

    final planResult = await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('optional-exec'),
        difficulty: Difficulty.beginner,
      ),
    );
    final planId = planResult.value.id;

    // 1-week plan:
    // Day 1: 1 required workout (pos 1) + 1 optional workout (pos 2)
    // Day 2: optional day with 1 workout (pos 1)
    final versionResult = await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: wReq),
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wOpt,
                  isOptional: true,
                ),
              ],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              isOptional: true,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wOpt,
                  isOptional: true,
                ),
              ],
            ),
          ],
        ),
      ],
    );
    expect(versionResult.isOk(), isTrue);
    expect(versionResult.value.totalDays, 1);
    expect(versionResult.value.totalWorkouts, 1);

    final planRecord = (await recordRepo.createWorkoutPlanRecord(
      WorkoutPlanRecordInput(workoutPlanId: planId),
    )).value;

    // 1. Completing optional workout on Day 1 pos 2 does NOT complete Day 1, Week 1, or Plan,
    //    and does NOT increment required completed count.
    final optRec1 = await insertWorkoutRecord(db, wOpt);
    final afterOpt1 = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: optRec1,
        week: 1,
        weekDay: 1,
        workoutPosition: 2,
        status: ProgressStatus.completed,
      ),
    );
    expect(afterOpt1.isOk(), isTrue);
    expect(afterOpt1.value.status, ProgressStatus.inProgress);
    expect(afterOpt1.value.weeks.single.status, ProgressStatus.inProgress);
    expect(
      afterOpt1.value.weeks.single.days.single.status,
      ProgressStatus.inProgress,
    );
    expect(
      (await recordRepo.getCompletedWorkoutsCount(planRecord.id)).value,
      0,
    );

    // 2. Completing optional Day 2 workout does NOT complete Week 1 or Plan,
    //    and does NOT increment required completed count.
    final optRec2 = await insertWorkoutRecord(db, wOpt);
    final afterOpt2 = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: optRec2,
        week: 1,
        weekDay: 2,
        workoutPosition: 1,
        status: ProgressStatus.completed,
      ),
    );
    expect(afterOpt2.isOk(), isTrue);
    expect(afterOpt2.value.status, ProgressStatus.inProgress);
    expect(
      afterOpt2.value.weeks.single.days.singleWhere((d) => d.day == 2).status,
      ProgressStatus.completed,
    );
    expect(
      (await recordRepo.getCompletedWorkoutsCount(planRecord.id)).value,
      0,
    );

    // 3. Completing the 1 required workout on Day 1 pos 1 completes Day 1, Week 1, and Plan,
    //    and yields exactly 100.0% progress (1 / 1).
    final reqRec = await insertWorkoutRecord(db, wReq);
    final afterReq = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: reqRec,
        week: 1,
        weekDay: 1,
        workoutPosition: 1,
        status: ProgressStatus.completed,
      ),
    );
    expect(afterReq.isOk(), isTrue);
    expect(afterReq.value.status, ProgressStatus.completed);
    expect(afterReq.value.weeks.single.status, ProgressStatus.completed);
    expect(
      afterReq.value.weeks.single.days.singleWhere((d) => d.day == 1).status,
      ProgressStatus.completed,
    );
    expect(
      (await recordRepo.getCompletedWorkoutsCount(planRecord.id)).value,
      1,
    );
    expect(
      (await recordRepo.getPlanProgressPercentage(
        planRecord.id,
        planId,
        1,
      )).value,
      100.0,
    );

    // 4. Logging a bonus optional workout AFTER required completion preserves
    //    existing completedAt on the plan record and stays at 100%.
    final originalCompletedAt = afterReq.value.completedAt;
    expect(originalCompletedAt, isNotNull);
    final bonusRec = await insertWorkoutRecord(db, wOpt);
    final afterBonus = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: bonusRec,
        week: 1,
        weekDay: 1,
        workoutPosition: 2,
        status: ProgressStatus.completed,
      ),
    );
    expect(afterBonus.isOk(), isTrue);
    expect(afterBonus.value.status, ProgressStatus.completed);
    expect(afterBonus.value.completedAt, originalCompletedAt);
    expect(
      (await recordRepo.getPlanProgressPercentage(
        planRecord.id,
        planId,
        1,
      )).value,
      100.0,
    );
  });

  test('skip endpoints reject optional workouts and ignore optional items in day/week skips', () async {
    final db = await testDatabase.db;
    final wReq = await insertWorkout(db, 'skip-req');
    final wOpt = await insertWorkout(db, 'skip-opt');

    final planId = (await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('skip-opt-plan'),
        difficulty: Difficulty.beginner,
      ),
    )).value.id;

    final version = (await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: wReq),
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wOpt,
                  isOptional: true,
                ),
              ],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              isOptional: true,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wOpt,
                  isOptional: true,
                ),
              ],
            ),
            const WorkoutPlanDayBatchCreateInput(
              day: 3,
              isRestDay: true,
              workouts: [],
            ),
          ],
        ),
      ],
    )).value;

    final planRecord = (await recordRepo.createWorkoutPlanRecord(
      WorkoutPlanRecordInput(workoutPlanId: planId),
    )).value;

    // Direct skipPlanWorkout on optional workout is rejected
    final skipOptWorkout = await recordRepo.skipPlanWorkout(
      workoutPlanRecordId: planRecord.id,
      week: 1,
      day: 1,
      workoutPosition: 2,
      workoutId: wOpt,
    );
    expect(skipOptWorkout.isErr(), isTrue);
    expect(skipOptWorkout.error.type, SingleErrorTypes.invalidInput);

    // Direct skipPlanWorkout on optional day is rejected
    final skipOptDay = await recordRepo.skipPlanWorkout(
      workoutPlanRecordId: planRecord.id,
      week: 1,
      day: 2,
      workoutPosition: 1,
      workoutId: wOpt,
    );
    expect(skipOptDay.isErr(), isTrue);
    expect(skipOptDay.error.type, SingleErrorTypes.invalidInput);

    // Direct skipPlanWorkout on rest day is rejected with a rest-day message
    final skipRestDay = await recordRepo.skipPlanWorkout(
      workoutPlanRecordId: planRecord.id,
      week: 1,
      day: 3,
      workoutPosition: 1,
      workoutId: wReq,
    );
    expect(skipRestDay.isErr(), isTrue);
    expect(skipRestDay.error.type, SingleErrorTypes.invalidInput);
    expect(skipRestDay.error.description, 'Rest days cannot be skipped');

    // skipPlanDay skips only required workout (pos 1) even if optional workout is passed
    final day1Workouts = version.weeks!.single.days[0].planWorkouts!;
    final skipDayResult = await recordRepo.skipPlanDay(
      workoutPlanRecordId: planRecord.id,
      week: 1,
      day: 1,
      planWorkouts: day1Workouts,
    );
    expect(skipDayResult.isOk(), isTrue);
    final skippedPositions = skipDayResult
        .value!
        .weeks
        .single
        .days
        .single
        .workouts
        .map((w) => w.position)
        .toList();
    expect(skippedPositions, [1]);
  });

  test('WorkoutPlanRecordCubit resolves today workouts with moving projection and optional prioritization', () async {
    final db = await testDatabase.db;
    final wOpt = await insertWorkout(db, 'cubit-opt');
    final wReq = await insertWorkout(db, 'cubit-req');

    final planId = (await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('cubit-moving'),
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.moving,
      ),
    )).value.id;

    // 2-day moving cycle: Day 1 has 1 required + 1 optional; Day 2 is optional-only
    await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 2,
          scheduleMode: WorkoutPlanWeekScheduleMode.moving,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wOpt,
                  isOptional: true,
                ),
                WorkoutPlanWorkoutBatchCreateInput(workoutId: wReq),
              ],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              isOptional: true,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wOpt,
                  isOptional: true,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final cubit = WorkoutPlanRecordCubit(
      workoutPlanRecordRepository: recordRepo,
      workoutPlanRepository: planRepo,
    );
    await cubit.getOrCreateActivePlanRecord(planId);

    // Day 1 should surface only the required workout (not the optional one)
    final todaysWorkouts = cubit.state.currentPlanRecord.todaysWorkouts;
    expect(todaysWorkouts.map((w) => w.id).toList(), [wReq]);

    await cubit.close();
  });

  test('getTotalWorkoutsCount returns operationFailure when template-tree read fails', () async {
    final db = await testDatabase.db;
    final wId = await insertWorkout(db, 'tree-fail-count');

    final planId = (await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('tree-fail-count-plan'),
        difficulty: Difficulty.beginner,
      ),
    )).value.id;

    await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wId)],
            ),
          ],
        ),
      ],
    );

    final helper = DatabaseHelper();
    final failingRepo = WorkoutPlanRecordRepository(
      workoutPlanRecordDao: Dao<WorkoutPlanRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanRecord.table,
        fromMap: WorkoutPlanRecord.fromMap,
      ),
      workoutPlanWeekRecordDao: Dao<WorkoutPlanWeekRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeekRecord.table,
        fromMap: WorkoutPlanWeekRecord.fromMap,
      ),
      workoutPlanDayRecordDao: Dao<WorkoutPlanDayRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanDayRecord.table,
        fromMap: WorkoutPlanDayRecord.fromMap,
      ),
      workoutPlanWorkoutRecordDao: Dao<WorkoutPlanWorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkoutRecord.table,
        fromMap: WorkoutPlanWorkoutRecord.fromMap,
      ),
      workoutPlanDao: Dao<WorkoutPlan>(
        databaseHelper: helper,
        tableName: WorkoutPlan.table,
        fromMap: WorkoutPlan.fromMap,
      ),
      workoutPlanWeekDao: Dao<WorkoutPlanWeek>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeek.table,
        fromMap: (_) => throw StateError('simulated template read failure'),
      ),
      workoutPlanDayDao: Dao<WorkoutPlanDay>(
        databaseHelper: helper,
        tableName: WorkoutPlanDay.table,
        fromMap: WorkoutPlanDay.fromMap,
      ),
      workoutPlanWorkoutDao: Dao<WorkoutPlanWorkout>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkout.table,
        fromMap: WorkoutPlanWorkout.fromMap,
      ),
      workoutDao: Dao<Workout>(
        databaseHelper: helper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      ),
      workoutRecordDao: Dao<WorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutRecord.table,
        fromMap: WorkoutRecord.fromMap,
      ),
    );

    final result = await failingRepo.getTotalWorkoutsCount(planId);
    expect(result.isErr(), isTrue);
    expect(result.error.type, OperationErrorTypes.operationFailure);
  });

  test('upsertWorkoutPlanWorkoutRecord rolls back transaction when template-tree read fails', () async {
    final db = await testDatabase.db;
    final wId = await insertWorkout(db, 'tree-fail-rollback');

    final planId = (await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('tree-fail-rollback-plan'),
        difficulty: Difficulty.beginner,
      ),
    )).value.id;

    await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wId)],
            ),
          ],
        ),
      ],
    );

    final planRecord = (await recordRepo.createWorkoutPlanRecord(
      WorkoutPlanRecordInput(workoutPlanId: planId),
    )).value;
    final workoutRecordId = await insertWorkoutRecord(db, wId);

    int weekReads = 0;
    final helper = DatabaseHelper();
    final failingRepo = WorkoutPlanRecordRepository(
      workoutPlanRecordDao: Dao<WorkoutPlanRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanRecord.table,
        fromMap: WorkoutPlanRecord.fromMap,
      ),
      workoutPlanWeekRecordDao: Dao<WorkoutPlanWeekRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeekRecord.table,
        fromMap: WorkoutPlanWeekRecord.fromMap,
      ),
      workoutPlanDayRecordDao: Dao<WorkoutPlanDayRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanDayRecord.table,
        fromMap: WorkoutPlanDayRecord.fromMap,
      ),
      workoutPlanWorkoutRecordDao: Dao<WorkoutPlanWorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkoutRecord.table,
        fromMap: WorkoutPlanWorkoutRecord.fromMap,
      ),
      workoutPlanDao: Dao<WorkoutPlan>(
        databaseHelper: helper,
        tableName: WorkoutPlan.table,
        fromMap: WorkoutPlan.fromMap,
      ),
      workoutPlanWeekDao: Dao<WorkoutPlanWeek>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeek.table,
        fromMap: (map) {
          weekReads++;
          if (weekReads > 1) {
            throw StateError('simulated template read failure');
          }
          return WorkoutPlanWeek.fromMap(map);
        },
      ),
      workoutPlanDayDao: Dao<WorkoutPlanDay>(
        databaseHelper: helper,
        tableName: WorkoutPlanDay.table,
        fromMap: WorkoutPlanDay.fromMap,
      ),
      workoutPlanWorkoutDao: Dao<WorkoutPlanWorkout>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkout.table,
        fromMap: WorkoutPlanWorkout.fromMap,
      ),
      workoutDao: Dao<Workout>(
        databaseHelper: helper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      ),
      workoutRecordDao: Dao<WorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutRecord.table,
        fromMap: WorkoutRecord.fromMap,
      ),
    );

    final result = await failingRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: workoutRecordId,
        week: 1,
        weekDay: 1,
        workoutPosition: 1,
        status: ProgressStatus.completed,
      ),
    );

    expect(result.isErr(), isTrue);
    expect(result.error.type, SingleErrorTypes.operationFailure);

    final weekRecordRows = await db.query(
      WorkoutPlanWeekRecord.table,
      where: 'workout_plan_record_id = ?',
      whereArgs: [planRecord.id],
    );
    final dayRecordRows = await db.query(
      WorkoutPlanDayRecord.table,
      where: 'workout_plan_record_id = ?',
      whereArgs: [planRecord.id],
    );
    final workoutRecordRows = await db.query(
      WorkoutPlanWorkoutRecord.table,
      where: 'workout_plan_record_id = ?',
      whereArgs: [planRecord.id],
    );
    expect(weekRecordRows, isEmpty);
    expect(dayRecordRows, isEmpty);
    expect(workoutRecordRows, isEmpty);
  });

  test('completed plan with remaining optional workouts stays active in getLatestActivePlanRecord until bonus workouts finish', () async {
    final db = await testDatabase.db;
    final wReq = await insertWorkout(db, 'bonus-stay-req');
    final wOpt = await insertWorkout(db, 'bonus-stay-opt');

    final planId = (await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('bonus-stay-plan'),
        difficulty: Difficulty.beginner,
      ),
    )).value.id;

    await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wReq)],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              isOptional: true,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wOpt,
                  isOptional: true,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final planRecord = (await recordRepo.createWorkoutPlanRecord(
      WorkoutPlanRecordInput(workoutPlanId: planId),
    )).value;

    final reqRec = await insertWorkoutRecord(db, wReq);
    final afterReq = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: reqRec,
        week: 1,
        weekDay: 1,
        workoutPosition: 1,
        status: ProgressStatus.completed,
      ),
    );
    expect(afterReq.isOk(), isTrue);
    expect(afterReq.value.status, ProgressStatus.completed);

    // Bonus workout on Day 2 is still unfinished -> getLatestActivePlanRecord returns it
    final activeWithBonus = await recordRepo.getLatestActivePlanRecord();
    expect(activeWithBonus.isOk(), isTrue);
    expect(activeWithBonus.value.id, planRecord.id);
    expect(activeWithBonus.value.status, ProgressStatus.completed);

    // Complete the bonus workout -> getLatestActivePlanRecord now returns notFound
    final bonusRec = await insertWorkoutRecord(db, wOpt);
    final afterBonus = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: bonusRec,
        week: 1,
        weekDay: 2,
        workoutPosition: 1,
        status: ProgressStatus.completed,
      ),
    );
    expect(afterBonus.isOk(), isTrue);

    final activeAfterBonus = await recordRepo.getLatestActivePlanRecord();
    expect(activeAfterBonus.isErr(), isTrue);
    expect(activeAfterBonus.error.type, SingleErrorTypes.notFound);
  });

  test(
    'all-optional plan completes once all optional workouts are finished',
    () async {
      final db = await testDatabase.db;
      final wOpt1 = await insertWorkout(db, 'all-opt-1');
      final wOpt2 = await insertWorkout(db, 'all-opt-2');

      final planId = (await planRepo.createWorkoutPlan(
        WorkoutPlanInput(
          name: uniqueName('all-opt-plan'),
          difficulty: Difficulty.beginner,
        ),
      )).value.id;

      await planRepo.createWorkoutPlanVersionWithWeeks(
        workoutPlanId: planId,
        weeks: [
          WorkoutPlanWeekBatchCreateInput(
            startWeek: 1,
            endWeek: 1,
            scheduleMode: WorkoutPlanWeekScheduleMode.manual,
            days: [
              WorkoutPlanDayBatchCreateInput(
                day: 1,
                isOptional: true,
                workouts: [
                  WorkoutPlanWorkoutBatchCreateInput(
                    workoutId: wOpt1,
                    isOptional: true,
                  ),
                ],
              ),
              WorkoutPlanDayBatchCreateInput(
                day: 2,
                workouts: [
                  WorkoutPlanWorkoutBatchCreateInput(
                    workoutId: wOpt2,
                    isOptional: true,
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      final planRecord = (await recordRepo.createWorkoutPlanRecord(
        WorkoutPlanRecordInput(workoutPlanId: planId),
      )).value;

      final rec1 = await insertWorkoutRecord(db, wOpt1);
      final afterFirst = await recordRepo.upsertWorkoutPlanWorkoutRecord(
        WorkoutPlanWorkoutRecordInput(
          workoutPlanRecordId: planRecord.id,
          workoutRecordId: rec1,
          week: 1,
          weekDay: 1,
          workoutPosition: 1,
          status: ProgressStatus.completed,
        ),
      );
      expect(afterFirst.isOk(), isTrue);
      expect(afterFirst.value.status, ProgressStatus.inProgress);

      final rec2 = await insertWorkoutRecord(db, wOpt2);
      final afterSecond = await recordRepo.upsertWorkoutPlanWorkoutRecord(
        WorkoutPlanWorkoutRecordInput(
          workoutPlanRecordId: planRecord.id,
          workoutRecordId: rec2,
          week: 1,
          weekDay: 2,
          workoutPosition: 1,
          status: ProgressStatus.completed,
        ),
      );
      expect(afterSecond.isOk(), isTrue);
      expect(afterSecond.value.status, ProgressStatus.completed);
      expect(afterSecond.value.completedAt, isNotNull);
      expect(afterSecond.value.weeks.single.status, ProgressStatus.completed);
    },
  );

  test('skipped plan with remaining optional workouts stays active in getLatestActivePlanRecord until bonus workouts finish', () async {
    final db = await testDatabase.db;
    final wReq = await insertWorkout(db, 'skip-bonus-req');
    final wOpt = await insertWorkout(db, 'skip-bonus-opt');

    final planId = (await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('skip-bonus-plan'),
        difficulty: Difficulty.beginner,
      ),
    )).value.id;

    await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wReq)],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              isOptional: true,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wOpt,
                  isOptional: true,
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final planRecord = (await recordRepo.createWorkoutPlanRecord(
      WorkoutPlanRecordInput(workoutPlanId: planId),
    )).value;

    final afterSkip = await recordRepo.skipPlanWorkout(
      workoutPlanRecordId: planRecord.id,
      week: 1,
      day: 1,
      workoutPosition: 1,
      workoutId: wReq,
    );
    expect(afterSkip.isOk(), isTrue);
    expect(afterSkip.value.status, ProgressStatus.skipped);

    final activeWithBonus = await recordRepo.getLatestActivePlanRecord();
    expect(activeWithBonus.isOk(), isTrue);
    expect(activeWithBonus.value.id, planRecord.id);
    expect(activeWithBonus.value.status, ProgressStatus.skipped);

    final bonusRec = await insertWorkoutRecord(db, wOpt);
    final afterBonus = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: bonusRec,
        week: 1,
        weekDay: 2,
        workoutPosition: 1,
        status: ProgressStatus.completed,
      ),
    );
    expect(afterBonus.isOk(), isTrue);

    final activeAfterBonus = await recordRepo.getLatestActivePlanRecord();
    expect(activeAfterBonus.isErr(), isTrue);
    expect(activeAfterBonus.error.type, SingleErrorTypes.notFound);
  });

  test(
    'getLatestActivePlanRecord treats abandoned optional workout as finished',
    () async {
      final db = await testDatabase.db;
      final wReq = await insertWorkout(db, 'abandoned-opt-req');
      final wOpt = await insertWorkout(db, 'abandoned-opt-bonus');

      final planId = (await planRepo.createWorkoutPlan(
        WorkoutPlanInput(
          name: uniqueName('abandoned-opt-plan'),
          difficulty: Difficulty.beginner,
        ),
      )).value.id;

      await planRepo.createWorkoutPlanVersionWithWeeks(
        workoutPlanId: planId,
        weeks: [
          WorkoutPlanWeekBatchCreateInput(
            startWeek: 1,
            endWeek: 1,
            scheduleMode: WorkoutPlanWeekScheduleMode.manual,
            days: [
              WorkoutPlanDayBatchCreateInput(
                day: 1,
                workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wReq)],
              ),
              WorkoutPlanDayBatchCreateInput(
                day: 2,
                isOptional: true,
                workouts: [
                  WorkoutPlanWorkoutBatchCreateInput(
                    workoutId: wOpt,
                    isOptional: true,
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      final planRecord = (await recordRepo.createWorkoutPlanRecord(
        WorkoutPlanRecordInput(workoutPlanId: planId),
      )).value;

      final reqRec = await insertWorkoutRecord(db, wReq);
      final afterReq = await recordRepo.upsertWorkoutPlanWorkoutRecord(
        WorkoutPlanWorkoutRecordInput(
          workoutPlanRecordId: planRecord.id,
          workoutRecordId: reqRec,
          week: 1,
          weekDay: 1,
          workoutPosition: 1,
          status: ProgressStatus.completed,
        ),
      );
      expect(afterReq.isOk(), isTrue);
      expect(afterReq.value.status, ProgressStatus.completed);

      final optRec = await insertWorkoutRecord(db, wOpt);
      final afterAbandonedOpt = await recordRepo.upsertWorkoutPlanWorkoutRecord(
        WorkoutPlanWorkoutRecordInput(
          workoutPlanRecordId: planRecord.id,
          workoutRecordId: optRec,
          week: 1,
          weekDay: 2,
          workoutPosition: 1,
          status: ProgressStatus.abandoned,
        ),
      );
      expect(afterAbandonedOpt.isOk(), isTrue);

      final active = await recordRepo.getLatestActivePlanRecord();
      expect(active.isErr(), isTrue);
      expect(active.error.type, SingleErrorTypes.notFound);
    },
  );

  test('todaysWorkouts advances to next required day when D1 required is done and D1 bonus remains', () async {
    final db = await testDatabase.db;
    final wReqD1 = await insertWorkout(db, 'cursor-req-d1');
    final wBonusD1 = await insertWorkout(db, 'cursor-bonus-d1');
    final wReqD3 = await insertWorkout(db, 'cursor-req-d3');

    final planId = (await planRepo.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('cursor-alignment-plan'),
        difficulty: Difficulty.beginner,
      ),
    )).value.id;

    await planRepo.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: planId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: wReqD1),
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wBonusD1,
                  isOptional: true,
                ),
              ],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              isRestDay: true,
              workouts: const [],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 3,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: wReqD3)],
            ),
          ],
        ),
      ],
    );

    final planRecord = (await recordRepo.createWorkoutPlanRecord(
      WorkoutPlanRecordInput(workoutPlanId: planId),
    )).value;

    final reqRec = await insertWorkoutRecord(db, wReqD1);
    final afterD1Req = await recordRepo.upsertWorkoutPlanWorkoutRecord(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id,
        workoutRecordId: reqRec,
        week: 1,
        weekDay: 1,
        workoutPosition: 1,
        status: ProgressStatus.completed,
      ),
    );
    expect(afterD1Req.isOk(), isTrue);
    expect(afterD1Req.value.status, ProgressStatus.inProgress);

    final cubit = WorkoutPlanRecordCubit(
      workoutPlanRecordRepository: recordRepo,
      workoutPlanRepository: planRepo,
    );
    await cubit.getLatestActivePlanRecord();

    expect(
      cubit.state.currentPlanRecord.todaysWorkouts.map((w) => w.id).toList(),
      [wReqD3],
    );

    await cubit.close();
  });
}
