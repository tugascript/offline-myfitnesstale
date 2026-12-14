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
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../services/sqlite/join_dao.dart';
import '../../utils/enums.dart';
import 'backup_json_codec.dart';

/// Encapsulates multi-table snapshot reads and post-restore exercise integrity
/// validation across all 42 exported user/app SQLite tables.
final class BackupSnapshotStore {
  final Dao<Profile> _profileDao;
  final Dao<System> _systemDao;
  final Dao<RemindersConfig> _remindersConfigDao;
  final Dao<WeightRecord> _weightRecordDao;
  final Dao<WeightGoal> _weightGoalDao;
  final Dao<Equipment> _equipmentDao;
  final Dao<Exercise> _exerciseDao;
  final Dao<StrengthExercise> _strengthExerciseDao;
  final Dao<CardioExercise> _cardioExerciseDao;
  final JoinDao<ExerciseEquipment, Equipment, Exercise> _exerciseEquipmentDao;
  final Dao<ExerciseRecord> _exerciseRecordDao;
  final Dao<StrengthGoal> _strengthGoalDao;
  final Dao<CardioGoal> _cardioGoalDao;
  final Dao<Workout> _workoutDao;
  final Dao<WorkoutSet> _workoutSetDao;
  final Dao<WorkoutSetExercise> _workoutSetExerciseDao;
  final Dao<WorkoutSetExerciseOption> _workoutSetExerciseOptionDao;
  final Dao<WorkoutSetExerciseTarget> _workoutSetExerciseTargetDao;
  final Dao<WorkoutCardioSet> _workoutCardioSetDao;
  final Dao<WorkoutCardioSetExercise> _workoutCardioSetExerciseDao;
  final Dao<WorkoutRecord> _workoutRecordDao;
  final Dao<WorkoutSetRecord> _workoutSetRecordDao;
  final Dao<WorkoutSetExerciseRecord> _workoutSetExerciseRecordDao;
  final Dao<WorkoutCardioSetRecord> _workoutCardioSetRecordDao;
  final Dao<WorkoutCardioSetExerciseRecord> _workoutCardioSetExerciseRecordDao;
  final Dao<WorkoutPlan> _workoutPlanDao;
  final Dao<WorkoutPlanWeek> _workoutPlanWeekDao;
  final Dao<WorkoutPlanDay> _workoutPlanDayDao;
  final Dao<WorkoutPlanWorkout> _workoutPlanWorkoutDao;
  final Dao<WorkoutPlanRecord> _workoutPlanRecordDao;
  final Dao<WorkoutPlanWeekRecord> _workoutPlanWeekRecordDao;
  final Dao<WorkoutPlanDayRecord> _workoutPlanDayRecordDao;
  final Dao<WorkoutPlanWorkoutRecord> _workoutPlanWorkoutRecordDao;
  final Dao<Food> _foodDao;
  final Dao<FoodPortion> _foodPortionDao;
  final Dao<Recipe> _recipeDao;
  final Dao<RecipeItem> _recipeItemDao;
  final Dao<WeekMacroGoal> _weekMacroGoalDao;
  final Dao<DayMacroGoal> _dayMacroGoalDao;
  final Dao<DailyNutritionLog> _dailyNutritionLogDao;
  final Dao<MealLog> _mealLogDao;
  final Dao<MealLogItem> _mealLogItemDao;

  final Logger _logger = Logger('Backup Snapshot Store');

  BackupSnapshotStore({
    required this._profileDao,
    required this._systemDao,
    required this._remindersConfigDao,
    required this._weightRecordDao,
    required this._weightGoalDao,
    required this._equipmentDao,
    required this._exerciseDao,
    required this._strengthExerciseDao,
    required this._cardioExerciseDao,
    required this._exerciseEquipmentDao,
    required this._exerciseRecordDao,
    required this._strengthGoalDao,
    required this._cardioGoalDao,
    required this._workoutDao,
    required this._workoutSetDao,
    required this._workoutSetExerciseDao,
    required this._workoutSetExerciseOptionDao,
    required this._workoutSetExerciseTargetDao,
    required this._workoutCardioSetDao,
    required this._workoutCardioSetExerciseDao,
    required this._workoutRecordDao,
    required this._workoutSetRecordDao,
    required this._workoutSetExerciseRecordDao,
    required this._workoutCardioSetRecordDao,
    required this._workoutCardioSetExerciseRecordDao,
    required this._workoutPlanDao,
    required this._workoutPlanWeekDao,
    required this._workoutPlanDayDao,
    required this._workoutPlanWorkoutDao,
    required this._workoutPlanRecordDao,
    required this._workoutPlanWeekRecordDao,
    required this._workoutPlanDayRecordDao,
    required this._workoutPlanWorkoutRecordDao,
    required this._foodDao,
    required this._foodPortionDao,
    required this._recipeDao,
    required this._recipeItemDao,
    required this._weekMacroGoalDao,
    required this._dayMacroGoalDao,
    required this._dailyNutritionLogDao,
    required this._mealLogDao,
    required this._mealLogItemDao,
  });

  factory BackupSnapshotStore.create({required DatabaseHelper databaseHelper}) {
    return BackupSnapshotStore(
      profileDao: Dao<Profile>(
        databaseHelper: databaseHelper,
        tableName: Profile.table,
        fromMap: Profile.fromMap,
      ),
      systemDao: Dao<System>(
        databaseHelper: databaseHelper,
        tableName: System.table,
        fromMap: System.fromMap,
      ),
      remindersConfigDao: Dao<RemindersConfig>(
        databaseHelper: databaseHelper,
        tableName: RemindersConfig.table,
        fromMap: RemindersConfig.fromMap,
      ),
      weightRecordDao: Dao<WeightRecord>(
        databaseHelper: databaseHelper,
        tableName: WeightRecord.table,
        fromMap: WeightRecord.fromMap,
      ),
      weightGoalDao: Dao<WeightGoal>(
        databaseHelper: databaseHelper,
        tableName: WeightGoal.table,
        fromMap: WeightGoal.fromMap,
      ),
      equipmentDao: Dao<Equipment>(
        databaseHelper: databaseHelper,
        tableName: Equipment.table,
        fromMap: Equipment.fromMap,
      ),
      exerciseDao: Dao<Exercise>(
        databaseHelper: databaseHelper,
        tableName: Exercise.table,
        fromMap: Exercise.fromMap,
      ),
      strengthExerciseDao: Dao<StrengthExercise>(
        databaseHelper: databaseHelper,
        tableName: StrengthExercise.table,
        fromMap: StrengthExercise.fromMap,
      ),
      cardioExerciseDao: Dao<CardioExercise>(
        databaseHelper: databaseHelper,
        tableName: CardioExercise.table,
        fromMap: CardioExercise.fromMap,
      ),
      exerciseEquipmentDao: JoinDao<ExerciseEquipment, Equipment, Exercise>(
        databaseHelper: databaseHelper,
        tableName: ExerciseEquipment.table,
        primaryKeys: ExerciseEquipment.primaryKeys,
        fromMap: ExerciseEquipment.fromMap,
        joinTableName: Equipment.table,
        joinFromMap: Equipment.fromMap,
        reverseTableName: Exercise.table,
        reverseFromMap: Exercise.fromMap,
      ),
      exerciseRecordDao: Dao<ExerciseRecord>(
        databaseHelper: databaseHelper,
        tableName: ExerciseRecord.table,
        fromMap: ExerciseRecord.fromMap,
      ),
      strengthGoalDao: Dao<StrengthGoal>(
        databaseHelper: databaseHelper,
        tableName: StrengthGoal.table,
        fromMap: StrengthGoal.fromMap,
      ),
      cardioGoalDao: Dao<CardioGoal>(
        databaseHelper: databaseHelper,
        tableName: CardioGoal.table,
        fromMap: CardioGoal.fromMap,
      ),
      workoutDao: Dao<Workout>(
        databaseHelper: databaseHelper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      ),
      workoutSetDao: Dao<WorkoutSet>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSet.table,
        fromMap: WorkoutSet.fromMap,
      ),
      workoutSetExerciseDao: Dao<WorkoutSetExercise>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSetExercise.table,
        fromMap: WorkoutSetExercise.fromMap,
      ),
      workoutSetExerciseOptionDao: Dao<WorkoutSetExerciseOption>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSetExerciseOption.table,
        fromMap: WorkoutSetExerciseOption.fromMap,
      ),
      workoutSetExerciseTargetDao: Dao<WorkoutSetExerciseTarget>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSetExerciseTarget.table,
        fromMap: WorkoutSetExerciseTarget.fromMap,
      ),
      workoutCardioSetDao: Dao<WorkoutCardioSet>(
        databaseHelper: databaseHelper,
        tableName: WorkoutCardioSet.table,
        fromMap: WorkoutCardioSet.fromMap,
      ),
      workoutCardioSetExerciseDao: Dao<WorkoutCardioSetExercise>(
        databaseHelper: databaseHelper,
        tableName: WorkoutCardioSetExercise.table,
        fromMap: WorkoutCardioSetExercise.fromMap,
      ),
      workoutRecordDao: Dao<WorkoutRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutRecord.table,
        fromMap: WorkoutRecord.fromMap,
      ),
      workoutSetRecordDao: Dao<WorkoutSetRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSetRecord.table,
        fromMap: WorkoutSetRecord.fromMap,
      ),
      workoutSetExerciseRecordDao: Dao<WorkoutSetExerciseRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutSetExerciseRecord.table,
        fromMap: WorkoutSetExerciseRecord.fromMap,
      ),
      workoutCardioSetRecordDao: Dao<WorkoutCardioSetRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutCardioSetRecord.table,
        fromMap: WorkoutCardioSetRecord.fromMap,
      ),
      workoutCardioSetExerciseRecordDao: Dao<WorkoutCardioSetExerciseRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutCardioSetExerciseRecord.table,
        fromMap: WorkoutCardioSetExerciseRecord.fromMap,
      ),
      workoutPlanDao: Dao<WorkoutPlan>(
        databaseHelper: databaseHelper,
        tableName: WorkoutPlan.table,
        fromMap: WorkoutPlan.fromMap,
      ),
      workoutPlanWeekDao: Dao<WorkoutPlanWeek>(
        databaseHelper: databaseHelper,
        tableName: WorkoutPlanWeek.table,
        fromMap: WorkoutPlanWeek.fromMap,
      ),
      workoutPlanDayDao: Dao<WorkoutPlanDay>(
        databaseHelper: databaseHelper,
        tableName: WorkoutPlanDay.table,
        fromMap: WorkoutPlanDay.fromMap,
      ),
      workoutPlanWorkoutDao: Dao<WorkoutPlanWorkout>(
        databaseHelper: databaseHelper,
        tableName: WorkoutPlanWorkout.table,
        fromMap: WorkoutPlanWorkout.fromMap,
      ),
      workoutPlanRecordDao: Dao<WorkoutPlanRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutPlanRecord.table,
        fromMap: WorkoutPlanRecord.fromMap,
      ),
      workoutPlanWeekRecordDao: Dao<WorkoutPlanWeekRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutPlanWeekRecord.table,
        fromMap: WorkoutPlanWeekRecord.fromMap,
      ),
      workoutPlanDayRecordDao: Dao<WorkoutPlanDayRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutPlanDayRecord.table,
        fromMap: WorkoutPlanDayRecord.fromMap,
      ),
      workoutPlanWorkoutRecordDao: Dao<WorkoutPlanWorkoutRecord>(
        databaseHelper: databaseHelper,
        tableName: WorkoutPlanWorkoutRecord.table,
        fromMap: WorkoutPlanWorkoutRecord.fromMap,
      ),
      foodDao: Dao<Food>(
        databaseHelper: databaseHelper,
        tableName: Food.table,
        fromMap: Food.fromMap,
      ),
      foodPortionDao: Dao<FoodPortion>(
        databaseHelper: databaseHelper,
        tableName: FoodPortion.table,
        fromMap: FoodPortion.fromMap,
      ),
      recipeDao: Dao<Recipe>(
        databaseHelper: databaseHelper,
        tableName: Recipe.table,
        fromMap: Recipe.fromMap,
      ),
      recipeItemDao: Dao<RecipeItem>(
        databaseHelper: databaseHelper,
        tableName: RecipeItem.table,
        fromMap: RecipeItem.fromMap,
      ),
      weekMacroGoalDao: Dao<WeekMacroGoal>(
        databaseHelper: databaseHelper,
        tableName: WeekMacroGoal.table,
        fromMap: WeekMacroGoal.fromMap,
      ),
      dayMacroGoalDao: Dao<DayMacroGoal>(
        databaseHelper: databaseHelper,
        tableName: DayMacroGoal.table,
        fromMap: DayMacroGoal.fromMap,
      ),
      dailyNutritionLogDao: Dao<DailyNutritionLog>(
        databaseHelper: databaseHelper,
        tableName: DailyNutritionLog.table,
        fromMap: DailyNutritionLog.fromMap,
      ),
      mealLogDao: Dao<MealLog>(
        databaseHelper: databaseHelper,
        tableName: MealLog.table,
        fromMap: MealLog.fromMap,
      ),
      mealLogItemDao: Dao<MealLogItem>(
        databaseHelper: databaseHelper,
        tableName: MealLogItem.table,
        fromMap: MealLogItem.fromMap,
      ),
    );
  }

  Future<Result<BackupExportSnapshot, ServiceError<OperationErrorTypes>>>
  captureSnapshot(Transaction txn, Migration latestMigration) async {
    try {
      final profiles = await _profileDao.selectMany(
        orderBy: [ProfileColumns.id.orderAsc],
        trx: txn,
      );
      final systems = await _systemDao.selectMany(
        orderBy: [SystemColumns.id.orderAsc],
        trx: txn,
      );
      final remindersConfigs = await _remindersConfigDao.selectMany(
        orderBy: [RemindersConfigColumns.id.orderAsc],
        trx: txn,
      );
      final weightRecords = await _weightRecordDao.selectMany(
        orderBy: [WeightRecordColumns.id.orderAsc],
        trx: txn,
      );
      final weightGoals = await _weightGoalDao.selectMany(
        orderBy: [WeightGoalColumns.id.orderAsc],
        trx: txn,
      );
      final equipment = await _equipmentDao.selectMany(
        orderBy: [EquipmentColumns.id.orderAsc],
        trx: txn,
      );
      final exercises = await _exerciseDao.selectMany(
        orderBy: [ExerciseColumns.id.orderAsc],
        trx: txn,
      );
      final strengthExercises = await _strengthExerciseDao.selectMany(
        orderBy: [StrengthExerciseColumns.id.orderAsc],
        trx: txn,
      );
      final cardioExercises = await _cardioExerciseDao.selectMany(
        orderBy: [CardioExerciseColumns.id.orderAsc],
        trx: txn,
      );
      final exerciseEquipment = await _exerciseEquipmentDao.selectMany(
        orderBy: [
          ExerciseEquipmentColumns.exerciseId.orderAsc,
          ExerciseEquipmentColumns.equipmentId.orderAsc,
        ],
        trx: txn,
      );
      final exerciseRecords = await _exerciseRecordDao.selectMany(
        orderBy: [ExerciseRecordColumns.id.orderAsc],
        trx: txn,
      );
      final strengthGoals = await _strengthGoalDao.selectMany(
        orderBy: [StrengthGoalColumns.id.orderAsc],
        trx: txn,
      );
      final cardioGoals = await _cardioGoalDao.selectMany(
        orderBy: [CardioGoalColumns.id.orderAsc],
        trx: txn,
      );
      final workouts = await _workoutDao.selectMany(
        orderBy: [WorkoutColumns.id.orderAsc],
        trx: txn,
      );
      final workoutSets = await _workoutSetDao.selectMany(
        orderBy: [WorkoutSetColumns.id.orderAsc],
        trx: txn,
      );
      final workoutSetExercises = await _workoutSetExerciseDao.selectMany(
        orderBy: [WorkoutSetExerciseColumns.id.orderAsc],
        trx: txn,
      );
      final workoutSetExerciseOptions = await _workoutSetExerciseOptionDao
          .selectMany(
            orderBy: [WorkoutSetExerciseOptionColumns.id.orderAsc],
            trx: txn,
          );
      final workoutSetExerciseTargets = await _workoutSetExerciseTargetDao
          .selectMany(
            orderBy: [WorkoutSetExerciseTargetColumns.id.orderAsc],
            trx: txn,
          );
      final workoutCardioSets = await _workoutCardioSetDao.selectMany(
        orderBy: [WorkoutCardioSetColumns.id.orderAsc],
        trx: txn,
      );
      final workoutCardioSetExercises = await _workoutCardioSetExerciseDao
          .selectMany(
            orderBy: [WorkoutCardioSetExerciseColumns.id.orderAsc],
            trx: txn,
          );
      final workoutRecords = await _workoutRecordDao.selectMany(
        orderBy: [WorkoutRecordColumns.id.orderAsc],
        trx: txn,
      );
      final workoutSetRecords = await _workoutSetRecordDao.selectMany(
        orderBy: [WorkoutSetRecordColumns.id.orderAsc],
        trx: txn,
      );
      final workoutSetExerciseRecords = await _workoutSetExerciseRecordDao
          .selectMany(
            orderBy: [WorkoutSetExerciseRecordColumns.id.orderAsc],
            trx: txn,
          );
      final workoutCardioSetRecords = await _workoutCardioSetRecordDao
          .selectMany(
            orderBy: [WorkoutCardioSetRecordColumns.id.orderAsc],
            trx: txn,
          );
      final workoutCardioSetExerciseRecords =
          await _workoutCardioSetExerciseRecordDao.selectMany(
            orderBy: [WorkoutCardioSetExerciseRecordColumns.id.orderAsc],
            trx: txn,
          );
      final workoutPlans = await _workoutPlanDao.selectMany(
        orderBy: [WorkoutPlanColumns.id.orderAsc],
        trx: txn,
      );
      final workoutPlanWeeks = await _workoutPlanWeekDao.selectMany(
        orderBy: [WorkoutPlanWeekColumns.id.orderAsc],
        trx: txn,
      );
      final workoutPlanDays = await _workoutPlanDayDao.selectMany(
        orderBy: [WorkoutPlanDayColumns.id.orderAsc],
        trx: txn,
      );
      final workoutPlanWorkouts = await _workoutPlanWorkoutDao.selectMany(
        orderBy: [WorkoutPlanWorkoutColumns.id.orderAsc],
        trx: txn,
      );
      final workoutPlanRecords = await _workoutPlanRecordDao.selectMany(
        orderBy: [WorkoutPlanRecordColumns.id.orderAsc],
        trx: txn,
      );
      final workoutPlanWeekRecords = await _workoutPlanWeekRecordDao.selectMany(
        orderBy: [WorkoutPlanWeekRecordColumns.id.orderAsc],
        trx: txn,
      );
      final workoutPlanDayRecords = await _workoutPlanDayRecordDao.selectMany(
        orderBy: [WorkoutPlanDayRecordColumns.id.orderAsc],
        trx: txn,
      );
      final workoutPlanWorkoutRecords = await _workoutPlanWorkoutRecordDao
          .selectMany(
            orderBy: [WorkoutPlanWorkoutRecordColumns.id.orderAsc],
            trx: txn,
          );
      final foods = await _foodDao.selectMany(
        orderBy: [FoodColumns.id.orderAsc],
        trx: txn,
      );
      final foodPortions = await _foodPortionDao.selectMany(
        orderBy: [FoodPortionColumns.id.orderAsc],
        trx: txn,
      );
      final recipes = await _recipeDao.selectMany(
        orderBy: [RecipeColumns.id.orderAsc],
        trx: txn,
      );
      final recipeItems = await _recipeItemDao.selectMany(
        orderBy: [RecipeItemColumns.id.orderAsc],
        trx: txn,
      );
      final weekMacroGoals = await _weekMacroGoalDao.selectMany(
        orderBy: [WeekMacroGoalColumns.id.orderAsc],
        trx: txn,
      );
      final dayMacroGoals = await _dayMacroGoalDao.selectMany(
        orderBy: [DayMacroGoalColumns.id.orderAsc],
        trx: txn,
      );
      final dailyNutritionLogs = await _dailyNutritionLogDao.selectMany(
        orderBy: [DailyNutritionLogColumns.id.orderAsc],
        trx: txn,
      );
      final mealLogs = await _mealLogDao.selectMany(
        orderBy: [MealLogColumns.id.orderAsc],
        trx: txn,
      );
      final mealLogItems = await _mealLogItemDao.selectMany(
        orderBy: [MealLogItemColumns.id.orderAsc],
        trx: txn,
      );

      return ok(
        BackupExportSnapshot(
          latestMigration: latestMigration,
          tables: [
            BackupExportTableRows.models(Profile.table, profiles),
            BackupExportTableRows.models(System.table, systems),
            BackupExportTableRows.models(
              RemindersConfig.table,
              remindersConfigs,
            ),
            BackupExportTableRows.models(WeightRecord.table, weightRecords),
            BackupExportTableRows.models(WeightGoal.table, weightGoals),
            BackupExportTableRows.models(Equipment.table, equipment),
            BackupExportTableRows.models(Exercise.table, exercises),
            BackupExportTableRows.models(
              StrengthExercise.table,
              strengthExercises,
            ),
            BackupExportTableRows.models(CardioExercise.table, cardioExercises),
            BackupExportTableRows.joinModels(
              ExerciseEquipment.table,
              exerciseEquipment,
            ),
            BackupExportTableRows.models(ExerciseRecord.table, exerciseRecords),
            BackupExportTableRows.models(StrengthGoal.table, strengthGoals),
            BackupExportTableRows.models(CardioGoal.table, cardioGoals),
            BackupExportTableRows.models(Workout.table, workouts),
            BackupExportTableRows.models(WorkoutSet.table, workoutSets),
            BackupExportTableRows.models(
              WorkoutSetExercise.table,
              workoutSetExercises,
            ),
            BackupExportTableRows.models(
              WorkoutSetExerciseOption.table,
              workoutSetExerciseOptions,
            ),
            BackupExportTableRows.models(
              WorkoutSetExerciseTarget.table,
              workoutSetExerciseTargets,
            ),
            BackupExportTableRows.models(
              WorkoutCardioSet.table,
              workoutCardioSets,
            ),
            BackupExportTableRows.models(
              WorkoutCardioSetExercise.table,
              workoutCardioSetExercises,
            ),
            BackupExportTableRows.models(WorkoutRecord.table, workoutRecords),
            BackupExportTableRows.models(
              WorkoutSetRecord.table,
              workoutSetRecords,
            ),
            BackupExportTableRows.models(
              WorkoutSetExerciseRecord.table,
              workoutSetExerciseRecords,
            ),
            BackupExportTableRows.models(
              WorkoutCardioSetRecord.table,
              workoutCardioSetRecords,
            ),
            BackupExportTableRows.models(
              WorkoutCardioSetExerciseRecord.table,
              workoutCardioSetExerciseRecords,
            ),
            BackupExportTableRows.models(WorkoutPlan.table, workoutPlans),
            BackupExportTableRows.models(
              WorkoutPlanWeek.table,
              workoutPlanWeeks,
            ),
            BackupExportTableRows.models(WorkoutPlanDay.table, workoutPlanDays),
            BackupExportTableRows.models(
              WorkoutPlanWorkout.table,
              workoutPlanWorkouts,
            ),
            BackupExportTableRows.models(
              WorkoutPlanRecord.table,
              workoutPlanRecords,
            ),
            BackupExportTableRows.models(
              WorkoutPlanWeekRecord.table,
              workoutPlanWeekRecords,
            ),
            BackupExportTableRows.models(
              WorkoutPlanDayRecord.table,
              workoutPlanDayRecords,
            ),
            BackupExportTableRows.models(
              WorkoutPlanWorkoutRecord.table,
              workoutPlanWorkoutRecords,
            ),
            BackupExportTableRows.models(Food.table, foods),
            BackupExportTableRows.models(FoodPortion.table, foodPortions),
            BackupExportTableRows.models(Recipe.table, recipes),
            BackupExportTableRows.models(RecipeItem.table, recipeItems),
            BackupExportTableRows.models(WeekMacroGoal.table, weekMacroGoals),
            BackupExportTableRows.models(DayMacroGoal.table, dayMacroGoals),
            BackupExportTableRows.models(
              DailyNutritionLog.table,
              dailyNutritionLogs,
            ),
            BackupExportTableRows.models(MealLog.table, mealLogs),
            BackupExportTableRows.models(MealLogItem.table, mealLogItems),
          ],
        ),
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
