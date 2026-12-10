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
  final bool isJoinTable;
  final List<Model> models;
  final List<JoinModel> joinModels;

  const BackupExportTableRows.models(this.tableName, this.models)
    : isJoinTable = false,
      joinModels = const [];

  const BackupExportTableRows.joinModels(this.tableName, this.joinModels)
    : isJoinTable = true,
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

final class _ImportTableSpec {
  final String tableName;
  final Map<String, Object?> Function(Map<String, dynamic> json) parseRow;

  const _ImportTableSpec(this.tableName, this.parseRow);
}

sealed class BackupJsonCodec {
  static const int _minUnixSeconds = -8640000000000;
  static const int _maxUnixSeconds = 8640000000000;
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
    _importTableSpecs.map((spec) => spec.tableName),
  );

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
    if (value < _minUnixSeconds || value > _maxUnixSeconds) {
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
      final rowsJson = entry.isJoinTable
          ? [for (final model in entry.joinModels) model.toJson()]
          : [for (final model in entry.models) model.toJson()];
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

    for (final spec in _importTableSpecs) {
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

  static final List<_ImportTableSpec> _importTableSpecs = <_ImportTableSpec>[
    _ImportTableSpec(Profile.table, (j) => Profile.fromJson(j).toMap()),
    _ImportTableSpec(System.table, (j) => System.fromJson(j).toMap()),
    _ImportTableSpec(
      RemindersConfig.table,
      (j) => RemindersConfig.fromJson(j).toMap(),
    ),
    _ImportTableSpec(WeightGoal.table, (j) => WeightGoal.fromJson(j).toMap()),
    _ImportTableSpec(
      WeightRecord.table,
      (j) => WeightRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(Equipment.table, (j) => Equipment.fromJson(j).toMap()),
    _ImportTableSpec(Exercise.table, (j) => Exercise.fromJson(j).toMap()),
    _ImportTableSpec(
      StrengthExercise.table,
      (j) => StrengthExercise.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      CardioExercise.table,
      (j) => CardioExercise.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      ExerciseEquipment.table,
      (j) => ExerciseEquipment.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      ExerciseRecord.table,
      (j) => ExerciseRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      StrengthGoal.table,
      (j) => StrengthGoal.fromJson(j).toMap(),
    ),
    _ImportTableSpec(CardioGoal.table, (j) => CardioGoal.fromJson(j).toMap()),
    _ImportTableSpec(Workout.table, (j) => Workout.fromJson(j).toMap()),
    _ImportTableSpec(WorkoutSet.table, (j) => WorkoutSet.fromJson(j).toMap()),
    _ImportTableSpec(
      WorkoutSetExercise.table,
      (j) => WorkoutSetExercise.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutSetExerciseOption.table,
      (j) => WorkoutSetExerciseOption.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutSetExerciseTarget.table,
      (j) => WorkoutSetExerciseTarget.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutCardioSet.table,
      (j) => WorkoutCardioSet.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutCardioSetExercise.table,
      (j) => WorkoutCardioSetExercise.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutRecord.table,
      (j) => WorkoutRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutSetRecord.table,
      (j) => WorkoutSetRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutSetExerciseRecord.table,
      (j) => WorkoutSetExerciseRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutCardioSetRecord.table,
      (j) => WorkoutCardioSetRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutCardioSetExerciseRecord.table,
      (j) => WorkoutCardioSetExerciseRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(WorkoutPlan.table, (j) => WorkoutPlan.fromJson(j).toMap()),
    _ImportTableSpec(
      WorkoutPlanWeek.table,
      (j) => WorkoutPlanWeek.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutPlanDay.table,
      (j) => WorkoutPlanDay.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutPlanWorkout.table,
      (j) => WorkoutPlanWorkout.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutPlanRecord.table,
      (j) => WorkoutPlanRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutPlanWeekRecord.table,
      (j) => WorkoutPlanWeekRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutPlanDayRecord.table,
      (j) => WorkoutPlanDayRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      WorkoutPlanWorkoutRecord.table,
      (j) => WorkoutPlanWorkoutRecord.fromJson(j).toMap(),
    ),
    _ImportTableSpec(Food.table, (j) => Food.fromJson(j).toMap()),
    _ImportTableSpec(FoodPortion.table, (j) => FoodPortion.fromJson(j).toMap()),
    _ImportTableSpec(Recipe.table, (j) => Recipe.fromJson(j).toMap()),
    _ImportTableSpec(RecipeItem.table, (j) => RecipeItem.fromJson(j).toMap()),
    _ImportTableSpec(
      WeekMacroGoal.table,
      (j) => WeekMacroGoal.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      DayMacroGoal.table,
      (j) => DayMacroGoal.fromJson(j).toMap(),
    ),
    _ImportTableSpec(
      DailyNutritionLog.table,
      (j) => DailyNutritionLog.fromJson(j).toMap(),
    ),
    _ImportTableSpec(MealLog.table, (j) => MealLog.fromJson(j).toMap()),
    _ImportTableSpec(MealLogItem.table, (j) => MealLogItem.fromJson(j).toMap()),
  ];
}
