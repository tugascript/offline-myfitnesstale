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
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/editor_draft_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_target_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/sqlite/editor_draft_dao.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  final databaseHelper = DatabaseHelper();
  late Directory temporaryDirectory;
  late String originalDatabasesPath;

  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    await databaseHelper.useProductionDatabaseForTesting();
    originalDatabasesPath = await databaseFactory.getDatabasesPath();
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'myfitnesstale_database_isolation_',
    );
    await databaseFactory.setDatabasesPath(temporaryDirectory.path);
  });

  tearDown(() async {
    await databaseHelper.useProductionDatabaseForTesting();
    await databaseFactory.setDatabasesPath(originalDatabasesPath);
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('integration reset preserves the production database', () async {
    final productionPath = join(temporaryDirectory.path, 'app.db');
    final productionDatabase = await openDatabase(
      productionPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE sentinel (value TEXT NOT NULL)');
      },
    );
    await productionDatabase.insert('sentinel', {'value': 'keep me'});
    await productionDatabase.close();

    await databaseHelper.useIntegrationTestDatabaseForTesting();
    await databaseHelper.initialize();
    final integrationDatabase = await databaseHelper.db;
    expect(
      integrationDatabase.path,
      join(temporaryDirectory.path, 'integration_test.db'),
    );

    await databaseHelper.deleteIntegrationTestDatabaseForTesting();

    expect(
      await databaseExists(
        join(temporaryDirectory.path, 'integration_test.db'),
      ),
      isFalse,
    );
    expect(await databaseExists(productionPath), isTrue);

    final preservedDatabase = await openDatabase(productionPath);
    final preservedRows = await preservedDatabase.query('sentinel');
    await preservedDatabase.close();
    expect(preservedRows, [
      {'value': 'keep me'},
    ]);
  });

  test('integration deletion refuses to target production', () async {
    await databaseHelper.useProductionDatabaseForTesting();

    expect(
      databaseHelper.deleteIntegrationTestDatabaseForTesting,
      throwsA(isA<StateError>()),
    );
  });

  test('opening an existing v1 database without editor_drafts creates it idempotently', () async {
    final productionPath = join(temporaryDirectory.path, 'app.db');
    final legacyDb = await openDatabase(
      productionPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE sentinel (value TEXT NOT NULL)');
        await db.insert('sentinel', {'value': 'preserve-me'});
      },
    );
    await legacyDb.close();

    await databaseHelper.useProductionDatabaseForTesting();
    final db = await databaseHelper.db;

    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      [EditorDraft.table],
    );
    expect(tables, hasLength(1));

    final sentinelRows = await db.query('sentinel');
    expect(sentinelRows, [
      {'value': 'preserve-me'},
    ]);

    final draftDao = EditorDraftDao(databaseHelper);
    await draftDao.write('workout:legacy', '{"ok":true}');
    expect(await draftDao.read('workout:legacy'), '{"ok":true}');
  });

  test(
    'fresh version 1 database creates backup and migration tables and indexes',
    () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();
      final db = await databaseHelper.db;
      expect(await db.getVersion(), 1);
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      expect(
        tables.map((row) => row['name']),
        containsAll([
          Migration.table,
          Backup.table,
          BackupConfig.table,
          BackupPasskeys.table,
        ]),
      );

      final migrationIndexes = await db.rawQuery(
        'PRAGMA index_list(${Migration.table})',
      );
      for (final (name, column) in [
        ('idx_migrations_version', MigrationColumns.version.value),
        ('idx_migrations_status', MigrationColumns.status.value),
      ]) {
        expect(migrationIndexes.map((row) => row['name']), contains(name));
        final info = await db.rawQuery('PRAGMA index_info($name)');
        expect(info.single['name'], column);
      }

      final migrations = await databaseHelper.getMigrations();
      expect(migrations, hasLength(1));
      expect(migrations.single.version, 1);
      expect(migrations.single.name, 'initial_schema');
      expect(migrations.single.status, MigrationStatus.applied);
      expect(migrations.single.direction, MigrationDirection.up);
      expect(migrations.single.appliedAt, isNotNull);
      expect(migrations.single.failure, isNull);

      final backupIndexes = await db.rawQuery('PRAGMA index_list(backups)');
      for (final (name, column) in [
        (
          'idx_backups_provider_status_finished_at',
          BackupColumns.provider.value,
        ),
        ('idx_backups_started_at', BackupColumns.startedAt.value),
        ('idx_backups_backup_config_id', BackupColumns.backupConfigId.value),
        ('idx_backups_backup_passkey_id', BackupColumns.backupPasskeyId.value),
      ]) {
        expect(backupIndexes.map((row) => row['name']), contains(name));
        final info = await db.rawQuery('PRAGMA index_info($name)');
        expect(info.first['name'], column);
      }
      final passkeyIndexes = await db.rawQuery(
        'PRAGMA index_list(backup_passkeys)',
      );
      expect(
        passkeyIndexes.singleWhere(
          (row) => row['name'] == 'uidx_backup_passkeys_passkey',
        )['unique'],
        1,
      );
      final info = await db.rawQuery(
        'PRAGMA index_info(uidx_backup_passkeys_passkey)',
      );
      expect(info.single['name'], BackupPasskeysColumns.passkey.value);
    },
  );

  test(
    'backup and migration models support persisted CRUD and nullable updates',
    () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();
      final backup = Backup.create(
        provider: BackupProvider.localFile,
        path: '/backup.zip',
        encrypted: false,
        schemaVersion: 1,
      ).copyWith(finishedAt: const Nullable(42));
      await _expectCrud(
        Dao<Backup>(
          databaseHelper: databaseHelper,
          tableName: Backup.table,
          fromMap: Backup.fromMap,
        ),
        backup,
        (id) => backup.copyWith(id: id),
        (id) => backup.copyWith(
          id: id,
          path: '/updated.zip',
          finishedAt: const Nullable(null),
        ),
      );

      final config = BackupConfig.create(
        provider: BackupProvider.localFile,
        schedule: BackupSchedule.weekly,
        backupsOn: true,
        encrypted: false,
      );
      await _expectCrud(
        Dao<BackupConfig>(
          databaseHelper: databaseHelper,
          tableName: BackupConfig.table,
          fromMap: BackupConfig.fromMap,
        ),
        config,
        (id) => config.copyWith(id: id),
        (id) => config.copyWith(
          id: id,
          schedule: BackupSchedule.monthly,
          encrypted: true,
        ),
      );

      final passkey = BackupPasskeys.create(
        passkey: r'$argon2id$v=19$m=65536,t=3,p=1$test-salt$test-hash',
      ).copyWith(lastUsedAt: const Nullable(42));
      await _expectCrud(
        Dao<BackupPasskeys>(
          databaseHelper: databaseHelper,
          tableName: BackupPasskeys.table,
          fromMap: BackupPasskeys.fromMap,
        ),
        passkey,
        (id) => passkey.copyWith(id: id),
        (id) => passkey.copyWith(
          id: id,
          passkey: r'$argon2id$v=19$m=65536,t=3,p=1$updated-salt$updated-hash',
          lastUsedAt: const Nullable(null),
        ),
      );

      final migration = Migration.create(
        version: 2,
        name: 'add_notes_table',
        status: MigrationStatus.failed,
        direction: MigrationDirection.up,
        failedAt: 100,
        failure: 'syntax error',
      );
      await _expectCrud(
        Dao<Migration>(
          databaseHelper: databaseHelper,
          tableName: Migration.table,
          fromMap: Migration.fromMap,
        ),
        migration,
        (id) => migration.copyWith(id: Nullable(id)),
        (id) => migration.copyWith(
          id: Nullable(id),
          status: MigrationStatus.applied,
          appliedAt: const Nullable(200),
          failedAt: const Nullable(null),
          failure: const Nullable(null),
        ),
      );
    },
  );

  test(
    'exportSnapshotTo creates a valid standalone SQLite database copy',
    () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();
      final db = await databaseHelper.db;
      const now = 1764840000;
      await db.insert(
        BackupConfig.table,
        const BackupConfig(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: false,
          encrypted: false,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      final snapshotPath = join(temporaryDirectory.path, 'snapshot.db');
      await databaseHelper.exportSnapshotTo(snapshotPath);

      final snapshotFile = File(snapshotPath);
      expect(await snapshotFile.exists(), isTrue);
      expect(await snapshotFile.length(), greaterThan(0));

      final snapshotDb = await openReadOnlyDatabase(snapshotPath);
      addTearDown(snapshotDb.close);

      final integrity = await snapshotDb.rawQuery('PRAGMA integrity_check');
      expect(integrity.single.values.single, 'ok');
      expect(await snapshotDb.getVersion(), 1);

      final configs = await snapshotDb.query(BackupConfig.table);
      expect(configs, hasLength(1));
      expect(
        configs.single[BackupConfigColumns.provider.value],
        BackupProvider.localFile.value,
      );
    },
  );

  test('exportSnapshotTo rejects empty or already-existing paths', () async {
    await databaseHelper.useIntegrationTestDatabaseForTesting();
    await databaseHelper.initialize();

    await expectLater(
      () => databaseHelper.exportSnapshotTo('   '),
      throwsArgumentError,
    );

    final existingFile = File(join(temporaryDirectory.path, 'existing.db'));
    await existingFile.writeAsString('occupied');
    await expectLater(
      () => databaseHelper.exportSnapshotTo(existingFile.path),
      throwsStateError,
    );
    expect(await existingFile.readAsString(), 'occupied');
  });

  test(
    'checkpoint fallback exports a valid standalone snapshot after WAL writes',
    () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();
      final db = await databaseHelper.db;
      await db.rawQuery('PRAGMA journal_mode = WAL');
      const now = 1764840000;
      await db.insert(
        BackupConfig.table,
        const BackupConfig(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.weekly,
          backupsOn: true,
          encrypted: false,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      final snapshotPath = join(temporaryDirectory.path, 'fallback.db');
      await databaseHelper.exportSnapshotWithCheckpointFallbackForTesting(
        snapshotPath,
      );

      final snapshotFile = File(snapshotPath);
      expect(await snapshotFile.exists(), isTrue);
      expect(await snapshotFile.length(), greaterThan(0));

      final snapshotDb = await openReadOnlyDatabase(snapshotPath);
      addTearDown(snapshotDb.close);

      final integrity = await snapshotDb.rawQuery('PRAGMA integrity_check');
      expect(integrity.single.values.single, 'ok');
      expect(await snapshotDb.getVersion(), 1);

      final configs = await snapshotDb.query(BackupConfig.table);
      expect(configs, hasLength(1));
      expect(
        configs.single[BackupConfigColumns.schedule.value],
        BackupSchedule.weekly.value,
      );
    },
  );

  test(
    'checkpoint fallback fails and cleans up when WAL cannot be checkpointed',
    () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();
      final db = await databaseHelper.db;
      await db.rawQuery('PRAGMA journal_mode = WAL');
      const now = 1764840000;
      await db.insert(
        BackupConfig.table,
        const BackupConfig(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.monthly,
          backupsOn: false,
          encrypted: false,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      // Hold a read transaction on a separate connection so TRUNCATE checkpoint
      // reports busy != 0 and refuses to copy an incomplete snapshot.
      final reader = await openDatabase(
        db.path,
        readOnly: true,
        singleInstance: false,
      );
      addTearDown(reader.close);
      await reader.execute('BEGIN');
      await reader.query(BackupConfig.table);
      addTearDown(() async {
        try {
          await reader.execute('ROLLBACK');
        } catch (_) {}
      });

      final snapshotPath = join(temporaryDirectory.path, 'busy_fallback.db');
      await expectLater(
        () => databaseHelper.exportSnapshotWithCheckpointFallbackForTesting(
          snapshotPath,
        ),
        throwsStateError,
      );
      expect(await File(snapshotPath).exists(), isFalse);
    },
  );

  test(
    'cardio_goals table, indexes, CRUD, and exercise cascade delete work',
    () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();
      final db = await databaseHelper.db;

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      expect(tables.map((row) => row['name']), contains(CardioGoal.table));

      final cardioGoalIndexes = await db.rawQuery(
        'PRAGMA index_list(${CardioGoal.table})',
      );
      expect(
        cardioGoalIndexes.map((row) => row['name']),
        contains('idx_cardio_goals_exercise_status_start'),
      );
      final cardioCompositeInfo = await db.rawQuery(
        'PRAGMA index_info(idx_cardio_goals_exercise_status_start)',
      );
      expect(cardioCompositeInfo.map((r) => r['name']).toList(), [
        CardioGoalColumns.exerciseId.value,
        CardioGoalColumns.status.value,
        CardioGoalColumns.startDate.value,
        CardioGoalColumns.createdAt.value,
        CardioGoalColumns.id.value,
      ]);
      for (final (name, column) in [
        ('idx_cardio_goal_mode', CardioGoalColumns.mode.value),
        ('idx_cardio_goal_status', CardioGoalColumns.status.value),
        ('idx_cardio_goal_start_date', CardioGoalColumns.startDate.value),
        ('idx_cardio_goal_completed_at', CardioGoalColumns.completedAt.value),
      ]) {
        expect(cardioGoalIndexes.map((row) => row['name']), contains(name));
        final info = await db.rawQuery('PRAGMA index_info($name)');
        expect(info.single['name'], column);
      }

      final exerciseDao = Dao<Exercise>(
        databaseHelper: databaseHelper,
        tableName: Exercise.table,
        fromMap: Exercise.fromMap,
      );
      final cardioGoalDao = Dao<CardioGoal>(
        databaseHelper: databaseHelper,
        tableName: CardioGoal.table,
        fromMap: CardioGoal.fromMap,
      );

      final exerciseId = await exerciseDao.insert(
        Exercise.create(name: 'Running', type: ExerciseType.cardio),
      );

      final goal = CardioGoal.create(
        name: 'Sub-25 5K',
        mode: CardioBaseMode.units,
        targetQuantity: 5,
        targetDurationSecs: 1500,
        exerciseId: exerciseId,
        startDate: 1700000000,
        completedAt: 1700086400,
      );
      await _expectCrud(
        cardioGoalDao,
        goal,
        (id) => goal.copyWith(id: Nullable(id)),
        (id) => goal.copyWith(
          id: Nullable(id),
          name: const Nullable(null),
          mode: CardioBaseMode.time,
          targetQuantity: 10,
          targetDurationSecs: 3000,
          status: ProgressStatus.completed,
          completedAt: const Nullable(null),
        ),
      );

      final cascadedGoalId = await cardioGoalDao.insert(goal);
      expect(await cardioGoalDao.selectOne(cascadedGoalId), isNotNull);
      expect(await exerciseDao.deleteOne(exerciseId), isTrue);
      expect(await cardioGoalDao.selectOne(cascadedGoalId), isNull);
    },
  );

  group('workout_set_exercise_targets schema', () {
    const effectiveFrom = 1764840000;

    Future<
      ({
        int exerciseId,
        int altExerciseId,
        int workoutId,
        int workoutSetId,
        int workoutSetExerciseId,
        Dao<Exercise> exerciseDao,
        Dao<Workout> workoutDao,
        Dao<WorkoutSet> workoutSetDao,
        Dao<WorkoutSetExercise> workoutSetExerciseDao,
        Dao<WorkoutSetExerciseTarget> targetDao,
      })
    >
    seedParents(String suffix) async {
      final exerciseDao = Dao<Exercise>(
        databaseHelper: databaseHelper,
        tableName: Exercise.table,
        fromMap: Exercise.fromMap,
      );
      final workoutDao = Dao<Workout>(
        databaseHelper: databaseHelper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      );
      final workoutSetDao = Dao<WorkoutSet>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSet.table,
        fromMap: WorkoutSet.fromMap,
      );
      final workoutSetExerciseDao = Dao<WorkoutSetExercise>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSetExercise.table,
        fromMap: WorkoutSetExercise.fromMap,
      );
      final targetDao = Dao<WorkoutSetExerciseTarget>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSetExerciseTarget.table,
        fromMap: WorkoutSetExerciseTarget.fromMap,
      );

      final exerciseId = await exerciseDao.insert(
        Exercise.create(
          name: 'Bench Press $suffix',
          type: ExerciseType.strength,
        ),
      );
      final altExerciseId = await exerciseDao.insert(
        Exercise.create(
          name: 'Dumbbell Press $suffix',
          type: ExerciseType.strength,
        ),
      );
      final workoutId = await workoutDao.insert(
        Workout.create(
          name: 'Push $suffix',
          muscleGroups: const {MuscleGroup.push},
          muscles: const TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.triceps},
          ),
          difficulty: Difficulty.intermediate,
        ),
      );
      final workoutSetId = await workoutSetDao.insert(
        WorkoutSet.create(
          position: 1,
          workoutId: workoutId,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          workoutVersion: 1,
        ),
      );
      final workoutSetExerciseId = await workoutSetExerciseDao.insert(
        WorkoutSetExercise.create(
          position: 1,
          workoutId: workoutId,
          workoutVersion: 1,
          workoutSetId: workoutSetId,
          exerciseId: exerciseId,
          minReps: 8,
          maxReps: 12,
        ),
      );
      return (
        exerciseId: exerciseId,
        altExerciseId: altExerciseId,
        workoutId: workoutId,
        workoutSetId: workoutSetId,
        workoutSetExerciseId: workoutSetExerciseId,
        exerciseDao: exerciseDao,
        workoutDao: workoutDao,
        workoutSetDao: workoutSetDao,
        workoutSetExerciseDao: workoutSetExerciseDao,
        targetDao: targetDao,
      );
    }

    test('creates table, expected indexes, query plans without temp B-tree, and supports CRUD', () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();
      final db = await databaseHelper.db;

      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      expect(
        tables.map((row) => row['name']),
        contains(WorkoutSetExerciseTarget.table),
      );

      final targetIndexes = await db.rawQuery(
        'PRAGMA index_list(${WorkoutSetExerciseTarget.table})',
      );
      final indexNames = targetIndexes.map((row) => row['name']).toSet();
      expect(
        indexNames,
        isNot(contains('idx_workout_set_exercise_targets_effective_from')),
      );
      for (final (name, unique, expectedColumns) in [
        (
          'uidx_workout_set_exercise_targets_default',
          1,
          [
            WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value,
            WorkoutSetExerciseTargetColumns.exerciseId.value,
            WorkoutSetExerciseTargetColumns.effectiveFrom.value,
          ],
        ),
        (
          'uidx_workout_set_exercise_targets_set_number',
          1,
          [
            WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value,
            WorkoutSetExerciseTargetColumns.exerciseId.value,
            WorkoutSetExerciseTargetColumns.setNumber.value,
            WorkoutSetExerciseTargetColumns.effectiveFrom.value,
          ],
        ),
        (
          'idx_workout_set_exercise_targets_workout_id_version_scope',
          0,
          [
            WorkoutSetExerciseTargetColumns.workoutId.value,
            WorkoutSetExerciseTargetColumns.workoutVersion.value,
            WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value,
            WorkoutSetExerciseTargetColumns.exerciseId.value,
            WorkoutSetExerciseTargetColumns.setNumber.value,
            WorkoutSetExerciseTargetColumns.effectiveFrom.value,
          ],
        ),
        (
          'idx_workout_set_exercise_targets_set_id',
          0,
          [WorkoutSetExerciseTargetColumns.workoutSetId.value],
        ),
        (
          'idx_workout_set_exercise_targets_set_exercise_effective_from',
          0,
          [
            WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value,
            WorkoutSetExerciseTargetColumns.effectiveFrom.value,
          ],
        ),
        (
          'idx_workout_set_exercise_targets_exercise_id',
          0,
          [WorkoutSetExerciseTargetColumns.exerciseId.value],
        ),
      ]) {
        final idxRow = targetIndexes.singleWhere((row) => row['name'] == name);
        expect(idxRow['unique'], unique);
        final info = await db.rawQuery('PRAGMA index_info($name)');
        expect(info.map((row) => row['name']).toList(), expectedColumns);
      }

      final activePlan = await db.rawQuery('''
          EXPLAIN QUERY PLAN
          SELECT ${WorkoutSetExerciseTargetColumns.id.value},
                 ${WorkoutSetExerciseTargetColumns.workoutId.value},
                 ${WorkoutSetExerciseTargetColumns.workoutVersion.value},
                 ${WorkoutSetExerciseTargetColumns.workoutSetId.value},
                 ${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value},
                 ${WorkoutSetExerciseTargetColumns.exerciseId.value},
                 ${WorkoutSetExerciseTargetColumns.setNumber.value},
                 ${WorkoutSetExerciseTargetColumns.targetReps.value},
                 ${WorkoutSetExerciseTargetColumns.targetWeight.value},
                 MAX(${WorkoutSetExerciseTargetColumns.effectiveFrom.value}) AS ${WorkoutSetExerciseTargetColumns.effectiveFrom.value},
                 ${WorkoutSetExerciseTargetColumns.createdBy.value},
                 ${WorkoutSetExerciseTargetColumns.createdAt.value},
                 ${WorkoutSetExerciseTargetColumns.updatedAt.value}
          FROM ${WorkoutSetExerciseTarget.table}
          WHERE ${WorkoutSetExerciseTargetColumns.workoutId.value} = 1
            AND ${WorkoutSetExerciseTargetColumns.workoutVersion.value} = 1
            AND ${WorkoutSetExerciseTargetColumns.effectiveFrom.value} <= 1764840000
          GROUP BY ${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value},
                   ${WorkoutSetExerciseTargetColumns.exerciseId.value},
                   ${WorkoutSetExerciseTargetColumns.setNumber.value}
        ''');
      final activeDetails = activePlan
          .map((row) => row['detail'] as String)
          .join('\n');
      expect(
        activeDetails,
        contains('idx_workout_set_exercise_targets_workout_id_version_scope'),
      );
      expect(activeDetails, isNot(contains('TEMP B-TREE')));

      final historyPlan = await db.rawQuery('''
          EXPLAIN QUERY PLAN
          SELECT *
          FROM ${WorkoutSetExerciseTarget.table}
          WHERE ${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value} = 1
          ORDER BY ${WorkoutSetExerciseTargetColumns.effectiveFrom.value} DESC,
                   ${WorkoutSetExerciseTargetColumns.id.value} DESC
        ''');
      final historyDetails = historyPlan
          .map((row) => row['detail'] as String)
          .join('\n');
      expect(
        historyDetails,
        contains(
          'idx_workout_set_exercise_targets_set_exercise_effective_from',
        ),
      );
      expect(historyDetails, isNot(contains('TEMP B-TREE')));

      final parents = await seedParents('CRUD');
      final initialTarget = WorkoutSetExerciseTarget.create(
        workoutId: parents.workoutId,
        workoutVersion: 1,
        workoutSetId: parents.workoutSetId,
        workoutSetExerciseId: parents.workoutSetExerciseId,
        exerciseId: parents.exerciseId,
        setNumber: 1,
        targetReps: 10,
        targetWeight: 80000,
        effectiveFrom: effectiveFrom,
      );

      await _expectCrud(
        parents.targetDao,
        initialTarget,
        (id) => initialTarget.copyWith(id: Nullable(id)),
        (id) => initialTarget.copyWith(
          id: Nullable(id),
          setNumber: const Nullable(null),
          targetReps: const Nullable(12),
          targetWeight: const Nullable(85000),
        ),
      );
    });

    test('enforces partial unique indexes and CHECK constraints', () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();
      final db = await databaseHelper.db;
      final parents = await seedParents('Constraints');

      final defaultTargetId = await parents.targetDao.insert(
        WorkoutSetExerciseTarget.create(
          workoutId: parents.workoutId,
          workoutVersion: 1,
          workoutSetId: parents.workoutSetId,
          workoutSetExerciseId: parents.workoutSetExerciseId,
          exerciseId: parents.exerciseId,
          targetReps: 10,
          targetWeight: 80000,
          effectiveFrom: effectiveFrom,
        ),
      );
      expect(defaultTargetId, greaterThan(0));

      await expectLater(
        () => db.insert(
          WorkoutSetExerciseTarget.table,
          WorkoutSetExerciseTarget.create(
            workoutId: parents.workoutId,
            workoutVersion: 1,
            workoutSetId: parents.workoutSetId,
            workoutSetExerciseId: parents.workoutSetExerciseId,
            exerciseId: parents.exerciseId,
            targetReps: 12,
            targetWeight: 82500,
            effectiveFrom: effectiveFrom,
          ).toMap(),
        ),
        throwsA(isA<DatabaseException>()),
      );

      final setOneId = await parents.targetDao.insert(
        WorkoutSetExerciseTarget.create(
          workoutId: parents.workoutId,
          workoutVersion: 1,
          workoutSetId: parents.workoutSetId,
          workoutSetExerciseId: parents.workoutSetExerciseId,
          exerciseId: parents.exerciseId,
          setNumber: 1,
          targetReps: 8,
          targetWeight: 90000,
          effectiveFrom: effectiveFrom,
        ),
      );
      expect(setOneId, greaterThan(0));

      await expectLater(
        () => db.insert(
          WorkoutSetExerciseTarget.table,
          WorkoutSetExerciseTarget.create(
            workoutId: parents.workoutId,
            workoutVersion: 1,
            workoutSetId: parents.workoutSetId,
            workoutSetExerciseId: parents.workoutSetExerciseId,
            exerciseId: parents.exerciseId,
            setNumber: 1,
            targetReps: 6,
            targetWeight: 95000,
            effectiveFrom: effectiveFrom,
          ).toMap(),
        ),
        throwsA(isA<DatabaseException>()),
      );

      expect(
        await parents.targetDao.insert(
          WorkoutSetExerciseTarget.create(
            workoutId: parents.workoutId,
            workoutVersion: 1,
            workoutSetId: parents.workoutSetId,
            workoutSetExerciseId: parents.workoutSetExerciseId,
            exerciseId: parents.exerciseId,
            setNumber: 1,
            targetReps: 8,
            targetWeight: 92500,
            effectiveFrom: effectiveFrom + 604800,
          ),
        ),
        greaterThan(0),
      );

      expect(
        await parents.targetDao.insert(
          WorkoutSetExerciseTarget.create(
            workoutId: parents.workoutId,
            workoutVersion: 1,
            workoutSetId: parents.workoutSetId,
            workoutSetExerciseId: parents.workoutSetExerciseId,
            exerciseId: parents.altExerciseId,
            setNumber: 1,
            targetReps: 10,
            targetWeight: 0,
            effectiveFrom: effectiveFrom,
          ),
        ),
        greaterThan(0),
      );

      // Effective-dated cleared row (NULL, NULL) is valid under CHECK constraint.
      expect(
        await parents.targetDao.insert(
          WorkoutSetExerciseTarget.clear(
            workoutId: parents.workoutId,
            workoutVersion: 1,
            workoutSetId: parents.workoutSetId,
            workoutSetExerciseId: parents.workoutSetExerciseId,
            exerciseId: parents.altExerciseId,
            setNumber: 1,
            effectiveFrom: effectiveFrom + 60,
          ),
        ),
        greaterThan(0),
      );

      // Partial null pairs (NULL, 0) and (10, NULL) must be rejected by CHECK.
      for (final invalidMap in [
        WorkoutSetExerciseTarget.create(
          workoutId: parents.workoutId,
          workoutVersion: 1,
          workoutSetId: parents.workoutSetId,
          workoutSetExerciseId: parents.workoutSetExerciseId,
          exerciseId: parents.exerciseId,
          targetReps: 10,
          targetWeight: 0,
          effectiveFrom: effectiveFrom + 20,
        ).toMap()..[WorkoutSetExerciseTargetColumns.targetReps.value] = null,
        WorkoutSetExerciseTarget.create(
          workoutId: parents.workoutId,
          workoutVersion: 1,
          workoutSetId: parents.workoutSetId,
          workoutSetExerciseId: parents.workoutSetExerciseId,
          exerciseId: parents.exerciseId,
          targetReps: 10,
          targetWeight: 0,
          effectiveFrom: effectiveFrom + 30,
        ).toMap()..[WorkoutSetExerciseTargetColumns.targetWeight.value] = null,
      ]) {
        await expectLater(
          () => db.insert(WorkoutSetExerciseTarget.table, invalidMap),
          throwsA(isA<DatabaseException>()),
        );
      }

      for (final invalidTarget in [
        WorkoutSetExerciseTarget.create(
          workoutId: parents.workoutId,
          workoutVersion: 1,
          workoutSetId: parents.workoutSetId,
          workoutSetExerciseId: parents.workoutSetExerciseId,
          exerciseId: parents.exerciseId,
          setNumber: 0,
          targetReps: 8,
          targetWeight: 50000,
          effectiveFrom: effectiveFrom + 10,
        ),
        WorkoutSetExerciseTarget.create(
          workoutId: parents.workoutId,
          workoutVersion: 1,
          workoutSetId: parents.workoutSetId,
          workoutSetExerciseId: parents.workoutSetExerciseId,
          exerciseId: parents.exerciseId,
          targetReps: 0,
          targetWeight: 50000,
          effectiveFrom: effectiveFrom + 20,
        ),
        WorkoutSetExerciseTarget.create(
          workoutId: parents.workoutId,
          workoutVersion: 1,
          workoutSetId: parents.workoutSetId,
          workoutSetExerciseId: parents.workoutSetExerciseId,
          exerciseId: parents.exerciseId,
          targetReps: 8,
          targetWeight: -1,
          effectiveFrom: effectiveFrom + 30,
        ),
        WorkoutSetExerciseTarget.create(
          workoutId: parents.workoutId,
          workoutVersion: 1,
          workoutSetId: parents.workoutSetId,
          workoutSetExerciseId: parents.workoutSetExerciseId,
          exerciseId: parents.exerciseId,
          targetReps: 8,
          targetWeight: 50000,
          effectiveFrom: -1,
        ),
      ]) {
        await expectLater(
          () =>
              db.insert(WorkoutSetExerciseTarget.table, invalidTarget.toMap()),
          throwsA(isA<DatabaseException>()),
        );
      }
    });

    test('cascades deletes from workout_set_exercises, workout_sets, workouts, and exercises', () async {
      await databaseHelper.useIntegrationTestDatabaseForTesting();

      final setExParents = await seedParents('SetExCascade');
      final setExTargetId = await setExParents.targetDao.insert(
        WorkoutSetExerciseTarget.create(
          workoutId: setExParents.workoutId,
          workoutVersion: 1,
          workoutSetId: setExParents.workoutSetId,
          workoutSetExerciseId: setExParents.workoutSetExerciseId,
          exerciseId: setExParents.exerciseId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: effectiveFrom,
        ),
      );
      expect(await setExParents.targetDao.selectOne(setExTargetId), isNotNull);
      expect(
        await setExParents.workoutSetExerciseDao.deleteOne(
          setExParents.workoutSetExerciseId,
        ),
        isTrue,
      );
      expect(await setExParents.targetDao.selectOne(setExTargetId), isNull);

      final setParents = await seedParents('SetCascade');
      final setTargetId = await setParents.targetDao.insert(
        WorkoutSetExerciseTarget.create(
          workoutId: setParents.workoutId,
          workoutVersion: 1,
          workoutSetId: setParents.workoutSetId,
          workoutSetExerciseId: setParents.workoutSetExerciseId,
          exerciseId: setParents.exerciseId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: effectiveFrom,
        ),
      );
      expect(
        await setParents.workoutSetDao.deleteOne(setParents.workoutSetId),
        isTrue,
      );
      expect(await setParents.targetDao.selectOne(setTargetId), isNull);

      final workoutParents = await seedParents('WorkoutCascade');
      final workoutTargetId = await workoutParents.targetDao.insert(
        WorkoutSetExerciseTarget.create(
          workoutId: workoutParents.workoutId,
          workoutVersion: 1,
          workoutSetId: workoutParents.workoutSetId,
          workoutSetExerciseId: workoutParents.workoutSetExerciseId,
          exerciseId: workoutParents.exerciseId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: effectiveFrom,
        ),
      );
      expect(
        await workoutParents.workoutDao.deleteOne(workoutParents.workoutId),
        isTrue,
      );
      expect(await workoutParents.targetDao.selectOne(workoutTargetId), isNull);

      final exerciseParents = await seedParents('ExerciseCascade');
      final exerciseTargetId = await exerciseParents.targetDao.insert(
        WorkoutSetExerciseTarget.create(
          workoutId: exerciseParents.workoutId,
          workoutVersion: 1,
          workoutSetId: exerciseParents.workoutSetId,
          workoutSetExerciseId: exerciseParents.workoutSetExerciseId,
          exerciseId: exerciseParents.exerciseId,
          targetReps: 10,
          targetWeight: 60000,
          effectiveFrom: effectiveFrom,
        ),
      );
      expect(
        await exerciseParents.exerciseDao.deleteOne(exerciseParents.exerciseId),
        isTrue,
      );
      expect(
        await exerciseParents.targetDao.selectOne(exerciseTargetId),
        isNull,
      );
    });
  });
}

Future<void> _expectCrud<T extends Model>(
  Dao<T> dao,
  T initial,
  T Function(int) inserted,
  T Function(int) updated,
) async {
  final id = await dao.insert(initial);
  expect(id, greaterThan(0));
  expect(await dao.selectOne(id), inserted(id));
  expect(await dao.update(updated(id)), isTrue);
  expect(await dao.selectOne(id), updated(id));
  expect(await dao.deleteOne(id), isTrue);
  expect(await dao.selectOne(id), isNull);
}
