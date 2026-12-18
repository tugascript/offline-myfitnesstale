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

import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/week_workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_day_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_week_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_week_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_workout_batch_create_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final workoutPlanService = WorkoutPlanRepository.create();
  final workoutPlanRecordService = WorkoutPlanRecordRepository.create();
  int seedCounter = 0;

  String uniqueName(String prefix) => '$prefix-${seedCounter++}';

  Future<int> createWorkout(Database db) async {
    final workout = Workout.create(
      name: uniqueName('workout'),
      difficulty: Difficulty.beginner,
    );
    return db.insert(Workout.table, workout.toMap());
  }

  Future<int> createWorkoutPlan(
    Database db, {
    int version = 1,
    CreatedBy createdBy = CreatedBy.user,
  }) async {
    final plan = WorkoutPlan.create(
      name: uniqueName('workout-plan'),
      difficulty: Difficulty.beginner,
      version: version,
      createdBy: createdBy,
    );
    return db.insert(WorkoutPlan.table, plan.toMap());
  }

  Future<WorkoutPlan> getPlan(Database db, int workoutPlanId) async {
    final map = (await db.query(
      WorkoutPlan.table,
      where: '${WorkoutPlanColumns.id.value} = ?',
      whereArgs: [workoutPlanId],
      limit: 1,
    )).single;
    return WorkoutPlan.fromMap(map);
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

  test(
    'invalid blocks roll back a new plan without leaving an empty entry',
    () async {
      final db = await testDatabase.db;
      final name = uniqueName('unpublished');
      final result = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
        workoutPlanId: 0,
        creation: WorkoutPlanInput(name: name, difficulty: Difficulty.beginner),
        weeks: const [
          WorkoutPlanWeekBatchCreateInput(startWeek: 3, endWeek: 2, days: []),
        ],
      );
      expect(result.isErr(), isTrue);
      expect(result.error.type, SingleErrorTypes.invalidInput);
      expect(
        await db.query(WorkoutPlan.table, where: 'name = ?', whereArgs: [name]),
        isEmpty,
      );
    },
  );
  test('creates initial plan structure and updates plan aggregates', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);
    final workoutA = await createWorkout(db);
    final workoutB = await createWorkout(db);
    final workoutC = await createWorkout(db);

    final result = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 4,
          phase: WorkoutPhase.endurance,
          scheduleMode: WorkoutPlanWeekScheduleMode.manual,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
            const WorkoutPlanDayBatchCreateInput(
              day: 2,
              isRestDay: true,
              workouts: [],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 3,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutB),
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutC),
              ],
            ),
          ],
        ),
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 5,
          endWeek: 6,
          phase: WorkoutPhase.hypertrophy,
          scheduleMode: WorkoutPlanWeekScheduleMode.hybrid,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
          ],
        ),
      ],
    );

    expect(result.isOk(), isTrue);
    final dto = result.value;
    expect(dto.currentVersion, 1);
    expect(dto.totalWeeks, 6);
    expect(dto.totalDays, 10);
    expect(dto.totalWorkouts, 14);
    expect(dto.weeks, hasLength(2));
    expect(dto.weeks![0].totalDays, 2);
    expect(dto.weeks![0].totalWorkouts, 3);
    expect(dto.weeks![1].totalDays, 1);
    expect(dto.weeks![1].totalWorkouts, 1);

    final plan = await getPlan(db, workoutPlanId);
    expect(plan.version, 1);
    expect(plan.totalWeeks, 6);
    expect(plan.totalDays, 10);
    expect(plan.totalWorkouts, 14);

    final weekCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanWeek.table} WHERE ${WorkoutPlanWeekColumns.workoutPlanId.value} = ?',
            [workoutPlanId],
          ),
        ) ??
        0;
    final dayCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanDay.table} WHERE ${WorkoutPlanDayColumns.workoutPlanId.value} = ?',
            [workoutPlanId],
          ),
        ) ??
        0;
    final workoutCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanWorkout.table} WHERE ${WorkoutPlanWorkoutColumns.workoutPlanId.value} = ?',
            [workoutPlanId],
          ),
        ) ??
        0;

    expect(weekCount, 2);
    expect(dayCount, 4);
    expect(workoutCount, 4);

    final weekVersions =
        (await db.query(
              WorkoutPlanWeek.table,
              columns: [WorkoutPlanWeekColumns.planVersion.value],
              where: '${WorkoutPlanWeekColumns.workoutPlanId.value} = ?',
              whereArgs: [workoutPlanId],
            ))
            .map((row) => row[WorkoutPlanWeekColumns.planVersion.value] as int)
            .toSet();
    expect(weekVersions, {1});
  });

  test('creating a new structure creates a new version and preserves old rows', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);
    final workoutA = await createWorkout(db);
    final workoutB = await createWorkout(db);

    final first = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 2,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
          ],
        ),
      ],
    );
    expect(first.isOk(), isTrue);
    expect(first.value.currentVersion, 1);

    final second = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 3,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutB),
              ],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
          ],
        ),
      ],
    );

    expect(second.isOk(), isTrue);
    expect(second.value.currentVersion, 2);

    final plan = await getPlan(db, workoutPlanId);
    expect(plan.version, 2);

    final weekV1Count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanWeek.table} WHERE ${WorkoutPlanWeekColumns.workoutPlanId.value} = ? AND ${WorkoutPlanWeekColumns.planVersion.value} = 1',
            [workoutPlanId],
          ),
        ) ??
        0;
    final weekV2Count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanWeek.table} WHERE ${WorkoutPlanWeekColumns.workoutPlanId.value} = ? AND ${WorkoutPlanWeekColumns.planVersion.value} = 2',
            [workoutPlanId],
          ),
        ) ??
        0;
    expect(weekV1Count, 1);
    expect(weekV2Count, 1);

    final dayV1Count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanDay.table} WHERE ${WorkoutPlanDayColumns.workoutPlanId.value} = ? AND ${WorkoutPlanDayColumns.planVersion.value} = 1',
            [workoutPlanId],
          ),
        ) ??
        0;
    final dayV2Count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanDay.table} WHERE ${WorkoutPlanDayColumns.workoutPlanId.value} = ? AND ${WorkoutPlanDayColumns.planVersion.value} = 2',
            [workoutPlanId],
          ),
        ) ??
        0;
    expect(dayV1Count, 1);
    expect(dayV2Count, 2);
  });

  test('existing plan records stay linked to original plan version', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);
    final workoutA = await createWorkout(db);
    final workoutB = await createWorkout(db);

    final initial = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
          ],
        ),
      ],
    );
    expect(initial.isOk(), isTrue);

    final recordResult = await workoutPlanRecordService.createWorkoutPlanRecord(
      WorkoutPlanRecordInput(workoutPlanId: workoutPlanId),
    );
    expect(recordResult.isOk(), isTrue);
    expect(recordResult.value.workoutPlanVersion, 1);

    final versionTwo = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 2,
              days: [
                WorkoutPlanDayBatchCreateInput(
                  day: 1,
                  workouts: [
                    WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutB),
                  ],
                ),
              ],
            ),
          ],
        );
    expect(versionTwo.isOk(), isTrue);
    expect(versionTwo.value.currentVersion, 2);

    final persistedRecord = WorkoutPlanRecord.fromMap(
      (await db.query(
        WorkoutPlanRecord.table,
        where: '${WorkoutPlanRecordColumns.id.value} = ?',
        whereArgs: [recordResult.value.id],
        limit: 1,
      )).single,
    );
    expect(persistedRecord.workoutPlanVersion, 1);
  });

  test('fails validation for invalid week ranges', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);

    final endBeforeStart = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            const WorkoutPlanWeekBatchCreateInput(
              startWeek: 3,
              endWeek: 2,
              days: [],
            ),
          ],
        );

    expect(endBeforeStart.isErr(), isTrue);
    expect(endBeforeStart.error.type, SingleErrorTypes.invalidInput);

    final longerThan12 = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            const WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 13,
              days: [],
            ),
          ],
        );

    expect(longerThan12.isErr(), isTrue);
    expect(longerThan12.error.type, SingleErrorTypes.invalidInput);
  });

  test('fails validation for non-contiguous week blocks', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);
    final workoutA = await createWorkout(db);

    final result = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 2,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
          ],
        ),
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 4,
          endWeek: 5,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
          ],
        ),
      ],
    );

    expect(result.isErr(), isTrue);
    expect(result.error.type, SingleErrorTypes.invalidInput);
  });

  test('fails validation for invalid day structures', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);
    final workoutA = await createWorkout(db);

    final dayOutOfRange = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              days: [
                WorkoutPlanDayBatchCreateInput(
                  day: 8,
                  workouts: [
                    WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                  ],
                ),
              ],
            ),
          ],
        );
    expect(dayOutOfRange.isErr(), isTrue);
    expect(dayOutOfRange.error.type, SingleErrorTypes.invalidInput);

    final duplicateDay = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              days: [
                WorkoutPlanDayBatchCreateInput(
                  day: 1,
                  workouts: [
                    WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                  ],
                ),
                WorkoutPlanDayBatchCreateInput(
                  day: 1,
                  workouts: [
                    WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                  ],
                ),
              ],
            ),
          ],
        );
    expect(duplicateDay.isErr(), isTrue);
    expect(duplicateDay.error.type, SingleErrorTypes.invalidInput);

    final tooManyDays = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              days: [
                for (int i = 1; i <= 7; i++)
                  WorkoutPlanDayBatchCreateInput(
                    day: i,
                    workouts: [
                      WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                    ],
                  ),
                WorkoutPlanDayBatchCreateInput(
                  day: 7,
                  workouts: [
                    WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                  ],
                ),
              ],
            ),
          ],
        );
    expect(tooManyDays.isErr(), isTrue);
    expect(tooManyDays.error.type, SingleErrorTypes.invalidInput);
  });

  test('fails invariants for rest and workout days', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);
    final workoutA = await createWorkout(db);

    final restDayWithWorkout = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              days: [
                WorkoutPlanDayBatchCreateInput(
                  day: 1,
                  isRestDay: true,
                  workouts: [
                    WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                  ],
                ),
              ],
            ),
          ],
        );

    expect(restDayWithWorkout.isErr(), isTrue);
    expect(restDayWithWorkout.error.type, SingleErrorTypes.invalidInput);

    final workoutDayWithoutWorkouts = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: const [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              days: [
                WorkoutPlanDayBatchCreateInput(
                  day: 1,
                  isRestDay: false,
                  workouts: [],
                ),
              ],
            ),
          ],
        );

    expect(workoutDayWithoutWorkouts.isErr(), isTrue);
    expect(workoutDayWithoutWorkouts.error.type, SingleErrorTypes.invalidInput);
  });

  test('fails when a workout day has more than 3 workouts', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);
    final w1 = await createWorkout(db);
    final w2 = await createWorkout(db);
    final w3 = await createWorkout(db);
    final w4 = await createWorkout(db);

    final result = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: w1),
                WorkoutPlanWorkoutBatchCreateInput(workoutId: w2),
                WorkoutPlanWorkoutBatchCreateInput(workoutId: w3),
                WorkoutPlanWorkoutBatchCreateInput(workoutId: w4),
              ],
            ),
          ],
        ),
      ],
    );

    expect(result.isErr(), isTrue);
    expect(result.error.type, SingleErrorTypes.invalidInput);
  });

  test('fails with notFound when referenced workouts are missing', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);

    final result = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        const WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [WorkoutPlanWorkoutBatchCreateInput(workoutId: 999999)],
            ),
          ],
        ),
      ],
    );

    expect(result.isErr(), isTrue);
    expect(result.error.type, SingleErrorTypes.notFound);
  });

  test('rolls back all writes when a transaction fails mid-insert', () async {
    final db = await testDatabase.db;
    final workoutPlanId = await createWorkoutPlan(db);
    final workoutA = await createWorkout(db);

    await db.execute('''
      CREATE TRIGGER test_fail_plan_day_insert
      BEFORE INSERT ON ${WorkoutPlanDay.table}
      BEGIN
        SELECT RAISE(ABORT, 'forced failure during test');
      END;
    ''');

    final result = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
          ],
        ),
      ],
    );

    await db.execute('DROP TRIGGER IF EXISTS test_fail_plan_day_insert');

    expect(result.isErr(), isTrue);
    expect(result.error.type, SingleErrorTypes.operationFailure);

    final plan = await getPlan(db, workoutPlanId);
    expect(plan.version, 1);
    expect(plan.totalWeeks, 0);
    expect(plan.totalDays, 0);
    expect(plan.totalWorkouts, 0);

    final weekCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanWeek.table} WHERE ${WorkoutPlanWeekColumns.workoutPlanId.value} = ?',
            [workoutPlanId],
          ),
        ) ??
        0;
    final dayCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanDay.table} WHERE ${WorkoutPlanDayColumns.workoutPlanId.value} = ?',
            [workoutPlanId],
          ),
        ) ??
        0;
    final workoutCount =
        Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) AS count FROM ${WorkoutPlanWorkout.table} WHERE ${WorkoutPlanWorkoutColumns.workoutPlanId.value} = ?',
            [workoutPlanId],
          ),
        ) ??
        0;

    expect(weekCount, 0);
    expect(dayCount, 0);
    expect(workoutCount, 0);
  });

  test('creates moving-days plan version with projected totals and unpadded cycle days', () async {
    final db = await testDatabase.db;
    final createdPlan = await workoutPlanService.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('moving-plan'),
        difficulty: Difficulty.intermediate,
        scheduleType: WorkoutPlanScheduleType.moving,
      ),
    );
    expect(createdPlan.isOk(), isTrue);
    final workoutPlanId = createdPlan.value.id;
    expect(createdPlan.value.scheduleType, WorkoutPlanScheduleType.moving);

    final wStrength1 = await createWorkout(db);
    final wCardio1 = await createWorkout(db);
    final wStrength2 = await createWorkout(db);
    final wCardio2 = await createWorkout(db);

    // 6-day cycle over 4 weeks (28 days):
    // [S1, C1, R, S2 (with 1 optional workout), C2 (optional day), R]
    // In 28 days: S1 appears 5x, C1 appears 5x, R appears 5x, S2 appears 5x (1 req + 1 opt),
    // C2 (optional day) appears 4x, R appears 4x => 15 required days, 15 required workouts.
    final result = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: workoutPlanId,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 4,
          phase: WorkoutPhase.hypertrophy,
          scheduleMode: WorkoutPlanWeekScheduleMode.moving,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: wStrength1),
              ],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 2,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: wCardio1),
              ],
            ),
            const WorkoutPlanDayBatchCreateInput(
              day: 3,
              isRestDay: true,
              workouts: [],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 4,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: wStrength2),
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wCardio2,
                  isOptional: true,
                ),
              ],
            ),
            WorkoutPlanDayBatchCreateInput(
              day: 5,
              isOptional: true,
              workouts: [
                // Even if passed false, optional day cascades to optional workout
                WorkoutPlanWorkoutBatchCreateInput(
                  workoutId: wCardio2,
                  isOptional: false,
                ),
              ],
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

    expect(result.isOk(), isTrue);
    final dto = result.value;
    expect(dto.totalWeeks, 4);
    expect(dto.totalDays, 15);
    expect(dto.totalWorkouts, 15);
    expect(dto.weeks!.single.scheduleMode, WorkoutPlanWeekScheduleMode.moving);
    expect(dto.weeks!.single.days, hasLength(6));
    expect(dto.weeks!.single.days[4].isOptional, isTrue);
    expect(dto.weeks!.single.days[4].planWorkouts!.single.isOptional, isTrue);

    // getWorkoutPlan returns unpadded 6 cycle days
    final loaded = await workoutPlanService.getWorkoutPlan(workoutPlanId);
    expect(loaded.isOk(), isTrue);
    expect(loaded.value.scheduleType, WorkoutPlanScheduleType.moving);
    expect(loaded.value.weeks!.single.days, hasLength(6));

    // Changing scheduleType once weeks exist is rejected
    final switchModeResult = await workoutPlanService.updateWorkoutPlan(
      workoutPlanId,
      WorkoutPlanInput(
        name: loaded.value.name,
        difficulty: loaded.value.difficulty,
        scheduleType: WorkoutPlanScheduleType.fixed,
        totalWeeks: loaded.value.totalWeeks,
      ),
    );
    expect(switchModeResult.isErr(), isTrue);
    expect(switchModeResult.error.type, SingleErrorTypes.invalidInput);
  });

  test('allows up to 35 moving cycle days and rejects 36 days or optional rest days', () async {
    final db = await testDatabase.db;
    final createdPlan = await workoutPlanService.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('moving-35'),
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.moving,
      ),
    );
    final workoutPlanId = createdPlan.value.id;
    final workoutA = await createWorkout(db);

    final optionalRest = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: const [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              scheduleMode: WorkoutPlanWeekScheduleMode.moving,
              days: [
                WorkoutPlanDayBatchCreateInput(
                  day: 1,
                  isRestDay: true,
                  isOptional: true,
                  workouts: [],
                ),
              ],
            ),
          ],
        );
    expect(optionalRest.isErr(), isTrue);
    expect(optionalRest.error.type, SingleErrorTypes.invalidInput);

    final tooManyMovingDays = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 5,
              scheduleMode: WorkoutPlanWeekScheduleMode.moving,
              days: [
                for (int i = 1; i <= 36; i++)
                  WorkoutPlanDayBatchCreateInput(
                    day: i,
                    workouts: [
                      WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                    ],
                  ),
              ],
            ),
          ],
        );
    expect(tooManyMovingDays.isErr(), isTrue);
    expect(tooManyMovingDays.error.type, SingleErrorTypes.invalidInput);

    final maxMovingDays = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: workoutPlanId,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 5,
              scheduleMode: WorkoutPlanWeekScheduleMode.moving,
              days: [
                for (int i = 1; i <= 35; i++)
                  WorkoutPlanDayBatchCreateInput(
                    day: i,
                    workouts: [
                      WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                    ],
                  ),
              ],
            ),
          ],
        );
    expect(maxMovingDays.isOk(), isTrue);
    expect(maxMovingDays.value.totalDays, 35);
    expect(maxMovingDays.value.totalWorkouts, 35);
  });

  test('enforces scheduleType/mode invariants and refreshes moving totals on single-entity mutations', () async {
    final db = await testDatabase.db;
    final workoutA = await createWorkout(db);

    // 1. Plan with 0 weeks can switch scheduleType from fixed -> moving
    final plan = (await workoutPlanService.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('switchable'),
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.fixed,
      ),
    )).value;

    // Reject creating a moving week on a fixed plan
    final badWeek = await workoutPlanService.createWorkoutPlanWeek(
      plan.id,
      const WorkoutPlanWeekInput(
        startWeek: 1,
        endWeek: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
      ),
    );
    expect(badWeek.isErr(), isTrue);
    expect(badWeek.error.type, SingleErrorTypes.invalidInput);

    final switched = await workoutPlanService.updateWorkoutPlan(
      plan.id,
      WorkoutPlanInput(
        name: plan.name,
        difficulty: plan.difficulty,
        scheduleType: WorkoutPlanScheduleType.moving,
        totalWeeks: 0,
      ),
    );
    expect(switched.isOk(), isTrue);
    expect(switched.value.scheduleType, WorkoutPlanScheduleType.moving);

    // 2. Empty moving cycle is rejected
    final emptyMoving = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: plan.id,
          weeks: const [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              scheduleMode: WorkoutPlanWeekScheduleMode.moving,
              days: [],
            ),
          ],
        );
    expect(emptyMoving.isErr(), isTrue);
    expect(emptyMoving.error.type, SingleErrorTypes.invalidInput);

    // 3. Create 1-week moving plan with 3-day cycle: [Workout, Rest, Rest]
    // Offsets 0, 3, 6 -> 3 workout days / 3 workouts
    final created = (await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      workoutPlanId: plan.id,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          scheduleMode: WorkoutPlanWeekScheduleMode.moving,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
              ],
            ),
            const WorkoutPlanDayBatchCreateInput(
              day: 2,
              isRestDay: true,
              workouts: [],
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
    expect(created.totalDays, 3);
    expect(created.totalWorkouts, 3);

    final days = created.weeks!.single.days;
    final workoutDayId = days[0].id;
    final restDay2Id = days[1].id;
    final restDay3Id = days[2].id;
    final planWorkoutId = days[0].planWorkouts!.single.id;

    // 4. Reordering Day 1 -> Day 2 produces [Rest, Workout, Rest] -> offsets 1, 4 -> 2 days / 2 workouts
    final reordered = await workoutPlanService.updateWorkoutPlanDay(
      workoutPlanDayId: workoutDayId,
      day: 2,
    );
    expect(reordered.isOk(), isTrue);
    var loaded = (await workoutPlanService.getWorkoutPlan(plan.id)).value;
    expect(loaded.totalDays, 2);
    expect(loaded.totalWorkouts, 2);

    // 4b. Marking a rest day optional is rejected, while reordering a rest day succeeds
    final markRestOpt = await workoutPlanService.updateWorkoutPlanDay(
      workoutPlanDayId: restDay2Id,
      day: 1,
      isOptional: true,
    );
    expect(markRestOpt.isErr(), isTrue);
    expect(markRestOpt.error.type, SingleErrorTypes.invalidInput);

    final reorderRest = await workoutPlanService.updateWorkoutPlanDay(
      workoutPlanDayId: restDay2Id,
      day: 3,
    );
    expect(reorderRest.isOk(), isTrue);
    final restoreRest = await workoutPlanService.updateWorkoutPlanDay(
      workoutPlanDayId: restDay2Id,
      day: 1,
    );
    expect(restoreRest.isOk(), isTrue);

    // 5. Deleting a rest day shrinks cycle to 2 days [Rest, Workout] -> offsets 1, 3, 5 -> 3 days / 3 workouts
    final deletedRest = await workoutPlanService.deleteWorkoutPlanDay(
      restDay3Id,
    );
    expect(deletedRest.isOk(), isTrue);
    loaded = (await workoutPlanService.getWorkoutPlan(plan.id)).value;
    expect(loaded.totalDays, 3);
    expect(loaded.totalWorkouts, 3);

    // 6. Deleting the second rest day shrinks cycle to 1 day [Workout] -> 7 days / 7 workouts
    final deletedRest2 = await workoutPlanService.deleteWorkoutPlanDay(
      restDay2Id,
    );
    expect(deletedRest2.isOk(), isTrue);
    loaded = (await workoutPlanService.getWorkoutPlan(plan.id)).value;
    expect(loaded.totalDays, 7);
    expect(loaded.totalWorkouts, 7);

    // 7. Deleting the last remaining day in a moving cycle is rejected
    final deleteLast = await workoutPlanService.deleteWorkoutPlanDay(
      workoutDayId,
    );
    expect(deleteLast.isErr(), isTrue);
    expect(deleteLast.error.type, SingleErrorTypes.invalidInput);

    // 8. Toggling workout optionality updates totals to 0, toggling back restores 7
    final markOpt = await workoutPlanService.updateWorkoutPlanWorkout(
      planWorkoutId,
      WorkoutPlanWorkoutInput(workoutId: workoutA, isOptional: true),
    );
    expect(markOpt.isOk(), isTrue);
    loaded = (await workoutPlanService.getWorkoutPlan(plan.id)).value;
    expect(loaded.totalDays, 0);
    expect(loaded.totalWorkouts, 0);

    final markReq = await workoutPlanService.updateWorkoutPlanWorkout(
      planWorkoutId,
      WorkoutPlanWorkoutInput(workoutId: workoutA, isOptional: false),
    );
    expect(markReq.isOk(), isTrue);
    loaded = (await workoutPlanService.getWorkoutPlan(plan.id)).value;
    expect(loaded.totalDays, 7);
    expect(loaded.totalWorkouts, 7);

    // 9. Toggling day optionality cascades both true and false to child workouts and refreshes totals
    final markDayOpt = await workoutPlanService.updateWorkoutPlanDay(
      workoutPlanDayId: workoutDayId,
      day: 1,
      isOptional: true,
    );
    expect(markDayOpt.isOk(), isTrue);
    expect(markDayOpt.value.isOptional, isTrue);
    expect(markDayOpt.value.planWorkouts!.single.isOptional, isTrue);
    loaded = (await workoutPlanService.getWorkoutPlan(plan.id)).value;
    expect(loaded.totalDays, 0);
    expect(loaded.totalWorkouts, 0);

    final markDayReq = await workoutPlanService.updateWorkoutPlanDay(
      workoutPlanDayId: workoutDayId,
      day: 1,
      isOptional: false,
    );
    expect(markDayReq.isOk(), isTrue);
    expect(markDayReq.value.isOptional, isFalse);
    expect(markDayReq.value.planWorkouts!.single.isOptional, isFalse);
    loaded = (await workoutPlanService.getWorkoutPlan(plan.id)).value;
    expect(loaded.totalDays, 7);
    expect(loaded.totalWorkouts, 7);
  });

  test('rejects moving cycles that exceed the block duration on create, day add, and week shrink', () async {
    final db = await testDatabase.db;
    final workoutA = await createWorkout(db);

    final plan = (await workoutPlanService.createWorkoutPlan(
      WorkoutPlanInput(
        name: uniqueName('moving-block-cap'),
        difficulty: Difficulty.beginner,
        scheduleType: WorkoutPlanScheduleType.moving,
      ),
    )).value;

    // 1. 1-week block (7 calendar days) rejects an 8-day moving cycle
    final tooLongCycle = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: plan.id,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              scheduleMode: WorkoutPlanWeekScheduleMode.moving,
              days: [
                for (int d = 1; d <= 8; d++)
                  WorkoutPlanDayBatchCreateInput(
                    day: d,
                    workouts: [
                      WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                    ],
                  ),
              ],
            ),
          ],
        );
    expect(tooLongCycle.isErr(), isTrue);
    expect(tooLongCycle.error.type, SingleErrorTypes.invalidInput);

    // 2. 1-week block with 7 days rejects adding day 8 via createWorkoutPlanDay
    final sevenDayVersion = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: plan.id,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 1,
              scheduleMode: WorkoutPlanWeekScheduleMode.moving,
              days: [
                for (int d = 1; d <= 7; d++)
                  WorkoutPlanDayBatchCreateInput(
                    day: d,
                    workouts: [
                      WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                    ],
                  ),
              ],
            ),
          ],
        );
    expect(sevenDayVersion.isOk(), isTrue);
    final weekId = sevenDayVersion.value.weeks!.single.id;

    final eighthDay = await workoutPlanService.createWorkoutPlanDay(
      workoutPlanWeekId: weekId,
      day: 8,
      workouts: [WeekWorkoutInput(workoutId: workoutA)],
    );
    expect(eighthDay.isErr(), isTrue);
    expect(eighthDay.error.type, SingleErrorTypes.invalidInput);

    // 3. 2-week block with 8 days succeeds, but shrinking to 1 week is rejected
    final twoWeekVersion = await workoutPlanService
        .createWorkoutPlanVersionWithWeeks(
          workoutPlanId: plan.id,
          weeks: [
            WorkoutPlanWeekBatchCreateInput(
              startWeek: 1,
              endWeek: 2,
              scheduleMode: WorkoutPlanWeekScheduleMode.moving,
              days: [
                for (int d = 1; d <= 8; d++)
                  WorkoutPlanDayBatchCreateInput(
                    day: d,
                    workouts: [
                      WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutA),
                    ],
                  ),
              ],
            ),
          ],
        );
    expect(twoWeekVersion.isOk(), isTrue);
    final twoWeekId = twoWeekVersion.value.weeks!.single.id;

    final shrinkWeek = await workoutPlanService.updateWorkoutPlanWeek(
      twoWeekId,
      WorkoutPlanWeekInput(
        startWeek: 1,
        endWeek: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.moving,
      ),
    );
    expect(shrinkWeek.isErr(), isTrue);
    expect(shrinkWeek.error.type, SingleErrorTypes.invalidInput);
  });

  test('atomic creation rejects duplicate plan name as invalidInput', () async {
    final db = await testDatabase.db;
    final existingId = await createWorkoutPlan(db);
    final existing = await getPlan(db, existingId);
    final workoutId = await createWorkout(db);

    final dupRes = await workoutPlanService.createWorkoutPlanVersionWithWeeks(
      creation: WorkoutPlanInput(
        name: existing.name,
        difficulty: Difficulty.beginner,
      ),
      workoutPlanId: 0,
      weeks: [
        WorkoutPlanWeekBatchCreateInput(
          startWeek: 1,
          endWeek: 1,
          days: [
            WorkoutPlanDayBatchCreateInput(
              day: 1,
              workouts: [
                WorkoutPlanWorkoutBatchCreateInput(workoutId: workoutId),
              ],
            ),
          ],
        ),
      ],
    );
    expect(dupRes.isErr(), isTrue);
    expect(dupRes.error.type, SingleErrorTypes.invalidInput);
  });
}
