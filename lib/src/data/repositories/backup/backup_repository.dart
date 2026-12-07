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

import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/backup_passkeys_model.dart';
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
import '../../models/sqlite/workout_set_model.dart';
import '../../models/sqlite/workout_set_record_model.dart';
import '../../services/backup/backup_crypto.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../services/sqlite/join_dao.dart';
import '../../services/storage/local_file_storage_service.dart';
import '../../utils/backup_passkey.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/repository.dart';
import 'backup_binary_codec.dart';
import 'backup_json_codec.dart';
import 'dtos/db_snapshot_export_dto.dart';
import 'dtos/json_export_dto.dart';
import 'dtos/json_import_dto.dart';
import 'dtos/staged_import_dto.dart';

final class BackupRepository implements Repository {
  static const String _sqliteMimeType = 'application/vnd.sqlite3';
  static const String _binaryBackupMimeType = 'application/octet-stream';

  final DatabaseHelper _databaseHelper;
  final LocalFileStorageService _fileStorageService;
  final BackupCrypto _backupCrypto;
  final Dao<BackupPasskeys> _backupPasskeysDao;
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
    required this._backupCrypto,
    required this._backupPasskeysDao,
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
    BackupCrypto? backupCrypto,
  }) {
    final helper = databaseHelper ?? DatabaseHelper();
    final storage = fileStorageService ?? LocalFileStorageService.create();
    final crypto = backupCrypto ?? BackupCrypto.create();

    return BackupRepository(
      databaseHelper: helper,
      fileStorageService: storage,
      backupCrypto: crypto,
      backupPasskeysDao: Dao<BackupPasskeys>(
        databaseHelper: helper,
        tableName: BackupPasskeys.table,
        fromMap: BackupPasskeys.fromMap,
      ),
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

  Future<Result<Migration, ServiceError<OperationErrorTypes>>>
  _selectLatestAppliedMigration({
    required String missingDescription,
    Transaction? trx,
  }) async {
    try {
      final where = WhereBuilder()
        ..and(MigrationColumns.status.equal, MigrationStatus.applied.value)
        ..and(MigrationColumns.direction.equal, MigrationDirection.up.value);
      final migrations = await _migrationDao.selectMany(
        where: where.where,
        whereArgs: where.args,
        orderBy: [
          MigrationColumns.version.orderDesc,
          MigrationColumns.id.orderDesc,
        ],
        limit: 1,
        trx: trx,
      );
      if (migrations.isEmpty) {
        return err(
          ServiceError(
            type: OperationErrorTypes.operationFailure,
            description: missingDescription,
          ),
        );
      }
      return ok(migrations.first);
    } catch (e, st) {
      _logger.severe('Failed to load latest applied migration', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to load applied migration metadata',
        ),
      );
    }
  }

  Future<Result<BackupExportSnapshot, ServiceError<OperationErrorTypes>>>
  _captureExportSnapshot() async {
    return _migrationDao.startTransaction<
      Result<BackupExportSnapshot, ServiceError<OperationErrorTypes>>
    >((txn) async {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for export',
        trx: txn,
      );
      if (migrationResult.isErr()) {
        return err(migrationResult.error);
      }
      final latestMigration = migrationResult.value;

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
    });
  }

  Future<({String fileName, String? filePath})?> _presentExportFileWithCleanup({
    required File savedFile,
    required String mimeType,
    required String cancelLogMessage,
  }) async {
    final bool delivered;
    try {
      delivered = await _fileStorageService.presentExportFile(
        savedFile,
        mimeType: mimeType,
      );
    } catch (_) {
      await _fileStorageService.cleanupExportFiles(directory: savedFile.parent);
      rethrow;
    }

    if (!delivered) {
      await _fileStorageService.cleanupExportFiles(directory: savedFile.parent);
      _logger.info(cancelLogMessage);
      return null;
    }

    final fileName = p.basename(savedFile.path);
    final usesExternalFlow = _fileStorageService.usesExternalExportFlow;
    if (usesExternalFlow) {
      await _fileStorageService.cleanupExportFiles(directory: savedFile.parent);
    } else {
      await _fileStorageService.cleanupExportFiles(
        keepFile: savedFile,
        directory: savedFile.parent,
      );
    }

    return (
      fileName: fileName,
      filePath: usesExternalFlow ? null : savedFile.path,
    );
  }

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  _presentAndFinalizeExport({
    required File savedFile,
    required String mimeType,
    required int migrationVersion,
    required int totalRows,
    required Map<String, int> tableCounts,
    required String cancelLogMessage,
  }) async {
    final presented = await _presentExportFileWithCleanup(
      savedFile: savedFile,
      mimeType: mimeType,
      cancelLogMessage: cancelLogMessage,
    );
    if (presented == null) {
      return ok(null);
    }

    _logger.info(
      'Exported $totalRows rows (migration v$migrationVersion) to ${presented.fileName}',
    );
    return ok(
      JsonExportDto(
        fileName: presented.fileName,
        filePath: presented.filePath,
        migrationVersion: migrationVersion,
        exportedAt: DateTime.now().toUtc(),
        totalRows: totalRows,
        tableCounts: Map<String, int>.unmodifiable(tableCounts),
      ),
    );
  }

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportDataToJson() async {
    _logger.info('Exporting local database data to JSON...');
    try {
      final snapshotResult = await _captureExportSnapshot();
      if (snapshotResult.isErr()) {
        _logger.warning(
          'Export transaction failed: ${snapshotResult.error.description}',
        );
        return err(snapshotResult.error);
      }

      final snapshot = snapshotResult.value;
      final encoded = await BackupJsonCodec.encodeExportInIsolate(snapshot);
      final savedFile = await _fileStorageService.saveExportJson(
        encoded.jsonContent,
      );
      return await _presentAndFinalizeExport(
        savedFile: savedFile,
        mimeType: 'application/json',
        migrationVersion: encoded.migrationVersion,
        totalRows: encoded.totalRows,
        tableCounts: encoded.tableCounts,
        cancelLogMessage: 'Data JSON export cancelled before external save',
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

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportEncryptedBackup(String password) async {
    _logger.info('Exporting encrypted local database backup (.emftbackup)...');
    if (password.isEmpty || isBackupPasskeyTooShort(password)) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description:
              'Backup password must be at least $backupPasskeyMinLength characters',
        ),
      );
    }
    if (isBackupPasskeyTooLong(password)) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description:
              'Backup password must be at most $backupPasskeyMaxBytes bytes',
        ),
      );
    }

    try {
      final snapshotResult = await _captureExportSnapshot();
      if (snapshotResult.isErr()) {
        _logger.warning(
          'Encrypted export transaction failed: ${snapshotResult.error.description}',
        );
        return err(snapshotResult.error);
      }

      final encoded = await BackupBinaryCodec.encodeEncryptedExportInIsolate(
        snapshotResult.value,
        password,
        cryptoParamsOverride: _backupCrypto.paramsOverride,
      );
      final savedFile = await _fileStorageService.saveExportBytes(
        encoded.bytes,
        extension: BackupBinaryCodec.encryptedExtension,
      );
      return await _presentAndFinalizeExport(
        savedFile: savedFile,
        mimeType: _binaryBackupMimeType,
        migrationVersion: encoded.migrationVersion,
        totalRows: encoded.totalRows,
        tableCounts: encoded.tableCounts,
        cancelLogMessage:
            'Encrypted backup export cancelled before external save',
      );
    } on BackupImportValidationException catch (e) {
      _logger.warning(
        'Encrypted backup export validation failed: ${e.message}',
      );
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to export encrypted backup', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to export encrypted backup',
        ),
      );
    }
  }

  Future<Result<JsonExportDto?, ServiceError<OperationErrorTypes>>>
  exportCompressedBackup() async {
    _logger.info('Exporting compressed local database backup (.umftbackup)...');
    try {
      final snapshotResult = await _captureExportSnapshot();
      if (snapshotResult.isErr()) {
        _logger.warning(
          'Compressed export transaction failed: ${snapshotResult.error.description}',
        );
        return err(snapshotResult.error);
      }

      final encoded = await BackupBinaryCodec.encodeUnencryptedExportInIsolate(
        snapshotResult.value,
      );
      final savedFile = await _fileStorageService.saveExportBytes(
        encoded.bytes,
        extension: BackupBinaryCodec.unencryptedExtension,
      );
      return await _presentAndFinalizeExport(
        savedFile: savedFile,
        mimeType: _binaryBackupMimeType,
        migrationVersion: encoded.migrationVersion,
        totalRows: encoded.totalRows,
        tableCounts: encoded.tableCounts,
        cancelLogMessage:
            'Compressed backup export cancelled before external save',
      );
    } on BackupImportValidationException catch (e) {
      _logger.warning(
        'Compressed backup export validation failed: ${e.message}',
      );
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to export compressed backup', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to export compressed backup',
        ),
      );
    }
  }

  Future<Result<DbSnapshotExportDto?, ServiceError<OperationErrorTypes>>>
  exportDatabaseSnapshot() async {
    _logger.info('Exporting local SQLite database snapshot...');
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for export',
      );
      if (migrationResult.isErr()) {
        _logger.warning(
          'Database snapshot export failed: ${migrationResult.error.description}',
        );
        return err(migrationResult.error);
      }
      final latestMigration = migrationResult.value;

      final savedFile = await _fileStorageService.saveExportSnapshot(
        _databaseHelper.exportSnapshotTo,
      );
      final sizeBytes = await savedFile.length();
      final presented = await _presentExportFileWithCleanup(
        savedFile: savedFile,
        mimeType: _sqliteMimeType,
        cancelLogMessage:
            'Database snapshot export cancelled before external save',
      );
      if (presented == null) {
        return ok(null);
      }

      _logger.info(
        'Exported database snapshot ($sizeBytes bytes, migration v${latestMigration.version}) to ${presented.fileName}',
      );
      return ok(
        DbSnapshotExportDto(
          fileName: presented.fileName,
          filePath: presented.filePath,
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

  Future<Result<void, ServiceError<OperationErrorTypes>>>
  _validateImportedExerciseIntegrity(
    Transaction txn,
    Map<String, int> tableCounts,
  ) async {
    try {
      final exercises = await _exerciseDao.selectMany(trx: txn);
      final exerciseTypesById = <int, ExerciseType>{
        for (final exercise in exercises)
          if (exercise.id != null) exercise.id!: exercise.type,
      };

      final strengthExercises = await _strengthExerciseDao.selectMany(trx: txn);
      final cardioExercises = await _cardioExerciseDao.selectMany(trx: txn);

      final strengthDetailIds = <int>{};
      for (final detail in strengthExercises) {
        if (exerciseTypesById[detail.exerciseId] != ExerciseType.strength) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description:
                  'Imported JSON contains incompatible exercise references',
            ),
          );
        }
        strengthDetailIds.add(detail.exerciseId);
      }

      final cardioDetailIds = <int>{};
      for (final detail in cardioExercises) {
        if (exerciseTypesById[detail.exerciseId] != ExerciseType.cardio) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description:
                  'Imported JSON contains incompatible exercise references',
            ),
          );
        }
        cardioDetailIds.add(detail.exerciseId);
      }

      for (final exercise in exercises) {
        final id = exercise.id;
        final hasMatchingDetails = switch (exercise.type) {
          ExerciseType.strength => strengthDetailIds.contains(id),
          ExerciseType.cardio => cardioDetailIds.contains(id),
        };
        if (!hasMatchingDetails) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description:
                  'Imported JSON contains exercises missing subtype details',
            ),
          );
        }
      }

      bool hasIncompatibleIds(
        Iterable<int> exerciseIds,
        ExerciseType expectedType,
      ) {
        for (final exerciseId in exerciseIds) {
          if (exerciseTypesById[exerciseId] != expectedType) {
            return true;
          }
        }
        return false;
      }

      final referenceChecks =
          <(String, ExerciseType, Future<Iterable<int>> Function())>[
            (
              StrengthGoal.table,
              ExerciseType.strength,
              () async =>
                  (await _strengthGoalDao.selectMany(trx: txn))
                      .map((row) => row.exerciseId),
            ),
            (
              WorkoutSetExercise.table,
              ExerciseType.strength,
              () async =>
                  (await _workoutSetExerciseDao.selectMany(trx: txn))
                      .map((row) => row.exerciseId),
            ),
            (
              WorkoutSetExerciseOption.table,
              ExerciseType.strength,
              () async =>
                  (await _workoutSetExerciseOptionDao.selectMany(trx: txn))
                      .map((row) => row.exerciseId),
            ),
            (
              WorkoutSetExerciseRecord.table,
              ExerciseType.strength,
              () async =>
                  (await _workoutSetExerciseRecordDao.selectMany(trx: txn))
                      .map((row) => row.exerciseId),
            ),
            (
              CardioGoal.table,
              ExerciseType.cardio,
              () async =>
                  (await _cardioGoalDao.selectMany(trx: txn))
                      .map((row) => row.exerciseId),
            ),
            (
              WorkoutCardioSetExercise.table,
              ExerciseType.cardio,
              () async =>
                  (await _workoutCardioSetExerciseDao.selectMany(trx: txn))
                      .map((row) => row.exerciseId),
            ),
            (
              WorkoutCardioSetExerciseRecord.table,
              ExerciseType.cardio,
              () async => (await _workoutCardioSetExerciseRecordDao.selectMany(
                trx: txn,
              )).map((row) => row.exerciseId),
            ),
          ];

      for (final (tableName, expectedType, loadExerciseIds)
          in referenceChecks) {
        if ((tableCounts[tableName] ?? 0) == 0) continue;
        final exerciseIds = await loadExerciseIds();
        if (hasIncompatibleIds(exerciseIds, expectedType)) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description:
                  'Imported JSON contains incompatible exercise references',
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

  Future<void> _restoreDecodedImport(BackupDecodedImport decoded) async {
    await _migrationDao.startTransaction<void>((txn) async {
      final batch = txn.batch();
      for (final tableName in BackupJsonCodec.importTableNames.reversed) {
        batch.delete(tableName);
      }

      for (final tableRows in decoded.tables) {
        for (final row in tableRows.rows) {
          batch.insert(tableRows.tableName, row);
        }
      }
      await batch.commit(noResult: true);

      final fkViolations = await txn.rawQuery('PRAGMA foreign_key_check');
      if (fkViolations.isNotEmpty) {
        throw const BackupImportValidationException(
          'Imported JSON contains invalid foreign key references',
        );
      }

      final integrityResult = await _validateImportedExerciseIntegrity(
        txn,
        decoded.tableCounts,
      );
      if (integrityResult.isErr()) {
        throw BackupImportValidationException(
          integrityResult.error.description,
        );
      }
    });
  }

  /// Picks and stages a backup file (`.emftbackup`, `.umftbackup`, or `.json`)
  /// and strictly validates both the original file extension and the file/GZIP
  /// headers. On validation failure, deletes the staged file immediately.
  Future<Result<StagedImportDto?, ServiceError<OperationErrorTypes>>>
  pickImportBackup() async {
    _logger.info('Picking backup file for import...');
    Directory? importsDir;
    var keepStagedFile = false;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) {
        return err(migrationResult.error);
      }

      final staged = await _fileStorageService.pickImportBackupFile();
      if (staged == null) {
        _logger.info('Backup import cancelled by user');
        return ok(null);
      }

      importsDir = staged.file.parent;
      final format = await BackupBinaryCodec.inspectFileFormat(
        filePath: staged.file.path,
        originalFileName: staged.originalFileName,
      );
      keepStagedFile = true;
      return ok(
        StagedImportDto(
          filePath: staged.file.path,
          originalFileName: staged.originalFileName,
          format: format,
        ),
      );
    } on BackupImportValidationException catch (e) {
      _logger.warning('Invalid backup file selected: ${e.message}');
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to pick backup file', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to select backup file',
        ),
      );
    } finally {
      if (!keepStagedFile && importsDir != null) {
        await _fileStorageService.cleanupImportFiles(directory: importsDir);
      }
    }
  }

  /// Authenticates (when encrypted), decompresses, validates, and restores a
  /// previously staged backup file inside a single SQLite transaction.
  ///
  /// The database is never modified until authentication, decryption,
  /// decompression, and JSON validation succeed.
  Future<Result<JsonImportDto, ServiceError<BackupImportErrorTypes>>>
  importBackupFromStagedFile({
    required StagedImportDto staged,
    String? password,
    bool cleanupOnDecryptionError = false,
  }) async {
    _logger.info(
      'Importing staged ${staged.format.name} backup (${staged.originalFileName})...',
    );
    final importsDir = File(staged.filePath).parent;
    var shouldCleanup = true;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) {
        return err(
          ServiceError(
            type: BackupImportErrorTypes.operationFailure,
            description: migrationResult.error.description,
          ),
        );
      }
      final currentMigrationVersion = migrationResult.value.version;

      final BackupDecodedImport decoded;
      switch (staged.format) {
        case BackupFileFormat.encryptedBackup:
          if (password == null || password.isEmpty) {
            shouldCleanup = cleanupOnDecryptionError;
            return err(
              const ServiceError(
                type: BackupImportErrorTypes.invalidInput,
                description: 'Backup password is required',
              ),
            );
          }
          if (isBackupPasskeyTooLong(password)) {
            shouldCleanup = cleanupOnDecryptionError;
            return err(
              const ServiceError(
                type: BackupImportErrorTypes.invalidInput,
                description:
                    'Backup password must be at most $backupPasskeyMaxBytes bytes',
              ),
            );
          }
          decoded = await BackupBinaryCodec.decodeEncryptedImportFileInIsolate(
            filePath: staged.filePath,
            originalFileName: staged.originalFileName,
            password: password,
            expectedMigrationVersion: currentMigrationVersion,
            cryptoParamsOverride: _backupCrypto.paramsOverride,
          );
        case BackupFileFormat.unencryptedBackup:
          decoded =
              await BackupBinaryCodec.decodeUnencryptedImportFileInIsolate(
                filePath: staged.filePath,
                originalFileName: staged.originalFileName,
                expectedMigrationVersion: currentMigrationVersion,
              );
        case BackupFileFormat.plainJson:
          decoded = await BackupJsonCodec.decodeImportFileInIsolate(
            staged.filePath,
            currentMigrationVersion,
          );
      }

      await _restoreDecodedImport(decoded);

      _logger.info(
        'Imported ${decoded.totalRows} rows (migration v${decoded.migrationVersion}) from ${staged.format.name}',
      );
      return ok(
        JsonImportDto(
          migrationVersion: decoded.migrationVersion,
          importedAt: DateTime.now().toUtc(),
          totalRows: decoded.totalRows,
          tableCounts: Map<String, int>.unmodifiable(decoded.tableCounts),
        ),
      );
    } on BackupDecryptionException catch (e) {
      shouldCleanup = cleanupOnDecryptionError;
      _logger.warning('Encrypted backup decryption failed: ${e.message}');
      return err(
        ServiceError(
          type: BackupImportErrorTypes.incorrectPassword,
          description: e.message,
        ),
      );
    } on BackupImportValidationException catch (e) {
      _logger.warning('Invalid backup import payload: ${e.message}');
      return err(
        ServiceError(
          type: BackupImportErrorTypes.operationFailure,
          description: e.message,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to import backup data', e, st);
      return err(
        const ServiceError(
          type: BackupImportErrorTypes.operationFailure,
          description: 'Failed to import backup data',
        ),
      );
    } finally {
      if (shouldCleanup) {
        await _fileStorageService.cleanupImportFiles(directory: importsDir);
      }
    }
  }

  Future<void> cancelStagedImport(StagedImportDto staged) async {
    await _fileStorageService.cleanupImportFiles(
      directory: File(staged.filePath).parent,
    );
  }

  Future<Result<JsonImportDto?, ServiceError<OperationErrorTypes>>>
  importDataFromJson() async {
    _logger.info('Importing local database data from JSON...');
    Directory? importsDir;
    try {
      final migrationResult = await _selectLatestAppliedMigration(
        missingDescription: 'No applied migration metadata found for import',
      );
      if (migrationResult.isErr()) {
        _logger.warning(
          'JSON import failed: ${migrationResult.error.description}',
        );
        return err(migrationResult.error);
      }

      final currentMigrationVersion = migrationResult.value.version;
      final stagedFile = await _fileStorageService.pickImportJsonFile();
      if (stagedFile == null) {
        _logger.info('Data JSON import cancelled by user');
        return ok(null);
      }

      importsDir = stagedFile.parent;
      final decoded = await BackupJsonCodec.decodeImportFileInIsolate(
        stagedFile.path,
        currentMigrationVersion,
      );

      await _restoreDecodedImport(decoded);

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
    } on BackupImportValidationException catch (e) {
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

  /// Hashes [password] with Argon2id (never persisting plaintext or encryption
  /// keys) and stores the verification hash in `backup_passkeys`.
  Future<Result<int, ServiceError<OperationErrorTypes>>> saveBackupPasskey(
    String password,
  ) async {
    if (password.isEmpty || isBackupPasskeyTooShort(password)) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description:
              'Backup passkey must be at least $backupPasskeyMinLength characters',
        ),
      );
    }
    if (isBackupPasskeyTooLong(password)) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description:
              'Backup passkey must be at most $backupPasskeyMaxBytes bytes',
        ),
      );
    }

    try {
      final hash = await _backupCrypto.hashPasskey(password);
      final id = await _backupPasskeysDao.insert(
        BackupPasskeys.create(passkey: hash),
      );
      return ok(id);
    } catch (e, st) {
      _logger.severe('Failed to save backup passkey', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to save backup passkey',
        ),
      );
    }
  }

  /// Verifies [password] against stored `backup_passkeys` Argon2id hashes and
  /// updates `last_used_at` on a match.
  Future<Result<bool, ServiceError<OperationErrorTypes>>> verifyBackupPasskey(
    String password,
  ) async {
    if (password.isEmpty || isBackupPasskeyTooLong(password)) {
      return ok(false);
    }
    try {
      final passkeys = await _backupPasskeysDao.selectMany(
        orderBy: [BackupPasskeysColumns.id.orderDesc],
      );
      for (final record in passkeys) {
        if (await _backupCrypto.verifyPasskey(password, record.passkey)) {
          final now = DateUtilities.getNowUtcUnix();
          await _backupPasskeysDao.update(
            record.copyWith(lastUsedAt: Nullable(now), updatedAt: now),
          );
          return ok(true);
        }
      }
      return ok(false);
    } catch (e, st) {
      _logger.severe('Failed to verify backup passkey', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to verify backup passkey',
        ),
      );
    }
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  hasBackupPasskey() async {
    try {
      final count = await _backupPasskeysDao.count();
      return ok(count > 0);
    } catch (e, st) {
      _logger.severe('Failed to check backup passkeys', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to check backup passkeys',
        ),
      );
    }
  }
}
