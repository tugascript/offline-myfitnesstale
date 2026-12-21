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

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/cardio_exercise_model.dart';
import '../../models/sqlite/cardio_goal_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/migration_model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../models/sqlite/strength_goal_model.dart';
import '../../models/sqlite/workout_cardio_set_exercise_model.dart';
import '../../models/sqlite/workout_cardio_set_exercise_record_model.dart';
import '../../models/sqlite/workout_set_exercise_model.dart';
import '../../models/sqlite/workout_set_exercise_option_model.dart';
import '../../models/sqlite/workout_set_exercise_record_model.dart';
import '../../models/sqlite/workout_set_exercise_target_model.dart';
import '../../models/sqlite/workout_set_model.dart';
import '../../utils/enums.dart';
import 'backup_json_codec.dart';

/// Encapsulates multi-table snapshot reads and post-restore exercise integrity
/// validation across all 42 exported user/app SQLite tables.
final class BackupSnapshotStore {
  final Logger _logger = Logger('Backup Snapshot Store');

  BackupSnapshotStore();

  /// Reads raw SQLite rows for every exported table inside [txn] without
  /// deserializing models on the main isolate. Model mapping and JSON encoding
  /// run inside the backup worker isolate via [BackupJsonCodec].
  ///
  /// Verified against `sqflite_common` 2.5.17: `QueryResultSet` / `QueryRow`
  /// hold only pure Dart lists/maps of primitive column values, so they are
  /// safely sendable across [Isolate.run] on Android, iOS, and FFI.
  Future<Result<BackupExportSnapshot, ServiceError<OperationErrorTypes>>>
  captureSnapshot(Transaction txn, Migration latestMigration) async {
    try {
      final tables = <BackupExportTableRows>[];
      for (final spec in BackupJsonCodec.exportTableQueries) {
        final rows = await txn.query(spec.tableName, orderBy: spec.orderBy);
        tables.add(BackupExportTableRows.rawRows(spec.tableName, rows));
      }
      return ok(
        BackupExportSnapshot(latestMigration: latestMigration, tables: tables),
      );
    } catch (e, st) {
      _logger.severe('Failed to capture export snapshot', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to capture export snapshot',
        ),
      );
    }
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  _hasInvalidExerciseReference(
    Transaction txn, {
    required String tableName,
    required String exerciseIdColumn,
    required ExerciseType expectedType,
  }) async {
    try {
      final rows = await txn.rawQuery(
        'SELECT 1 FROM $tableName t '
        'LEFT JOIN ${Exercise.table} e '
        'ON e.${ExerciseColumns.id.value} = t.$exerciseIdColumn '
        'WHERE e.${ExerciseColumns.id.value} IS NULL '
        'OR e.${ExerciseColumns.type.value} != ? '
        'LIMIT 1',
        [expectedType.value],
      );
      return ok(rows.isNotEmpty);
    } catch (e, st) {
      _logger.severe('Failed to validate imported exercise integrity', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to validate imported exercise references',
        ),
      );
    }
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  _hasMissingExerciseSubtype(
    Transaction txn, {
    required String subtypeTable,
    required String exerciseIdColumn,
    required ExerciseType exerciseType,
  }) async {
    try {
      final rows = await txn.rawQuery(
        'SELECT 1 FROM ${Exercise.table} e '
        'LEFT JOIN $subtypeTable s '
        'ON s.$exerciseIdColumn = e.${ExerciseColumns.id.value} '
        'WHERE e.${ExerciseColumns.type.value} = ? '
        'AND s.$exerciseIdColumn IS NULL '
        'LIMIT 1',
        [exerciseType.value],
      );
      return ok(rows.isNotEmpty);
    } catch (e, st) {
      _logger.severe('Failed to validate imported exercise integrity', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to validate imported exercise references',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<OperationErrorTypes>>>
  validateImportedExerciseIntegrity(
    Transaction txn,
    Map<String, int> tableCounts,
  ) async {
    try {
      final subtypeDetailChecks = <(String, String, ExerciseType)>[
        (
          StrengthExercise.table,
          StrengthExerciseColumns.exerciseId.value,
          ExerciseType.strength,
        ),
        (
          CardioExercise.table,
          CardioExerciseColumns.exerciseId.value,
          ExerciseType.cardio,
        ),
      ];

      for (final (tableName, exerciseIdCol, expectedType)
          in subtypeDetailChecks) {
        if ((tableCounts[tableName] ?? 0) == 0) continue;
        final checkResult = await _hasInvalidExerciseReference(
          txn,
          tableName: tableName,
          exerciseIdColumn: exerciseIdCol,
          expectedType: expectedType,
        );
        if (checkResult.isErr()) {
          return err(checkResult.error);
        }
        if (checkResult.value) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description:
                  'Imported JSON contains incompatible exercise references',
            ),
          );
        }
      }

      if ((tableCounts[Exercise.table] ?? 0) > 0) {
        for (final (tableName, exerciseIdCol, exerciseType)
            in subtypeDetailChecks) {
          final checkResult = await _hasMissingExerciseSubtype(
            txn,
            subtypeTable: tableName,
            exerciseIdColumn: exerciseIdCol,
            exerciseType: exerciseType,
          );
          if (checkResult.isErr()) {
            return err(checkResult.error);
          }
          if (checkResult.value) {
            return err(
              const ServiceError(
                type: OperationErrorTypes.operationFailure,
                description:
                    'Imported JSON contains exercises missing subtype details',
              ),
            );
          }
        }
      }

      final referenceChecks = <(String, String, ExerciseType)>[
        (
          StrengthGoal.table,
          StrengthGoalColumns.exerciseId.value,
          ExerciseType.strength,
        ),
        (
          WorkoutSetExercise.table,
          WorkoutSetExerciseColumns.exerciseId.value,
          ExerciseType.strength,
        ),
        (
          WorkoutSetExerciseOption.table,
          WorkoutSetExerciseOptionColumns.exerciseId.value,
          ExerciseType.strength,
        ),
        (
          WorkoutSetExerciseTarget.table,
          WorkoutSetExerciseTargetColumns.exerciseId.value,
          ExerciseType.strength,
        ),
        (
          WorkoutSetExerciseRecord.table,
          WorkoutSetExerciseRecordColumns.exerciseId.value,
          ExerciseType.strength,
        ),
        (
          CardioGoal.table,
          CardioGoalColumns.exerciseId.value,
          ExerciseType.cardio,
        ),
        (
          WorkoutCardioSetExercise.table,
          WorkoutCardioSetExerciseColumns.exerciseId.value,
          ExerciseType.cardio,
        ),
        (
          WorkoutCardioSetExerciseRecord.table,
          WorkoutCardioSetExerciseRecordColumns.exerciseId.value,
          ExerciseType.cardio,
        ),
      ];

      for (final (tableName, exerciseIdCol, expectedType) in referenceChecks) {
        if ((tableCounts[tableName] ?? 0) == 0) continue;
        final checkResult = await _hasInvalidExerciseReference(
          txn,
          tableName: tableName,
          exerciseIdColumn: exerciseIdCol,
          expectedType: expectedType,
        );
        if (checkResult.isErr()) {
          return err(checkResult.error);
        }
        if (checkResult.value) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description:
                  'Imported JSON contains incompatible exercise references',
            ),
          );
        }
      }

      if ((tableCounts[WorkoutSetExerciseTarget.table] ?? 0) > 0) {
        final mismatchedTargets = await txn.rawQuery(
          'SELECT 1 FROM ${WorkoutSetExerciseTarget.table} t '
          'INNER JOIN ${WorkoutSetExercise.table} se '
          'ON se.${WorkoutSetExerciseColumns.id.value} = '
          't.${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value} '
          'WHERE t.${WorkoutSetExerciseTargetColumns.workoutId.value} != '
          'se.${WorkoutSetExerciseColumns.workoutId.value} '
          'OR t.${WorkoutSetExerciseTargetColumns.workoutVersion.value} != '
          'se.${WorkoutSetExerciseColumns.workoutVersion.value} '
          'OR t.${WorkoutSetExerciseTargetColumns.workoutSetId.value} != '
          'se.${WorkoutSetExerciseColumns.workoutSetId.value} '
          'LIMIT 1',
        );
        if (mismatchedTargets.isNotEmpty) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description: 'Imported JSON contains workout targets mismatched with their parent set exercise',
            ),
          );
        }

        final unassignedTargets = await txn.rawQuery(
          'SELECT 1 FROM ${WorkoutSetExerciseTarget.table} t '
          'INNER JOIN ${WorkoutSetExercise.table} se '
          'ON se.${WorkoutSetExerciseColumns.id.value} = '
          't.${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value} '
          'WHERE t.${WorkoutSetExerciseTargetColumns.exerciseId.value} != '
          'se.${WorkoutSetExerciseColumns.exerciseId.value} '
          'AND NOT EXISTS ('
          'SELECT 1 FROM ${WorkoutSetExerciseOption.table} o '
          'WHERE o.${WorkoutSetExerciseOptionColumns.workoutSetExerciseId.value} = '
          'se.${WorkoutSetExerciseColumns.id.value} '
          'AND o.${WorkoutSetExerciseOptionColumns.exerciseId.value} = '
          't.${WorkoutSetExerciseTargetColumns.exerciseId.value}'
          ') LIMIT 1',
        );
        if (unassignedTargets.isNotEmpty) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description: 'Imported JSON contains workout targets referencing unassigned exercises',
            ),
          );
        }

        final outOfBoundsTargets = await txn.rawQuery(
          'SELECT 1 FROM ${WorkoutSetExerciseTarget.table} t '
          'INNER JOIN ${WorkoutSetExercise.table} se '
          'ON se.${WorkoutSetExerciseColumns.id.value} = '
          't.${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value} '
          'INNER JOIN ${WorkoutSet.table} ws '
          'ON ws.${WorkoutSetColumns.id.value} = '
          'se.${WorkoutSetExerciseColumns.workoutSetId.value} '
          'WHERE t.${WorkoutSetExerciseTargetColumns.setNumber.value} IS NOT NULL '
          'AND t.${WorkoutSetExerciseTargetColumns.setNumber.value} > '
          'COALESCE(ws.${WorkoutSetColumns.maxSets.value}, ws.${WorkoutSetColumns.minSets.value}) '
          'LIMIT 1',
        );
        if (outOfBoundsTargets.isNotEmpty) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description: 'Imported JSON contains workout targets with set numbers exceeding the parent set limit',
            ),
          );
        }
      }

      return ok(null);
    } catch (e, st) {
      _logger.severe('Failed to validate imported exercise integrity', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to validate imported exercise references',
        ),
      );
    }
  }
}
