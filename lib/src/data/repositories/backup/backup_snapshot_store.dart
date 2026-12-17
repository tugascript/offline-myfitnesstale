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
import '../../services/sqlite/database_helper.dart';
import '../../utils/enums.dart';
import 'backup_json_codec.dart';

/// Encapsulates single-batch raw multi-table snapshot reads and single-query
/// post-restore exercise integrity validation across all 42 exported tables.
final class BackupSnapshotStore {
  final Logger _logger = Logger('Backup Snapshot Store');

  BackupSnapshotStore();

  factory BackupSnapshotStore.create({
    required DatabaseHelper databaseHelper,
  }) => BackupSnapshotStore();

  static final List<(String table, String orderBy)> _tableSpecs = [
    (Profile.table, ProfileColumns.id.orderAsc),
    (System.table, SystemColumns.id.orderAsc),
    (RemindersConfig.table, RemindersConfigColumns.id.orderAsc),
    (WeightRecord.table, WeightRecordColumns.id.orderAsc),
    (WeightGoal.table, WeightGoalColumns.id.orderAsc),
    (Equipment.table, EquipmentColumns.id.orderAsc),
    (Exercise.table, ExerciseColumns.id.orderAsc),
    (StrengthExercise.table, StrengthExerciseColumns.id.orderAsc),
    (CardioExercise.table, CardioExerciseColumns.id.orderAsc),
    (
      ExerciseEquipment.table,
      '${ExerciseEquipmentColumns.exerciseId.orderAsc}, ${ExerciseEquipmentColumns.equipmentId.orderAsc}',
    ),
    (ExerciseRecord.table, ExerciseRecordColumns.id.orderAsc),
    (StrengthGoal.table, StrengthGoalColumns.id.orderAsc),
    (CardioGoal.table, CardioGoalColumns.id.orderAsc),
    (Workout.table, WorkoutColumns.id.orderAsc),
    (WorkoutSet.table, WorkoutSetColumns.id.orderAsc),
    (WorkoutSetExercise.table, WorkoutSetExerciseColumns.id.orderAsc),
    (
      WorkoutSetExerciseOption.table,
      WorkoutSetExerciseOptionColumns.id.orderAsc,
    ),
    (
      WorkoutSetExerciseTarget.table,
      WorkoutSetExerciseTargetColumns.id.orderAsc,
    ),
    (WorkoutCardioSet.table, WorkoutCardioSetColumns.id.orderAsc),
    (
      WorkoutCardioSetExercise.table,
      WorkoutCardioSetExerciseColumns.id.orderAsc,
    ),
    (WorkoutRecord.table, WorkoutRecordColumns.id.orderAsc),
    (WorkoutSetRecord.table, WorkoutSetRecordColumns.id.orderAsc),
    (
      WorkoutSetExerciseRecord.table,
      WorkoutSetExerciseRecordColumns.id.orderAsc,
    ),
    (WorkoutCardioSetRecord.table, WorkoutCardioSetRecordColumns.id.orderAsc),
    (
      WorkoutCardioSetExerciseRecord.table,
      WorkoutCardioSetExerciseRecordColumns.id.orderAsc,
    ),
    (WorkoutPlan.table, WorkoutPlanColumns.id.orderAsc),
    (WorkoutPlanWeek.table, WorkoutPlanWeekColumns.id.orderAsc),
    (WorkoutPlanDay.table, WorkoutPlanDayColumns.id.orderAsc),
    (WorkoutPlanWorkout.table, WorkoutPlanWorkoutColumns.id.orderAsc),
    (WorkoutPlanRecord.table, WorkoutPlanRecordColumns.id.orderAsc),
    (WorkoutPlanWeekRecord.table, WorkoutPlanWeekRecordColumns.id.orderAsc),
    (WorkoutPlanDayRecord.table, WorkoutPlanDayRecordColumns.id.orderAsc),
    (
      WorkoutPlanWorkoutRecord.table,
      WorkoutPlanWorkoutRecordColumns.id.orderAsc,
    ),
    (Food.table, FoodColumns.id.orderAsc),
    (FoodPortion.table, FoodPortionColumns.id.orderAsc),
    (Recipe.table, RecipeColumns.id.orderAsc),
    (RecipeItem.table, RecipeItemColumns.id.orderAsc),
    (WeekMacroGoal.table, WeekMacroGoalColumns.id.orderAsc),
    (DayMacroGoal.table, DayMacroGoalColumns.id.orderAsc),
    (DailyNutritionLog.table, DailyNutritionLogColumns.id.orderAsc),
    (MealLog.table, MealLogColumns.id.orderAsc),
    (MealLogItem.table, MealLogItemColumns.id.orderAsc),
  ];

  Future<Result<BackupRawSnapshot, ServiceError<OperationErrorTypes>>>
  captureRawSnapshot(Transaction txn, Migration latestMigration) async {
    try {
      final batch = txn.batch();
      for (final (table, orderBy) in _tableSpecs) {
        batch.query(table, orderBy: orderBy);
      }
      final results = await batch.commit();
      final tables = <BackupRawTableRows>[
        for (var i = 0; i < _tableSpecs.length; i++)
          BackupRawTableRows(
            _tableSpecs[i].$1,
            (results[i] as List<Object?>).cast<Map<String, Object?>>(),
          ),
      ];
      return ok(
        BackupRawSnapshot(latestMigration: latestMigration, tables: tables),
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

  Future<Result<void, ServiceError<OperationErrorTypes>>>
  validateImportedExerciseIntegrity(
    Transaction txn,
    Map<String, int> tableCounts,
  ) async {
    try {
      final branches = <String>[];
      final args = <Object?>[];

      void addInvalidRefCheck(
        String tableName,
        String exerciseIdCol,
        ExerciseType expectedType,
      ) {
        if ((tableCounts[tableName] ?? 0) == 0) return;
        branches.add(
          "SELECT 'incompatible_ref' AS err WHERE EXISTS ("
          'SELECT 1 FROM $tableName t '
          'LEFT JOIN ${Exercise.table} e '
          'ON e.${ExerciseColumns.id.value} = t.$exerciseIdCol '
          'WHERE e.${ExerciseColumns.id.value} IS NULL '
          'OR e.${ExerciseColumns.type.value} != ?)',
        );
        args.add(expectedType.value);
      }

      addInvalidRefCheck(
        StrengthExercise.table,
        StrengthExerciseColumns.exerciseId.value,
        ExerciseType.strength,
      );
      addInvalidRefCheck(
        CardioExercise.table,
        CardioExerciseColumns.exerciseId.value,
        ExerciseType.cardio,
      );

      if ((tableCounts[Exercise.table] ?? 0) > 0) {
        for (final (subTable, exCol, exType) in [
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
        ]) {
          branches.add(
            "SELECT 'missing_subtype' AS err WHERE EXISTS ("
            'SELECT 1 FROM ${Exercise.table} e '
            'LEFT JOIN $subTable s ON s.$exCol = e.${ExerciseColumns.id.value} '
            'WHERE e.${ExerciseColumns.type.value} = ? AND s.$exCol IS NULL)',
          );
          args.add(exType.value);
        }
      }

      for (final (tableName, exCol, exType) in [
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
      ]) {
        addInvalidRefCheck(tableName, exCol, exType);
      }

      if ((tableCounts[WorkoutSetExerciseTarget.table] ?? 0) > 0) {
        branches.add(
          "SELECT 'mismatched_target' AS err WHERE EXISTS ("
          'SELECT 1 FROM ${WorkoutSetExerciseTarget.table} t '
          'INNER JOIN ${WorkoutSetExercise.table} se '
          'ON se.${WorkoutSetExerciseColumns.id.value} = '
          't.${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value} '
          'WHERE t.${WorkoutSetExerciseTargetColumns.workoutId.value} != '
          'se.${WorkoutSetExerciseColumns.workoutId.value} '
          'OR t.${WorkoutSetExerciseTargetColumns.workoutVersion.value} != '
          'se.${WorkoutSetExerciseColumns.workoutVersion.value} '
          'OR t.${WorkoutSetExerciseTargetColumns.workoutSetId.value} != '
          'se.${WorkoutSetExerciseColumns.workoutSetId.value})',
        );
        branches.add(
          "SELECT 'unassigned_target' AS err WHERE EXISTS ("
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
          't.${WorkoutSetExerciseTargetColumns.exerciseId.value}))',
        );
        branches.add(
          "SELECT 'oob_target' AS err WHERE EXISTS ("
          'SELECT 1 FROM ${WorkoutSetExerciseTarget.table} t '
          'INNER JOIN ${WorkoutSetExercise.table} se '
          'ON se.${WorkoutSetExerciseColumns.id.value} = '
          't.${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value} '
          'INNER JOIN ${WorkoutSet.table} ws '
          'ON ws.${WorkoutSetColumns.id.value} = '
          'se.${WorkoutSetExerciseColumns.workoutSetId.value} '
          'WHERE t.${WorkoutSetExerciseTargetColumns.setNumber.value} IS NOT NULL '
          'AND t.${WorkoutSetExerciseTargetColumns.setNumber.value} > '
          'COALESCE(ws.${WorkoutSetColumns.maxSets.value}, ws.${WorkoutSetColumns.minSets.value}))',
        );
      }

      if (branches.isEmpty) return ok(null);

      final rows = await txn.rawQuery(
        '${branches.join(' UNION ALL ')} LIMIT 1',
        args,
      );
      if (rows.isEmpty) return ok(null);

      final message = switch (rows.first['err'] as String?) {
        'incompatible_ref' =>
          'Imported JSON contains incompatible exercise references',
        'missing_subtype' =>
          'Imported JSON contains exercises missing subtype details',
        'mismatched_target' => 'Imported JSON contains workout targets mismatched with their parent set exercise',
        'unassigned_target' => 'Imported JSON contains workout targets referencing unassigned exercises',
        'oob_target' => 'Imported JSON contains workout targets with set numbers exceeding the parent set limit',
        _ => 'Failed to validate imported exercise references',
      };
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: message,
        ),
      );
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
