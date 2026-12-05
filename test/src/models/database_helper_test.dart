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
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/dao.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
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
        ('idx_backups_provider', BackupColumns.provider.value),
        ('idx_backups_started_at', BackupColumns.startedAt.value),
        ('idx_backups_backup_config_id', BackupColumns.backupConfigId.value),
        ('idx_backups_backup_passkey_id', BackupColumns.backupPasskeyId.value),
      ]) {
        expect(backupIndexes.map((row) => row['name']), contains(name));
        final info = await db.rawQuery('PRAGMA index_info($name)');
        expect(info.single['name'], column);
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
        passkey: r'$2b$10$test-hash',
        salt: 'AAECAwQFBgcICQoLDA0ODw==',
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
          salt: 'Dw4NDAsKCQgHBgUEAwIBAA==',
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
      for (final (name, column) in [
        ('idx_cardio_goal_exercise_id', CardioGoalColumns.exerciseId.value),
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

  test('exercise_records, strength_exercise_records, and cardio_exercise_records tables, indexes, CRUD, and cascades work', () async {
    await databaseHelper.useIntegrationTestDatabaseForTesting();
    final db = await databaseHelper.db;

    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    expect(
      tables.map((row) => row['name']),
      containsAll([
        ExerciseRecord.table,
        StrengthExerciseRecord.table,
        CardioExerciseRecord.table,
      ]),
    );

    final recordIndexes = await db.rawQuery(
      'PRAGMA index_list(${ExerciseRecord.table})',
    );
    for (final (name, column) in [
      (
        'idx_exercise_records_exercise_id',
        ExerciseRecordColumns.exerciseId.value,
      ),
      ('idx_exercise_records_type', ExerciseRecordColumns.type.value),
    ]) {
      expect(recordIndexes.map((row) => row['name']), contains(name));
      final info = await db.rawQuery('PRAGMA index_info($name)');
      expect(info.single['name'], column);
    }

    final strengthIndexes = await db.rawQuery(
      'PRAGMA index_list(${StrengthExerciseRecord.table})',
    );
    expect(
      strengthIndexes.singleWhere(
        (row) =>
            row['name'] == 'uidx_strength_exercise_records_exercise_record_id',
      )['unique'],
      1,
    );

    final cardioIndexes = await db.rawQuery(
      'PRAGMA index_list(${CardioExerciseRecord.table})',
    );
    expect(
      cardioIndexes.singleWhere(
        (row) =>
            row['name'] == 'uidx_cardio_exercise_records_exercise_record_id',
      )['unique'],
      1,
    );
    expect(
      cardioIndexes.map((row) => row['name']),
      contains('idx_cardio_exercise_records_mode'),
    );

    final exerciseDao = Dao<Exercise>(
      databaseHelper: databaseHelper,
      tableName: Exercise.table,
      fromMap: Exercise.fromMap,
    );
    final recordDao = Dao<ExerciseRecord>(
      databaseHelper: databaseHelper,
      tableName: ExerciseRecord.table,
      fromMap: ExerciseRecord.fromMap,
    );
    final strengthRecordDao = Dao<StrengthExerciseRecord>(
      databaseHelper: databaseHelper,
      tableName: StrengthExerciseRecord.table,
      fromMap: StrengthExerciseRecord.fromMap,
    );
    final cardioRecordDao = Dao<CardioExerciseRecord>(
      databaseHelper: databaseHelper,
      tableName: CardioExerciseRecord.table,
      fromMap: CardioExerciseRecord.fromMap,
    );

    final strengthExerciseId = await exerciseDao.insert(
      Exercise.create(name: 'Squat', type: ExerciseType.strength),
    );
    final cardioExerciseId = await exerciseDao.insert(
      Exercise.create(name: 'Cycling', type: ExerciseType.cardio),
    );

    final strengthBaseId = await recordDao.insert(
      ExerciseRecord.create(
        exerciseId: strengthExerciseId,
        type: ExerciseType.strength,
        recordDate: 1700000000,
      ),
    );
    final strengthSubtype = StrengthExerciseRecord.create(
      exerciseRecordId: strengthBaseId,
      weight: 100000,
      reps: 5,
    );
    await _expectCrud(
      strengthRecordDao,
      strengthSubtype,
      (id) => strengthSubtype.copyWith(id: Nullable(id)),
      (id) =>
          strengthSubtype.copyWith(id: Nullable(id), weight: 110000, reps: 6),
    );

    final cascadedStrengthSubtypeId = await strengthRecordDao.insert(
      strengthSubtype,
    );
    expect(
      await strengthRecordDao.selectOne(cascadedStrengthSubtypeId),
      isNotNull,
    );
    expect(await recordDao.deleteOne(strengthBaseId), isTrue);
    expect(
      await strengthRecordDao.selectOne(cascadedStrengthSubtypeId),
      isNull,
    );

    final cardioBaseId = await recordDao.insert(
      ExerciseRecord.create(
        exerciseId: cardioExerciseId,
        type: ExerciseType.cardio,
        recordDate: 1700000000,
      ),
    );
    final cardioSubtype = CardioExerciseRecord.create(
      exerciseRecordId: cardioBaseId,
      mode: CardioBaseMode.units,
      quantity: 10,
      durationSecs: 1800,
    );
    await _expectCrud(
      cardioRecordDao,
      cardioSubtype,
      (id) => cardioSubtype.copyWith(id: Nullable(id)),
      (id) => cardioSubtype.copyWith(
        id: Nullable(id),
        mode: CardioBaseMode.time,
        quantity: 12,
        durationSecs: 2400,
      ),
    );

    final cascadedCardioSubtypeId = await cardioRecordDao.insert(cardioSubtype);
    expect(await cardioRecordDao.selectOne(cascadedCardioSubtypeId), isNotNull);
    expect(await exerciseDao.deleteOne(cardioExerciseId), isTrue);
    expect(await recordDao.selectOne(cardioBaseId), isNull);
    expect(await cardioRecordDao.selectOne(cascadedCardioSubtypeId), isNull);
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
