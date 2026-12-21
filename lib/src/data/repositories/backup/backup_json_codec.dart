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

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import '../../models/sqlite/cardio_exercise_model.dart';
import '../../models/sqlite/cardio_goal_model.dart';
import '../../models/sqlite/daily_nutrition_log_model.dart';
import '../../models/sqlite/day_macro_goal_model.dart';
import '../../models/sqlite/equipment_model.dart';
import '../../models/sqlite/exercise_equipment_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/exercise_record_model.dart';
import '../../models/sqlite/food_model.dart';
import '../../models/sqlite/food_portion_model.dart';
import '../../models/sqlite/meal_log_item_model.dart';
import '../../models/sqlite/meal_log_model.dart';
import '../../models/sqlite/migration_model.dart';
import '../../models/sqlite/model.dart';
import '../../models/sqlite/profile_model.dart';
import '../../models/sqlite/recipe_item_model.dart';
import '../../models/sqlite/recipe_model.dart';
import '../../models/sqlite/reminders_config_model.dart';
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
import '../../utils/time_of_day_value.dart';
import '../../utils/weekday_time_of_day_value.dart';

final class BackupExportSnapshot {
  final Migration latestMigration;
  final List<BackupExportTableRows> tables;

  const BackupExportSnapshot({
    required this.latestMigration,
    required this.tables,
  });
}

final class BackupExportTableRows {
  final String tableName;
  final bool isRawRows;
  final List<Model> models;
  final List<Map<String, Object?>> rawRows;

  const BackupExportTableRows.models(this.tableName, this.models)
    : isRawRows = false,
      rawRows = const [];

  const BackupExportTableRows.rawRows(this.tableName, this.rawRows)
    : isRawRows = true,
      models = const [];
}

final class BackupEncodedExport {
  final String jsonContent;
  final int migrationVersion;
  final int totalRows;
  final Map<String, int> tableCounts;

  const BackupEncodedExport({
    required this.jsonContent,
    required this.migrationVersion,
    required this.totalRows,
    required this.tableCounts,
  });
}

final class BackupImportTableRows {
  final String tableName;
  final List<Map<String, Object?>> rows;

  const BackupImportTableRows(this.tableName, this.rows);
}

final class BackupDecodedImport {
  final int migrationVersion;
  final int totalRows;
  final Map<String, int> tableCounts;
  final List<BackupImportTableRows> tables;

  const BackupDecodedImport({
    required this.migrationVersion,
    required this.totalRows,
    required this.tableCounts,
    required this.tables,
  });
}

final class BackupImportValidationException implements Exception {
  final String message;

  const BackupImportValidationException(this.message);
}

final class _BackupTableSpec {
  final String tableName;
  final String orderBy;
  final Map<String, Object?> Function(Map<String, dynamic> json) parseRow;
  final Map<String, dynamic> Function(Map<String, Object?> row) serializeRow;

  const _BackupTableSpec(
    this.tableName,
    this.orderBy,
    this.parseRow,
    this.serializeRow,
  );
}

sealed class BackupJsonCodec {
  static const Set<String> _unixTimestampColumns = <String>{
    'created_at',
    'updated_at',
    'started_at',
    'completed_at',
    'dropped_at',
    'start_date',
    'record_date',
    'log_time',
    'effective_from',
  };

  static final List<String> importTableNames = List<String>.unmodifiable(
    _tableSpecs.map((spec) => spec.tableName),
  );

  // Import keeps weight_goals before weight_records (FK constraint), while
  // export preserves the historical JSON key order (weight_records first).
  static final List<({String tableName, String orderBy})> exportTableQueries =
      List<({String tableName, String orderBy})>.unmodifiable(() {
        final queries = [
          for (final spec in _tableSpecs)
            (tableName: spec.tableName, orderBy: spec.orderBy),
        ];
        final weightGoalIdx = queries.indexWhere(
          (q) => q.tableName == WeightGoal.table,
        );
        final weightRecordIdx = queries.indexWhere(
          (q) => q.tableName == WeightRecord.table,
        );
        if (weightGoalIdx >= 0 &&
            weightRecordIdx >= 0 &&
            weightGoalIdx < weightRecordIdx) {
          final goal = queries[weightGoalIdx];
          queries[weightGoalIdx] = queries[weightRecordIdx];
          queries[weightRecordIdx] = goal;
        }
        return queries;
      }());

  static final Map<String, _BackupTableSpec> _specsByTable = {
    for (final spec in _tableSpecs) spec.tableName: spec,
  };

  static void _validateNumericDate(int value) {
    if (value < 10000101 || value > 99991231) {
      throw const FormatException('Numeric date out of range');
    }
    final year = value ~/ 10000;
    final month = (value ~/ 100) % 100;
    final day = value % 100;
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      throw const FormatException('Invalid calendar date');
    }
    final parsed = DateUtilities.convertNumericDate(value);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      throw const FormatException('Invalid calendar date');
    }
  }

  static void _validateUnixTimestamp(int value) {
    if (value < DateUtilities.minUnixSeconds ||
        value > DateUtilities.maxUnixSeconds) {
      throw const FormatException('Unix timestamp out of range');
    }
    DateUtilities.getDateFromUnix(value);
  }

  static void _validateRowTemporalFields(
    String tableName,
    Map<String, Object?> row,
  ) {
    if (tableName == Profile.table) {
      final birthdate = row[ProfileColumns.birthdate.value];
      if (birthdate is! int) {
        throw const FormatException('Invalid profile birthdate');
      }
      _validateNumericDate(birthdate);
    } else if (tableName == DailyNutritionLog.table) {
      final date = row[DailyNutritionLogColumns.date.value];
      if (date is! int) {
        throw const FormatException('Invalid daily nutrition log date');
      }
      _validateNumericDate(date);
    }

    for (final column in _unixTimestampColumns) {
      if (!row.containsKey(column)) continue;
      final value = row[column];
      if (value == null) continue;
      if (value is! int) {
        throw FormatException('Invalid timestamp in "$column"');
      }
      _validateUnixTimestamp(value);
    }
  }

  static Future<BackupEncodedExport> encodeExportInIsolate(
    BackupExportSnapshot snapshot,
  ) {
    return Isolate.run(() => encodeExportSnapshot(snapshot));
  }

  static Future<BackupDecodedImport> decodeImportFileInIsolate(
    String filePath,
    int expectedMigrationVersion,
  ) {
    return Isolate.run(() {
      final bytes = File(filePath).readAsBytesSync();
      final String jsonContent;
      try {
        jsonContent = utf8.decode(bytes);
      } on FormatException {
        throw const BackupImportValidationException(
          'Selected file is not valid JSON',
        );
      }
      return decodeImportJson(jsonContent, expectedMigrationVersion);
    });
  }

  static ({
    Map<String, dynamic> payload,
    int migrationVersion,
    int totalRows,
    Map<String, int> tableCounts,
  })
  _buildExportPayload(BackupExportSnapshot snapshot) {
    final tableCounts = <String, int>{};
    final tablesData = <String, List<Map<String, dynamic>>>{};
    var totalRows = 0;

    for (final entry in snapshot.tables) {
      final List<Map<String, dynamic>> rowsJson;
      if (entry.isRawRows) {
        final spec = _specsByTable[entry.tableName];
        if (spec == null) {
          throw ArgumentError.value(
            entry.tableName,
            'entry.tableName',
            'Unknown backup export table',
          );
        }
        rowsJson = [for (final row in entry.rawRows) spec.serializeRow(row)];
      } else {
        rowsJson = [for (final model in entry.models) model.toJson()];
      }
      tablesData[entry.tableName] = rowsJson;
      tableCounts[entry.tableName] = rowsJson.length;
      totalRows += rowsJson.length;
    }

    final payload = <String, dynamic>{
      'latest_migration_data': <String, dynamic>{
        MigrationColumns.id.value: snapshot.latestMigration.id,
        MigrationColumns.version.value: snapshot.latestMigration.version,
        MigrationColumns.name.value: snapshot.latestMigration.name,
      },
      'tables_data': tablesData,
    };

    return (
      payload: payload,
      migrationVersion: snapshot.latestMigration.version,
      totalRows: totalRows,
      tableCounts: tableCounts,
    );
  }

  static BackupEncodedExport encodeExportSnapshot(
    BackupExportSnapshot snapshot,
  ) {
    final (:payload, :migrationVersion, :totalRows, :tableCounts) =
        _buildExportPayload(snapshot);

    return BackupEncodedExport(
      jsonContent: jsonEncode(payload),
      migrationVersion: migrationVersion,
      totalRows: totalRows,
      tableCounts: tableCounts,
    );
  }

  static ({
    Uint8List utf8Bytes,
    int migrationVersion,
    int totalRows,
    Map<String, int> tableCounts,
  })
  encodeExportSnapshotToUtf8(BackupExportSnapshot snapshot) {
    final (:payload, :migrationVersion, :totalRows, :tableCounts) =
        _buildExportPayload(snapshot);
    final encoded = JsonUtf8Encoder().convert(payload);
    final utf8Bytes = encoded is Uint8List
        ? encoded
        : Uint8List.fromList(encoded);

    return (
      utf8Bytes: utf8Bytes,
      migrationVersion: migrationVersion,
      totalRows: totalRows,
      tableCounts: tableCounts,
    );
  }

  static BackupDecodedImport decodeImportJson(
    String jsonContent,
    int expectedMigrationVersion,
  ) {
    final Object? rawRoot;
    try {
      rawRoot = jsonDecode(jsonContent);
    } on FormatException {
      throw const BackupImportValidationException(
        'Selected file is not valid JSON',
      );
    }

    if (rawRoot is! Map<String, dynamic>) {
      throw const BackupImportValidationException(
        'Invalid JSON export format: expected a JSON object',
      );
    }

    final rawMigration = rawRoot['latest_migration_data'];
    if (rawMigration is! Map<String, dynamic>) {
      throw const BackupImportValidationException(
        'Invalid JSON export format: missing migration metadata',
      );
    }

    final migrationVersion = rawMigration[MigrationColumns.version.value];
    final migrationName = rawMigration[MigrationColumns.name.value];
    if (migrationVersion is! int ||
        migrationName is! String ||
        migrationName.trim().isEmpty) {
      throw const BackupImportValidationException(
        'Invalid JSON export format: malformed migration metadata',
      );
    }
    if (migrationVersion != expectedMigrationVersion) {
      throw BackupImportValidationException(
        'Incompatible export schema version (v$migrationVersion); '
        'expected v$expectedMigrationVersion',
      );
    }

    final rawTables = rawRoot['tables_data'];
    if (rawTables is! Map<String, dynamic>) {
      throw const BackupImportValidationException(
        'Invalid JSON export format: missing tables_data',
      );
    }

    final tableCounts = <String, int>{};
    final parsedTables = <BackupImportTableRows>[];
    var totalRows = 0;

    for (final spec in _tableSpecs) {
      final rawRows = rawTables[spec.tableName];
      if (rawRows == null) {
        tableCounts[spec.tableName] = 0;
        parsedTables.add(BackupImportTableRows(spec.tableName, const []));
        continue;
      }

      if (rawRows is! List) {
        throw BackupImportValidationException(
          'Invalid JSON export format: table "${spec.tableName}" must be a list',
        );
      }

      final rows = <Map<String, Object?>>[];
      for (final item in rawRows) {
        if (item is! Map<String, dynamic>) {
          throw BackupImportValidationException(
            'Invalid JSON export format: malformed row in "${spec.tableName}"',
          );
        }
        try {
          final parsedRow = spec.parseRow(item);
          _validateRowTemporalFields(spec.tableName, parsedRow);
          rows.add(parsedRow);
        } catch (_) {
          throw BackupImportValidationException(
            'Invalid JSON export format: invalid data in "${spec.tableName}"',
          );
        }
      }

      tableCounts[spec.tableName] = rows.length;
      parsedTables.add(BackupImportTableRows(spec.tableName, rows));
      totalRows += rows.length;
    }

    final profileCount = tableCounts[Profile.table] ?? 0;
    final systemCount = tableCounts[System.table] ?? 0;
    if (profileCount == 0 || systemCount == 0) {
      throw const BackupImportValidationException(
        'Invalid JSON export format: profile and system data are required',
      );
    }
    if (profileCount > 1 || systemCount > 1) {
      throw const BackupImportValidationException(
        'Invalid JSON export format: expected a single profile and system record',
      );
    }

    final systemRows = parsedTables
        .firstWhere((entry) => entry.tableName == System.table)
        .rows;
    final importedSystem = System.fromMap(systemRows.single);
    if (importedSystem.initialSetup != SetUpStatus.completed) {
      throw const BackupImportValidationException(
        'Invalid JSON export format: incomplete onboarding state',
      );
    }

    if ((tableCounts[RemindersConfig.table] ?? 0) == 0) {
      final defaultReminders = RemindersConfig(
        workoutsOn: false,
        workoutsReminderTime:
            TimeOfDayValue.defaultReminder.minutesSinceMidnight,
        weightRecordsOn: false,
        weightRecordsReminderTime:
            WeekdayTimeOfDayValue.defaultReminder.packedValue,
        macroTrackingOn: false,
        macroTrackingReminderTime:
            TimeOfDayValue.defaultReminder.minutesSinceMidnight,
        profileId: importedSystem.profileId,
        createdAt: importedSystem.createdAt,
        updatedAt: importedSystem.updatedAt,
      ).toMap();
      final idx = parsedTables.indexWhere(
        (entry) => entry.tableName == RemindersConfig.table,
      );
      if (idx >= 0) {
        parsedTables[idx] = BackupImportTableRows(RemindersConfig.table, [
          defaultReminders,
        ]);
        tableCounts[RemindersConfig.table] = 1;
        totalRows += 1;
      }
    }

    return BackupDecodedImport(
      migrationVersion: migrationVersion,
      totalRows: totalRows,
      tableCounts: tableCounts,
      tables: parsedTables,
    );
  }

  static final List<_BackupTableSpec> _tableSpecs = <_BackupTableSpec>[
    _BackupTableSpec(
      Profile.table,
      ProfileColumns.id.orderAsc,
      (j) => Profile.fromJson(j).toMap(),
      (r) => Profile.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      System.table,
      SystemColumns.id.orderAsc,
      (j) => System.fromJson(j).toMap(),
      (r) => System.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      RemindersConfig.table,
      RemindersConfigColumns.id.orderAsc,
      (j) => RemindersConfig.fromJson(j).toMap(),
      (r) => RemindersConfig.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WeightGoal.table,
      WeightGoalColumns.id.orderAsc,
      (j) => WeightGoal.fromJson(j).toMap(),
      (r) => WeightGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WeightRecord.table,
      WeightRecordColumns.id.orderAsc,
      (j) => WeightRecord.fromJson(j).toMap(),
      (r) => WeightRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Equipment.table,
      EquipmentColumns.id.orderAsc,
      (j) => Equipment.fromJson(j).toMap(),
      (r) => Equipment.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Exercise.table,
      ExerciseColumns.id.orderAsc,
      (j) => Exercise.fromJson(j).toMap(),
      (r) => Exercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      StrengthExercise.table,
      StrengthExerciseColumns.id.orderAsc,
      (j) => StrengthExercise.fromJson(j).toMap(),
      (r) => StrengthExercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      CardioExercise.table,
      CardioExerciseColumns.id.orderAsc,
      (j) => CardioExercise.fromJson(j).toMap(),
      (r) => CardioExercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      ExerciseEquipment.table,
      '${ExerciseEquipmentColumns.exerciseId.orderAsc}, ${ExerciseEquipmentColumns.equipmentId.orderAsc}',
      (j) => ExerciseEquipment.fromJson(j).toMap(),
      (r) => ExerciseEquipment.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      ExerciseRecord.table,
      ExerciseRecordColumns.id.orderAsc,
      (j) => ExerciseRecord.fromJson(j).toMap(),
      (r) => ExerciseRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      StrengthGoal.table,
      StrengthGoalColumns.id.orderAsc,
      (j) => StrengthGoal.fromJson(j).toMap(),
      (r) => StrengthGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      CardioGoal.table,
      CardioGoalColumns.id.orderAsc,
      (j) => CardioGoal.fromJson(j).toMap(),
      (r) => CardioGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Workout.table,
      WorkoutColumns.id.orderAsc,
      (j) => Workout.fromJson(j).toMap(),
      (r) => Workout.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSet.table,
      WorkoutSetColumns.id.orderAsc,
      (j) => WorkoutSet.fromJson(j).toMap(),
      (r) => WorkoutSet.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetExercise.table,
      WorkoutSetExerciseColumns.id.orderAsc,
      (j) => WorkoutSetExercise.fromJson(j).toMap(),
      (r) => WorkoutSetExercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetExerciseOption.table,
      WorkoutSetExerciseOptionColumns.id.orderAsc,
      (j) => WorkoutSetExerciseOption.fromJson(j).toMap(),
      (r) => WorkoutSetExerciseOption.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetExerciseTarget.table,
      WorkoutSetExerciseTargetColumns.id.orderAsc,
      (j) => WorkoutSetExerciseTarget.fromJson(j).toMap(),
      (r) => WorkoutSetExerciseTarget.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutCardioSet.table,
      WorkoutCardioSetColumns.id.orderAsc,
      (j) => WorkoutCardioSet.fromJson(j).toMap(),
      (r) => WorkoutCardioSet.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutCardioSetExercise.table,
      WorkoutCardioSetExerciseColumns.id.orderAsc,
      (j) => WorkoutCardioSetExercise.fromJson(j).toMap(),
      (r) => WorkoutCardioSetExercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutRecord.table,
      WorkoutRecordColumns.id.orderAsc,
      (j) => WorkoutRecord.fromJson(j).toMap(),
      (r) => WorkoutRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetRecord.table,
      WorkoutSetRecordColumns.id.orderAsc,
      (j) => WorkoutSetRecord.fromJson(j).toMap(),
      (r) => WorkoutSetRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetExerciseRecord.table,
      WorkoutSetExerciseRecordColumns.id.orderAsc,
      (j) => WorkoutSetExerciseRecord.fromJson(j).toMap(),
      (r) => WorkoutSetExerciseRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutCardioSetRecord.table,
      WorkoutCardioSetRecordColumns.id.orderAsc,
      (j) => WorkoutCardioSetRecord.fromJson(j).toMap(),
      (r) => WorkoutCardioSetRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutCardioSetExerciseRecord.table,
      WorkoutCardioSetExerciseRecordColumns.id.orderAsc,
      (j) => WorkoutCardioSetExerciseRecord.fromJson(j).toMap(),
      (r) => WorkoutCardioSetExerciseRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlan.table,
      WorkoutPlanColumns.id.orderAsc,
      (j) => WorkoutPlan.fromJson(j).toMap(),
      (r) => WorkoutPlan.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanWeek.table,
      WorkoutPlanWeekColumns.id.orderAsc,
      (j) => WorkoutPlanWeek.fromJson(j).toMap(),
      (r) => WorkoutPlanWeek.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanDay.table,
      WorkoutPlanDayColumns.id.orderAsc,
      (j) => WorkoutPlanDay.fromJson(j).toMap(),
      (r) => WorkoutPlanDay.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanWorkout.table,
      WorkoutPlanWorkoutColumns.id.orderAsc,
      (j) => WorkoutPlanWorkout.fromJson(j).toMap(),
      (r) => WorkoutPlanWorkout.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanRecord.table,
      WorkoutPlanRecordColumns.id.orderAsc,
      (j) => WorkoutPlanRecord.fromJson(j).toMap(),
      (r) => WorkoutPlanRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanWeekRecord.table,
      WorkoutPlanWeekRecordColumns.id.orderAsc,
      (j) => WorkoutPlanWeekRecord.fromJson(j).toMap(),
      (r) => WorkoutPlanWeekRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanDayRecord.table,
      WorkoutPlanDayRecordColumns.id.orderAsc,
      (j) => WorkoutPlanDayRecord.fromJson(j).toMap(),
      (r) => WorkoutPlanDayRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanWorkoutRecord.table,
      WorkoutPlanWorkoutRecordColumns.id.orderAsc,
      (j) => WorkoutPlanWorkoutRecord.fromJson(j).toMap(),
      (r) => WorkoutPlanWorkoutRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Food.table,
      FoodColumns.id.orderAsc,
      (j) => Food.fromJson(j).toMap(),
      (r) => Food.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      FoodPortion.table,
      FoodPortionColumns.id.orderAsc,
      (j) => FoodPortion.fromJson(j).toMap(),
      (r) => FoodPortion.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Recipe.table,
      RecipeColumns.id.orderAsc,
      (j) => Recipe.fromJson(j).toMap(),
      (r) => Recipe.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      RecipeItem.table,
      RecipeItemColumns.id.orderAsc,
      (j) => RecipeItem.fromJson(j).toMap(),
      (r) => RecipeItem.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WeekMacroGoal.table,
      WeekMacroGoalColumns.id.orderAsc,
      (j) => WeekMacroGoal.fromJson(j).toMap(),
      (r) => WeekMacroGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      DayMacroGoal.table,
      DayMacroGoalColumns.id.orderAsc,
      (j) => DayMacroGoal.fromJson(j).toMap(),
      (r) => DayMacroGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      DailyNutritionLog.table,
      DailyNutritionLogColumns.id.orderAsc,
      (j) => DailyNutritionLog.fromJson(j).toMap(),
      (r) => DailyNutritionLog.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      MealLog.table,
      MealLogColumns.id.orderAsc,
      (j) => MealLog.fromJson(j).toMap(),
      (r) => MealLog.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      MealLogItem.table,
      MealLogItemColumns.id.orderAsc,
      (j) => MealLogItem.fromJson(j).toMap(),
      (r) => MealLogItem.fromMap(r).toJson(),
    ),
  ];
}
