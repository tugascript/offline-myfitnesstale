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

import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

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
import '../../models/sqlite/workout_set_model.dart';
import '../../models/sqlite/workout_set_record_model.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../services/sqlite/join_dao.dart';
import '../../services/storage/local_file_storage_service.dart';
import '../../utils/enums.dart';
import '../../utils/time_of_day_value.dart';
import '../../utils/weekday_time_of_day_value.dart';
import '../core/repository.dart';
import 'dtos/db_snapshot_export_dto.dart';
import 'dtos/json_export_dto.dart';
import 'dtos/json_import_dto.dart';

final class BackupRepository implements Repository {
  static const String _sqliteMimeType = 'application/vnd.sqlite3';

  final DatabaseHelper _databaseHelper;
  final LocalFileStorageService _fileStorageService;
  final Dao<Migration> _migrationDao;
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

  final Logger _logger = Logger('Backup Repository');

  BackupRepository({
    required this._databaseHelper,
    required this._fileStorageService,
    required this._migrationDao,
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

  factory BackupRepository.create({
    DatabaseHelper? databaseHelper,
    LocalFileStorageService? fileStorageService,
  }) {
    final helper = databaseHelper ?? DatabaseHelper();
    final storage = fileStorageService ?? LocalFileStorageService.create();

    return BackupRepository(
      databaseHelper: helper,
      fileStorageService: storage,
      migrationDao: Dao<Migration>(
        databaseHelper: helper,
        tableName: Migration.table,
        fromMap: Migration.fromMap,
      ),
      profileDao: Dao<Profile>(
        databaseHelper: helper,
        tableName: Profile.table,
        fromMap: Profile.fromMap,
      ),
      systemDao: Dao<System>(
        databaseHelper: helper,
        tableName: System.table,
        fromMap: System.fromMap,
      ),
      remindersConfigDao: Dao<RemindersConfig>(
        databaseHelper: helper,
        tableName: RemindersConfig.table,
        fromMap: RemindersConfig.fromMap,
      ),
      weightRecordDao: Dao<WeightRecord>(
        databaseHelper: helper,
        tableName: WeightRecord.table,
        fromMap: WeightRecord.fromMap,
      ),
      weightGoalDao: Dao<WeightGoal>(
        databaseHelper: helper,
        tableName: WeightGoal.table,
        fromMap: WeightGoal.fromMap,
      ),
      equipmentDao: Dao<Equipment>(
        databaseHelper: helper,
        tableName: Equipment.table,
        fromMap: Equipment.fromMap,
      ),
      exerciseDao: Dao<Exercise>(
        databaseHelper: helper,
        tableName: Exercise.table,
        fromMap: Exercise.fromMap,
      ),
      strengthExerciseDao: Dao<StrengthExercise>(
        databaseHelper: helper,
        tableName: StrengthExercise.table,
        fromMap: StrengthExercise.fromMap,
      ),
      cardioExerciseDao: Dao<CardioExercise>(
        databaseHelper: helper,
        tableName: CardioExercise.table,
        fromMap: CardioExercise.fromMap,
      ),
      exerciseEquipmentDao: JoinDao<ExerciseEquipment, Equipment, Exercise>(
        databaseHelper: helper,
        tableName: ExerciseEquipment.table,
        primaryKeys: ExerciseEquipment.primaryKeys,
        fromMap: ExerciseEquipment.fromMap,
        joinTableName: Equipment.table,
        joinFromMap: Equipment.fromMap,
        reverseTableName: Exercise.table,
        reverseFromMap: Exercise.fromMap,
      ),
      exerciseRecordDao: Dao<ExerciseRecord>(
        databaseHelper: helper,
        tableName: ExerciseRecord.table,
        fromMap: ExerciseRecord.fromMap,
      ),
      strengthGoalDao: Dao<StrengthGoal>(
        databaseHelper: helper,
        tableName: StrengthGoal.table,
        fromMap: StrengthGoal.fromMap,
      ),
      cardioGoalDao: Dao<CardioGoal>(
        databaseHelper: helper,
        tableName: CardioGoal.table,
        fromMap: CardioGoal.fromMap,
      ),
      workoutDao: Dao<Workout>(
        databaseHelper: helper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      ),
      workoutSetDao: Dao<WorkoutSet>(
        databaseHelper: helper,
        tableName: WorkoutSet.table,
        fromMap: WorkoutSet.fromMap,
      ),
      workoutSetExerciseDao: Dao<WorkoutSetExercise>(
        databaseHelper: helper,
        tableName: WorkoutSetExercise.table,
        fromMap: WorkoutSetExercise.fromMap,
      ),
      workoutSetExerciseOptionDao: Dao<WorkoutSetExerciseOption>(
        databaseHelper: helper,
        tableName: WorkoutSetExerciseOption.table,
        fromMap: WorkoutSetExerciseOption.fromMap,
      ),
      workoutCardioSetDao: Dao<WorkoutCardioSet>(
        databaseHelper: helper,
        tableName: WorkoutCardioSet.table,
        fromMap: WorkoutCardioSet.fromMap,
      ),
      workoutCardioSetExerciseDao: Dao<WorkoutCardioSetExercise>(
        databaseHelper: helper,
        tableName: WorkoutCardioSetExercise.table,
        fromMap: WorkoutCardioSetExercise.fromMap,
      ),
      workoutRecordDao: Dao<WorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutRecord.table,
        fromMap: WorkoutRecord.fromMap,
      ),
      workoutSetRecordDao: Dao<WorkoutSetRecord>(
        databaseHelper: helper,
        tableName: WorkoutSetRecord.table,
        fromMap: WorkoutSetRecord.fromMap,
      ),
      workoutSetExerciseRecordDao: Dao<WorkoutSetExerciseRecord>(
        databaseHelper: helper,
        tableName: WorkoutSetExerciseRecord.table,
        fromMap: WorkoutSetExerciseRecord.fromMap,
      ),
      workoutCardioSetRecordDao: Dao<WorkoutCardioSetRecord>(
        databaseHelper: helper,
        tableName: WorkoutCardioSetRecord.table,
        fromMap: WorkoutCardioSetRecord.fromMap,
      ),
      workoutCardioSetExerciseRecordDao: Dao<WorkoutCardioSetExerciseRecord>(
        databaseHelper: helper,
        tableName: WorkoutCardioSetExerciseRecord.table,
        fromMap: WorkoutCardioSetExerciseRecord.fromMap,
      ),
      workoutPlanDao: Dao<WorkoutPlan>(
        databaseHelper: helper,
        tableName: WorkoutPlan.table,
        fromMap: WorkoutPlan.fromMap,
      ),
      workoutPlanWeekDao: Dao<WorkoutPlanWeek>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeek.table,
        fromMap: WorkoutPlanWeek.fromMap,
      ),
      workoutPlanDayDao: Dao<WorkoutPlanDay>(
        databaseHelper: helper,
        tableName: WorkoutPlanDay.table,
        fromMap: WorkoutPlanDay.fromMap,
      ),
      workoutPlanWorkoutDao: Dao<WorkoutPlanWorkout>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkout.table,
        fromMap: WorkoutPlanWorkout.fromMap,
      ),
      workoutPlanRecordDao: Dao<WorkoutPlanRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanRecord.table,
        fromMap: WorkoutPlanRecord.fromMap,
      ),
      workoutPlanWeekRecordDao: Dao<WorkoutPlanWeekRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeekRecord.table,
        fromMap: WorkoutPlanWeekRecord.fromMap,
      ),
      workoutPlanDayRecordDao: Dao<WorkoutPlanDayRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanDayRecord.table,
        fromMap: WorkoutPlanDayRecord.fromMap,
      ),
      workoutPlanWorkoutRecordDao: Dao<WorkoutPlanWorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkoutRecord.table,
        fromMap: WorkoutPlanWorkoutRecord.fromMap,
      ),
      foodDao: Dao<Food>(
        databaseHelper: helper,
        tableName: Food.table,
        fromMap: Food.fromMap,
      ),
      foodPortionDao: Dao<FoodPortion>(
        databaseHelper: helper,
        tableName: FoodPortion.table,
        fromMap: FoodPortion.fromMap,
      ),
      recipeDao: Dao<Recipe>(
        databaseHelper: helper,
        tableName: Recipe.table,
        fromMap: Recipe.fromMap,
      ),
      recipeItemDao: Dao<RecipeItem>(
        databaseHelper: helper,
        tableName: RecipeItem.table,
        fromMap: RecipeItem.fromMap,
      ),
      weekMacroGoalDao: Dao<WeekMacroGoal>(
        databaseHelper: helper,
        tableName: WeekMacroGoal.table,
        fromMap: WeekMacroGoal.fromMap,
      ),
      dayMacroGoalDao: Dao<DayMacroGoal>(
        databaseHelper: helper,
        tableName: DayMacroGoal.table,
        fromMap: DayMacroGoal.fromMap,
      ),
      dailyNutritionLogDao: Dao<DailyNutritionLog>(
        databaseHelper: helper,
        tableName: DailyNutritionLog.table,
        fromMap: DailyNutritionLog.fromMap,
      ),
      mealLogDao: Dao<MealLog>(
        databaseHelper: helper,
        tableName: MealLog.table,
        fromMap: MealLog.fromMap,
      ),
      mealLogItemDao: Dao<MealLogItem>(
        databaseHelper: helper,
        tableName: MealLogItem.table,
        fromMap: MealLogItem.fromMap,
      ),
    );
  }

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportDataToJson() async {
    _logger.info('Exporting local database data to JSON...');
    try {
      final snapshotResult = await _migrationDao
          .startTransaction<
            Result<_ExportSnapshot, ServiceError<OperationErrorTypes>>
          >((txn) async {
            final migrations = await _migrationDao.selectMany(
              where:
                  '${MigrationColumns.status.equal} AND ${MigrationColumns.direction.equal}',
              whereArgs: [
                MigrationStatus.applied.value,
                MigrationDirection.up.value,
              ],
              orderBy: [
                MigrationColumns.version.orderDesc,
                MigrationColumns.id.orderDesc,
              ],
              limit: 1,
              trx: txn,
            );
            if (migrations.isEmpty) {
              return err(
                const ServiceError(
                  type: OperationErrorTypes.operationFailure,
                  description: 'No applied migration metadata found for export',
                ),
              );
            }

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
            final workoutPlanWeekRecords = await _workoutPlanWeekRecordDao
                .selectMany(
                  orderBy: [WorkoutPlanWeekRecordColumns.id.orderAsc],
                  trx: txn,
                );
            final workoutPlanDayRecords = await _workoutPlanDayRecordDao
                .selectMany(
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
              _ExportSnapshot(
                latestMigration: migrations.first,
                tables: [
                  _ExportTableRows.models(Profile.table, profiles),
                  _ExportTableRows.models(System.table, systems),
                  _ExportTableRows.models(
                    RemindersConfig.table,
                    remindersConfigs,
                  ),
                  _ExportTableRows.models(WeightRecord.table, weightRecords),
                  _ExportTableRows.models(WeightGoal.table, weightGoals),
                  _ExportTableRows.models(Equipment.table, equipment),
                  _ExportTableRows.models(Exercise.table, exercises),
                  _ExportTableRows.models(
                    StrengthExercise.table,
                    strengthExercises,
                  ),
                  _ExportTableRows.models(
                    CardioExercise.table,
                    cardioExercises,
                  ),
                  _ExportTableRows.joinModels(
                    ExerciseEquipment.table,
                    exerciseEquipment,
                  ),
                  _ExportTableRows.models(
                    ExerciseRecord.table,
                    exerciseRecords,
                  ),
                  _ExportTableRows.models(StrengthGoal.table, strengthGoals),
                  _ExportTableRows.models(CardioGoal.table, cardioGoals),
                  _ExportTableRows.models(Workout.table, workouts),
                  _ExportTableRows.models(WorkoutSet.table, workoutSets),
                  _ExportTableRows.models(
                    WorkoutSetExercise.table,
                    workoutSetExercises,
                  ),
                  _ExportTableRows.models(
                    WorkoutSetExerciseOption.table,
                    workoutSetExerciseOptions,
                  ),
                  _ExportTableRows.models(
                    WorkoutCardioSet.table,
                    workoutCardioSets,
                  ),
                  _ExportTableRows.models(
                    WorkoutCardioSetExercise.table,
                    workoutCardioSetExercises,
                  ),
                  _ExportTableRows.models(WorkoutRecord.table, workoutRecords),
                  _ExportTableRows.models(
                    WorkoutSetRecord.table,
                    workoutSetRecords,
                  ),
                  _ExportTableRows.models(
                    WorkoutSetExerciseRecord.table,
                    workoutSetExerciseRecords,
                  ),
                  _ExportTableRows.models(
                    WorkoutCardioSetRecord.table,
                    workoutCardioSetRecords,
                  ),
                  _ExportTableRows.models(
                    WorkoutCardioSetExerciseRecord.table,
                    workoutCardioSetExerciseRecords,
                  ),
                  _ExportTableRows.models(WorkoutPlan.table, workoutPlans),
                  _ExportTableRows.models(
                    WorkoutPlanWeek.table,
                    workoutPlanWeeks,
                  ),
                  _ExportTableRows.models(
                    WorkoutPlanDay.table,
                    workoutPlanDays,
                  ),
                  _ExportTableRows.models(
                    WorkoutPlanWorkout.table,
                    workoutPlanWorkouts,
                  ),
                  _ExportTableRows.models(
                    WorkoutPlanRecord.table,
                    workoutPlanRecords,
                  ),
                  _ExportTableRows.models(
                    WorkoutPlanWeekRecord.table,
                    workoutPlanWeekRecords,
                  ),
                  _ExportTableRows.models(
                    WorkoutPlanDayRecord.table,
                    workoutPlanDayRecords,
                  ),
                  _ExportTableRows.models(
                    WorkoutPlanWorkoutRecord.table,
                    workoutPlanWorkoutRecords,
                  ),
                  _ExportTableRows.models(Food.table, foods),
                  _ExportTableRows.models(FoodPortion.table, foodPortions),
                  _ExportTableRows.models(Recipe.table, recipes),
                  _ExportTableRows.models(RecipeItem.table, recipeItems),
                  _ExportTableRows.models(WeekMacroGoal.table, weekMacroGoals),
                  _ExportTableRows.models(DayMacroGoal.table, dayMacroGoals),
                  _ExportTableRows.models(
                    DailyNutritionLog.table,
                    dailyNutritionLogs,
                  ),
                  _ExportTableRows.models(MealLog.table, mealLogs),
                  _ExportTableRows.models(MealLogItem.table, mealLogItems),
                ],
              ),
            );
          });

      if (snapshotResult.isErr()) {
        _logger.warning(
          'Export transaction failed: ${snapshotResult.error.description}',
        );
        return err(snapshotResult.error);
      }

      final snapshot = snapshotResult.value;
      final encoded = await _runExportInIsolate(snapshot);
      final savedFile = await _fileStorageService.saveExportJson(
        encoded.jsonContent,
      );
      final bool delivered;
      try {
        delivered = await _fileStorageService.presentExportFile(savedFile);
      } catch (_) {
        await _fileStorageService.cleanupExportFiles(
          directory: savedFile.parent,
        );
        rethrow;
      }

      if (!delivered) {
        await _fileStorageService.cleanupExportFiles(
          directory: savedFile.parent,
        );
        _logger.info('Data JSON export cancelled before external save');
        return ok(null);
      }

      final fileName = p.basename(savedFile.path);
      final usesExternalFlow = _fileStorageService.usesExternalExportFlow;
      if (usesExternalFlow) {
        await _fileStorageService.cleanupExportFiles(
          directory: savedFile.parent,
        );
      } else {
        await _fileStorageService.cleanupExportFiles(
          keepFile: savedFile,
          directory: savedFile.parent,
        );
      }

      _logger.info(
        'Exported ${encoded.totalRows} rows (migration v${encoded.migrationVersion}) to $fileName',
      );
      return ok(
        JsonExportDto(
          fileName: fileName,
          filePath: usesExternalFlow ? null : savedFile.path,
          migrationVersion: encoded.migrationVersion,
          exportedAt: DateTime.now().toUtc(),
          totalRows: encoded.totalRows,
          tableCounts: Map<String, int>.unmodifiable(encoded.tableCounts),
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to export data to JSON', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to export data to JSON',
        ),
      );
    }
  }

  Future<Result<DbSnapshotExportDto?, ServiceError<OperationErrorTypes>>>
  exportDatabaseSnapshot() async {
    _logger.info('Exporting local SQLite database snapshot...');
    try {
      final migrations = await _migrationDao.selectMany(
        where:
            '${MigrationColumns.status.equal} AND ${MigrationColumns.direction.equal}',
        whereArgs: [MigrationStatus.applied.value, MigrationDirection.up.value],
        orderBy: [
          MigrationColumns.version.orderDesc,
          MigrationColumns.id.orderDesc,
        ],
        limit: 1,
      );
      if (migrations.isEmpty) {
        _logger.warning(
          'Database snapshot export failed: no applied migration metadata found',
        );
        return err(
          const ServiceError(
            type: OperationErrorTypes.operationFailure,
            description: 'No applied migration metadata found for export',
          ),
        );
      }

      final latestMigration = migrations.first;
      final savedFile = await _fileStorageService.saveExportSnapshot(
        _databaseHelper.exportSnapshotTo,
      );
      final sizeBytes = await savedFile.length();
      final bool delivered;
      try {
        delivered = await _fileStorageService.presentExportFile(
          savedFile,
          mimeType: _sqliteMimeType,
        );
      } catch (_) {
        await _fileStorageService.cleanupExportFiles(
          directory: savedFile.parent,
        );
        rethrow;
      }

      if (!delivered) {
        await _fileStorageService.cleanupExportFiles(
          directory: savedFile.parent,
        );
        _logger.info('Database snapshot export cancelled before external save');
        return ok(null);
      }

      final fileName = p.basename(savedFile.path);
      final usesExternalFlow = _fileStorageService.usesExternalExportFlow;
      if (usesExternalFlow) {
        await _fileStorageService.cleanupExportFiles(
          directory: savedFile.parent,
        );
      } else {
        await _fileStorageService.cleanupExportFiles(
          keepFile: savedFile,
          directory: savedFile.parent,
        );
      }

      _logger.info(
        'Exported database snapshot ($sizeBytes bytes, migration v${latestMigration.version}) to $fileName',
      );
      return ok(
        DbSnapshotExportDto(
          fileName: fileName,
          filePath: usesExternalFlow ? null : savedFile.path,
          migrationVersion: latestMigration.version,
          exportedAt: DateTime.now().toUtc(),
          sizeBytes: sizeBytes,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to export database snapshot', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to export database snapshot',
        ),
      );
    }
  }

  Future<Result<JsonImportDto?, ServiceError<OperationErrorTypes>>>
  importDataFromJson() async {
    _logger.info('Importing local database data from JSON...');
    Directory? importsDir;
    try {
      final migrations = await _migrationDao.selectMany(
        where:
            '${MigrationColumns.status.equal} AND ${MigrationColumns.direction.equal}',
        whereArgs: [MigrationStatus.applied.value, MigrationDirection.up.value],
        orderBy: [
          MigrationColumns.version.orderDesc,
          MigrationColumns.id.orderDesc,
        ],
        limit: 1,
      );
      if (migrations.isEmpty) {
        _logger.warning(
          'JSON import failed: no applied migration metadata found',
        );
        return err(
          const ServiceError(
            type: OperationErrorTypes.operationFailure,
            description: 'No applied migration metadata found for import',
          ),
        );
      }

      final currentMigrationVersion = migrations.first.version;
      final stagedFile = await _fileStorageService.pickImportJsonFile();
      if (stagedFile == null) {
        _logger.info('Data JSON import cancelled by user');
        return ok(null);
      }

      importsDir = stagedFile.parent;
      final jsonContent = await stagedFile.readAsString();
      final decoded = await _runImportDecodeInIsolate(
        jsonContent,
        currentMigrationVersion,
      );

      await _migrationDao.startTransaction<void>((txn) async {
        for (final table in _importTableSpecs.reversed) {
          await txn.delete(table.tableName);
        }

        for (final tableRows in decoded.tables) {
          for (final row in tableRows.rows) {
            await txn.insert(tableRows.tableName, row);
          }
        }

        final fkViolations = await txn.rawQuery('PRAGMA foreign_key_check');
        if (fkViolations.isNotEmpty) {
          throw const _ImportValidationException(
            'Imported JSON contains invalid foreign key references',
          );
        }
      });

      _logger.info(
        'Imported ${decoded.totalRows} rows (migration v${decoded.migrationVersion}) from JSON',
      );
      return ok(
        JsonImportDto(
          migrationVersion: decoded.migrationVersion,
          importedAt: DateTime.now().toUtc(),
          totalRows: decoded.totalRows,
          tableCounts: Map<String, int>.unmodifiable(decoded.tableCounts),
        ),
      );
    } on _ImportValidationException catch (e) {
      _logger.warning('Invalid JSON import payload: ${e.message}');
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to import data from JSON', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to import data from JSON',
        ),
      );
    } finally {
      if (importsDir != null) {
        await _fileStorageService.cleanupImportFiles(directory: importsDir);
      }
    }
  }

  static Future<_DecodedImport> _runImportDecodeInIsolate(
    String jsonContent,
    int expectedMigrationVersion,
  ) {
    return Isolate.run(
      () => _decodeImportJson(jsonContent, expectedMigrationVersion),
    );
  }

  static _DecodedImport _decodeImportJson(
    String jsonContent,
    int expectedMigrationVersion,
  ) {
    final Object? rawRoot;
    try {
      rawRoot = jsonDecode(jsonContent);
    } on FormatException {
      throw const _ImportValidationException('Selected file is not valid JSON');
    }

    if (rawRoot is! Map<String, dynamic>) {
      throw const _ImportValidationException(
        'Invalid JSON export format: expected a JSON object',
      );
    }

    final rawMigration = rawRoot['latest_migration_data'];
    if (rawMigration is! Map<String, dynamic>) {
      throw const _ImportValidationException(
        'Invalid JSON export format: missing migration metadata',
      );
    }

    final migrationVersion = rawMigration[MigrationColumns.version.value];
    final migrationName = rawMigration[MigrationColumns.name.value];
    if (migrationVersion is! int ||
        migrationName is! String ||
        migrationName.trim().isEmpty) {
      throw const _ImportValidationException(
        'Invalid JSON export format: malformed migration metadata',
      );
    }
    if (migrationVersion != expectedMigrationVersion) {
      throw _ImportValidationException(
        'Incompatible export schema version (v$migrationVersion); '
        'expected v$expectedMigrationVersion',
      );
    }

    final rawTables = rawRoot['tables_data'];
    if (rawTables is! Map<String, dynamic>) {
      throw const _ImportValidationException(
        'Invalid JSON export format: missing tables_data',
      );
    }

    final tableCounts = <String, int>{};
    final parsedTables = <_ImportTableRows>[];
    var totalRows = 0;

    for (final spec in _importTableSpecs) {
      final rawRows = rawTables[spec.tableName];
      if (rawRows == null) {
        tableCounts[spec.tableName] = 0;
        parsedTables.add(_ImportTableRows(spec.tableName, const []));
        continue;
      }

      if (rawRows is! List) {
        throw _ImportValidationException(
          'Invalid JSON export format: table "${spec.tableName}" must be a list',
        );
      }

      final rows = <Map<String, Object?>>[];
      for (final item in rawRows) {
        if (item is! Map<String, dynamic>) {
          throw _ImportValidationException(
            'Invalid JSON export format: malformed row in "${spec.tableName}"',
          );
        }
        try {
          rows.add(spec.parseRow(item));
        } catch (_) {
          throw _ImportValidationException(
            'Invalid JSON export format: invalid data in "${spec.tableName}"',
          );
        }
      }

      tableCounts[spec.tableName] = rows.length;
      parsedTables.add(_ImportTableRows(spec.tableName, rows));
      totalRows += rows.length;
    }

    if ((tableCounts[Profile.table] ?? 0) == 0 ||
        (tableCounts[System.table] ?? 0) == 0) {
      throw const _ImportValidationException(
        'Invalid JSON export format: profile and system data are required',
      );
    }

    final systemRows = parsedTables
        .firstWhere((entry) => entry.tableName == System.table)
        .rows;
    final importedSystem = System.fromMap(systemRows.first);
    if (importedSystem.initialSetup != SetUpStatus.completed) {
      throw const _ImportValidationException(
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
        parsedTables[idx] = _ImportTableRows(RemindersConfig.table, [
          defaultReminders,
        ]);
      }
    }

    return _DecodedImport(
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

  static Future<_EncodedExport> _runExportInIsolate(_ExportSnapshot snapshot) {
    return Isolate.run(() => _encodeExportSnapshot(snapshot));
  }

  static _EncodedExport _encodeExportSnapshot(_ExportSnapshot snapshot) {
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

    return _EncodedExport(
      jsonContent: jsonEncode(payload),
      migrationVersion: snapshot.latestMigration.version,
      totalRows: totalRows,
      tableCounts: tableCounts,
    );
  }
}

final class _ExportSnapshot {
  final Migration latestMigration;
  final List<_ExportTableRows> tables;

  const _ExportSnapshot({required this.latestMigration, required this.tables});
}

final class _ExportTableRows {
  final String tableName;
  final bool isJoinTable;
  final List<Model> models;
  final List<JoinModel> joinModels;

  const _ExportTableRows.models(this.tableName, this.models)
    : isJoinTable = false,
      joinModels = const [];

  const _ExportTableRows.joinModels(this.tableName, this.joinModels)
    : isJoinTable = true,
      models = const [];
}

final class _EncodedExport {
  final String jsonContent;
  final int migrationVersion;
  final int totalRows;
  final Map<String, int> tableCounts;

  const _EncodedExport({
    required this.jsonContent,
    required this.migrationVersion,
    required this.totalRows,
    required this.tableCounts,
  });
}

final class _ImportTableSpec {
  final String tableName;
  final Map<String, Object?> Function(Map<String, dynamic> json) parseRow;

  const _ImportTableSpec(this.tableName, this.parseRow);
}

final class _ImportTableRows {
  final String tableName;
  final List<Map<String, Object?>> rows;

  const _ImportTableRows(this.tableName, this.rows);
}

final class _DecodedImport {
  final int migrationVersion;
  final int totalRows;
  final Map<String, int> tableCounts;
  final List<_ImportTableRows> tables;

  const _DecodedImport({
    required this.migrationVersion,
    required this.totalRows,
    required this.tableCounts,
    required this.tables,
  });
}

final class _ImportValidationException implements Exception {
  final String message;

  const _ImportValidationException(this.message);
}
