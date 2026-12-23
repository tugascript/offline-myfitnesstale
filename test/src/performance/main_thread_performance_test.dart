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

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_option_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_target_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/staged_import_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_record_batch_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/services/notifications/local_notifications_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/dates.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/core/utils/formatters.dart';
import 'package:sqflite/sqflite.dart';

import '../../support/test_database.dart';
import '../../support/workout_test_fixtures.dart';

Future<int> _countWhere(
  Database db,
  String table,
  String column,
  int id,
) async {
  final rows = await db.rawQuery(
    'SELECT COUNT(*) AS c FROM $table WHERE $column = ?',
    [id],
  );
  return (rows.first['c'] as num).toInt();
}

Future<String> _plan(Database db, String sql) async {
  final rows = await db.rawQuery('EXPLAIN QUERY PLAN $sql');
  return rows.map((r) => r['detail']?.toString() ?? '').join(' | ');
}

void main() {
  final database = TestDatabase();

  setUp(() async => database.initialize());
  tearDown(() async => database.destroy());

  test(
    'file-backed SQLite enables WAL pragmas and capability probes',
    () async {
      await database.destroy();
      final tempDir = await Directory.systemTemp.createTemp('mft_wal_test_');
      addTearDown(() => tempDir.delete(recursive: true));
      final originalPath = await getDatabasesPath();
      addTearDown(() => databaseFactory.setDatabasesPath(originalPath));
      await databaseFactory.setDatabasesPath(tempDir.path);

      final helper = DatabaseHelper();
      await helper.resetForTesting();
      final db = await helper.db;
      addTearDown(helper.resetForTesting);

      expect(
        (await db.rawQuery('PRAGMA journal_mode')).first.values.first
            ?.toString()
            .toLowerCase(),
        'wal',
      );
      expect((await db.rawQuery('PRAGMA synchronous')).first.values.first, 1);
      expect((await db.rawQuery('PRAGMA temp_store')).first.values.first, 2);
      expect(
        (await db.rawQuery('PRAGMA cache_size')).first.values.first,
        -8000,
      );
      expect(
        (await db.rawQuery('PRAGMA busy_timeout')).first.values.first,
        5000,
      );
      expect(helper.supportsWindowFunctions, isTrue);
      expect(helper.supportsInsertReturning, isTrue);
    },
  );

  test('Formatters formats negative years, single digits, and midnight identically to intl', () {
    expect(
      Formatters.formatDate(Units.metric, DateTime.utc(-5, 3, 7)),
      '07/03/0005',
    );
    expect(
      Formatters.formatDate(Units.imperial, DateTime.utc(-44, 3, 15)),
      '03/15/0044',
    );
    expect(
      Formatters.formatDate(Units.metric, DateTime.utc(2026, 1, 5)),
      '05/01/2026',
    );
    expect(Formatters.formatTime(DateTime.utc(2026, 1, 5, 0, 0)), '00:00');
    expect(Formatters.formatTime(DateTime.utc(2026, 1, 5, 23, 59)), '23:59');
    expect(
      Formatters.formatDateTime(Units.metric, DateTime.utc(2026, 1, 5, 8, 4)),
      '05/01/2026 08:04',
    );
  });

  test('LocalNotificationsService.initialize does not let strict caller poison permissive caller', () async {
    var shouldFailTz = true;
    final service = LocalNotificationsService(
      timezoneNameResolver: () async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        if (shouldFailTz) throw Exception('tz unavailable');
        return 'UTC';
      },
    );
    final strictFuture = service.initialize(requireLocalTimezone: true);
    final permissiveFuture = service.initialize(requireLocalTimezone: false);
    await expectLater(strictFuture, throwsException);
    await permissiveFuture;
    shouldFailTz = false;
    await service.initialize(requireLocalTimezone: true);
  });

  test(
    'EXPLAIN QUERY PLAN uses composite and COLLATE NOCASE indexes',
    () async {
      final db = await database.db;
      expect(
        await _plan(
          db,
          'SELECT * FROM exercise_records WHERE exercise_id = 1 ORDER BY record_date DESC, id DESC LIMIT 20',
        ),
        allOf(
          contains('idx_exercise_records_exercise_date_id'),
          isNot(contains('TEMP B-TREE')),
        ),
      );
      expect(
        await _plan(
          db,
          "SELECT * FROM workout_records WHERE workout_id = 1 AND status = 'in_progress'",
        ),
        contains('idx_workout_records_workout_status'),
      );
      expect(
        await _plan(
          db,
          "SELECT * FROM workout_plan_records WHERE status = 'in_progress' ORDER BY created_at DESC LIMIT 1",
        ),
        allOf(
          contains('idx_workout_plan_records_status_created'),
          isNot(contains('TEMP B-TREE')),
        ),
      );
      expect(
        await _plan(
          db,
          'SELECT * FROM week_macro_goals WHERE is_active = 1 ORDER BY created_at DESC LIMIT 1',
        ),
        allOf(
          contains('idx_week_macro_goals_active_created'),
          isNot(contains('TEMP B-TREE')),
        ),
      );
      expect(
        await _plan(
          db,
          'SELECT * FROM exercise_equipment WHERE equipment_id = 1',
        ),
        allOf(
          contains('SEARCH'),
          contains('idx_exercise_equipments_equipment_id'),
        ),
      );
      expect(
        await _plan(
          db,
          'SELECT * FROM foods ORDER BY name COLLATE NOCASE ASC LIMIT 20',
        ),
        allOf(
          contains('idx_foods_name_nocase'),
          isNot(contains('TEMP B-TREE')),
        ),
      );
    },
  );

  test('duplicateWorkout unhydrated clones full strength graph via SQL and fallback', () async {
    final db = await database.db;
    final exA = await createTestStrengthExercise(db, name: 'Bench A');
    final exB = await createTestStrengthExercise(db, name: 'Bench B');
    final sourceId = await createTestWorkout(db, name: 'Strength Src');
    final now = DateUtilities.getNowUtcUnix();

    final setId = await db.insert(
      WorkoutSet.table,
      WorkoutSet.create(
        position: 1,
        workoutId: sourceId,
        setType: WorkoutSetType.standard,
        minSets: 3,
        recommendedRestSecs: 90,
        totalExercises: 1,
        totalReps: 30,
        workoutVersion: 1,
        createdBy: CreatedBy.user,
      ).toMap(),
    );
    final setExId = await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise.create(
        position: 1,
        workoutId: sourceId,
        workoutVersion: 1,
        workoutSetId: setId,
        exerciseId: exA,
        minReps: 8,
        maxReps: 12,
        toMaxReps: false,
        createdBy: CreatedBy.user,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExerciseOption.table,
      WorkoutSetExerciseOption.create(
        workoutId: sourceId,
        workoutSetId: setId,
        workoutSetExerciseId: setExId,
        workoutVersion: 1,
        exerciseId: exB,
        position: 1,
        createdBy: CreatedBy.user,
      ).toMap(),
    );
    // Old superseded active target, latest active target, and future target.
    for (final t in [
      (eff: now - 1000, reps: 6, weight: 60000),
      (eff: now - 100, reps: 8, weight: 65000),
      (eff: now + 3600, reps: 10, weight: 70000),
    ]) {
      await db.insert(
        WorkoutSetExerciseTarget.table,
        WorkoutSetExerciseTarget(
          workoutId: sourceId,
          workoutVersion: 1,
          workoutSetId: setId,
          workoutSetExerciseId: setExId,
          exerciseId: exA,
          setNumber: 1,
          targetReps: t.reps,
          targetWeight: t.weight,
          effectiveFrom: t.eff,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
    }

    final repo = WorkoutRepository.create();
    for (final useFallback in [false, true]) {
      if (useFallback) DatabaseHelper().disableWindowFunctionsForTesting();
      final res = await repo.duplicateWorkout(
        sourceId,
        name: useFallback ? 'Strength Fallback' : 'Strength SQL',
        hydrateDetails: false,
      );
      expect(
        res.isOk(),
        isTrue,
        reason: res.isErr() ? res.error.description : null,
      );
      final newId = res.value.id;
      expect(await _countWhere(db, WorkoutSet.table, 'workout_id', newId), 1);
      expect(
        await _countWhere(db, WorkoutSetExercise.table, 'workout_id', newId),
        1,
      );
      expect(
        await _countWhere(
          db,
          WorkoutSetExerciseOption.table,
          'workout_id',
          newId,
        ),
        1,
      );
      expect(
        await _countWhere(
          db,
          WorkoutSetExerciseTarget.table,
          'workout_id',
          newId,
        ),
        2,
      );
    }
  });

  test('duplicateWorkout cardio and duplicateWorkoutPlan unhydrated work via SQL and fallback', () async {
    final db = await database.db;
    final cardioEx = await insertExerciseWithDetails(
      db,
      exercise: Exercise.create(
        name: 'Rowing',
        type: ExerciseType.cardio,
        difficulty: Difficulty.beginner,
      ),
      details: const CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.distance,
        unit: 'km',
      ),
    );
    final cardioWorkoutId = await createTestWorkout(
      db,
      name: 'Cardio Src',
      editorType: EditorType.cardio,
    );
    final cSetId = await db.insert(
      WorkoutCardioSet.table,
      WorkoutCardioSet.create(
        position: 1,
        workoutId: cardioWorkoutId,
        workoutVersion: 1,
        setType: CardioSetType.constant,
        rounds: 3,
        restSecs: 60,
        createdBy: CreatedBy.user,
      ).toMap(),
    );
    await db.insert(
      WorkoutCardioSetExercise.table,
      WorkoutCardioSetExercise.create(
        position: 1,
        workoutId: cardioWorkoutId,
        workoutVersion: 1,
        workoutCardioSetId: cSetId,
        exerciseId: cardioEx,
        mode: CardioBaseMode.time,
        quantity: 300,
        restSecs: 30,
        createdBy: CreatedBy.user,
      ).toMap(),
    );

    final planId = await db.insert(
      WorkoutPlan.table,
      WorkoutPlan.create(
        name: 'Plan Src',
        difficulty: Difficulty.intermediate,
        totalWeeks: 1,
        totalDays: 1,
        totalWorkouts: 1,
      ).toMap(),
    );
    final weekId = await db.insert(
      WorkoutPlanWeek.table,
      WorkoutPlanWeek.create(
        workoutPlanId: planId,
        planVersion: 1,
        startWeek: 1,
        endWeek: 1,
        totalDays: 1,
        totalWorkouts: 1,
        scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
        createdBy: CreatedBy.user,
      ).toMap(),
    );
    final dayId = await db.insert(
      WorkoutPlanDay.table,
      WorkoutPlanDay.create(
        workoutPlanId: planId,
        workoutPlanWeekId: weekId,
        planVersion: 1,
        day: 1,
        totalWorkouts: 1,
        isRestDay: false,
        isOptional: false,
        createdBy: CreatedBy.user,
      ).toMap(),
    );
    await db.insert(
      WorkoutPlanWorkout.table,
      WorkoutPlanWorkout.create(
        position: 1,
        workoutPlanId: planId,
        workoutPlanWeekId: weekId,
        workoutPlanDayId: dayId,
        planVersion: 1,
        workoutId: cardioWorkoutId,
        isOptional: false,
        createdBy: CreatedBy.user,
      ).toMap(),
    );

    final workoutRepo = WorkoutRepository.create();
    final planRepo = WorkoutPlanRepository.create();
    for (final useFallback in [false, true]) {
      if (useFallback) DatabaseHelper().disableWindowFunctionsForTesting();
      final cw = await workoutRepo.duplicateWorkout(
        cardioWorkoutId,
        name: useFallback ? 'Cardio FB' : 'Cardio SQL',
        hydrateDetails: false,
      );
      expect(cw.isOk(), isTrue);
      expect(
        await _countWhere(
          db,
          WorkoutCardioSet.table,
          'workout_id',
          cw.value.id,
        ),
        1,
      );
      expect(
        await _countWhere(
          db,
          WorkoutCardioSetExercise.table,
          'workout_id',
          cw.value.id,
        ),
        1,
      );

      final wp = await planRepo.duplicateWorkoutPlan(
        planId,
        name: useFallback ? 'Plan FB' : 'Plan SQL',
        hydrateDetails: false,
      );
      expect(wp.isOk(), isTrue);
      expect(
        await _countWhere(
          db,
          WorkoutPlanWeek.table,
          'workout_plan_id',
          wp.value.id,
        ),
        1,
      );
      expect(
        await _countWhere(
          db,
          WorkoutPlanDay.table,
          'workout_plan_id',
          wp.value.id,
        ),
        1,
      );
      expect(
        await _countWhere(
          db,
          WorkoutPlanWorkout.table,
          'workout_plan_id',
          wp.value.id,
        ),
        1,
      );
    }
  });

  test(
    'batchCreate and batchUpdate workout records round-trip cleanly',
    () async {
      final db = await database.db;
      final exId = await createTestStrengthExercise(db, name: 'Squat');
      final wId = await createTestWorkout(db, name: 'Legs');
      final setId = await db.insert(
        WorkoutSet.table,
        WorkoutSet.create(
          position: 1,
          workoutId: wId,
          setType: WorkoutSetType.standard,
          minSets: 2,
          recommendedRestSecs: 90,
          totalExercises: 1,
          totalReps: 16,
          workoutVersion: 1,
          createdBy: CreatedBy.user,
        ).toMap(),
      );
      final setExId = await db.insert(
        WorkoutSetExercise.table,
        WorkoutSetExercise.create(
          position: 1,
          workoutId: wId,
          workoutVersion: 1,
          workoutSetId: setId,
          exerciseId: exId,
          minReps: 8,
          maxReps: 10,
          toMaxReps: false,
          createdBy: CreatedBy.user,
        ).toMap(),
      );
      final now = DateTime.now().toUtc();
      final repo = WorkoutRecordRepository.create();

      WorkoutRecordBatchInput input(int reps) => WorkoutRecordBatchInput(
        workoutId: wId,
        version: 1,
        startedAt: now.subtract(const Duration(minutes: 20)),
        completedAt: now,
        sets: [
          for (int n = 1; n <= 2; n++)
            WorkoutSetRecordBatchInput(
              workoutSetId: setId,
              setNumber: n,
              startedAt: now.subtract(Duration(minutes: 10 - n)),
              completedAt: now.subtract(Duration(minutes: 9 - n)),
              totalRestSecs: 90,
              exercises: [
                WorkoutSetExerciseRecordBatchInput(
                  workoutSetExerciseId: setExId,
                  exerciseId: exId,
                  position: 1,
                  reps: reps,
                  weight: 100000,
                  difficulty: const WorkoutSetExerciseDifficulty(
                    type: WorkoutSetExerciseDifficultyType.rpe,
                    value: 8,
                  ),
                ),
              ],
            ),
        ],
      );

      final created = await repo.batchCreateWorkoutRecord(input(8));
      expect(created.isOk(), isTrue);
      expect(created.value.totalReps, 16);

      final updated = await repo.batchUpdateWorkoutRecord(
        created.value.id,
        input(10),
      );
      expect(updated.isOk(), isTrue);
      expect(updated.value.totalReps, 20);
    },
  );

  test(
    'BackupRepository restores multi-chunk equipment table cleanly',
    () async {
      final db = await database.db;
      final profile = Profile.create(
        name: 'Perf',
        birthdate: DateTime.utc(1990, 1, 1),
        gender: Gender.male,
        height: 180,
      );
      final profileId = await db.insert(Profile.table, profile.toMap());
      await db.insert(
        System.table,
        System.create(
          theme: ThemeType.light,
          units: Units.metric,
          profileId: profileId,
          notificationsOn: false,
        ).copyWith(initialSetup: SetUpStatus.completed).toMap(),
      );
      for (int i = 0; i < 350; i++) {
        await db.insert(
          Equipment.table,
          Equipment.create(name: 'Eq $i').toMap(),
        );
      }

      final latestMigration = Migration.fromMap(
        (await db.query(
          Migration.table,
          orderBy: '${MigrationColumns.version.value} DESC',
          limit: 1,
        )).first,
      );
      final tableRows = [
        for (final table in BackupJsonCodec.importTableNames)
          BackupExportTableRows.rawRows(table, await db.query(table)),
      ];
      final encoded = await BackupJsonCodec.encodeExportInIsolate(
        BackupExportSnapshot(
          latestMigration: latestMigration,
          tables: tableRows,
        ),
      );
      final tempDir = await Directory.systemTemp.createTemp('mft_backup_perf_');
      final fileStorage = LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
      );
      final importsDir = await fileStorage.getImportsDirectory();
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });
      final file = File('${importsDir.path}/backup.json')
        ..writeAsStringSync(encoded.jsonContent);

      await db.delete(Equipment.table);
      final repo = BackupRepository.create(fileStorageService: fileStorage);
      final res = await repo.importBackupFromStagedFile(
        staged: StagedImportDto(
          filePath: file.path,
          originalFileName: 'backup.json',
          format: BackupFileFormat.plainJson,
        ),
      );
      expect(
        res.isOk(),
        isTrue,
        reason: res.isErr() ? res.error.description : null,
      );
      expect(
        (await db.rawQuery('SELECT COUNT(*) AS c FROM ${Equipment.table}'))
            .first['c'],
        350,
      );
    },
  );
}
