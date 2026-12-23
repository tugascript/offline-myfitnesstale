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
import '../../models/sqlite/cardio_exercise_record_model.dart';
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
import '../../utils/time_of_day_value.dart';
import '../../utils/weekday_time_of_day_value.dart';

final class BackupRawTableRows {
  final String tableName;
  final List<Map<String, Object?>> rows;

  const BackupRawTableRows(this.tableName, this.rows);
}

final class BackupRawSnapshot {
  final Migration latestMigration;
  final List<BackupRawTableRows> tables;

  const BackupRawSnapshot({
    required this.latestMigration,
    required this.tables,
  });
}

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
  final List<String> requiredColumns;
  final Map<String, Object?> Function(Map<String, dynamic> json) parseRow;
  final Map<String, Object?> Function(Map<String, Object?> row) parseDbRow;
  final Map<String, dynamic> Function(Map<String, Object?> row) serializeRow;

  const _BackupTableSpec(
    this.tableName,
    this.requiredColumns,
    this.parseRow,
    this.parseDbRow,
    this.serializeRow, {
    this.orderBy = 'id ASC',
  });
}

sealed class BackupJsonCodec {
  static final Converter<List<int>, Object?> _utf8JsonDecoder = utf8.decoder
      .fuse(json.decoder);

  static const List<String> _unixTimestampColumns = <String>[
    'created_at',
    'updated_at',
    'started_at',
    'completed_at',
    'dropped_at',
    'start_date',
    'record_date',
    'log_time',
    'effective_from',
    'installed_at',
  ];

  static final List<String> importTableNames = List<String>.unmodifiable(
    _backupTableSpecs.map((spec) => spec.tableName),
  );

  static final Map<String, List<String>> requiredColumnsByTable =
      Map<String, List<String>>.unmodifiable({
        for (final spec in _backupTableSpecs)
          spec.tableName: List<String>.unmodifiable(spec.requiredColumns),
      });

  // Import keeps weight_goals before weight_records (FK constraint), while
  // export preserves the historical JSON key order (weight_records first).
  static final List<({String tableName, String orderBy})> exportTableQueries =
      List<({String tableName, String orderBy})>.unmodifiable(() {
        final queries = [
          for (final spec in _backupTableSpecs)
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

  static final List<(String table, String orderBy)> exportTableSpecs =
      List<(String, String)>.unmodifiable(
        _backupTableSpecs.map((spec) => (spec.tableName, spec.orderBy)),
      );

  static final Map<String, _BackupTableSpec> _specsByTable = {
    for (final spec in _backupTableSpecs) spec.tableName: spec,
  };

  static void _validateNumericDate(int value) {
    if (value < 10000101 || value > 99991231) {
      throw const FormatException('Numeric date out of range');
    }
    final year = value ~/ 10000;
    final month = (value ~/ 100) % 100;
    final day = value % 100;
    final parsed = DateTime.utc(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      throw const FormatException('Invalid calendar date');
    }
  }

  static void _validateUnixTimestamp(int value) {
    if (value < DateUtilities.minUnixSeconds ||
        value > DateUtilities.maxUnixSeconds) {
      throw const FormatException('Unix timestamp out of range');
    }
  }

  static List<String> _temporalColumnsForRow(Map<String, Object?> row) => [
    for (final column in _unixTimestampColumns)
      if (row.containsKey(column)) column,
  ];

  static void _validateRowTemporalFields(
    String tableName,
    Map<String, Object?> row,
    List<String> temporalColumns,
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

    for (var i = 0; i < temporalColumns.length; i++) {
      final column = temporalColumns[i];
      final value = row[column];
      if (value == null) continue;
      if (value is! int) {
        throw FormatException('Invalid timestamp in "$column"');
      }
      _validateUnixTimestamp(value);
    }
  }

  static const int _streamFlushThresholdChars = 32 * 1024;

  static const Map<String, Set<String>> _boolColumnsByTable = {
    DayMacroGoal.table: {'is_active'},
    Equipment.table: {'is_favorite'},
    Exercise.table: {'is_favorite'},
    Food.table: {'is_favorite'},
    Recipe.table: {'is_favorite'},
    RemindersConfig.table: {
      'macro_tracking_on',
      'weight_records_on',
      'workouts_on',
    },
    System.table: {'notifications_on'},
    WeekMacroGoal.table: {'is_active'},
    Workout.table: {'is_favorite'},
    WorkoutPlanDay.table: {'is_optional', 'is_rest_day'},
    WorkoutPlan.table: {'is_favorite'},
    WorkoutPlanWorkout.table: {'is_optional'},
    WorkoutSetExercise.table: {'to_max_reps'},
  };

  static const Map<String, Set<String>> _rawJsonColumnsByTable = {
    DayMacroGoal.table: {'days'},
    Equipment.table: {'picture'},
    Exercise.table: {'picture', 'video'},
    ExerciseRecord.table: {'picture', 'video'},
    Food.table: {'micros'},
    MealLogItem.table: {'logged_micros'},
    RecipeItem.table: {'total_micros'},
    Recipe.table: {'serving_micros'},
    StrengthExercise.table: {'muscles'},
    Workout.table: {'muscle_groups', 'muscles', 'picture', 'video'},
    WorkoutPlan.table: {'picture', 'video'},
    WorkoutRecord.table: {'muscle_groups', 'muscles'},
    WorkoutSetExercise.table: {'difficulty'},
    WorkoutSetExerciseRecord.table: {'difficulty'},
  };

  /// Streams [snapshot] directly as UTF-8 JSON bytes into [byteSink] in 32 KiB
  /// chunks without materializing ORM Models or a full-document JSON buffer.
  static ({int migrationVersion, int totalRows, Map<String, int> tableCounts})
  writeRawSnapshotToSink(
    BackupRawSnapshot snapshot,
    Sink<List<int>> byteSink, {
    int? maxUtf8Bytes,
  }) {
    final buf = StringBuffer();
    var emittedBytes = 0;

    void flushIfNeeded({bool force = false}) {
      if (buf.isEmpty || (!force && buf.length < _streamFlushThresholdChars)) {
        return;
      }
      final chunk = utf8.encode(buf.toString());
      buf.clear();
      emittedBytes += chunk.length;
      if (maxUtf8Bytes != null && emittedBytes > maxUtf8Bytes) {
        throw const FormatException(
          'Backup payload exceeds maximum supported uncompressed size',
        );
      }
      byteSink.add(chunk);
    }

    final m = snapshot.latestMigration;
    buf
      ..write('{"latest_migration_data":{')
      ..write(jsonEncode(MigrationColumns.id.value))
      ..write(':')
      ..write(m.id ?? 'null')
      ..write(',')
      ..write(jsonEncode(MigrationColumns.version.value))
      ..write(':')
      ..write(m.version)
      ..write(',')
      ..write(jsonEncode(MigrationColumns.name.value))
      ..write(':')
      ..write(jsonEncode(m.name))
      ..write('},"tables_data":{');

    final tableCounts = <String, int>{};
    var totalRows = 0;

    for (var t = 0; t < snapshot.tables.length; t++) {
      final entry = snapshot.tables[t];
      if (t > 0) buf.write(',');
      buf
        ..write(jsonEncode(entry.tableName))
        ..write(':[');

      final boolCols = _boolColumnsByTable[entry.tableName];
      final rawJsonCols = _rawJsonColumnsByTable[entry.tableName];
      final rows = entry.rows;
      tableCounts[entry.tableName] = rows.length;
      totalRows += rows.length;

      if (rows.isNotEmpty) {
        final cols = rows.first.keys.toList(growable: false);
        final colCount = cols.length;
        final colPrefixes = List<String>.generate(
          colCount,
          (c) => '${c > 0 ? ',' : ''}${jsonEncode(cols[c])}:',
          growable: false,
        );
        final colKinds = Uint8List(colCount);
        for (var c = 0; c < colCount; c++) {
          final col = cols[c];
          if (boolCols != null && boolCols.contains(col)) {
            colKinds[c] = 1;
          } else if (rawJsonCols != null && rawJsonCols.contains(col)) {
            colKinds[c] = 2;
          }
        }

        for (var r = 0; r < rows.length; r++) {
          if (r > 0) buf.write(',');
          buf.write('{');
          final row = rows[r];
          for (var c = 0; c < colCount; c++) {
            buf.write(colPrefixes[c]);
            final val = row[cols[c]];
            if (val == null) {
              buf.write('null');
            } else {
              switch (colKinds[c]) {
                case 1:
                  buf.write((val == 1 || val == true) ? 'true' : 'false');
                case 2 when val is String && val.isNotEmpty:
                  buf.write(val);
                default:
                  if (val is double && !val.isFinite) {
                    throw FormatException(
                      'Non-finite numeric value in "${cols[c]}"',
                    );
                  }
                  if (val is num || val is bool) {
                    buf.write(val);
                  } else {
                    buf.write(jsonEncode(val));
                  }
              }
            }
          }
          buf.write('}');
          flushIfNeeded();
        }
      }
      buf.write(']');
      flushIfNeeded();
    }
    buf.write('}}');
    flushIfNeeded(force: true);

    return (
      migrationVersion: m.version,
      totalRows: totalRows,
      tableCounts: tableCounts,
    );
  }

  static Uint8List readFileWithLimitSync(String filePath, int maxFileBytes) {
    final file = File(filePath);
    if (!file.existsSync()) {
      throw const BackupImportValidationException(
        'Selected backup file does not exist',
      );
    }
    final length = file.lengthSync();
    if (length <= 0) {
      throw const BackupImportValidationException(
        'Selected backup file is empty',
      );
    }
    if (length > maxFileBytes) {
      throw const BackupImportValidationException(
        'Backup file exceeds maximum supported size',
      );
    }
    return file.readAsBytesSync();
  }

  static T writeFileWithCleanupSync<T>(
    String outputFilePath,
    T Function(RandomAccessFile raf) write,
  ) {
    final file = File(outputFilePath);
    final raf = file.openSync(mode: FileMode.write);
    var success = false;
    try {
      final result = write(raf);
      success = true;
      return result;
    } finally {
      raf.closeSync();
      if (!success && file.existsSync()) {
        file.deleteSync();
      }
    }
  }

  static Future<
    ({int migrationVersion, int totalRows, Map<String, int> tableCounts})
  >
  encodeRawExportToFileInIsolate(
    BackupRawSnapshot snapshot,
    String outputFilePath, {
    int maxUtf8Bytes = 50 * 1024 * 1024,
  }) {
    return Isolate.run(() {
      return writeFileWithCleanupSync(outputFilePath, (raf) {
        try {
          return writeRawSnapshotToSink(
            snapshot,
            _RafByteSink(raf),
            maxUtf8Bytes: maxUtf8Bytes,
          );
        } on FormatException catch (e) {
          if (e.message.contains('maximum')) {
            throw const BackupImportValidationException(
              'Exported JSON exceeds maximum supported file size',
            );
          }
          rethrow;
        }
      });
    });
  }

  static Future<BackupEncodedExport> encodeExportInIsolate(
    BackupExportSnapshot snapshot,
  ) {
    return Isolate.run(() => encodeExportSnapshot(snapshot));
  }

  static Future<BackupDecodedImport> decodeImportFileInIsolate(
    String filePath,
    int expectedMigrationVersion, {
    int maxFileBytes = 50 * 1024 * 1024,
  }) {
    return Isolate.run(() {
      final bytes = readFileWithLimitSync(filePath, maxFileBytes);
      return decodeImportUtf8Bytes(
        bytes,
        expectedMigrationVersion,
        invalidEncodingMessage: 'Selected file is not valid JSON',
      );
    });
  }

  /// Parses raw UTF-8 JSON bytes directly without allocating an intermediate
  /// full-document Dart [String].
  static BackupDecodedImport decodeImportUtf8Bytes(
    Uint8List utf8Bytes,
    int expectedMigrationVersion, {
    String invalidEncodingMessage = 'Selected file is not valid JSON',
  }) {
    final Object? rawRoot;
    try {
      rawRoot = _utf8JsonDecoder.convert(utf8Bytes);
    } on FormatException {
      throw BackupImportValidationException(invalidEncodingMessage);
    }
    return _decodeImportRoot(rawRoot, expectedMigrationVersion);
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
            'Unknown backup table',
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
    return _decodeImportRoot(rawRoot, expectedMigrationVersion);
  }

  /// Directly validates raw SQLite row maps for all 44 domain tables without
  /// serializing to or reparsing JSON. Enforces strict boolean (`0`/`1`),
  /// finite numeric, temporal, domain-range, and required singleton checks.
  static BackupDecodedImport decodeRawSnapshot({
    required int migrationVersion,
    required int expectedMigrationVersion,
    required Map<String, List<Map<String, Object?>>> tableRows,
  }) {
    if (migrationVersion != expectedMigrationVersion) {
      throw BackupImportValidationException(
        'Database snapshot migration version ($migrationVersion) does not match '
        'app version ($expectedMigrationVersion)',
      );
    }

    const prefix = 'Invalid database snapshot';
    final tableCounts = <String, int>{};
    final parsedTables = <BackupImportTableRows>[];
    var totalRows = 0;

    for (final spec in _backupTableSpecs) {
      final rawRows = tableRows[spec.tableName];
      if (rawRows == null) {
        throw BackupImportValidationException(
          '$prefix: missing table "${spec.tableName}"',
        );
      }

      final boolCols = _boolColumnsByTable[spec.tableName];
      final rows = <Map<String, Object?>>[];
      List<String>? temporalColumns;
      for (final item in rawRows) {
        try {
          if (boolCols != null) {
            for (final col in boolCols) {
              final value = item[col];
              if (value is! int || (value != 0 && value != 1)) {
                throw FormatException(
                  'Invalid boolean integer in "${spec.tableName}.$col"',
                );
              }
            }
          }
          for (final entry in item.entries) {
            final value = entry.value;
            if (value is double && !value.isFinite) {
              throw FormatException(
                'Non-finite numeric value in "${spec.tableName}.${entry.key}"',
              );
            }
          }

          final parsedRow = spec.parseDbRow(item);
          temporalColumns ??= _temporalColumnsForRow(parsedRow);
          _validateRowTemporalFields(
            spec.tableName,
            parsedRow,
            temporalColumns,
          );
          rows.add(parsedRow);
        } catch (_) {
          throw BackupImportValidationException(
            '$prefix: invalid data in "${spec.tableName}"',
          );
        }
      }

      tableCounts[spec.tableName] = rows.length;
      parsedTables.add(BackupImportTableRows(spec.tableName, rows));
      totalRows += rows.length;
    }

    return _finalizeDecodedImport(
      migrationVersion: migrationVersion,
      tableCounts: tableCounts,
      parsedTables: parsedTables,
      totalRows: totalRows,
      errorPrefix: prefix,
    );
  }

  static Future<BackupDecodedImport> decodeRawSnapshotInIsolate({
    required int migrationVersion,
    required int expectedMigrationVersion,
    required Map<String, List<Map<String, Object?>>> tableRows,
  }) => Isolate.run(
    () => decodeRawSnapshot(
      migrationVersion: migrationVersion,
      expectedMigrationVersion: expectedMigrationVersion,
      tableRows: tableRows,
    ),
  );

  static BackupDecodedImport _finalizeDecodedImport({
    required int migrationVersion,
    required Map<String, int> tableCounts,
    required List<BackupImportTableRows> parsedTables,
    required int totalRows,
    required String errorPrefix,
  }) {
    final profileCount = tableCounts[Profile.table] ?? 0;
    final systemCount = tableCounts[System.table] ?? 0;
    if (profileCount == 0 || systemCount == 0) {
      throw BackupImportValidationException(
        '$errorPrefix: profile and system data are required',
      );
    }
    if (profileCount > 1 || systemCount > 1) {
      throw BackupImportValidationException(
        '$errorPrefix: expected a single profile and system record',
      );
    }

    final systemRows = parsedTables
        .firstWhere((entry) => entry.tableName == System.table)
        .rows;
    final importedSystem = System.fromMap(systemRows.single);
    if (importedSystem.initialSetup != SetUpStatus.completed) {
      throw BackupImportValidationException(
        '$errorPrefix: incomplete onboarding state',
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

  static BackupDecodedImport _decodeImportRoot(
    Object? rawRoot,
    int expectedMigrationVersion,
  ) {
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

    for (final spec in _backupTableSpecs) {
      final rawRows = rawTables.remove(spec.tableName);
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
      List<String>? temporalColumns;
      for (final item in rawRows) {
        if (item is! Map<String, dynamic>) {
          throw BackupImportValidationException(
            'Invalid JSON export format: malformed row in "${spec.tableName}"',
          );
        }
        try {
          final parsedRow = spec.parseRow(item);
          temporalColumns ??= _temporalColumnsForRow(parsedRow);
          _validateRowTemporalFields(
            spec.tableName,
            parsedRow,
            temporalColumns,
          );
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

    return _finalizeDecodedImport(
      migrationVersion: migrationVersion,
      tableCounts: tableCounts,
      parsedTables: parsedTables,
      totalRows: totalRows,
      errorPrefix: 'Invalid JSON export format',
    );
  }

  static Map<String, Object?> _validateWeightRecord(WeightRecord record) {
    if (record.weight <= 0) {
      throw const FormatException('Weight record must be greater than zero');
    }
    final fat = record.fatPercentage;
    // Stored as integer hundredths of a percent (e.g. 20.00% -> 2000).
    if (fat != null && (fat < 0 || fat > 10000)) {
      throw const FormatException(
        'Weight record fat percentage must be between 0 and 10000 (0%-100%)',
      );
    }
    return record.toMap();
  }

  static Map<String, Object?> _validateExerciseRecord(ExerciseRecord record) {
    if (record.weight < 0) {
      throw const FormatException('Exercise record weight cannot be negative');
    }
    if (record.reps < 0) {
      throw const FormatException('Exercise record reps cannot be negative');
    }
    return record.toMap();
  }

  static Map<String, Object?> _validateCardioExerciseRecord(
    CardioExerciseRecord record,
  ) {
    if (record.quantity < 0) {
      throw const FormatException(
        'Cardio exercise record quantity cannot be negative',
      );
    }
    if (record.durationSecs < 0) {
      throw const FormatException(
        'Cardio exercise record duration cannot be negative',
      );
    }
    if (record.mode == CardioBaseMode.units && record.quantity <= 0) {
      throw const FormatException(
        'Cardio exercise record quantity must be positive for units mode',
      );
    }
    if (record.mode == CardioBaseMode.time && record.durationSecs <= 0) {
      throw const FormatException(
        'Cardio exercise record duration must be positive for time mode',
      );
    }
    if (record.rpe != null && (record.rpe! < 1 || record.rpe! > 10)) {
      throw const FormatException(
        'Cardio exercise record RPE must be between 1 and 10',
      );
    }
    return record.toMap();
  }

  static Map<String, Object?> _validateWorkoutCardioSetExerciseRecord(
    WorkoutCardioSetExerciseRecord record,
  ) {
    if (record.quantity < 0) {
      throw const FormatException(
        'Workout cardio record quantity cannot be negative',
      );
    }
    if (record.durationSecs < 0) {
      throw const FormatException(
        'Workout cardio record duration cannot be negative',
      );
    }
    if (record.rpe < 0 || record.rpe > 10) {
      throw const FormatException(
        'Workout cardio record RPE must be between 0 and 10',
      );
    }
    return record.toMap();
  }

  static final List<_BackupTableSpec> _backupTableSpecs = <_BackupTableSpec>[
    _BackupTableSpec(
      Profile.table,
      [for (final c in ProfileColumns.values) c.value],
      (j) => Profile.fromJson(j).toMap(),
      (r) => Profile.fromMap(r).toMap(),
      (r) => Profile.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      System.table,
      [for (final c in SystemColumns.values) c.value],
      (j) => System.fromJson(j).toMap(),
      (r) => System.fromMap(r).toMap(),
      (r) => System.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      RemindersConfig.table,
      [for (final c in RemindersConfigColumns.values) c.value],
      (j) => RemindersConfig.fromJson(j).toMap(),
      (r) => RemindersConfig.fromMap(r).toMap(),
      (r) => RemindersConfig.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      SeedPackRecord.table,
      [for (final c in SeedPackColumns.values) c.value],
      (j) => SeedPackRecord.fromJson(j).toMap(),
      (r) => SeedPackRecord.fromMap(r).toMap(),
      (r) => SeedPackRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WeightGoal.table,
      [for (final c in WeightGoalColumns.values) c.value],
      (j) => WeightGoal.fromJson(j).toMap(),
      (r) => WeightGoal.fromMap(r).toMap(),
      (r) => WeightGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WeightRecord.table,
      [for (final c in WeightRecordColumns.values) c.value],
      (j) => _validateWeightRecord(WeightRecord.fromJson(j)),
      (r) => _validateWeightRecord(WeightRecord.fromMap(r)),
      (r) => WeightRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Equipment.table,
      [for (final c in EquipmentColumns.values) c.value],
      (j) => Equipment.fromJson(j).toMap(),
      (r) => Equipment.fromMap(r).toMap(),
      (r) => Equipment.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Exercise.table,
      [for (final c in ExerciseColumns.values) c.value],
      (j) => Exercise.fromJson(j).toMap(),
      (r) => Exercise.fromMap(r).toMap(),
      (r) => Exercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      StrengthExercise.table,
      [for (final c in StrengthExerciseColumns.values) c.value],
      (j) => StrengthExercise.fromJson(j).toMap(),
      (r) => StrengthExercise.fromMap(r).toMap(),
      (r) => StrengthExercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      CardioExercise.table,
      [for (final c in CardioExerciseColumns.values) c.value],
      (j) => CardioExercise.fromJson(j).toMap(),
      (r) => CardioExercise.fromMap(r).toMap(),
      (r) => CardioExercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      ExerciseEquipment.table,
      [for (final c in ExerciseEquipmentColumns.values) c.value],
      (j) => ExerciseEquipment.fromJson(j).toMap(),
      (r) => ExerciseEquipment.fromMap(r).toMap(),
      (r) => ExerciseEquipment.fromMap(r).toJson(),
      orderBy:
          '${ExerciseEquipmentColumns.exerciseId.orderAsc}, ${ExerciseEquipmentColumns.equipmentId.orderAsc}',
    ),
    _BackupTableSpec(
      ExerciseRecord.table,
      [for (final c in ExerciseRecordColumns.values) c.value],
      (j) => _validateExerciseRecord(ExerciseRecord.fromJson(j)),
      (r) => _validateExerciseRecord(ExerciseRecord.fromMap(r)),
      (r) => ExerciseRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      CardioExerciseRecord.table,
      [for (final c in CardioExerciseRecordColumns.values) c.value],
      (j) => _validateCardioExerciseRecord(CardioExerciseRecord.fromJson(j)),
      (r) => _validateCardioExerciseRecord(CardioExerciseRecord.fromMap(r)),
      (r) => CardioExerciseRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      StrengthGoal.table,
      [for (final c in StrengthGoalColumns.values) c.value],
      (j) => StrengthGoal.fromJson(j).toMap(),
      (r) => StrengthGoal.fromMap(r).toMap(),
      (r) => StrengthGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      CardioGoal.table,
      [for (final c in CardioGoalColumns.values) c.value],
      (j) => CardioGoal.fromJson(j).toMap(),
      (r) => CardioGoal.fromMap(r).toMap(),
      (r) => CardioGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Workout.table,
      [for (final c in WorkoutColumns.values) c.value],
      (j) => Workout.fromJson(j).toMap(),
      (r) => Workout.fromMap(r).toMap(),
      (r) => Workout.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSet.table,
      [for (final c in WorkoutSetColumns.values) c.value],
      (j) => WorkoutSet.fromJson(j).toMap(),
      (r) => WorkoutSet.fromMap(r).toMap(),
      (r) => WorkoutSet.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetExercise.table,
      [for (final c in WorkoutSetExerciseColumns.values) c.value],
      (j) => WorkoutSetExercise.fromJson(j).toMap(),
      (r) => WorkoutSetExercise.fromMap(r).toMap(),
      (r) => WorkoutSetExercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetExerciseOption.table,
      [for (final c in WorkoutSetExerciseOptionColumns.values) c.value],
      (j) => WorkoutSetExerciseOption.fromJson(j).toMap(),
      (r) => WorkoutSetExerciseOption.fromMap(r).toMap(),
      (r) => WorkoutSetExerciseOption.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetExerciseTarget.table,
      [for (final c in WorkoutSetExerciseTargetColumns.values) c.value],
      (j) => WorkoutSetExerciseTarget.fromJson(j).toMap(),
      (r) => WorkoutSetExerciseTarget.fromMap(r).toMap(),
      (r) => WorkoutSetExerciseTarget.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutCardioSet.table,
      [for (final c in WorkoutCardioSetColumns.values) c.value],
      (j) => WorkoutCardioSet.fromJson(j).toMap(),
      (r) => WorkoutCardioSet.fromMap(r).toMap(),
      (r) => WorkoutCardioSet.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutCardioSetExercise.table,
      [for (final c in WorkoutCardioSetExerciseColumns.values) c.value],
      (j) => WorkoutCardioSetExercise.fromJson(j).toMap(),
      (r) => WorkoutCardioSetExercise.fromMap(r).toMap(),
      (r) => WorkoutCardioSetExercise.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutRecord.table,
      [for (final c in WorkoutRecordColumns.values) c.value],
      (j) => WorkoutRecord.fromJson(j).toMap(),
      (r) => WorkoutRecord.fromMap(r).toMap(),
      (r) => WorkoutRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetRecord.table,
      [for (final c in WorkoutSetRecordColumns.values) c.value],
      (j) => WorkoutSetRecord.fromJson(j).toMap(),
      (r) => WorkoutSetRecord.fromMap(r).toMap(),
      (r) => WorkoutSetRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutSetExerciseRecord.table,
      [for (final c in WorkoutSetExerciseRecordColumns.values) c.value],
      (j) => WorkoutSetExerciseRecord.fromJson(j).toMap(),
      (r) => WorkoutSetExerciseRecord.fromMap(r).toMap(),
      (r) => WorkoutSetExerciseRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutCardioSetRecord.table,
      [for (final c in WorkoutCardioSetRecordColumns.values) c.value],
      (j) => WorkoutCardioSetRecord.fromJson(j).toMap(),
      (r) => WorkoutCardioSetRecord.fromMap(r).toMap(),
      (r) => WorkoutCardioSetRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutCardioSetExerciseRecord.table,
      [for (final c in WorkoutCardioSetExerciseRecordColumns.values) c.value],
      (j) => _validateWorkoutCardioSetExerciseRecord(
        WorkoutCardioSetExerciseRecord.fromJson(j),
      ),
      (r) => _validateWorkoutCardioSetExerciseRecord(
        WorkoutCardioSetExerciseRecord.fromMap(r),
      ),
      (r) => WorkoutCardioSetExerciseRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlan.table,
      [for (final c in WorkoutPlanColumns.values) c.value],
      (j) => WorkoutPlan.fromJson(j).toMap(),
      (r) => WorkoutPlan.fromMap(r).toMap(),
      (r) => WorkoutPlan.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanWeek.table,
      [for (final c in WorkoutPlanWeekColumns.values) c.value],
      (j) => WorkoutPlanWeek.fromJson(j).toMap(),
      (r) => WorkoutPlanWeek.fromMap(r).toMap(),
      (r) => WorkoutPlanWeek.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanDay.table,
      [for (final c in WorkoutPlanDayColumns.values) c.value],
      (j) => WorkoutPlanDay.fromJson(j).toMap(),
      (r) => WorkoutPlanDay.fromMap(r).toMap(),
      (r) => WorkoutPlanDay.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanWorkout.table,
      [for (final c in WorkoutPlanWorkoutColumns.values) c.value],
      (j) => WorkoutPlanWorkout.fromJson(j).toMap(),
      (r) => WorkoutPlanWorkout.fromMap(r).toMap(),
      (r) => WorkoutPlanWorkout.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanRecord.table,
      [for (final c in WorkoutPlanRecordColumns.values) c.value],
      (j) => WorkoutPlanRecord.fromJson(j).toMap(),
      (r) => WorkoutPlanRecord.fromMap(r).toMap(),
      (r) => WorkoutPlanRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanWeekRecord.table,
      [for (final c in WorkoutPlanWeekRecordColumns.values) c.value],
      (j) => WorkoutPlanWeekRecord.fromJson(j).toMap(),
      (r) => WorkoutPlanWeekRecord.fromMap(r).toMap(),
      (r) => WorkoutPlanWeekRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanDayRecord.table,
      [for (final c in WorkoutPlanDayRecordColumns.values) c.value],
      (j) => WorkoutPlanDayRecord.fromJson(j).toMap(),
      (r) => WorkoutPlanDayRecord.fromMap(r).toMap(),
      (r) => WorkoutPlanDayRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WorkoutPlanWorkoutRecord.table,
      [for (final c in WorkoutPlanWorkoutRecordColumns.values) c.value],
      (j) => WorkoutPlanWorkoutRecord.fromJson(j).toMap(),
      (r) => WorkoutPlanWorkoutRecord.fromMap(r).toMap(),
      (r) => WorkoutPlanWorkoutRecord.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Food.table,
      [for (final c in FoodColumns.values) c.value],
      (j) => Food.fromJson(j).toMap(),
      (r) => Food.fromMap(r).toMap(),
      (r) => Food.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      FoodPortion.table,
      [for (final c in FoodPortionColumns.values) c.value],
      (j) => FoodPortion.fromJson(j).toMap(),
      (r) => FoodPortion.fromMap(r).toMap(),
      (r) => FoodPortion.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      Recipe.table,
      [for (final c in RecipeColumns.values) c.value],
      (j) => Recipe.fromJson(j).toMap(),
      (r) => Recipe.fromMap(r).toMap(),
      (r) => Recipe.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      RecipeItem.table,
      [for (final c in RecipeItemColumns.values) c.value],
      (j) => RecipeItem.fromJson(j).toMap(),
      (r) => RecipeItem.fromMap(r).toMap(),
      (r) => RecipeItem.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      WeekMacroGoal.table,
      [for (final c in WeekMacroGoalColumns.values) c.value],
      (j) => WeekMacroGoal.fromJson(j).toMap(),
      (r) => WeekMacroGoal.fromMap(r).toMap(),
      (r) => WeekMacroGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      DayMacroGoal.table,
      [for (final c in DayMacroGoalColumns.values) c.value],
      (j) => DayMacroGoal.fromJson(j).toMap(),
      (r) => DayMacroGoal.fromMap(r).toMap(),
      (r) => DayMacroGoal.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      DailyNutritionLog.table,
      [for (final c in DailyNutritionLogColumns.values) c.value],
      (j) => DailyNutritionLog.fromJson(j).toMap(),
      (r) => DailyNutritionLog.fromMap(r).toMap(),
      (r) => DailyNutritionLog.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      MealLog.table,
      [for (final c in MealLogColumns.values) c.value],
      (j) => MealLog.fromJson(j).toMap(),
      (r) => MealLog.fromMap(r).toMap(),
      (r) => MealLog.fromMap(r).toJson(),
    ),
    _BackupTableSpec(
      MealLogItem.table,
      [for (final c in MealLogItemColumns.values) c.value],
      (j) => MealLogItem.fromJson(j).toMap(),
      (r) => MealLogItem.fromMap(r).toMap(),
      (r) => MealLogItem.fromMap(r).toJson(),
    ),
  ];
}

final class _RafByteSink implements Sink<List<int>> {
  final RandomAccessFile _raf;

  _RafByteSink(this._raf);

  @override
  void add(List<int> data) => _raf.writeFromSync(data);

  @override
  void close() {}
}
