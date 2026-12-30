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

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/sqlite/backup_config_model.dart';
import '../../models/sqlite/backup_model.dart';
import '../../models/sqlite/backup_passkeys_model.dart';
import '../../models/sqlite/cardio_exercise_model.dart';
import '../../models/sqlite/cardio_exercise_record_model.dart';
import '../../models/sqlite/cardio_goal_model.dart';
import '../../models/sqlite/daily_nutrition_log_model.dart';
import '../../models/sqlite/day_macro_goal_model.dart';
import '../../models/sqlite/editor_draft_model.dart';
import '../../models/sqlite/equipment_model.dart';
import '../../models/sqlite/exercise_equipment_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/exercise_record_model.dart';
import '../../models/sqlite/food_model.dart';
import '../../models/sqlite/food_portion_model.dart';
import '../../models/sqlite/meal_log_item_model.dart';
import '../../models/sqlite/meal_log_model.dart';
import '../../models/sqlite/migration_model.dart';
import '../../models/sqlite/profile_model.dart';
import '../../models/sqlite/recipe_item_model.dart';
import '../../models/sqlite/recipe_model.dart';
import '../../models/sqlite/reminders_config_model.dart';
import '../../models/sqlite/seed_pack_model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../models/sqlite/strength_goal_model.dart';
import '../../models/sqlite/system_model.dart';
import '../../models/sqlite/week_macro_goal_model.dart';
import '../../models/sqlite/weight_goal_model.dart';
import '../../models/sqlite/weight_record_model.dart';
import '../../models/sqlite/workout_cardio_set_exercise_model.dart';
import '../../models/sqlite/workout_cardio_set_exercise_record_model.dart';
import '../../models/sqlite/workout_cardio_set_model.dart';
import '../../models/sqlite/workout_cardio_set_record_model.dart';
import '../../models/sqlite/workout_model.dart';

import '../../models/sqlite/workout_plan_day_model.dart';
import '../../models/sqlite/workout_plan_day_record_model.dart';
import '../../models/sqlite/workout_plan_model.dart';
import '../../models/sqlite/workout_plan_record_model.dart';
import '../../models/sqlite/workout_plan_week_model.dart';
import '../../models/sqlite/workout_plan_week_record_model.dart';
import '../../models/sqlite/workout_plan_workout_model.dart';
import '../../models/sqlite/workout_plan_workout_record_model.dart';
import '../../models/sqlite/workout_record_model.dart';
import '../../models/sqlite/workout_set_exercise_model.dart';
import '../../models/sqlite/workout_set_exercise_option_model.dart';
import '../../models/sqlite/workout_set_exercise_record_model.dart';
import '../../models/sqlite/workout_set_exercise_target_model.dart';
import '../../models/sqlite/workout_set_model.dart';
import '../../models/sqlite/workout_set_record_model.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import 'database_migration.dart';

const String _productionDatabaseName = "app.db";
const String _integrationTestDatabaseName = "integration_test.db";
const int _databaseVersion = 1;
const String _initialSchemaMigrationName = "initial_schema";
const List<DatabaseMigration> _defaultMigrations = [];

final class _ActiveTransactionToken {
  final DatabaseHelper helper;
  bool isActive = true;

  _ActiveTransactionToken(this.helper);
}

final class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._();
  static final Object _activeTxZoneKey = Object();
  static final Logger _logger = Logger('Database');

  factory DatabaseHelper() => _instance;
  static Database? _db;
  static Future<Database>? _initFuture;
  Set<_ActiveTransactionToken>? _activeTokens;
  String _databaseName = _productionDatabaseName;
  int _targetVersion = _databaseVersion;
  bool _supportsUpsert = false;
  bool _supportsWindowFunctions = false;
  bool _supportsInsertReturning = false;
  List<DatabaseMigration> _registeredMigrations = _defaultMigrations;
  MigrationStepCallback? _onCreateExtraStepForTesting;

  DatabaseHelper._();

  bool get supportsUpsert => _supportsUpsert;
  bool get supportsWindowFunctions => _supportsWindowFunctions;
  bool get supportsInsertReturning => _supportsInsertReturning;

  bool isManagedDatabase(Database candidate) => identical(candidate, _db);

  bool get _isInActiveTransaction {
    final token = Zone.current[_activeTxZoneKey];
    return token is _ActiveTransactionToken &&
        token.isActive &&
        identical(token.helper, this);
  }

  void assertNotInActiveTransaction() {
    assert(() {
      if (_isInActiveTransaction) {
        const message =
            'SQLite deadlock prevented: database operation attempted without trx '
            'inside an active transaction.';
        _logger.severe(message);
        throw StateError(message);
      }
      return true;
    }());
  }

  Future<R> runWithActiveTransactionZone<R>(Future<R> Function() body) =>
      _runInTransactionZone(body, allowReentry: false);

  Future<R> runWithActiveTransactionZoneIfNeeded<R>(
    Future<R> Function() body,
  ) => _runInTransactionZone(body, allowReentry: true);

  Future<R> _runInTransactionZone<R>(
    Future<R> Function() body, {
    required bool allowReentry,
  }) {
    var assertsEnabled = false;
    assert(() {
      assertsEnabled = true;
      return true;
    }());
    if (!assertsEnabled) return body();
    if (allowReentry && _isInActiveTransaction) return body();
    return _runWithActiveTransactionZoneDebug(body);
  }

  Future<R> _runWithActiveTransactionZoneDebug<R>(
    Future<R> Function() body,
  ) async {
    assertNotInActiveTransaction();
    final token = _ActiveTransactionToken(this);
    (_activeTokens ??= {}).add(token);
    try {
      return await runZoned(body, zoneValues: {_activeTxZoneKey: token});
    } finally {
      token.isActive = false;
      _activeTokens?.remove(token);
    }
  }

  void _clearActiveTokens() {
    final tokens = _activeTokens;
    if (tokens != null) {
      for (final token in tokens) {
        token.isActive = false;
      }
      tokens.clear();
      _activeTokens = null;
    }
  }

  void disableInsertReturning() {
    if (_supportsInsertReturning) {
      _logger.warning(
        'Disabling SQLite INSERT ... RETURNING support; falling back to batched inserts',
      );
    }
    _supportsInsertReturning = false;
  }

  @visibleForTesting
  void disableInsertReturningForTesting() {
    _supportsInsertReturning = false;
  }

  @visibleForTesting
  void disableWindowFunctionsForTesting() {
    _supportsWindowFunctions = false;
  }

  @visibleForTesting
  void disableUpsertForTesting() {
    _supportsUpsert = false;
  }

  static String? _scalarString(List<Map<String, Object?>> rows) {
    if (rows.isEmpty || rows.first.isEmpty) return null;
    return rows.first.values.first?.toString();
  }

  void _resetCapabilities() {
    _supportsUpsert = false;
    _supportsWindowFunctions = false;
    _supportsInsertReturning = false;
  }

  static bool _isSqliteAtLeast(String? version, int minMajor, int minMinor) {
    if (version == null || version.isEmpty) return false;
    final parts = version.split('.');
    if (parts.length < 2) return false;
    final major = int.tryParse(parts[0]);
    final minor = int.tryParse(parts[1]);
    if (major == null || minor == null) return false;
    return major > minMajor || (major == minMajor && minor >= minMinor);
  }

  Future<Database> get db {
    assertNotInActiveTransaction();
    if (_db != null) {
      return Future.value(_db!);
    }

    if (_initFuture != null) {
      return _initFuture!;
    }

    final future = _initDb()
        .then((database) {
          _db = database;
          return database;
        })
        .whenComplete(() {
          _initFuture = null;
        });
    _initFuture = future;
    return future;
  }

  Future<void> initialize() async {
    await db;
  }

  Future<void> exportSnapshotTo(String destinationPath) async {
    final trimmedPath = destinationPath.trim();
    if (trimmedPath.isEmpty) {
      throw ArgumentError.value(
        destinationPath,
        'destinationPath',
        'Snapshot destination path must not be empty.',
      );
    }

    final destinationFile = File(trimmedPath);
    if (await destinationFile.exists()) {
      throw StateError(
        'Snapshot destination file already exists: $trimmedPath',
      );
    }

    final Stopwatch? stopwatch = _logger.isLoggable(Level.SEVERE)
        ? (Stopwatch()..start())
        : null;
    final String? fileName = _logger.isLoggable(Level.SEVERE)
        ? basename(trimmedPath)
        : null;
    if (fileName != null) {
      _logger.info(() => 'Exporting database snapshot: file=$fileName');
    }

    final database = await db;
    try {
      var method = 'vacuum_into';
      try {
        await database.execute('VACUUM INTO ?', [trimmedPath]);
      } on DatabaseException catch (e, st) {
        if (!e.toString().toLowerCase().contains('near "into"')) {
          rethrow;
        }
        _logger.warning(
          'VACUUM INTO unsupported by SQLite runtime; falling back to WAL checkpoint copy',
          e,
          st,
        );
        await _deleteFileIfExists(destinationFile);
        await _copyDatabaseWithCheckpoint(database, destinationFile);
        method = 'wal_checkpoint_copy';
      }
      stopwatch?.stop();
      if (fileName != null) {
        _logger.info(
          () =>
              'Exported database snapshot: file=$fileName method=$method durationMs=${stopwatch?.elapsedMilliseconds ?? 0}',
        );
      }
    } catch (e, st) {
      stopwatch?.stop();
      if (fileName != null) {
        _logger.severe(
          'Database snapshot export failed: file=$fileName after ${stopwatch?.elapsedMilliseconds ?? 0}ms',
          e,
          st,
        );
      }
      await _deleteFileIfExists(destinationFile);
      rethrow;
    }
  }

  @visibleForTesting
  Future<void> exportSnapshotWithCheckpointFallbackForTesting(
    String destinationPath,
  ) async {
    final trimmedPath = destinationPath.trim();
    if (trimmedPath.isEmpty) {
      throw ArgumentError.value(
        destinationPath,
        'destinationPath',
        'Snapshot destination path must not be empty.',
      );
    }

    final destinationFile = File(trimmedPath);
    if (await destinationFile.exists()) {
      throw StateError(
        'Snapshot destination file already exists: $trimmedPath',
      );
    }

    final database = await db;
    try {
      await _copyDatabaseWithCheckpoint(database, destinationFile);
    } catch (_) {
      await _deleteFileIfExists(destinationFile);
      rethrow;
    }
  }

  Future<void> _copyDatabaseWithCheckpoint(
    Database database,
    File destinationFile,
  ) async {
    const maxAttempts = 3;
    final walFile = File('${database.path}-wal');
    final Stopwatch? stopwatch = _logger.isLoggable(Level.INFO)
        ? (Stopwatch()..start())
        : null;

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final checkpointRows = await database.rawQuery(
        'PRAGMA wal_checkpoint(TRUNCATE)',
      );
      if (checkpointRows.isEmpty) {
        throw StateError('WAL checkpoint returned no status rows.');
      }

      final status = checkpointRows.first;
      final busy = (status['busy'] as num?)?.toInt() ?? 1;
      final log = (status['log'] as num?)?.toInt() ?? -1;
      final checkpointed = (status['checkpointed'] as num?)?.toInt() ?? -1;
      final hasUncheckpointedFrames =
          busy != 0 || (log >= 0 && checkpointed != log);

      if (hasUncheckpointedFrames) {
        if (attempt == maxAttempts) {
          _logger.severe(
            () =>
                'WAL checkpoint failed after $maxAttempts attempts (busy=$busy log=$log checkpointed=$checkpointed)',
          );
          throw StateError(
            'Unable to checkpoint SQLite WAL before snapshot copy '
            '(busy=$busy, log=$log, checkpointed=$checkpointed).',
          );
        }
        _logger.warning(
          () =>
              'WAL checkpoint incomplete; retrying snapshot copy (attempt=$attempt/$maxAttempts busy=$busy log=$log checkpointed=$checkpointed)',
        );
        continue;
      }

      var copied = false;
      await database.transaction(
        (txn) => runWithActiveTransactionZone(() async {
          // Hold a transaction on the database connection to serialize writers
          // while verifying no WAL frames were appended before copying.
          await txn.rawQuery('SELECT 1');
          if (await walFile.exists() && await walFile.length() > 0) {
            return;
          }
          await File(database.path).copy(destinationFile.path);
          copied = true;
        }),
      );

      if (copied) {
        final copyDb = await openDatabase(
          destinationFile.path,
          singleInstance: false,
        );
        try {
          await copyDb.execute('PRAGMA journal_mode = DELETE');
        } finally {
          await copyDb.close();
        }
        stopwatch?.stop();
        _logger.info(
          () =>
              'WAL checkpoint snapshot copy succeeded (attempt=$attempt/$maxAttempts durationMs=${stopwatch?.elapsedMilliseconds ?? 0})',
        );
        return;
      }

      if (attempt < maxAttempts) {
        _logger.warning(
          () =>
              'WAL frames detected during snapshot copy; retrying (attempt=$attempt/$maxAttempts)',
        );
      }
      await _deleteFileIfExists(destinationFile);
    }

    _logger.severe(
      'Unable to obtain clean SQLite snapshot after $maxAttempts attempts',
    );
    throw StateError(
      'Unable to obtain a clean SQLite snapshot without pending WAL writes.',
    );
  }

  Future<void> _deleteFileIfExists(File file) async {
    if (await file.exists()) {
      try {
        await file.delete();
      } catch (e, st) {
        _logger.warning(
          'Failed to clean up partial snapshot file: ${basename(file.path)}',
          e,
          st,
        );
      }
    }
  }

  Future<List<Migration>> getMigrations() async {
    final database = await db;
    final rows = await database.query(
      Migration.table,
      orderBy: MigrationColumns.id.orderAsc,
    );
    return rows.map(Migration.fromMap).toList();
  }

  Future<void> rollbackTo(int targetVersion) async {
    final database = await db;
    final int currentVersion = await database.getVersion();
    if (targetVersion < 1 || targetVersion >= currentVersion) {
      _logger.warning(
        'Invalid rollback target requested: v$currentVersion -> v$targetVersion',
      );
      throw ArgumentError.value(
        targetVersion,
        'targetVersion',
        'Target rollback version must be between 1 and ${currentVersion - 1} '
            '(current version is $currentVersion).',
      );
    }

    _logger.info(
      'Database rollback requested: v$currentVersion -> v$targetVersion',
    );
    await _onDowngrade(database, currentVersion, targetVersion);
  }

  Future<void> resetForTesting({bool resetMigrations = true}) async {
    assertNotInActiveTransaction();
    try {
      final pendingInit = _initFuture;
      if (pendingInit != null) {
        try {
          await pendingInit;
        } catch (_) {}
        _initFuture = null;
      }

      if (resetMigrations) {
        _targetVersion = _databaseVersion;
        _registeredMigrations = _defaultMigrations;
        _onCreateExtraStepForTesting = null;
      }

      _resetCapabilities();
      if (_db == null) {
        return;
      }

      try {
        await _db!.close();
      } finally {
        _db = null;
        _resetCapabilities();
      }
    } finally {
      _clearActiveTokens();
    }
  }

  @visibleForTesting
  void configureMigrationsForTesting({
    int? targetVersion,
    List<DatabaseMigration>? migrations,
    MigrationStepCallback? onCreateExtraStep,
  }) {
    if (targetVersion != null) {
      if (targetVersion < 1) {
        throw ArgumentError.value(
          targetVersion,
          'targetVersion',
          'Database targetVersion must be >= 1.',
        );
      }
      _targetVersion = targetVersion;
    }
    if (migrations != null) {
      _registeredMigrations = List<DatabaseMigration>.unmodifiable(migrations);
    }
    _onCreateExtraStepForTesting = onCreateExtraStep;
  }

  @visibleForTesting
  Future<void> useIntegrationTestDatabaseForTesting() async {
    await resetForTesting();
    _databaseName = _integrationTestDatabaseName;
  }

  @visibleForTesting
  Future<void> useProductionDatabaseForTesting() async {
    await resetForTesting();
    _databaseName = _productionDatabaseName;
  }

  @visibleForTesting
  Future<void> deleteIntegrationTestDatabaseForTesting() async {
    if (_databaseName != _integrationTestDatabaseName) {
      throw StateError(
        'Refusing to delete a database unless the integration-test database '
        'is selected.',
      );
    }
    await resetForTesting();
    final path = join(await getDatabasesPath(), _integrationTestDatabaseName);
    await deleteDatabase(path);
  }

  Future<Database> _initDb() async {
    final Stopwatch? stopwatch = _logger.isLoggable(Level.SEVERE)
        ? (Stopwatch()..start())
        : null;
    try {
      final String path = join(await getDatabasesPath(), _databaseName);
      _logger.info(
        () =>
            'Opening database: name=$_databaseName targetVersion=$_targetVersion',
      );
      _logger.fine(() => 'Database path: $path');

      final db = await openDatabase(
        path,
        onConfigure: _onConfigure,
        onOpen: _onOpen,
      );
      stopwatch?.stop();
      _logger.info(
        () =>
            'Opened database: name=$_databaseName durationMs=${stopwatch?.elapsedMilliseconds ?? 0}',
      );
      return db;
    } catch (e, st) {
      stopwatch?.stop();
      _resetCapabilities();
      _logger.severe(
        () =>
            'Failed to open database: name=$_databaseName after ${stopwatch?.elapsedMilliseconds ?? 0}ms',
        e,
        st,
      );
      rethrow;
    }
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');

    Future<void> runOptionalPragma(String sql) async {
      try {
        await db.execute(sql);
      } catch (e, st) {
        _logger.warning('Optional SQLite pragma failed: $sql', e, st);
      }
    }

    try {
      await db.rawQuery('PRAGMA busy_timeout = 5000');
    } catch (e, st) {
      _logger.warning(
        'Optional SQLite pragma failed: PRAGMA busy_timeout = 5000',
        e,
        st,
      );
    }
    String? journalMode;
    try {
      final modeRows = await db.rawQuery('PRAGMA journal_mode = WAL');
      final mode = _scalarString(modeRows)?.toLowerCase();
      journalMode = mode;
      if (mode == 'wal') {
        await runOptionalPragma('PRAGMA synchronous = NORMAL');
      } else {
        _logger.warning(
          () =>
              'Requested SQLite WAL journal mode but received mode=${mode ?? 'unknown'}',
        );
      }
    } catch (e, st) {
      _logger.warning('Optional WAL mode configuration failed', e, st);
    }
    await runOptionalPragma('PRAGMA temp_store = MEMORY');
    await runOptionalPragma('PRAGMA cache_size = -8000');

    try {
      final versionRows = await db.rawQuery('SELECT sqlite_version()');
      final versionStr = _scalarString(versionRows);
      _supportsUpsert = _isSqliteAtLeast(versionStr, 3, 24);
      _supportsWindowFunctions = _isSqliteAtLeast(versionStr, 3, 25);
      _supportsInsertReturning = _isSqliteAtLeast(versionStr, 3, 35);
      _logger.info(
        () =>
            'SQLite configured: version=${versionStr ?? 'unknown'} '
            'journalMode=${journalMode ?? 'unknown'} '
            'upsert=$_supportsUpsert '
            'windowFunctions=$_supportsWindowFunctions '
            'insertReturning=$_supportsInsertReturning',
      );
    } catch (e, st) {
      _logger.warning('Failed to probe SQLite version capabilities', e, st);
      _resetCapabilities();
    }
  }

  Future<void> _onOpen(Database db) async {
    await _ensureMigrationsTable(db);
    final int currentVersion = await db.getVersion();
    void logOpen(String action) => _logger.info(
      () =>
          'Database open: currentVersion=$currentVersion targetVersion=$_targetVersion action=$action',
    );

    if (currentVersion == 0) {
      logOpen('create');
      await _onCreate(db, 1);
      if (_targetVersion > 1) {
        await _onUpgrade(db, 1, _targetVersion);
      }
      return;
    }

    await _ensureBaselineMigrationRecord(db, currentVersion);
    await _ensureEditorDraftsTable(db);
    await _ensureSeedPacksTable(db);
    await _ensureCardioExerciseRecordsTable(db);
    await _ensureAnalyticsIndexes(db);

    if (currentVersion < _targetVersion) {
      logOpen('upgrade');
      await _onUpgrade(db, currentVersion, _targetVersion);
    } else if (currentVersion > _targetVersion) {
      logOpen('downgrade');
      await _onDowngrade(db, currentVersion, _targetVersion);
    } else {
      logOpen('up_to_date');
    }
  }

  Future<void> _ensureMigrationsTable(Database db) async {
    await _executeStatements(db, Migration.tableCreate);
  }

  Future<void> _ensureEditorDraftsTable(Database db) async {
    await _executeStatements(db, EditorDraft.tableCreate);
  }

  Future<void> _ensureSeedPacksTable(Database db) async {
    await _executeStatements(db, SeedPackRecord.tableCreate);
  }

  Future<void> _ensureCardioExerciseRecordsTable(Database db) async {
    await _executeStatements(db, CardioExerciseRecord.tableCreate);
  }

  Future<void> _ensureAnalyticsIndexes(Database db) async {
    final tableRows = await db.rawQuery(
      "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
      [WorkoutRecord.table],
    );
    if (tableRows.isEmpty) return;
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_workout_records_status_completed_at '
      'ON ${WorkoutRecord.table} '
      '(${WorkoutRecordColumns.status.value}, ${WorkoutRecordColumns.completedAt.value})',
    );
  }

  Future<void> _ensureBaselineMigrationRecord(
    Database db,
    int currentVersion,
  ) async {
    if (currentVersion != 1) {
      return;
    }

    final existing = await db.query(
      Migration.table,
      columns: [MigrationColumns.id.value],
      where: MigrationColumns.version.equal,
      whereArgs: [1],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return;
    }

    final int now = DateUtilities.getNowUtcUnix();
    final baseline = Migration.create(
      version: 1,
      name: _initialSchemaMigrationName,
      status: MigrationStatus.applied,
      direction: MigrationDirection.up,
      appliedAt: now,
    );
    await db.insert(Migration.table, baseline.toMap());
    _logger.info(
      'Backfilled baseline migration record: v1 ($_initialSchemaMigrationName)',
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    final List<String> createQueries = [
      Profile.tableCreate,
      System.tableCreate,
      RemindersConfig.tableCreate,
      SeedPackRecord.tableCreate,
      BackupConfig.tableCreate,
      BackupPasskeys.tableCreate,
      Backup.tableCreate,
      WeightRecord.tableCreate,
      WeightGoal.tableCreate,
      Equipment.tableCreate,
      Exercise.tableCreate,
      StrengthExercise.tableCreate,
      CardioExercise.tableCreate,
      ExerciseEquipment.tableCreate,
      ExerciseRecord.tableCreate,
      CardioExerciseRecord.tableCreate,
      Workout.tableCreate,
      WorkoutSet.tableCreate,
      WorkoutCardioSet.tableCreate,
      WorkoutCardioSetExercise.tableCreate,
      WorkoutSetExercise.tableCreate,
      WorkoutSetExerciseOption.tableCreate,
      WorkoutSetExerciseTarget.tableCreate,
      WorkoutRecord.tableCreate,
      WorkoutSetRecord.tableCreate,
      WorkoutSetExerciseRecord.tableCreate,
      WorkoutCardioSetRecord.tableCreate,
      WorkoutCardioSetExerciseRecord.tableCreate,

      WorkoutPlan.tableCreate,
      WorkoutPlanWeek.tableCreate,
      WorkoutPlanDay.tableCreate,
      WorkoutPlanWorkout.tableCreate,
      WorkoutPlanRecord.tableCreate,
      WorkoutPlanWeekRecord.tableCreate,
      WorkoutPlanDayRecord.tableCreate,
      WorkoutPlanWorkoutRecord.tableCreate,
      Food.tableCreate,
      FoodPortion.tableCreate,
      Recipe.tableCreate,
      RecipeItem.tableCreate,
      WeekMacroGoal.tableCreate,
      DayMacroGoal.tableCreate,
      StrengthGoal.tableCreate,
      CardioGoal.tableCreate,
      DailyNutritionLog.tableCreate,
      MealLog.tableCreate,
      MealLogItem.tableCreate,
      EditorDraft.tableCreate,
    ];

    final int startedAt = DateUtilities.getNowUtcUnix();
    final stopwatch = Stopwatch()..start();
    _logger.info(
      'Creating initial database schema: v$version (${createQueries.length} tables)',
    );

    try {
      await db.transaction(
        (txn) => runWithActiveTransactionZone(() async {
          for (final query in createQueries) {
            await _executeStatements(txn, query);
          }

          if (_onCreateExtraStepForTesting != null) {
            await _onCreateExtraStepForTesting!(txn);
          }

          final int finishedAt = DateUtilities.getNowUtcUnix();
          final appliedMigration = Migration(
            version: version,
            name: _initialSchemaMigrationName,
            status: MigrationStatus.applied,
            direction: MigrationDirection.up,
            appliedAt: finishedAt,
            createdAt: startedAt,
            updatedAt: finishedAt,
          );
          await txn.insert(Migration.table, appliedMigration.toMap());
          await txn.execute('PRAGMA user_version = $version');
        }),
      );
      stopwatch.stop();
      _logger.info(
        'Created initial database schema: v$version (${createQueries.length} tables) in ${stopwatch.elapsedMilliseconds}ms',
      );
    } catch (error, stackTrace) {
      stopwatch.stop();
      await _recordMigrationFailure(
        db: db,
        version: version,
        name: _initialSchemaMigrationName,
        direction: MigrationDirection.up,
        startedAt: startedAt,
        durationMs: stopwatch.elapsedMilliseconds,
        error: error,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    final List<DatabaseMigration> steps = [
      for (int v = oldVersion + 1; v <= newVersion; v++) _requireMigration(v),
    ];

    final totalStopwatch = Stopwatch()..start();
    _logger.info(
      'Starting database upgrade: v$oldVersion -> v$newVersion (${steps.length} step(s))',
    );

    for (final migration in steps) {
      final int startedAt = DateUtilities.getNowUtcUnix();
      final stepStopwatch = Stopwatch()..start();
      _logger.info(
        'Applying migration up: v${migration.version} (${migration.name})',
      );

      try {
        await db.transaction(
          (txn) => runWithActiveTransactionZone(() async {
            await migration.up(txn);

            final int finishedAt = DateUtilities.getNowUtcUnix();
            final appliedMigration = Migration(
              version: migration.version,
              name: migration.name,
              status: MigrationStatus.applied,
              direction: MigrationDirection.up,
              appliedAt: finishedAt,
              createdAt: startedAt,
              updatedAt: finishedAt,
            );
            await txn.insert(Migration.table, appliedMigration.toMap());
            await txn.execute('PRAGMA user_version = ${migration.version}');
          }),
        );
        stepStopwatch.stop();
        _logger.info(
          'Applied migration up: v${migration.version} (${migration.name}) in ${stepStopwatch.elapsedMilliseconds}ms',
        );
      } catch (error, stackTrace) {
        stepStopwatch.stop();
        await _recordMigrationFailure(
          db: db,
          version: migration.version,
          name: migration.name,
          direction: MigrationDirection.up,
          startedAt: startedAt,
          durationMs: stepStopwatch.elapsedMilliseconds,
          error: error,
          stackTrace: stackTrace,
        );
        rethrow;
      }
    }

    totalStopwatch.stop();
    _logger.info(
      'Completed database upgrade: v$oldVersion -> v$newVersion (${steps.length} step(s)) in ${totalStopwatch.elapsedMilliseconds}ms',
    );
  }

  Future<void> _onDowngrade(Database db, int oldVersion, int newVersion) async {
    if (newVersion < 1) {
      _logger.warning(
        'Invalid downgrade target requested: v$oldVersion -> v$newVersion',
      );
      throw ArgumentError.value(
        newVersion,
        'newVersion',
        'Cannot downgrade database below version 1.',
      );
    }

    final List<DatabaseMigration> steps = [
      for (int v = oldVersion; v > newVersion; v--) _requireMigration(v),
    ];

    final totalStopwatch = Stopwatch()..start();
    _logger.info(
      'Starting database downgrade: v$oldVersion -> v$newVersion (${steps.length} step(s))',
    );

    for (final migration in steps) {
      final int startedAt = DateUtilities.getNowUtcUnix();
      final stepStopwatch = Stopwatch()..start();
      _logger.info(
        'Applying migration down: v${migration.version} (${migration.name}) -> v${migration.version - 1}',
      );

      try {
        await db.transaction(
          (txn) => runWithActiveTransactionZone(() async {
            await migration.down(txn);

            final int finishedAt = DateUtilities.getNowUtcUnix();
            final rolledBackMigration = Migration(
              version: migration.version,
              name: migration.name,
              status: MigrationStatus.rolledBack,
              direction: MigrationDirection.down,
              rolledBackAt: finishedAt,
              createdAt: startedAt,
              updatedAt: finishedAt,
            );
            await txn.insert(Migration.table, rolledBackMigration.toMap());
            await txn.execute('PRAGMA user_version = ${migration.version - 1}');
          }),
        );
        stepStopwatch.stop();
        _logger.info(
          'Rolled back migration down: v${migration.version} (${migration.name}) -> v${migration.version - 1} in ${stepStopwatch.elapsedMilliseconds}ms',
        );
      } catch (error, stackTrace) {
        stepStopwatch.stop();
        await _recordMigrationFailure(
          db: db,
          version: migration.version,
          name: migration.name,
          direction: MigrationDirection.down,
          startedAt: startedAt,
          durationMs: stepStopwatch.elapsedMilliseconds,
          error: error,
          stackTrace: stackTrace,
        );
        rethrow;
      }
    }

    totalStopwatch.stop();
    _logger.info(
      'Completed database downgrade: v$oldVersion -> v$newVersion (${steps.length} step(s)) in ${totalStopwatch.elapsedMilliseconds}ms',
    );
  }

  DatabaseMigration _requireMigration(int version) {
    for (final migration in _registeredMigrations) {
      if (migration.version == version) {
        return migration;
      }
    }
    _logger.severe(
      'Missing DatabaseMigration registration for version $version',
    );
    throw StateError('No DatabaseMigration registered for version $version.');
  }

  Future<void> _recordMigrationFailure({
    required Database db,
    required int version,
    required String name,
    required MigrationDirection direction,
    required int startedAt,
    required int durationMs,
    required Object error,
    required StackTrace stackTrace,
  }) async {
    _logger.severe(
      () =>
          'Migration v$version ($name, ${direction.value}) failed after ${durationMs}ms',
      error,
      stackTrace,
    );
    final int failedAt = DateUtilities.getNowUtcUnix();
    final failedMigration = Migration(
      version: version,
      name: name,
      status: MigrationStatus.failed,
      direction: direction,
      failedAt: failedAt,
      failure: error.toString(),
      createdAt: startedAt,
      updatedAt: failedAt,
    );
    try {
      await db.insert(Migration.table, failedMigration.toMap());
    } catch (recordError, recordStackTrace) {
      _logger.severe(
        'Failed to persist migration failure record for v$version ($name, ${direction.value})',
        recordError,
        recordStackTrace,
      );
    }
  }

  Future<void> _executeStatements(DatabaseExecutor executor, String sql) async {
    for (final singleExecutable in sql.split(';')) {
      final exec = singleExecutable.trim();
      if (exec.isEmpty) {
        continue;
      }

      await executor.execute(exec);
    }
  }
}
