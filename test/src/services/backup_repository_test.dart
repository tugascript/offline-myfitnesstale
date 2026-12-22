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
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:myfitnesstale/src/data/repositories/backup/inputs/backup_config_input.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_scheduler_service.dart';
import 'package:myfitnesstale/src/data/services/network/network_connectivity_service.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/day_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_portion_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/reminders_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/seed_pack_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_cardio_set_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_day_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_week_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_option_model.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_target_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/staged_import_dto.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_crypto.dart';
import 'package:myfitnesstale/src/data/services/backup/backup_destination.dart';
import 'package:myfitnesstale/src/data/services/backup/local_folder_backup_destination.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import '../../support/backup_test_fakes.dart';
import '../../support/test_database.dart';

void main() {
  final database = TestDatabase();
  late Directory tempDir;
  late LocalFileStorageService storage;
  late BackupRepository repository;

  const expectedTableKeys = <String>[
    Profile.table,
    System.table,
    RemindersConfig.table,
    SeedPackRecord.table,
    WeightGoal.table,
    WeightRecord.table,
    Equipment.table,
    Exercise.table,
    StrengthExercise.table,
    CardioExercise.table,
    ExerciseEquipment.table,
    ExerciseRecord.table,
    CardioExerciseRecord.table,
    StrengthGoal.table,
    CardioGoal.table,
    Workout.table,
    WorkoutSet.table,
    WorkoutSetExercise.table,
    WorkoutSetExerciseOption.table,
    WorkoutSetExerciseTarget.table,
    WorkoutCardioSet.table,
    WorkoutCardioSetExercise.table,
    WorkoutRecord.table,
    WorkoutSetRecord.table,
    WorkoutSetExerciseRecord.table,
    WorkoutCardioSetRecord.table,
    WorkoutCardioSetExerciseRecord.table,
    WorkoutPlan.table,
    WorkoutPlanWeek.table,
    WorkoutPlanDay.table,
    WorkoutPlanWorkout.table,
    WorkoutPlanRecord.table,
    WorkoutPlanWeekRecord.table,
    WorkoutPlanDayRecord.table,
    WorkoutPlanWorkoutRecord.table,
    Food.table,
    FoodPortion.table,
    Recipe.table,
    RecipeItem.table,
    WeekMacroGoal.table,
    DayMacroGoal.table,
    DailyNutritionLog.table,
    MealLog.table,
    MealLogItem.table,
  ];

  setUp(() async {
    await database.initialize();
    tempDir = await Directory.systemTemp.createTemp('mft_backup_repo_test_');
    storage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
    );
    repository = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: storage,
    );
  });

  tearDown(() async {
    await database.destroy();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('exportDataToJson writes expected schema, all 44 tables, and excludes backup/migration tables', () async {
    final result = await repository.exportDataToJson();

    expect(result.isOk(), isTrue);
    final dto = result.value!;
    expect(dto.migrationVersion, 1);
    expect(dto.totalRows, 0);
    expect(dto.tableCounts.keys, containsAll(expectedTableKeys));
    expect(dto.tableCounts.length, 44);

    final exportedFile = File(dto.filePath!);
    expect(await exportedFile.exists(), isTrue);

    final decoded =
        jsonDecode(await exportedFile.readAsString()) as Map<String, dynamic>;
    expect(decoded.keys.toSet(), {'latest_migration_data', 'tables_data'});

    final migrationData =
        decoded['latest_migration_data'] as Map<String, dynamic>;
    expect(migrationData['id'], isA<int>());
    expect(migrationData['version'], 1);
    expect(migrationData['name'], 'initial_schema');

    final tablesData = decoded['tables_data'] as Map<String, dynamic>;
    expect(tablesData.keys.toList(), expectedTableKeys);
    expect(tablesData.containsKey(Migration.table), isFalse);
    expect(tablesData.containsKey(BackupConfig.table), isFalse);
    expect(tablesData.containsKey(BackupPasskeys.table), isFalse);
    expect(tablesData.containsKey(Backup.table), isFalse);
  });

  test('exportDataToJson exports populated data across tables in isolate and omits backup tables', () async {
    final db = await database.db;
    const now = 1764840000;

    final profileId = await db.insert(
      Profile.table,
      const Profile(
        name: 'Exporter',
        height: 178,
        gender: Gender.other,
        birthdate: 19940203,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      System.table,
      System(
        theme: ThemeType.dark,
        units: Units.metric,
        initialSetup: SetUpStatus.completed,
        notificationsOn: true,
        profileId: profileId,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      SeedPackRecord.table,
      const SeedPackRecord(
        packKey: SeedPack.fitnessLibrary,
        version: 1,
        source: SeedSource.localJson,
        installedAt: now,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final passkeyId = await db.insert(
      BackupPasskeys.table,
      BackupPasskeys.create(
        passkey: r'$argon2id$v=19$m=65536,t=3,p=1$snapshot$hash',
      ).toMap(),
    );
    await db.insert(
      Backup.table,
      Backup.create(
        provider: BackupProvider.localFile,
        path: '/tmp/old.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        backupPasskeyId: passkeyId,
      ).toMap(),
    );
    await db.insert(
      BackupConfig.table,
      const BackupConfig(
        provider: BackupProvider.localFile,
        schedule: BackupSchedule.daily,
        backupsOn: true,
        encrypted: false,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    final equipmentId = await db.insert(
      Equipment.table,
      const Equipment(
        name: 'Barbell',
        rarity: EquipmentRarity.common,
        isFavorite: true,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final exerciseId = await db.insert(
      Exercise.table,
      const Exercise(
        name: 'Barbell Row',
        type: ExerciseType.strength,
        isFavorite: true,
        difficulty: Difficulty.intermediate,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      StrengthExercise.table,
      StrengthExercise(
        exerciseId: exerciseId,
        muscleGroup: MuscleGroup.pull,
        muscles: const TargetMuscles(
          primary: {Muscle.lats, Muscle.rhomboids},
          secondary: {Muscle.biceps},
        ),
        weightProgress: ExerciseWeightProgress.positive,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final cardioExerciseBaseId = await db.insert(
      Exercise.table,
      const Exercise(
        name: 'Running',
        type: ExerciseType.cardio,
        isFavorite: false,
        difficulty: Difficulty.beginner,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      CardioExercise.table,
      CardioExercise(
        exerciseId: cardioExerciseBaseId,
        defaultMode: CardioBaseMode.units,
        unitType: CardioUnitType.distance,
        unit: 'km',
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      CardioGoal.table,
      CardioGoal(
        name: '5K Goal',
        mode: CardioBaseMode.units,
        targetQuantity: 5,
        targetDurationSecs: 1500,
        exerciseId: cardioExerciseBaseId,
        status: ProgressStatus.inProgress,
        startDate: 20261204,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      ExerciseEquipment.table,
      ExerciseEquipment(
        exerciseId: exerciseId,
        equipmentId: equipmentId,
        createdAt: now,
      ).toMap(),
    );

    final cardioWorkoutId = await db.insert(
      Workout.table,
      const Workout(
        name: '5K Intervals',
        phase: WorkoutPhase.endurance,
        muscleGroups: {},
        muscles: TargetMuscles(primary: {}, secondary: {}),
        isFavorite: false,
        difficulty: Difficulty.beginner,
        version: 1,
        totalSets: 1,
        totalReps: 1,
        editorType: EditorType.cardio,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final cardioSetId = await db.insert(
      WorkoutCardioSet.table,
      WorkoutCardioSet(
        position: 1,
        workoutId: cardioWorkoutId,
        workoutVersion: 1,
        setType: CardioSetType.interval,
        restSecs: 60,
        rounds: 2,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final cardioSetExerciseId = await db.insert(
      WorkoutCardioSetExercise.table,
      WorkoutCardioSetExercise(
        position: 1,
        workoutId: cardioWorkoutId,
        workoutVersion: 1,
        workoutCardioSetId: cardioSetId,
        exerciseId: cardioExerciseBaseId,
        restSecs: 30,
        mode: CardioBaseMode.units,
        quantity: 2,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final cardioWorkoutRecordId = await db.insert(
      WorkoutRecord.table,
      WorkoutRecord(
        workoutId: cardioWorkoutId,
        totalSets: 1,
        totalReps: 1,
        totalRestSecs: 30,
        totalVolume: 0,
        muscleGroups: const {},
        muscles: const TargetMuscles(primary: {}, secondary: {}),
        currentSetPosition: 1,
        currentSetNumber: 1,
        currentExercisePosition: 1,
        version: 1,
        startedAt: now,
        status: ProgressStatus.completed,
        completedAt: now + 600,
        createdAt: now,
        updatedAt: now + 600,
      ).toMap(),
    );
    final cardioSetRecordId = await db.insert(
      WorkoutCardioSetRecord.table,
      WorkoutCardioSetRecord(
        workoutCardioSetId: cardioSetId,
        workoutRecordId: cardioWorkoutRecordId,
        roundNumber: 1,
        startedAt: now,
        totalRestSecs: 30,
        completedAt: now + 600,
        createdAt: now,
        updatedAt: now + 600,
      ).toMap(),
    );
    await db.insert(
      WorkoutCardioSetExerciseRecord.table,
      WorkoutCardioSetExerciseRecord(
        workoutCardioSetExerciseId: cardioSetExerciseId,
        workoutRecordId: cardioWorkoutRecordId,
        workoutCardioSetRecordId: cardioSetRecordId,
        exerciseId: cardioExerciseBaseId,
        position: 1,
        mode: CardioBaseMode.units,
        quantity: 2,
        durationSecs: 570,
        restSecs: 30,
        rpe: 7,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    final foodId = await db.insert(
      Food.table,
      const Food(
        name: 'Oats',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 389,
        proteinBase: 169,
        carbsBase: 663,
        fatBase: 69,
        micros: Micronutrients(magnesiumMg: 177),
        isFavorite: true,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final dailyLogId = await db.insert(
      DailyNutritionLog.table,
      const DailyNutritionLog(
        date: 20261204,
        waterIntakeMl: 2000,
        notes: 'Export test',
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final mealLogId = await db.insert(
      MealLog.table,
      MealLog(
        dailyLogId: dailyLogId,
        mealType: MealType.breakfast,
        logTime: 480,
        totalCalories: 389,
        totalProtein: 169,
        totalCarbs: 663,
        totalFat: 69,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      MealLogItem.table,
      MealLogItem(
        mealLogId: mealLogId,
        foodId: foodId,
        amount: 100,
        loggedFoodName: 'Oats',
        loggedCalories: 389,
        loggedProtein: 169,
        loggedCarbs: 663,
        loggedFat: 69,
        loggedMicros: const Micronutrients(magnesiumMg: 177),
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    final result = await repository.exportDataToJson();
    expect(result.isOk(), isTrue);

    final dto = result.value!;
    expect(dto.totalRows, 20);
    expect(dto.tableCounts[Profile.table], 1);
    expect(dto.tableCounts[System.table], 1);
    expect(dto.tableCounts[SeedPackRecord.table], 1);
    expect(dto.tableCounts[Equipment.table], 1);
    expect(dto.tableCounts[Exercise.table], 2);
    expect(dto.tableCounts[StrengthExercise.table], 1);
    expect(dto.tableCounts[CardioExercise.table], 1);
    expect(dto.tableCounts[CardioGoal.table], 1);
    expect(dto.tableCounts[ExerciseEquipment.table], 1);
    expect(dto.tableCounts[Workout.table], 1);
    expect(dto.tableCounts[WorkoutCardioSet.table], 1);
    expect(dto.tableCounts[WorkoutCardioSetExercise.table], 1);
    expect(dto.tableCounts[WorkoutRecord.table], 1);
    expect(dto.tableCounts[WorkoutCardioSetRecord.table], 1);
    expect(dto.tableCounts[WorkoutCardioSetExerciseRecord.table], 1);
    expect(dto.tableCounts[Food.table], 1);
    expect(dto.tableCounts[DailyNutritionLog.table], 1);
    expect(dto.tableCounts[MealLog.table], 1);
    expect(dto.tableCounts[MealLogItem.table], 1);

    final decoded = jsonDecode(
      await File(dto.filePath!).readAsString(),
    ) as Map<String, dynamic>;
    final tablesData = decoded['tables_data'] as Map<String, dynamic>;

    final exportedProfiles = tablesData[Profile.table] as List<dynamic>;
    final restoredProfile = Profile.fromJson(
      exportedProfiles.single as Map<String, dynamic>,
    );
    expect(restoredProfile.name, 'Exporter');

    final exportedSeedPacks = tablesData[SeedPackRecord.table] as List<dynamic>;
    final restoredSeedPack = SeedPackRecord.fromJson(
      exportedSeedPacks.single as Map<String, dynamic>,
    );
    expect(restoredSeedPack.packKey, SeedPack.fitnessLibrary);
    expect(restoredSeedPack.version, 1);
    expect(restoredSeedPack.source, SeedSource.localJson);
    expect(restoredSeedPack.installedAt, now);
    expect(restoredProfile.birthdate, 19940203);

    final exportedSystems = tablesData[System.table] as List<dynamic>;
    final systemJson = exportedSystems.single as Map<String, dynamic>;
    expect(systemJson[SystemColumns.notificationsOn.value], isTrue);
    expect(System.fromJson(systemJson).notificationsOn, isTrue);

    final exportedExercises = tablesData[Exercise.table] as List<dynamic>;
    final exerciseJson = exportedExercises.first as Map<String, dynamic>;
    expect(
      exerciseJson[ExerciseColumns.type.value],
      ExerciseType.strength.value,
    );
    expect(exerciseJson[ExerciseColumns.isFavorite.value], isTrue);
    expect(Exercise.fromJson(exerciseJson).type, ExerciseType.strength);

    final exportedStrengthExercises =
        tablesData[StrengthExercise.table] as List<dynamic>;
    final strengthExerciseJson =
        exportedStrengthExercises.single as Map<String, dynamic>;
    expect(
      strengthExerciseJson[StrengthExerciseColumns.muscles.value],
      isA<Map>(),
    );
    expect(StrengthExercise.fromJson(strengthExerciseJson).muscles.primary, {
      Muscle.lats,
      Muscle.rhomboids,
    });

    final exportedCardioExercises =
        tablesData[CardioExercise.table] as List<dynamic>;
    final restoredCardioExercise = CardioExercise.fromJson(
      exportedCardioExercises.single as Map<String, dynamic>,
    );
    expect(restoredCardioExercise.exerciseId, cardioExerciseBaseId);
    expect(restoredCardioExercise.unit, 'km');

    final exportedCardioGoals = tablesData[CardioGoal.table] as List<dynamic>;
    final restoredCardioGoal = CardioGoal.fromJson(
      exportedCardioGoals.single as Map<String, dynamic>,
    );
    expect(restoredCardioGoal.name, '5K Goal');
    expect(restoredCardioGoal.targetQuantity, 5);

    final exportedCardioSets =
        tablesData[WorkoutCardioSet.table] as List<dynamic>;
    expect(
      WorkoutCardioSet.fromJson(
        exportedCardioSets.single as Map<String, dynamic>,
      ).rounds,
      2,
    );

    final exportedCardioSetExercises =
        tablesData[WorkoutCardioSetExercise.table] as List<dynamic>;
    expect(
      WorkoutCardioSetExercise.fromJson(
        exportedCardioSetExercises.single as Map<String, dynamic>,
      ).quantity,
      2,
    );

    final exportedCardioSetRecords =
        tablesData[WorkoutCardioSetRecord.table] as List<dynamic>;
    expect(
      WorkoutCardioSetRecord.fromJson(
        exportedCardioSetRecords.single as Map<String, dynamic>,
      ).roundNumber,
      1,
    );

    final exportedCardioSetExerciseRecords =
        tablesData[WorkoutCardioSetExerciseRecord.table] as List<dynamic>;
    expect(
      WorkoutCardioSetExerciseRecord.fromJson(
        exportedCardioSetExerciseRecords.single as Map<String, dynamic>,
      ).rpe,
      7,
    );

    final exportedJoins = tablesData[ExerciseEquipment.table] as List<dynamic>;
    final restoredJoin = ExerciseEquipment.fromJson(
      exportedJoins.single as Map<String, dynamic>,
    );
    expect(restoredJoin.exerciseId, exerciseId);
    expect(restoredJoin.equipmentId, equipmentId);

    final exportedFoods = tablesData[Food.table] as List<dynamic>;
    final foodJson = exportedFoods.single as Map<String, dynamic>;
    expect(foodJson[FoodColumns.micros.value], {'magnesium_mg': 177});
    expect(Food.fromJson(foodJson).micros?.magnesiumMg, 177);
  });

  test('exportDataToJson returns operationFailure when no applied migration exists', () async {
    final db = await database.db;
    await db.delete(Migration.table);

    final result = await repository.exportDataToJson();

    expect(result.isErr(), isTrue);
    expect(result.error.type, OperationErrorTypes.operationFailure);
  });

  test('exportDataToJson returns null and removes sandbox file when user cancels external save', () async {
    File? presentedFile;
    final cancellingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (file) async {
        presentedFile = file;
        expect(await file.exists(), isTrue);
        return false;
      },
    );
    final cancellingRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: cancellingStorage,
    );

    final result = await cancellingRepo.exportDataToJson();

    expect(result.isOk(), isTrue);
    expect(result.value, isNull);
    expect(presentedFile, isNotNull);
    expect(await presentedFile!.exists(), isFalse);
  });

  test('exportDataToJson returns operationFailure and cleans up sandbox file when external save throws', () async {
    File? presentedFile;
    final failingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (file) async {
        presentedFile = file;
        throw StateError('picker unavailable');
      },
    );
    final failingRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: failingStorage,
    );

    final result = await failingRepo.exportDataToJson();

    expect(result.isErr(), isTrue);
    expect(result.error.type, OperationErrorTypes.operationFailure);
    expect(presentedFile, isNotNull);
    expect(await presentedFile!.exists(), isFalse);
  });

  test('exportDataToJson removes sandbox staging file and stale exports after external save succeeds', () async {
    final staleFile = await storage.saveExportJson('{"stale":true}');
    File? presentedFile;
    final externalStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (file) async {
        presentedFile = file;
        expect(await file.exists(), isTrue);
        return true;
      },
    );
    final externalRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: externalStorage,
    );

    final result = await externalRepo.exportDataToJson();

    expect(result.isOk(), isTrue);
    final dto = result.value!;
    expect(dto.filePath, isNull);
    expect(presentedFile, isNotNull);
    expect(await presentedFile!.exists(), isFalse);
    expect(await staleFile.exists(), isFalse);
    final exportsDir = await externalStorage.getExportsDirectory();
    expect(await exportsDir.list().isEmpty, isTrue);
  });

  test('exportDataToJson prunes prior export files when retaining local desktop export', () async {
    final firstResult = await repository.exportDataToJson();
    final secondResult = await repository.exportDataToJson();

    expect(firstResult.isOk(), isTrue);
    expect(secondResult.isOk(), isTrue);

    final firstFile = File(firstResult.value!.filePath!);
    final secondFile = File(secondResult.value!.filePath!);
    expect(await firstFile.exists(), isFalse);
    expect(await secondFile.exists(), isTrue);
  });

  test('exportDatabaseSnapshot exports readable SQLite snapshot with integrity and populated rows', () async {
    final db = await database.db;
    const now = 1764840000;
    final profileId = await db.insert(
      Profile.table,
      const Profile(
        name: 'Snapshot User',
        height: 180,
        gender: Gender.other,
        birthdate: 19950410,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      System.table,
      System(
        theme: ThemeType.dark,
        units: Units.metric,
        initialSetup: SetUpStatus.completed,
        notificationsOn: true,
        profileId: profileId,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      SeedPackRecord.table,
      const SeedPackRecord(
        packKey: SeedPack.fitnessLibrary,
        version: 1,
        source: SeedSource.localJson,
        installedAt: now,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final passkeyId = await db.insert(
      BackupPasskeys.table,
      BackupPasskeys.create(
        passkey: r'$argon2id$v=19$m=65536,t=3,p=1$snapshot$hash',
      ).toMap(),
    );
    await db.insert(
      Backup.table,
      Backup.create(
        provider: BackupProvider.localFile,
        path: '/tmp/old.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        backupPasskeyId: passkeyId,
      ).toMap(),
    );

    final result = await repository.exportDatabaseSnapshot();

    expect(result.isOk(), isTrue);
    final dto = result.value!;
    expect(dto.fileName, startsWith('my_fitness_tale_snapshot_'));
    expect(dto.fileName, endsWith('.db'));
    expect(dto.filePath, isNotNull);
    expect(dto.migrationVersion, 1);
    expect(dto.sizeBytes, greaterThan(0));

    final exportedFile = File(dto.filePath!);
    expect(await exportedFile.exists(), isTrue);
    expect(await exportedFile.length(), dto.sizeBytes);

    final snapshotDb = await openReadOnlyDatabase(exportedFile.path);
    addTearDown(snapshotDb.close);

    final integrity = await snapshotDb.rawQuery('PRAGMA integrity_check');
    expect(integrity.single.values.single, 'ok');
    expect(await snapshotDb.getVersion(), 1);

    final profiles = await snapshotDb.query(Profile.table);
    expect(profiles, hasLength(1));
    expect(profiles.single[ProfileColumns.name.value], 'Snapshot User');

    final systems = await snapshotDb.query(System.table);
    expect(systems, hasLength(1));
    expect(systems.single[SystemColumns.profileId.value], profileId);

    final seedPacks = await snapshotDb.query(SeedPackRecord.table);
    expect(seedPacks, hasLength(1));
    expect(
      seedPacks.single[SeedPackColumns.packKey.value],
      SeedPack.fitnessLibrary.value,
    );
    expect(seedPacks.single[SeedPackColumns.version.value], 1);
    expect(
      seedPacks.single[SeedPackColumns.source.value],
      SeedSource.localJson.value,
    );

    // Exported snapshot must scrub backup_passkeys with FK ON DELETE SET NULL
    // so backups.backup_passkey_id does not dangle, without touching live DB.
    expect(await snapshotDb.query(BackupPasskeys.table), isEmpty);
    expect(await snapshotDb.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    final snapshotBackups = await snapshotDb.query(Backup.table);
    expect(snapshotBackups, hasLength(1));
    expect(snapshotBackups.single[BackupColumns.backupPasskeyId.value], isNull);
    expect(await db.query(BackupPasskeys.table), hasLength(1));
  });

  test('exportDatabaseSnapshot returns operationFailure when no applied migration exists', () async {
    final db = await database.db;
    await db.delete(Migration.table);

    final result = await repository.exportDatabaseSnapshot();

    expect(result.isErr(), isTrue);
    expect(result.error.type, OperationErrorTypes.operationFailure);
  });

  test('exportDatabaseSnapshot returns null and removes sandbox file when user cancels external save', () async {
    File? presentedFile;
    final cancellingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (file) async {
        presentedFile = file;
        expect(await file.exists(), isTrue);
        return false;
      },
    );
    final cancellingRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: cancellingStorage,
    );

    final result = await cancellingRepo.exportDatabaseSnapshot();

    expect(result.isOk(), isTrue);
    expect(result.value, isNull);
    expect(presentedFile, isNotNull);
    expect(await presentedFile!.exists(), isFalse);
  });

  test('exportDatabaseSnapshot returns operationFailure and cleans up sandbox file when external save throws', () async {
    File? presentedFile;
    final failingStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (file) async {
        presentedFile = file;
        throw StateError('picker unavailable');
      },
    );
    final failingRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: failingStorage,
    );

    final result = await failingRepo.exportDatabaseSnapshot();

    expect(result.isErr(), isTrue);
    expect(result.error.type, OperationErrorTypes.operationFailure);
    expect(presentedFile, isNotNull);
    expect(await presentedFile!.exists(), isFalse);
  });

  test('exportDatabaseSnapshot removes sandbox staging file and stale exports after external save succeeds', () async {
    final staleFile = await storage.saveExportJson('{"stale":true}');
    File? presentedFile;
    final externalStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileExportHandler: (file) async {
        presentedFile = file;
        expect(await file.exists(), isTrue);
        return true;
      },
    );
    final externalRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: externalStorage,
    );

    final result = await externalRepo.exportDatabaseSnapshot();

    expect(result.isOk(), isTrue);
    final dto = result.value!;
    expect(dto.filePath, isNull);
    expect(dto.sizeBytes, greaterThan(0));
    expect(presentedFile, isNotNull);
    expect(await presentedFile!.exists(), isFalse);
    expect(await staleFile.exists(), isFalse);
    final exportsDir = await externalStorage.getExportsDirectory();
    expect(await exportsDir.list().isEmpty, isTrue);
  });

  test('exportDatabaseSnapshot prunes prior export files when retaining local desktop export', () async {
    final firstResult = await repository.exportDatabaseSnapshot();
    final secondResult = await repository.exportDatabaseSnapshot();

    expect(firstResult.isOk(), isTrue);
    expect(secondResult.isOk(), isTrue);

    final firstFile = File(firstResult.value!.filePath!);
    final secondFile = File(secondResult.value!.filePath!);
    expect(await firstFile.exists(), isFalse);
    expect(await secondFile.exists(), isTrue);
  });

  test('importDataFromJson round-trips exported data including FK relations and cleans up staged file', () async {
    final db = await database.db;
    const now = 1764840000;

    final profileId = await db.insert(
      Profile.table,
      const Profile(
        name: 'Roundtrip User',
        height: 182,
        gender: Gender.male,
        birthdate: 19930512,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      System.table,
      System(
        theme: ThemeType.dark,
        units: Units.imperial,
        initialSetup: SetUpStatus.completed,
        notificationsOn: true,
        profileId: profileId,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final weightGoalId = await db.insert(
      WeightGoal.table,
      const WeightGoal(
        targetWeight: 78000,
        startDate: now,
        status: ProgressStatus.inProgress,
        phase: WeightGoalPhase.cut,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      WeightRecord.table,
      WeightRecord(
        weight: 81500,
        recordDate: now,
        weightGoalId: weightGoalId,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final equipmentId = await db.insert(
      Equipment.table,
      const Equipment(
        name: 'Kettlebell',
        rarity: EquipmentRarity.common,
        isFavorite: true,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final exerciseId = await db.insert(
      Exercise.table,
      const Exercise(
        name: 'Kettlebell Swing',
        type: ExerciseType.strength,
        isFavorite: true,
        difficulty: Difficulty.intermediate,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      StrengthExercise.table,
      StrengthExercise(
        exerciseId: exerciseId,
        muscleGroup: MuscleGroup.legs,
        muscles: const TargetMuscles(
          primary: {Muscle.glutes, Muscle.hamstrings},
          secondary: {Muscle.lowerBack},
        ),
        weightProgress: ExerciseWeightProgress.positive,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      ExerciseEquipment.table,
      ExerciseEquipment(
        exerciseId: exerciseId,
        equipmentId: equipmentId,
        createdAt: now,
      ).toMap(),
    );
    final workoutId = await db.insert(
      Workout.table,
      const Workout(
        name: 'Kettlebell Session',
        muscleGroups: {MuscleGroup.legs},
        muscles: TargetMuscles(
          primary: {Muscle.glutes},
          secondary: {Muscle.hamstrings},
        ),
        isFavorite: false,
        difficulty: Difficulty.intermediate,
        version: 1,
        totalSets: 1,
        totalReps: 10,
        editorType: EditorType.basic,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final workoutSetId = await db.insert(
      WorkoutSet.table,
      WorkoutSet(
        position: 1,
        workoutId: workoutId,
        workoutVersion: 1,
        setType: WorkoutSetType.standard,
        minSets: 3,
        recommendedRestSecs: 90,
        totalExercises: 1,
        totalReps: 30,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final workoutSetExerciseId = await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise(
        position: 1,
        workoutId: workoutId,
        workoutVersion: 1,
        workoutSetId: workoutSetId,
        exerciseId: exerciseId,
        minReps: 10,
        toMaxReps: false,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExerciseTarget.table,
      WorkoutSetExerciseTarget(
        workoutId: workoutId,
        workoutVersion: 1,
        workoutSetId: workoutSetId,
        workoutSetExerciseId: workoutSetExerciseId,
        exerciseId: exerciseId,
        targetReps: 10,
        targetWeight: 24000,
        effectiveFrom: now,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExerciseTarget.table,
      WorkoutSetExerciseTarget(
        workoutId: workoutId,
        workoutVersion: 1,
        workoutSetId: workoutSetId,
        workoutSetExerciseId: workoutSetExerciseId,
        exerciseId: exerciseId,
        setNumber: 1,
        targetReps: 12,
        targetWeight: 28000,
        effectiveFrom: now + 604800,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    final exportResult = await repository.exportDataToJson();
    expect(exportResult.isOk(), isTrue);
    final exportedJson = await File(exportResult.value!.filePath!)
        .readAsString();

    // Reset database to a clean pre-onboarding state.
    await database.destroy();
    await database.initialize();

    File? stagedImportFile;
    final importStorage = LocalFileStorageService.create(
      directoryProvider: () async => tempDir,
      fileImportHandler: (destinationFile) async {
        stagedImportFile = destinationFile;
        await destinationFile.writeAsString(exportedJson);
        return true;
      },
    );
    final importRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: importStorage,
    );

    final importResult = await importRepo.importDataFromJson();
    expect(importResult.isOk(), isTrue);
    final importDto = importResult.value!;
    expect(importDto.migrationVersion, 1);
    expect(importDto.tableCounts[Profile.table], 1);
    expect(importDto.tableCounts[System.table], 1);
    expect(importDto.tableCounts[WeightGoal.table], 1);
    expect(importDto.tableCounts[WeightRecord.table], 1);
    expect(importDto.tableCounts[ExerciseEquipment.table], 1);
    expect(importDto.tableCounts[WorkoutSetExerciseTarget.table], 2);

    final restoredDb = await database.db;
    final profiles = await restoredDb.query(Profile.table);
    expect(profiles, hasLength(1));
    expect(profiles.single[ProfileColumns.name.value], 'Roundtrip User');

    final weightRecords = await restoredDb.query(WeightRecord.table);
    expect(weightRecords, hasLength(1));
    expect(
      weightRecords.single[WeightRecordColumns.weightGoalId.value],
      weightGoalId,
    );

    final restoredTargets = (await restoredDb.query(
      WorkoutSetExerciseTarget.table,
      orderBy: WorkoutSetExerciseTargetColumns.id.orderAsc,
    )).map(WorkoutSetExerciseTarget.fromMap).toList();
    expect(restoredTargets, hasLength(2));
    expect(restoredTargets[0].setNumber, isNull);
    expect(restoredTargets[0].targetWeight, 24000);
    expect(restoredTargets[1].setNumber, 1);
    expect(restoredTargets[1].targetWeight, 28000);
    expect(restoredTargets[1].effectiveFrom, now + 604800);

    final fkCheck = await restoredDb.rawQuery('PRAGMA foreign_key_check');
    expect(fkCheck, isEmpty);

    expect(stagedImportFile, isNotNull);
    expect(await stagedImportFile!.exists(), isFalse);
  });

  test('export and import preserve effective-dated cleared targets and valid option-assigned targets', () async {
    final db = await database.db;
    const now = 1764840000;
    final profileId = await db.insert(
      Profile.table,
      const Profile(
        name: 'Clear Roundtrip',
        height: 175,
        gender: Gender.other,
        birthdate: 19900101,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      System.table,
      System(
        theme: ThemeType.light,
        units: Units.metric,
        initialSetup: SetUpStatus.completed,
        notificationsOn: false,
        profileId: profileId,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      RemindersConfig.table,
      RemindersConfig(
        workoutsOn: false,
        workoutsReminderTime: 480,
        weightRecordsOn: false,
        weightRecordsReminderTime: 480,
        macroTrackingOn: false,
        macroTrackingReminderTime: 480,
        profileId: profileId,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final exPrimary = await db.insert(
      Exercise.table,
      const Exercise(
        name: 'Bench Press',
        type: ExerciseType.strength,
        isFavorite: false,
        difficulty: Difficulty.beginner,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      StrengthExercise.table,
      StrengthExercise(
        exerciseId: exPrimary,
        muscleGroup: MuscleGroup.push,
        muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        weightProgress: ExerciseWeightProgress.positive,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final exOption = await db.insert(
      Exercise.table,
      const Exercise(
        name: 'Incline Press',
        type: ExerciseType.strength,
        isFavorite: false,
        difficulty: Difficulty.beginner,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      StrengthExercise.table,
      StrengthExercise(
        exerciseId: exOption,
        muscleGroup: MuscleGroup.push,
        muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        weightProgress: ExerciseWeightProgress.positive,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final workoutId = await db.insert(
      Workout.table,
      const Workout(
        name: 'Push Day',
        phase: WorkoutPhase.hypertrophy,
        muscleGroups: {MuscleGroup.push},
        muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        isFavorite: false,
        difficulty: Difficulty.beginner,
        version: 1,
        totalSets: 3,
        totalReps: 30,
        editorType: EditorType.advanced,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final setId = await db.insert(
      WorkoutSet.table,
      WorkoutSet(
        position: 1,
        workoutId: workoutId,
        workoutVersion: 1,
        setType: WorkoutSetType.standard,
        minSets: 3,
        recommendedRestSecs: 90,
        totalExercises: 1,
        totalReps: 30,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    final setExId = await db.insert(
      WorkoutSetExercise.table,
      WorkoutSetExercise(
        position: 1,
        workoutId: workoutId,
        workoutVersion: 1,
        workoutSetId: setId,
        exerciseId: exPrimary,
        minReps: 8,
        toMaxReps: false,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    await db.insert(
      WorkoutSetExerciseOption.table,
      WorkoutSetExerciseOption(
        workoutSetExerciseId: setExId,
        workoutId: workoutId,
        workoutVersion: 1,
        workoutSetId: setId,
        exerciseId: exOption,
        position: 1,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    final workoutRepo = WorkoutRepository.create();
    await workoutRepo.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: [
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 8,
          targetWeight: 60000,
          effectiveFrom: now - 200,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          targetReps: 10,
          targetWeight: 65000,
          effectiveFrom: now - 100,
        ),
        WorkoutSetExerciseTargetUpsertInput.clear(
          workoutSetExerciseId: setExId,
          effectiveFrom: now,
        ),
        WorkoutSetExerciseTargetUpsertInput(
          workoutSetExerciseId: setExId,
          exerciseId: exOption,
          setNumber: 3,
          targetReps: 12,
          targetWeight: 40000,
          effectiveFrom: now,
        ),
      ],
    );

    String? exportedJson;
    final exportingRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        fileExportHandler: (file) async {
          exportedJson = await file.readAsString();
          return true;
        },
      ),
    );
    expect((await exportingRepo.exportDataToJson()).isOk(), isTrue);

    await db.delete(Workout.table);
    final importingRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        fileImportHandler: (dest) async {
          await dest.writeAsString(exportedJson!);
          return true;
        },
      ),
    );
    expect((await importingRepo.importDataFromJson()).isOk(), isTrue);

    // Historical targetsAsOf before clear still returns 10 reps.
    final atPast = await workoutRepo.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: now - 50,
    );
    expect(atPast.value[setExId]!.single.targetReps, 10);

    // Current active query has no primary default, only option set-3 target.
    final atNow = await workoutRepo.getActiveWorkoutTargets(
      workoutId: workoutId,
      targetsAsOf: now + 50,
    );
    expect(atNow.value[setExId], hasLength(1));
    expect(atNow.value[setExId]!.single.exerciseId, exOption);
    expect(atNow.value[setExId]!.single.setNumber, 3);
  });

  test(
    'importDataFromJson returns null when user cancels file selection',
    () async {
      final cancellingRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileImportHandler: (_) async => false,
        ),
      );

      final result = await cancellingRepo.importDataFromJson();
      expect(result.isOk(), isTrue);
      expect(result.value, isNull);
    },
  );

  test('importDataFromJson rejects incompatible version and preserves existing data', () async {
    final db = await database.db;
    const now = 1764840000;
    await db.insert(
      Profile.table,
      const Profile(
        name: 'Existing User',
        height: 170,
        gender: Gender.female,
        birthdate: 19950101,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    final badPayload = jsonEncode({
      'latest_migration_data': {'id': 2, 'version': 99, 'name': 'future'},
      'tables_data': <String, dynamic>{},
    });
    final importRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        fileImportHandler: (dest) async {
          await dest.writeAsString(badPayload);
          return true;
        },
      ),
    );

    final result = await importRepo.importDataFromJson();
    expect(result.isErr(), isTrue);
    expect(result.error.type, OperationErrorTypes.operationFailure);
    expect(result.error.description, contains('Incompatible export schema'));

    final profiles = await db.query(Profile.table);
    expect(profiles, hasLength(1));
    expect(profiles.single[ProfileColumns.name.value], 'Existing User');
  });

  test(
    'importDataFromJson rolls back atomically on foreign key violation',
    () async {
      final db = await database.db;
      const now = 1764840000;
      await db.insert(
        Profile.table,
        const Profile(
          name: 'Preserved User',
          height: 175,
          gender: Gender.other,
          birthdate: 19910304,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      final brokenFkPayload = jsonEncode({
        'latest_migration_data': {
          'id': 1,
          'version': 1,
          'name': 'initial_schema',
        },
        'tables_data': {
          Profile.table: [
            const Profile(
              id: 1,
              name: 'Broken Import',
              height: 175,
              gender: Gender.male,
              birthdate: 19900101,
              createdAt: now,
              updatedAt: now,
            ).toJson(),
          ],
          System.table: [
            const System(
              id: 1,
              theme: ThemeType.system,
              units: Units.metric,
              initialSetup: SetUpStatus.completed,
              notificationsOn: false,
              profileId: 999,
              createdAt: now,
              updatedAt: now,
            ).toJson(),
          ],
        },
      });

      final importRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileImportHandler: (dest) async {
            await dest.writeAsString(brokenFkPayload);
            return true;
          },
        ),
      );

      final result = await importRepo.importDataFromJson();
      expect(result.isErr(), isTrue);
      expect(result.error.type, OperationErrorTypes.operationFailure);

      final profiles = await db.query(Profile.table);
      expect(profiles, hasLength(1));
      expect(profiles.single[ProfileColumns.name.value], 'Preserved User');
    },
  );

  test(
    'importDataFromJson rejects non-UTF-8 binary file as invalid JSON',
    () async {
      final importRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileImportHandler: (dest) async {
            await dest.writeAsBytes(const <int>[0xFF, 0xFE, 0x00, 0x80]);
            return true;
          },
        ),
      );

      final result = await importRepo.importDataFromJson();
      expect(result.isErr(), isTrue);
      expect(result.error.type, OperationErrorTypes.operationFailure);
      expect(result.error.description, 'Selected file is not valid JSON');
    },
  );

  test('importDataFromJson rejects payloads missing profiles, missing systems, or incomplete onboarding', () async {
    const now = 1764840000;
    const validMigration = <String, dynamic>{
      'id': 1,
      'version': 1,
      'name': 'initial_schema',
    };
    final validProfile = const Profile(
      id: 1,
      name: 'Valid User',
      height: 175,
      gender: Gender.other,
      birthdate: 19940101,
      createdAt: now,
      updatedAt: now,
    ).toJson();
    final validSystem = const System(
      id: 1,
      theme: ThemeType.system,
      units: Units.metric,
      initialSetup: SetUpStatus.completed,
      notificationsOn: false,
      profileId: 1,
      createdAt: now,
      updatedAt: now,
    ).toJson();
    final incompleteSystem = const System(
      id: 1,
      theme: ThemeType.system,
      units: Units.metric,
      initialSetup: SetUpStatus.notStarted,
      notificationsOn: false,
      profileId: 1,
      createdAt: now,
      updatedAt: now,
    ).toJson();

    Future<void> expectRejected(
      Map<String, dynamic> tablesData,
      String expectedMessage,
    ) async {
      final payload = jsonEncode({
        'latest_migration_data': validMigration,
        'tables_data': tablesData,
      });
      final importRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileImportHandler: (dest) async {
            await dest.writeAsString(payload);
            return true;
          },
        ),
      );
      final result = await importRepo.importDataFromJson();
      expect(result.isErr(), isTrue);
      expect(result.error.type, OperationErrorTypes.operationFailure);
      expect(result.error.description, expectedMessage);
    }

    await expectRejected({
      System.table: [validSystem],
    }, 'Invalid JSON export format: profile and system data are required');
    await expectRejected({
      Profile.table: [validProfile],
    }, 'Invalid JSON export format: profile and system data are required');
    await expectRejected({
      Profile.table: [validProfile],
      System.table: [incompleteSystem],
    }, 'Invalid JSON export format: incomplete onboarding state');
    await expectRejected(
      {
        Profile.table: [
          validProfile,
          const Profile(
            id: 2,
            name: 'Second User',
            height: 170,
            gender: Gender.female,
            birthdate: 19950202,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        System.table: [validSystem],
      },
      'Invalid JSON export format: expected a single profile and system record',
    );
    await expectRejected(
      {
        Profile.table: [validProfile],
        System.table: [
          validSystem,
          const System(
            id: 2,
            theme: ThemeType.dark,
            units: Units.metric,
            initialSetup: SetUpStatus.notStarted,
            notificationsOn: false,
            profileId: 1,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
      },
      'Invalid JSON export format: expected a single profile and system record',
    );
  });

  test('importDataFromJson synthesizes default RemindersConfig when omitted and counts it in DTO', () async {
    const now = 1764840000;
    final payload = jsonEncode({
      'latest_migration_data': {
        'id': 1,
        'version': 1,
        'name': 'initial_schema',
      },
      'tables_data': {
        Profile.table: [
          const Profile(
            id: 1,
            name: 'No Reminders User',
            height: 175,
            gender: Gender.other,
            birthdate: 19940101,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        System.table: [
          const System(
            id: 1,
            theme: ThemeType.system,
            units: Units.metric,
            initialSetup: SetUpStatus.completed,
            notificationsOn: false,
            profileId: 1,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
      },
    });

    final importRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        fileImportHandler: (dest) async {
          await dest.writeAsString(payload);
          return true;
        },
      ),
    );

    final result = await importRepo.importDataFromJson();
    expect(result.isOk(), isTrue);
    final dto = result.value!;
    expect(dto.tableCounts[RemindersConfig.table], 1);
    expect(dto.totalRows, 3);

    final db = await database.db;
    final reminders = await db.query(RemindersConfig.table);
    expect(reminders, hasLength(1));
    expect(reminders.single[RemindersConfigColumns.profileId.value], 1);
  });

  test('importDataFromJson rejects invalid calendar dates and out-of-range Unix timestamps', () async {
    const now = 1764840000;
    const validMigration = <String, dynamic>{
      'id': 1,
      'version': 1,
      'name': 'initial_schema',
    };
    final validSystem = const System(
      id: 1,
      theme: ThemeType.system,
      units: Units.metric,
      initialSetup: SetUpStatus.completed,
      notificationsOn: false,
      profileId: 1,
      createdAt: now,
      updatedAt: now,
    ).toJson();
    final validProfile = const Profile(
      id: 1,
      name: 'Valid User',
      height: 175,
      gender: Gender.other,
      birthdate: 19940101,
      createdAt: now,
      updatedAt: now,
    ).toJson();

    Future<void> expectRejected(
      Map<String, dynamic> tablesData,
      String expectedTable,
    ) async {
      final payload = jsonEncode({
        'latest_migration_data': validMigration,
        'tables_data': tablesData,
      });
      final importRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileImportHandler: (dest) async {
            await dest.writeAsString(payload);
            return true;
          },
        ),
      );
      final result = await importRepo.importDataFromJson();
      expect(result.isErr(), isTrue);
      expect(result.error.type, OperationErrorTypes.operationFailure);
      expect(
        result.error.description,
        'Invalid JSON export format: invalid data in "$expectedTable"',
      );
    }

    await expectRejected({
      Profile.table: [
        const Profile(
          id: 1,
          name: 'Bad Birthdate',
          height: 175,
          gender: Gender.other,
          birthdate: 9999999999,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      System.table: [validSystem],
    }, Profile.table);

    await expectRejected({
      Profile.table: [
        const Profile(
          id: 1,
          name: 'Impossible Calendar Date',
          height: 175,
          gender: Gender.other,
          birthdate: 20260230,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      System.table: [validSystem],
    }, Profile.table);

    await expectRejected({
      Profile.table: [validProfile],
      System.table: [validSystem],
      StrengthGoal.table: [
        const StrengthGoal(
          id: 1,
          targetReps: 5,
          targetWeight: 100000,
          targetMaxStrength: 115000,
          exerciseId: 1,
          status: ProgressStatus.inProgress,
          startDate: 9000000000000,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
    }, StrengthGoal.table);

    await expectRejected({
      Profile.table: [validProfile],
      System.table: [validSystem],
      WorkoutSetExerciseTarget.table: [
        const WorkoutSetExerciseTarget(
          id: 1,
          workoutId: 1,
          workoutVersion: 1,
          workoutSetId: 1,
          workoutSetExerciseId: 1,
          exerciseId: 1,
          targetReps: 10,
          targetWeight: 50000,
          effectiveFrom: 9000000000000,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
    }, WorkoutSetExerciseTarget.table);

    await expectRejected({
      Profile.table: [validProfile],
      System.table: [validSystem],
      MealLog.table: [
        const MealLog(
          id: 1,
          dailyLogId: 1,
          mealType: MealType.lunch,
          logTime: 9000000000000,
          totalCalories: 500,
          totalProtein: 300,
          totalCarbs: 500,
          totalFat: 150,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
    }, MealLog.table);
  });

  test('importDataFromJson rolls back atomically on orphan strength goal exercise reference', () async {
    final db = await database.db;
    const now = 1764840000;
    await db.insert(
      Profile.table,
      const Profile(
        name: 'Preserved User',
        height: 175,
        gender: Gender.other,
        birthdate: 19910304,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    final orphanGoalPayload = jsonEncode({
      'latest_migration_data': {
        'id': 1,
        'version': 1,
        'name': 'initial_schema',
      },
      'tables_data': {
        Profile.table: [
          const Profile(
            id: 1,
            name: 'Imported User',
            height: 175,
            gender: Gender.male,
            birthdate: 19900101,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        System.table: [
          const System(
            id: 1,
            theme: ThemeType.system,
            units: Units.metric,
            initialSetup: SetUpStatus.completed,
            notificationsOn: false,
            profileId: 1,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        StrengthGoal.table: [
          const StrengthGoal(
            id: 1,
            targetReps: 5,
            targetWeight: 100000,
            targetMaxStrength: 115000,
            exerciseId: 999,
            status: ProgressStatus.inProgress,
            startDate: now,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
      },
    });

    final importRepo = BackupRepository.create(
      databaseHelper: DatabaseHelper(),
      fileStorageService: LocalFileStorageService.create(
        directoryProvider: () async => tempDir,
        fileImportHandler: (dest) async {
          await dest.writeAsString(orphanGoalPayload);
          return true;
        },
      ),
    );

    final result = await importRepo.importDataFromJson();
    expect(result.isErr(), isTrue);
    expect(result.error.type, OperationErrorTypes.operationFailure);
    expect(
      result.error.description,
      'Imported JSON contains incompatible exercise references',
    );

    final profiles = await db.query(Profile.table);
    expect(profiles, hasLength(1));
    expect(profiles.single[ProfileColumns.name.value], 'Preserved User');
  });

  test('importDataFromJson rolls back atomically when exercise is missing subtype details', () async {
    final db = await database.db;
    const now = 1764840000;
    await db.insert(
      Profile.table,
      const Profile(
        name: 'Preserved User',
        height: 175,
        gender: Gender.other,
        birthdate: 19910304,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    Future<void> expectIncompleteRejected(ExerciseType type) async {
      final payload = jsonEncode({
        'latest_migration_data': {
          'id': 1,
          'version': 1,
          'name': 'initial_schema',
        },
        'tables_data': {
          Profile.table: [
            const Profile(
              id: 1,
              name: 'Imported User',
              height: 175,
              gender: Gender.male,
              birthdate: 19900101,
              createdAt: now,
              updatedAt: now,
            ).toJson(),
          ],
          System.table: [
            const System(
              id: 1,
              theme: ThemeType.system,
              units: Units.metric,
              initialSetup: SetUpStatus.completed,
              notificationsOn: false,
              profileId: 1,
              createdAt: now,
              updatedAt: now,
            ).toJson(),
          ],
          Exercise.table: [
            Exercise(
              id: 1,
              name: 'Orphan ${type.value}',
              type: type,
              isFavorite: false,
              difficulty: Difficulty.beginner,
              createdBy: CreatedBy.user,
              createdAt: now,
              updatedAt: now,
            ).toJson(),
          ],
        },
      });

      final importRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileImportHandler: (dest) async {
            await dest.writeAsString(payload);
            return true;
          },
        ),
      );

      final result = await importRepo.importDataFromJson();
      expect(result.isErr(), isTrue);
      expect(result.error.type, OperationErrorTypes.operationFailure);
      expect(
        result.error.description,
        'Imported JSON contains exercises missing subtype details',
      );
    }

    await expectIncompleteRejected(ExerciseType.strength);
    await expectIncompleteRejected(ExerciseType.cardio);

    final profiles = await db.query(Profile.table);
    expect(profiles, hasLength(1));
    expect(profiles.single[ProfileColumns.name.value], 'Preserved User');
  });

  test('importDataFromJson rolls back atomically on incompatible exercise type references', () async {
    final db = await database.db;
    const now = 1764840000;
    await db.insert(
      Profile.table,
      const Profile(
        name: 'Preserved User',
        height: 175,
        gender: Gender.other,
        birthdate: 19910304,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );

    final baseTables = <String, dynamic>{
      Profile.table: [
        const Profile(
          id: 1,
          name: 'Imported User',
          height: 175,
          gender: Gender.male,
          birthdate: 19900101,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      System.table: [
        const System(
          id: 1,
          theme: ThemeType.system,
          units: Units.metric,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
          profileId: 1,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      Exercise.table: [
        const Exercise(
          id: 1,
          name: 'Bench Press',
          type: ExerciseType.strength,
          isFavorite: false,
          difficulty: Difficulty.beginner,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
        const Exercise(
          id: 2,
          name: 'Running',
          type: ExerciseType.cardio,
          isFavorite: false,
          difficulty: Difficulty.beginner,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      StrengthExercise.table: [
        const StrengthExercise(
          id: 1,
          exerciseId: 1,
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      CardioExercise.table: [
        const CardioExercise(
          id: 1,
          exerciseId: 2,
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.distance,
          unit: 'km',
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
    };

    Future<void> expectIncompatible(
      Map<String, dynamic> extraTables, {
      String expectedDescription =
          'Imported JSON contains incompatible exercise references',
    }) async {
      final payload = jsonEncode({
        'latest_migration_data': {
          'id': 1,
          'version': 1,
          'name': 'initial_schema',
        },
        'tables_data': {...baseTables, ...extraTables},
      });
      final importRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileImportHandler: (dest) async {
            await dest.writeAsString(payload);
            return true;
          },
        ),
      );
      final result = await importRepo.importDataFromJson();
      expect(result.isErr(), isTrue);
      expect(result.error.type, OperationErrorTypes.operationFailure);
      expect(result.error.description, expectedDescription);
    }

    // CardioGoal referencing a strength exercise.
    await expectIncompatible({
      CardioGoal.table: [
        const CardioGoal(
          id: 1,
          name: 'Mismatched Cardio Goal',
          mode: CardioBaseMode.units,
          targetQuantity: 5,
          targetDurationSecs: 1500,
          exerciseId: 1,
          status: ProgressStatus.inProgress,
          startDate: now,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
    });

    // Strength WorkoutSetExercise referencing a cardio exercise.
    await expectIncompatible({
      Workout.table: [
        const Workout(
          id: 1,
          name: 'Push Day',
          phase: WorkoutPhase.hypertrophy,
          muscleGroups: {MuscleGroup.push},
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          isFavorite: false,
          difficulty: Difficulty.beginner,
          version: 1,
          totalSets: 1,
          totalReps: 10,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      WorkoutSet.table: [
        const WorkoutSet(
          id: 1,
          position: 1,
          workoutId: 1,
          workoutVersion: 1,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          totalExercises: 1,
          totalReps: 30,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      WorkoutSetExercise.table: [
        const WorkoutSetExercise(
          id: 1,
          position: 1,
          workoutId: 1,
          workoutVersion: 1,
          workoutSetId: 1,
          exerciseId: 2,
          minReps: 10,
          toMaxReps: false,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
    });

    // Strength WorkoutSetExerciseTarget referencing a cardio exercise.
    await expectIncompatible({
      Workout.table: [
        const Workout(
          id: 1,
          name: 'Push Day',
          phase: WorkoutPhase.hypertrophy,
          muscleGroups: {MuscleGroup.push},
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          isFavorite: false,
          difficulty: Difficulty.beginner,
          version: 1,
          totalSets: 1,
          totalReps: 10,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      WorkoutSet.table: [
        const WorkoutSet(
          id: 1,
          position: 1,
          workoutId: 1,
          workoutVersion: 1,
          setType: WorkoutSetType.standard,
          minSets: 3,
          recommendedRestSecs: 90,
          totalExercises: 1,
          totalReps: 30,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      WorkoutSetExercise.table: [
        const WorkoutSetExercise(
          id: 1,
          position: 1,
          workoutId: 1,
          workoutVersion: 1,
          workoutSetId: 1,
          exerciseId: 1,
          minReps: 10,
          toMaxReps: false,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
      WorkoutSetExerciseTarget.table: [
        const WorkoutSetExerciseTarget(
          id: 1,
          workoutId: 1,
          workoutVersion: 1,
          workoutSetId: 1,
          workoutSetExerciseId: 1,
          exerciseId: 2,
          targetReps: 10,
          targetWeight: 50000,
          effectiveFrom: now,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        ).toJson(),
      ],
    });

    // WorkoutSetExerciseTarget with mismatched parent workoutVersion.
    await expectIncompatible(
      {
        Workout.table: [
          const Workout(
            id: 1,
            name: 'Push Day',
            phase: WorkoutPhase.hypertrophy,
            muscleGroups: {MuscleGroup.push},
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            isFavorite: false,
            difficulty: Difficulty.beginner,
            version: 1,
            totalSets: 1,
            totalReps: 10,
            editorType: EditorType.basic,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSet.table: [
          const WorkoutSet(
            id: 1,
            position: 1,
            workoutId: 1,
            workoutVersion: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 30,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSetExercise.table: [
          const WorkoutSetExercise(
            id: 1,
            position: 1,
            workoutId: 1,
            workoutVersion: 1,
            workoutSetId: 1,
            exerciseId: 1,
            minReps: 10,
            toMaxReps: false,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSetExerciseTarget.table: [
          const WorkoutSetExerciseTarget(
            id: 1,
            workoutId: 1,
            workoutVersion: 2,
            workoutSetId: 1,
            workoutSetExerciseId: 1,
            exerciseId: 1,
            targetReps: 10,
            targetWeight: 50000,
            effectiveFrom: now,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
      },
      expectedDescription: 'Imported JSON contains workout targets mismatched with their parent set exercise',
    );

    final existingProfiles = await db.query(Profile.table);
    expect(existingProfiles, hasLength(1));
    expect(
      existingProfiles.single[ProfileColumns.name.value],
      'Preserved User',
    );

    // WorkoutSetExerciseTarget referencing an unassigned strength exercise (neither primary nor option).
    await expectIncompatible(
      {
        Exercise.table: [
          ...baseTables[Exercise.table] as List<dynamic>,
          const Exercise(
            id: 3,
            name: 'Unassigned Curl',
            type: ExerciseType.strength,
            isFavorite: false,
            difficulty: Difficulty.beginner,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        StrengthExercise.table: [
          ...baseTables[StrengthExercise.table] as List<dynamic>,
          const StrengthExercise(
            id: 2,
            exerciseId: 3,
            muscleGroup: MuscleGroup.pull,
            muscles: TargetMuscles(primary: {Muscle.biceps}, secondary: {}),
            weightProgress: ExerciseWeightProgress.positive,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        Workout.table: [
          const Workout(
            id: 1,
            name: 'Push Day',
            phase: WorkoutPhase.hypertrophy,
            muscleGroups: {MuscleGroup.push},
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            isFavorite: false,
            difficulty: Difficulty.beginner,
            version: 1,
            totalSets: 1,
            totalReps: 10,
            editorType: EditorType.basic,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSet.table: [
          const WorkoutSet(
            id: 1,
            position: 1,
            workoutId: 1,
            workoutVersion: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 30,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSetExercise.table: [
          const WorkoutSetExercise(
            id: 1,
            position: 1,
            workoutId: 1,
            workoutVersion: 1,
            workoutSetId: 1,
            exerciseId: 1,
            minReps: 10,
            toMaxReps: false,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSetExerciseTarget.table: [
          const WorkoutSetExerciseTarget(
            id: 1,
            workoutId: 1,
            workoutVersion: 1,
            workoutSetId: 1,
            workoutSetExerciseId: 1,
            exerciseId: 3,
            targetReps: 10,
            targetWeight: 50000,
            effectiveFrom: now,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
      },
      expectedDescription: 'Imported JSON contains workout targets referencing unassigned exercises',
    );

    // WorkoutSetExerciseTarget with setNumber > parent set limit (set 4 on a 3-set group).
    await expectIncompatible(
      {
        Workout.table: [
          const Workout(
            id: 1,
            name: 'Push Day',
            phase: WorkoutPhase.hypertrophy,
            muscleGroups: {MuscleGroup.push},
            muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
            isFavorite: false,
            difficulty: Difficulty.beginner,
            version: 1,
            totalSets: 1,
            totalReps: 10,
            editorType: EditorType.basic,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSet.table: [
          const WorkoutSet(
            id: 1,
            position: 1,
            workoutId: 1,
            workoutVersion: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 30,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSetExercise.table: [
          const WorkoutSetExercise(
            id: 1,
            position: 1,
            workoutId: 1,
            workoutVersion: 1,
            workoutSetId: 1,
            exerciseId: 1,
            minReps: 10,
            toMaxReps: false,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
        WorkoutSetExerciseTarget.table: [
          const WorkoutSetExerciseTarget(
            id: 1,
            workoutId: 1,
            workoutVersion: 1,
            workoutSetId: 1,
            workoutSetExerciseId: 1,
            exerciseId: 1,
            setNumber: 4,
            targetReps: 10,
            targetWeight: 50000,
            effectiveFrom: now,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ).toJson(),
        ],
      },
      expectedDescription: 'Imported JSON contains workout targets with set numbers exceeding the parent set limit',
    );

    final preservedProfiles = await db.query(Profile.table);
    expect(preservedProfiles, hasLength(1));
    expect(
      preservedProfiles.single[ProfileColumns.name.value],
      'Preserved User',
    );
  });

  group('encrypted (.emftbackup) & compressed (.umftbackup) backups and passkeys', () {
    const fastCrypto = BackupCrypto(
      params: BackupCryptoParams(
        formatVersion: 1,
        memLimitBytes: 8 * 1024,
        opsLimit: 1,
        saltBytes: 16,
        nonceBytes: 24,
        keyBytes: 32,
        authTagBytes: 16,
      ),
    );

    test('exports and imports .emftbackup with password, leaves DB untouched on wrong password', () async {
      final db = await database.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Encrypted Owner',
          height: 181,
          gender: Gender.male,
          birthdate: 19910304,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        System.table,
        System(
          theme: ThemeType.dark,
          units: Units.metric,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
          profileId: profileId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        RemindersConfig.table,
        RemindersConfig(
          workoutsOn: false,
          workoutsReminderTime: 480,
          weightRecordsOn: false,
          weightRecordsReminderTime: 480,
          macroTrackingOn: false,
          macroTrackingReminderTime: 480,
          profileId: profileId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      Uint8List? exportedBytes;
      String? exportedFileName;
      final exportingRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileExportHandler: (file) async {
            exportedBytes = await file.readAsBytes();
            exportedFileName = file.uri.pathSegments.last;
            return true;
          },
        ),
      );

      final exportResult = await exportingRepo.exportEncryptedBackup(
        'my-secret-password',
      );
      expect(exportResult.isOk(), isTrue);
      expect(exportResult.value!.fileName, endsWith('.emftbackup'));
      expect(exportedBytes, isNotNull);
      expect(exportedBytes!.sublist(0, 4), BackupBinaryCodec.magicBytes);
      expect(exportedBytes![5], BackupBinaryCodec.flagsEncryptedCompressed);

      // Mutate current DB so we can prove wrong password does NOT modify DB.
      await db.update(
        Profile.table,
        {ProfileColumns.name.value: 'Current Local User'},
        where: '${ProfileColumns.id.value} = ?',
        whereArgs: [profileId],
      );

      final importingRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(exportedBytes!, flush: true);
            return exportedFileName!;
          },
        ),
      );

      final stagedResult = await importingRepo.pickImportBackup();
      expect(stagedResult.isOk(), isTrue);
      final staged = stagedResult.value!;
      expect(staged.requiresPassword, isTrue);
      expect(staged.format, BackupFileFormat.encryptedBackup);

      // Oversized password must fail with invalidInput and keep staged file.
      final oversizedPwdResult = await importingRepo.importBackupFromStagedFile(
        staged: staged,
        password: 'a' * 257,
      );
      expect(oversizedPwdResult.isErr(), isTrue);
      expect(
        oversizedPwdResult.error.type,
        BackupImportErrorTypes.invalidInput,
      );
      expect(await File(staged.filePath).exists(), isTrue);

      // Wrong password must fail with incorrectPassword, preserve DB, and keep staged file for retry.
      final wrongPwdResult = await importingRepo.importBackupFromStagedFile(
        staged: staged,
        password: 'wrong-password',
      );
      expect(wrongPwdResult.isErr(), isTrue);
      expect(
        wrongPwdResult.error.type,
        BackupImportErrorTypes.incorrectPassword,
      );
      expect(
        (await db.query(Profile.table)).single[ProfileColumns.name.value],
        'Current Local User',
      );
      expect(await File(staged.filePath).exists(), isTrue);

      // Seed a stale local passkey before restore and verify restore clears it.
      expect(
        (await importingRepo.saveBackupPasskey('stale-passkey-1')).isOk(),
        isTrue,
      );
      expect((await importingRepo.hasBackupPasskey()).value, isTrue);

      // Correct password restores original profile, clears stale passkeys, and cleans up staging.
      final rightPwdResult = await importingRepo.importBackupFromStagedFile(
        staged: staged,
        password: 'my-secret-password',
      );
      expect(rightPwdResult.isOk(), isTrue);
      expect(
        (await db.query(Profile.table)).single[ProfileColumns.name.value],
        'Encrypted Owner',
      );
      expect(await db.query(BackupPasskeys.table), isEmpty);
      expect((await importingRepo.hasBackupPasskey()).value, isFalse);
      expect(await File(staged.filePath).exists(), isFalse);
    });

    test('exports and imports .umftbackup without password and rejects header/extension mismatch', () async {
      final db = await database.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Compressed Owner',
          height: 172,
          gender: Gender.female,
          birthdate: 19930710,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        System.table,
        System(
          theme: ThemeType.light,
          units: Units.metric,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
          profileId: profileId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        RemindersConfig.table,
        RemindersConfig(
          workoutsOn: false,
          workoutsReminderTime: 480,
          weightRecordsOn: false,
          weightRecordsReminderTime: 480,
          macroTrackingOn: false,
          macroTrackingReminderTime: 480,
          profileId: profileId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      Uint8List? exportedBytes;
      String? exportedFileName;
      final exportingRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileExportHandler: (file) async {
            exportedBytes = await file.readAsBytes();
            exportedFileName = file.uri.pathSegments.last;
            return true;
          },
        ),
      );

      final exportResult = await exportingRepo.exportCompressedBackup();
      expect(exportResult.isOk(), isTrue);
      expect(exportResult.value!.fileName, endsWith('.umftbackup'));
      expect(exportedBytes![5], BackupBinaryCodec.flagsUnencryptedCompressed);
      expect(exportedBytes![6], BackupBinaryCodec.gzipMagicByte0);
      expect(exportedBytes![7], BackupBinaryCodec.gzipMagicByte1);

      // Mismatched extension (.emftbackup for .umftbackup bytes) must be rejected & cleaned up.
      final mismatchRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(exportedBytes!, flush: true);
            return 'renamed.emftbackup';
          },
        ),
      );
      final mismatchResult = await mismatchRepo.pickImportBackup();
      expect(mismatchResult.isErr(), isTrue);
      final importsDir = await storage.getImportsDirectory();
      expect(await importsDir.list().isEmpty, isTrue);

      // Wipe and restore via .umftbackup.
      await db.delete(RemindersConfig.table);
      await db.delete(System.table);
      await db.delete(Profile.table);

      final importingRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(exportedBytes!, flush: true);
            return exportedFileName!;
          },
        ),
      );
      final staged = (await importingRepo.pickImportBackup()).value!;
      expect(staged.requiresPassword, isFalse);
      final importResult = await importingRepo.importBackupFromStagedFile(
        staged: staged,
      );
      expect(importResult.isOk(), isTrue);
      expect(
        (await db.query(Profile.table)).single[ProfileColumns.name.value],
        'Compressed Owner',
      );
    });

    test('saveBackupPasskey and verifyBackupPasskey store Argon2id hash and update lastUsedAt', () async {
      final passkeyRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: storage,
      );

      expect((await passkeyRepo.hasBackupPasskey()).value, isFalse);

      final saveResult = await passkeyRepo.saveBackupPasskey('my-passkey-123');
      expect(saveResult.isOk(), isTrue);
      expect((await passkeyRepo.hasBackupPasskey()).value, isTrue);

      final db = await database.db;
      final rowsBefore = await db.query(BackupPasskeys.table);
      expect(rowsBefore, hasLength(1));
      final storedHash =
          rowsBefore.single[BackupPasskeysColumns.passkey.value]! as String;
      expect(storedHash, startsWith(r'$argon2id$'));
      expect(storedHash, isNot(contains('my-passkey-123')));
      expect(rowsBefore.single[BackupPasskeysColumns.lastUsedAt.value], isNull);

      expect(
        (await passkeyRepo.verifyBackupPasskey('wrong-passkey')).value,
        isFalse,
      );
      expect(
        (await passkeyRepo.verifyBackupPasskey('my-passkey-123')).value,
        isTrue,
      );

      final rowsAfter = await db.query(BackupPasskeys.table);
      expect(
        rowsAfter.single[BackupPasskeysColumns.lastUsedAt.value],
        isNotNull,
      );
    });

    test('pickImportBackup surfaces actionable messages for empty and oversized native picks', () async {
      final emptyRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(const <int>[], flush: true);
            return 'empty.emftbackup';
          },
        ),
      );
      final emptyResult = await emptyRepo.pickImportBackup();
      expect(emptyResult.isErr(), isTrue);
      expect(emptyResult.error.description, 'Selected backup file is empty');

      final oversizedRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          backupFileImportHandler: (_) async {
            throw PlatformException(
              code: 'IMPORT_FILE_TOO_LARGE',
              message: 'Import file exceeds maximum supported size.',
            );
          },
        ),
      );
      final oversizedResult = await oversizedRepo.pickImportBackup();
      expect(oversizedResult.isErr(), isTrue);
      expect(
        oversizedResult.error.description,
        'Backup file exceeds maximum supported size',
      );

      final importsDir = await storage.getImportsDirectory();
      expect(await importsDir.list().isEmpty, isTrue);
    });

    test('rejects .umftbackup with stripped 8-byte GZIP trailer and preserves existing rows', () async {
      final db = await database.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Exported User',
          height: 175,
          gender: Gender.other,
          birthdate: 19920101,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        System.table,
        System(
          theme: ThemeType.light,
          units: Units.metric,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
          profileId: profileId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      Uint8List? exportedBytes;
      final exportingRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          fileExportHandler: (file) async {
            exportedBytes = await file.readAsBytes();
            return true;
          },
        ),
      );
      final exportResult = await exportingRepo.exportCompressedBackup();
      expect(exportResult.isOk(), isTrue);
      expect(exportedBytes, isNotNull);

      await db.update(
        Profile.table,
        {ProfileColumns.name.value: 'Preserved Local User'},
        where: '${ProfileColumns.id.value} = ?',
        whereArgs: [profileId],
      );

      final truncatedBytes = Uint8List.sublistView(
        exportedBytes!,
        0,
        exportedBytes!.length - 8,
      );
      final importingRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        backupCrypto: fastCrypto,
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          backupFileImportHandler: (dest) async {
            await dest.writeAsBytes(truncatedBytes, flush: true);
            return 'truncated.umftbackup';
          },
        ),
      );

      final stagedResult = await importingRepo.pickImportBackup();
      expect(stagedResult.isOk(), isTrue);
      final importResult = await importingRepo.importBackupFromStagedFile(
        staged: stagedResult.value!,
      );
      expect(importResult.isErr(), isTrue);
      expect(importResult.error.type, BackupImportErrorTypes.operationFailure);
      expect(
        (await db.query(Profile.table)).single[ProfileColumns.name.value],
        'Preserved Local User',
      );
      final importsDir = await storage.getImportsDirectory();
      expect(await importsDir.list().isEmpty, isTrue);
    });
  });

  test(
    'importDataFromJson imports legacy v1 JSON backup omitting seed_packs',
    () async {
      final db = await database.db;
      const now = 1764840000;
      final profileId = await db.insert(
        Profile.table,
        const Profile(
          name: 'Legacy User',
          height: 175,
          gender: Gender.other,
          birthdate: 19950101,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
      await db.insert(
        System.table,
        System(
          theme: ThemeType.dark,
          units: Units.metric,
          initialSetup: SetUpStatus.completed,
          notificationsOn: false,
          profileId: profileId,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );

      final exportResult = await repository.exportDataToJson();
      expect(exportResult.isOk(), isTrue);

      final exportFile = File(exportResult.value!.filePath!);
      final payload =
          jsonDecode(await exportFile.readAsString()) as Map<String, dynamic>;
      final tables = Map<String, dynamic>.from(
        payload['tables_data'] as Map<String, dynamic>,
      );
      tables.remove(SeedPackRecord.table);
      payload['tables_data'] = tables;
      final legacyJson = jsonEncode(payload);

      final importingRepo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: LocalFileStorageService.create(
          directoryProvider: () async => tempDir,
          backupFileImportHandler: (dest) async {
            await dest.writeAsString(legacyJson, flush: true);
            return 'legacy_v1.json';
          },
        ),
      );

      final stagedResult = await importingRepo.pickImportBackup();
      expect(stagedResult.isOk(), isTrue);
      final importResult = await importingRepo.importBackupFromStagedFile(
        staged: stagedResult.value!,
      );
      expect(importResult.isOk(), isTrue);
      expect(await db.query(Profile.table), hasLength(1));
      expect(
        (await db.query(Profile.table)).single[ProfileColumns.name.value],
        'Legacy User',
      );
      expect(await db.query(System.table), hasLength(1));
      expect(await db.query(SeedPackRecord.table), isEmpty);
    },
  );

  test('BackupJsonCodec.decodeImportJson defaults omitted seed_packs.source and rejects unknown source or version 0', () {
    const now = 1764840000;
    Map<String, dynamic> buildPayload(Map<String, dynamic> seedPackRow) => {
      'latest_migration_data': {
        MigrationColumns.version.value: 1,
        MigrationColumns.name.value: 'initial_schema',
      },
      'tables_data': {
        Profile.table: [
          {
            ProfileColumns.id.value: 1,
            ProfileColumns.name.value: 'User',
            ProfileColumns.height.value: 175,
            ProfileColumns.gender.value: Gender.other.value,
            ProfileColumns.birthdate.value: 19950101,
            ProfileColumns.createdAt.value: now,
            ProfileColumns.updatedAt.value: now,
          },
        ],
        System.table: [
          {
            SystemColumns.id.value: 1,
            SystemColumns.theme.value: ThemeType.dark.value,
            SystemColumns.units.value: Units.metric.value,
            SystemColumns.initialSetup.value: SetUpStatus.completed.value,
            SystemColumns.notificationsOn.value: 0,
            SystemColumns.profileId.value: 1,
            SystemColumns.createdAt.value: now,
            SystemColumns.updatedAt.value: now,
          },
        ],
        SeedPackRecord.table: [seedPackRow],
      },
    };

    final omittedSource = BackupJsonCodec.decodeImportJson(
      jsonEncode(
        buildPayload({
          SeedPackColumns.id.value: 1,
          SeedPackColumns.packKey.value: SeedPack.foods.value,
          SeedPackColumns.version.value: 1,
          SeedPackColumns.installedAt.value: now,
          SeedPackColumns.createdAt.value: now,
          SeedPackColumns.updatedAt.value: now,
        }),
      ),
      1,
    );
    final parsedSeedRows = omittedSource.tables
        .firstWhere((t) => t.tableName == SeedPackRecord.table)
        .rows;
    expect(parsedSeedRows, hasLength(1));
    expect(
      parsedSeedRows.single[SeedPackColumns.source.value],
      SeedSource.localJson.value,
    );

    expect(
      () => BackupJsonCodec.decodeImportJson(
        jsonEncode(
          buildPayload({
            SeedPackColumns.id.value: 1,
            SeedPackColumns.packKey.value: SeedPack.foods.value,
            SeedPackColumns.version.value: 1,
            SeedPackColumns.source.value: 'bogus',
            SeedPackColumns.installedAt.value: now,
            SeedPackColumns.createdAt.value: now,
            SeedPackColumns.updatedAt.value: now,
          }),
        ),
        1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );

    expect(
      () => BackupJsonCodec.decodeImportJson(
        jsonEncode(
          buildPayload({
            SeedPackColumns.id.value: 1,
            SeedPackColumns.packKey.value: SeedPack.foods.value,
            SeedPackColumns.version.value: 0,
            SeedPackColumns.source.value: SeedSource.localJson.value,
            SeedPackColumns.installedAt.value: now,
            SeedPackColumns.createdAt.value: now,
            SeedPackColumns.updatedAt.value: now,
          }),
        ),
        1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );

    expect(
      () => BackupJsonCodec.decodeImportJson(
        jsonEncode(
          buildPayload({
            SeedPackColumns.id.value: 1,
            SeedPackColumns.packKey.value: SeedPack.foods.value,
            SeedPackColumns.version.value: 1,
            SeedPackColumns.source.value: null,
            SeedPackColumns.installedAt.value: now,
            SeedPackColumns.createdAt.value: now,
            SeedPackColumns.updatedAt.value: now,
          }),
        ),
        1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  group('Scheduled backups & cloud restore', () {
    const fastCrypto = BackupCrypto(
      params: BackupCryptoParams(
        formatVersion: 1,
        memLimitBytes: 1024 * 1024,
        opsLimit: 1,
        saltBytes: 16,
        nonceBytes: 24,
        keyBytes: 32,
        authTagBytes: 16,
      ),
    );

    Future<void> seedProfile(
      Database db, {
      String name = 'Cloud Tester',
    }) async {
      final now = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch ~/ 1000;
      await db.insert(Profile.table, {
        ProfileColumns.id.value: 1,
        ProfileColumns.name.value: name,
        ProfileColumns.height.value: 180,
        ProfileColumns.gender.value: Gender.male.value,
        ProfileColumns.birthdate.value: 19950101,
        ProfileColumns.createdAt.value: now,
        ProfileColumns.updatedAt.value: now,
      });
      await db.insert(System.table, {
        SystemColumns.id.value: 1,
        SystemColumns.profileId.value: 1,
        SystemColumns.units.value: Units.metric.value,
        SystemColumns.theme.value: ThemeType.system.value,
        SystemColumns.initialSetup.value: SetUpStatus.completed.value,
        SystemColumns.notificationsOn.value: 0,
        SystemColumns.createdAt.value: now,
        SystemColumns.updatedAt.value: now,
      });
      await db.insert(RemindersConfig.table, {
        RemindersConfigColumns.id.value: 1,
        RemindersConfigColumns.profileId.value: 1,
        RemindersConfigColumns.workoutsOn.value: 0,
        RemindersConfigColumns.workoutsReminderTime.value: 480,
        RemindersConfigColumns.weightRecordsOn.value: 0,
        RemindersConfigColumns.weightRecordsReminderTime.value: 1920,
        RemindersConfigColumns.macroTrackingOn.value: 0,
        RemindersConfigColumns.macroTrackingReminderTime.value: 480,
        RemindersConfigColumns.createdAt.value: now,
        RemindersConfigColumns.updatedAt.value: now,
      });
    }

    test('saveBackupConfig stores passkey only when encrypted & enabled, and rolls back if OS scheduler throws', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db);
      final secureStorage = SecureStorageService(
        storage: InMemoryFlutterSecureStorage(),
      );
      final schedulerClient = FakeBackupSchedulerClient();
      final destination = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: secureStorage,
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient([ConnectivityResult.wifi]),
        ),
        destinations: {BackupProvider.googleDrive: destination},
        isIos: false,
      );

      final enabledRes = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: true,
          wifiOnly: true,
          passkey: 'my-strong-passkey',
        ),
      );
      expect(enabledRes.isOk(), isTrue);
      expect(enabledRes.value.hasStoredPasskey, isTrue);
      expect(
        await secureStorage.readScheduledBackupPasskey(),
        'my-strong-passkey',
      );
      expect(schedulerClient.syncCalls, 1);

      // Disabling encryption deletes stored passkey.
      final unencryptedRes = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          wifiOnly: true,
        ),
      );
      expect(unencryptedRes.isOk(), isTrue);
      expect(await secureStorage.readScheduledBackupPasskey(), isNull);

      // Scheduler failure rolls back DB config & passkey.
      schedulerClient.throwOnSync = true;
      final failedRes = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.weekly,
          backupsOn: true,
          encrypted: true,
          wifiOnly: false,
          passkey: 'rollback-passkey',
        ),
      );
      expect(failedRes.isErr(), isTrue);
      final loaded = await repo.getBackupConfig();
      expect(loaded.value.schedule, BackupSchedule.daily);
      expect(loaded.value.encrypted, isFalse);
      expect(await secureStorage.readScheduledBackupPasskey(), isNull);
    });

    test('runScheduledBackupIfDue enforces schedule interval, wifiOnly for cloud, 7-backup retention, and cloud restore', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db);
      var currentNow = DateTime.utc(2026, 12, 16, 10, 0);
      final secureStorage = SecureStorageService(
        storage: InMemoryFlutterSecureStorage(),
      );
      final connectivity = FakeNetworkConnectivityClient([
        ConnectivityResult.mobile,
      ]);
      final destination = FakeBackupDestination(BackupProvider.googleDrive);

      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: secureStorage,
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(client: connectivity),
        destinations: {BackupProvider.googleDrive: destination},
        nowProvider: () => currentNow,
        isIos: false,
      );

      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: true,
          wifiOnly: true,
          passkey: 'cloud-pass-123',
        ),
      );

      // On cellular with wifiOnly = true -> deferredWifi.
      final deferred = await repo.runScheduledBackupIfDue(isBackground: true);
      expect(deferred.isOk(), isTrue);
      expect(deferred.value.outcome, ScheduledBackupRunOutcome.deferredWifi);
      expect(destination.storedBytes, isEmpty);

      // Switch to Wi-Fi -> uploads encrypted .emftbackup.
      connectivity.results = [ConnectivityResult.wifi];
      final firstRun = await repo.runScheduledBackupIfDue(isBackground: true);
      expect(firstRun.isOk(), isTrue);
      expect(firstRun.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(destination.storedBytes, hasLength(1));

      // 1 hour later -> not due.
      currentNow = currentNow.add(const Duration(hours: 1));
      final notDue = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(notDue.value.outcome, ScheduledBackupRunOutcome.notDue);

      // Run 8 times total -> retention prunes oldest so 7 remain.
      for (var i = 0; i < 7; i++) {
        currentNow = currentNow.add(const Duration(hours: 25));
        final res = await repo.runBackupNow();
        expect(res.isOk(), isTrue);
      }
      expect(destination.storedBytes.length, 7);

      // List cloud backups & restore into DB, verifying passkey is wiped post-restore.
      final listed = await repo.listCloudBackups(BackupProvider.googleDrive);
      expect(listed.isOk(), isTrue);
      expect(listed.value, hasLength(7));

      final staged = await repo.downloadAndStageCloudBackup(
        provider: BackupProvider.googleDrive,
        file: listed.value.first,
      );
      expect(staged.isOk(), isTrue);
      expect(staged.value.requiresPassword, isTrue);

      final imported = await repo.importBackupFromStagedFile(
        staged: staged.value,
        password: 'cloud-pass-123',
      );
      expect(imported.isOk(), isTrue);
      expect(await secureStorage.readScheduledBackupPasskey(), isNull);
    });

    test('saveBackupConfig rolls back backup_passkeys row when secure storage write fails', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db);
      final memoryStorage = InMemoryFlutterSecureStorage()..throwOnWrite = true;
      final secureStorage = SecureStorageService(storage: memoryStorage);
      final destination = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: secureStorage,
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: destination},
        isIos: false,
      );

      final result = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: true,
          wifiOnly: true,
          destinationUri: 'folder-1',
          destinationLabel: 'My Fitness Tale Backups',
          passkey: 'rollback-secret',
        ),
      );
      expect(result.isErr(), isTrue);
      expect(await db.query(BackupConfig.table), isEmpty);
      expect(await db.query(BackupPasskeys.table), isEmpty);
    });

    test('runScheduledBackupIfDue defers offline when wifiOnly is false and scopes due check by provider', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db);
      var currentNow = DateTime.utc(2026, 12, 16, 10, 0);
      final connectivity = FakeNetworkConnectivityClient([
        ConnectivityResult.none,
      ]);
      final driveDest = FakeBackupDestination(BackupProvider.googleDrive);
      final localDest = FakeBackupDestination(BackupProvider.localFile);

      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(client: connectivity),
        destinations: {
          BackupProvider.googleDrive: driveDest,
          BackupProvider.localFile: localDest,
        },
        nowProvider: () => currentNow,
        isIos: false,
      );

      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          wifiOnly: false,
          destinationUri: 'folder-1',
          destinationLabel: 'My Fitness Tale Backups',
        ),
      );

      final offlineRes = await repo.runScheduledBackupIfDue(isBackground: true);
      expect(offlineRes.isOk(), isTrue);
      expect(
        offlineRes.value.outcome,
        ScheduledBackupRunOutcome.deferredOffline,
      );

      connectivity.results = const [ConnectivityResult.mobile];
      final driveRun = await repo.runScheduledBackupIfDue(isBackground: true);
      expect(driveRun.isOk(), isTrue);
      expect(driveRun.value.outcome, ScheduledBackupRunOutcome.completed);

      // Switch to localFile 1 hour later; should be due immediately for new provider.
      currentNow = currentNow.add(const Duration(hours: 1));
      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          wifiOnly: false,
          destinationUri: 'local-1',
          destinationLabel: 'Backups',
        ),
      );
      final localRun = await repo.runScheduledBackupIfDue(isBackground: true);
      expect(localRun.isOk(), isTrue);
      expect(localRun.value.outcome, ScheduledBackupRunOutcome.completed);
    });

    test('runScheduledBackupIfDue recovers backward-clock in_progress run and restore clears backup tables', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db);
      final currentNow = DateTime.utc(2026, 12, 16, 10, 0);
      final nowUnix = currentNow.millisecondsSinceEpoch ~/ 1000;
      final destination = FakeBackupDestination(BackupProvider.googleDrive);

      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: destination},
        nowProvider: () => currentNow,
        isIos: false,
      );

      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          wifiOnly: true,
          destinationUri: 'folder-1',
          destinationLabel: 'My Fitness Tale Backups',
        ),
      );

      // Simulate an in_progress row whose startedAt is in the future (clock jumped backward).
      await db.insert(Backup.table, {
        BackupColumns.provider.value: BackupProvider.googleDrive.value,
        BackupColumns.status.value: BackupRunStatus.inProgress.value,
        BackupColumns.startedAt.value: nowUnix + 3600,
        BackupColumns.path.value: 'stale.umftbackup',
        BackupColumns.encrypted.value: 0,
        BackupColumns.schemaVersion.value: 1,
        BackupColumns.createdAt.value: nowUnix,
        BackupColumns.updatedAt.value: nowUnix,
      });

      final recoveredRun = await repo.runBackupNow();
      expect(recoveredRun.isOk(), isTrue);
      expect(recoveredRun.value?.provider, BackupProvider.googleDrive);

      // Restoring from the uploaded backup clears backup_configs and backups tables.
      final listRes = await repo.listCloudBackups(BackupProvider.googleDrive);
      final stageRes = await repo.downloadAndStageCloudBackup(
        provider: BackupProvider.googleDrive,
        file: listRes.value.first,
      );
      final importRes = await repo.importBackupFromStagedFile(
        staged: stageRes.value,
      );
      expect(importRes.isOk(), isTrue);
      expect(await db.query(BackupConfig.table), isEmpty);
      expect(await db.query(Backup.table), isEmpty);
    });

    test(
      'listCloudBackups succeeds with empty list on fresh Google Drive account',
      () async {
        final dest = FakeBackupDestination(BackupProvider.googleDrive);
        final repo = BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          fileStorageService: storage,
          destinations: {BackupProvider.googleDrive: dest},
        );
        final res = await repo.listCloudBackups(BackupProvider.googleDrive);
        expect(res.isOk(), isTrue);
        expect(res.value, isEmpty);
      },
    );

    test('scheduled backup cleanup deletes only its staged file and preserves sibling export', () async {
      final db = await database.db;
      await seedProfile(db, name: 'Exporter');

      final exportsDir = await storage.getExportsDirectory();
      final siblingExport = File('${exportsDir.path}/manual_export.json');
      await siblingExport.writeAsString('{"keep":true}');

      final dest = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: dest},
        nowProvider: () => DateTime.utc(2026, 12, 18, 0, 0, 0),
      );
      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );
      final runRes = await repo.runBackupNow();
      expect(runRes.isOk(), isTrue);
      expect(await siblingExport.exists(), isTrue);
      expect(
        exportsDir.listSync().whereType<File>().map((f) => f.path).toList(),
        [siblingExport.path],
      );
    });

    test('downloadAndStageCloudBackup rejects non-managed filenames', () async {
      final dest = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        destinations: {BackupProvider.googleDrive: dest},
      );
      final res = await repo.downloadAndStageCloudBackup(
        provider: BackupProvider.googleDrive,
        file: RemoteBackupFileDto(
          id: 'bad',
          fileName: '../evil.umftbackup',
          sizeBytes: 10,
          modifiedAt: DateTime.utc(2026, 12, 18),
          isEncrypted: false,
        ),
      );
      expect(res.isErr(), isTrue);
    });

    test('updateScheduledBackupPasskey rolls back backup_passkeys row on secure storage error', () async {
      final db = await database.db;
      final secure = InMemoryFlutterSecureStorage();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(storage: secure),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.googleDrive: FakeBackupDestination(
            BackupProvider.googleDrive,
          ),
        },
      );
      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: true,
          passkey: 'initial-pass-123',
        ),
      );
      final beforeCount = (await db.query(BackupPasskeys.table)).length;
      secure.throwOnWrite = true;
      final updateRes = await repo.updateScheduledBackupPasskey(
        'updated-pass-456',
      );
      expect(updateRes.isErr(), isTrue);
      expect((await db.query(BackupPasskeys.table)).length, beforeCount);
    });

    test('iOS reconcileBackupSchedule schedules remaining time until due and runBackupNowWithOutcome reports alreadyRunning', () async {
      final schedulerClient = FakeBackupSchedulerClient();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.iCloud: FakeBackupDestination(BackupProvider.iCloud),
        },
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
        isIos: true,
      );
      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.iCloud,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );
      // No completed backup yet -> schedules promptly (60s)
      expect(schedulerClient.lastEarliestBeginSeconds, 60);

      schedulerClient.lockAcquired = false;
      final lockedRes = await repo.runBackupNowWithOutcome();
      expect(lockedRes.isOk(), isTrue);
      expect(lockedRes.value.outcome, ScheduledBackupRunOutcome.alreadyRunning);
    });

    test(
      'importBackupFromStagedFile fails fast when BackupExecutionLock is held',
      () async {
        final db = await database.db;
        await seedProfile(db, name: 'Lock User');

        final schedulerClient = FakeBackupSchedulerClient();
        final repo = BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          fileStorageService: storage,
          secureStorageService: SecureStorageService(
            storage: InMemoryFlutterSecureStorage(),
          ),
          schedulerService: BackupSchedulerService(client: schedulerClient),
          connectivityService: NetworkConnectivityService(
            client: FakeNetworkConnectivityClient(),
          ),
          destinations: {
            BackupProvider.googleDrive: FakeBackupDestination(
              BackupProvider.googleDrive,
            ),
          },
          nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
          isIos: false,
        );

        final exportRes = await repo.exportCompressedBackup();
        expect(exportRes.isOk(), isTrue);
        final staged = StagedImportDto(
          filePath: exportRes.value!.filePath!,
          originalFileName: exportRes.value!.fileName,
          format: BackupFileFormat.unencryptedBackup,
        );

        schedulerClient.lockAcquired = false;
        final importRes = await repo.importBackupFromStagedFile(staged: staged);
        expect(importRes.isErr(), isTrue);
        expect(
          importRes.error.description,
          'A backup is currently in progress. Please try again in a moment.',
        );
      },
    );

    test(
      'pruning prefers filename UTC timestamp over evicted iCloud modifiedAt',
      () async {
        final db = await database.db;
        await seedProfile(db, name: 'Prune Order User');

        final dest = FakeBackupDestination(BackupProvider.iCloud);
        // Seed 7 existing backups: oldest filename has newest modifiedAt (simulating
        // a recently evicted `.icloud` stub on iOS).
        for (var day = 1; day <= 7; day++) {
          final name = 'my_fitness_tale_backup_2026120${day}_100000.umftbackup';
          dest.files.add(
            RemoteBackupFileDto(
              id: 'file-$day',
              fileName: name,
              sizeBytes: 100,
              modifiedAt: day == 1
                  ? DateTime.utc(2026, 12, 30, 12, 0, 0)
                  : DateTime.utc(2026, 12, day, 10, 0, 0),
              isEncrypted: false,
            ),
          );
        }

        final repo = BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          fileStorageService: storage,
          secureStorageService: SecureStorageService(
            storage: InMemoryFlutterSecureStorage(),
          ),
          schedulerService: BackupSchedulerService(
            client: FakeBackupSchedulerClient(),
          ),
          connectivityService: NetworkConnectivityService(
            client: FakeNetworkConnectivityClient(),
          ),
          destinations: {BackupProvider.iCloud: dest},
          nowProvider: () => DateTime.utc(2026, 12, 8, 10, 0, 0),
          isIos: true,
        );
        await repo.saveBackupConfig(
          const BackupConfigInput(
            provider: BackupProvider.iCloud,
            schedule: BackupSchedule.daily,
            backupsOn: true,
            encrypted: false,
          ),
        );

        final runRes = await repo.runBackupNowWithOutcome();
        expect(runRes.isOk(), isTrue);
        // Oldest filename ('file-1') must be pruned, NOT 'file-2'.
        expect(dest.deletedIds, ['file-1']);
      },
    );

    test('writeRawSnapshotToSink matches encodeExportSnapshot output and guards invalid values', () {
      const now = 1764840000;
      const migration = Migration(
        id: 1,
        version: 1,
        name: 'initial_schema',
        status: MigrationStatus.applied,
        direction: MigrationDirection.up,
        createdAt: now,
        updatedAt: now,
      );
      const profile = Profile(
        id: 1,
        name: 'Parity Athlete',
        height: 180,
        gender: Gender.male,
        birthdate: 19950515,
        createdAt: now,
        updatedAt: now,
      );
      const system = System(
        id: 1,
        theme: ThemeType.dark,
        units: Units.metric,
        initialSetup: SetUpStatus.completed,
        notificationsOn: true,
        profileId: 1,
        createdAt: now,
        updatedAt: now,
      );
      const equipment = Equipment(
        id: 1,
        name: 'Barbell',
        rarity: EquipmentRarity.common,
        isFavorite: true,
        picture: PictureData(
          storage: PictureStorage.files,
          uri: 'images/barbell.webp',
        ),
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      const exercise = Exercise(
        id: 1,
        name: 'Bench Press',
        type: ExerciseType.strength,
        difficulty: Difficulty.intermediate,
        isFavorite: false,
        createdBy: CreatedBy.user,
        createdAt: now,
        updatedAt: now,
      );
      const strength = StrengthExercise(
        id: 1,
        exerciseId: 1,
        muscleGroup: MuscleGroup.push,
        muscles: TargetMuscles(
          primary: {Muscle.chest},
          secondary: {Muscle.triceps},
        ),
        weightProgress: ExerciseWeightProgress.positive,
        createdAt: now,
        updatedAt: now,
      );

      final ormExport = BackupJsonCodec.encodeExportSnapshot(
        const BackupExportSnapshot(
          latestMigration: migration,
          tables: [
            BackupExportTableRows.models(Profile.table, [profile]),
            BackupExportTableRows.models(System.table, [system]),
            BackupExportTableRows.models(Equipment.table, [equipment]),
            BackupExportTableRows.models(Exercise.table, [exercise]),
            BackupExportTableRows.models(StrengthExercise.table, [strength]),
          ],
        ),
      );
      final rawBuilder = BytesBuilder(copy: false);
      final rawSink = ByteConversionSink.withCallback(rawBuilder.add);
      BackupJsonCodec.writeRawSnapshotToSink(
        BackupRawSnapshot(
          latestMigration: migration,
          tables: [
            BackupRawTableRows(Profile.table, [profile.toMap()]),
            BackupRawTableRows(System.table, [system.toMap()]),
            BackupRawTableRows(Equipment.table, [equipment.toMap()]),
            BackupRawTableRows(Exercise.table, [exercise.toMap()]),
            BackupRawTableRows(StrengthExercise.table, [strength.toMap()]),
          ],
        ),
        rawSink,
      );
      rawSink.close();

      expect(
        jsonDecode(utf8.decode(rawBuilder.takeBytes())),
        equals(jsonDecode(ormExport.jsonContent)),
      );

      final emptyJsonBuilder = BytesBuilder(copy: false);
      final emptyJsonSink = ByteConversionSink.withCallback(
        emptyJsonBuilder.add,
      );
      final badEquipMap = equipment.toMap()..['picture'] = '';
      BackupJsonCodec.writeRawSnapshotToSink(
        BackupRawSnapshot(
          latestMigration: migration,
          tables: [
            BackupRawTableRows(Equipment.table, [badEquipMap]),
          ],
        ),
        emptyJsonSink,
      );
      emptyJsonSink.close();
      final decodedBad = jsonDecode(
        utf8.decode(emptyJsonBuilder.takeBytes()),
      ) as Map<String, dynamic>;
      final equipRows =
          (decodedBad['tables_data'] as Map<String, dynamic>)[Equipment.table]
              as List<dynamic>;
      expect((equipRows.single as Map<String, dynamic>)['picture'], '');

      final nanMap = profile.toMap()..['height'] = double.nan;
      expect(
        () => BackupJsonCodec.writeRawSnapshotToSink(
          BackupRawSnapshot(
            latestMigration: migration,
            tables: [
              BackupRawTableRows(Profile.table, [nanMap]),
            ],
          ),
          ByteConversionSink.withCallback((_) {}),
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('staging failure returns Result.err, persists error, and activates foreground cooldown', () async {
      final db = await database.db;
      await seedProfile(db, name: 'Staging Error User');

      final failingStorage = LocalFileStorageService.create(
        directoryProvider: () async =>
            throw const FileSystemException('Simulated disk full'),
      );
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: failingStorage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.googleDrive: FakeBackupDestination(
            BackupProvider.googleDrive,
          ),
        },
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
        isIos: false,
      );
      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );

      final firstRun = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(firstRun.isErr(), isTrue);

      final configRes = await repo.getBackupConfig();
      expect(configRes.isOk(), isTrue);
      expect(configRes.value.lastError, isNotNull);
      expect(configRes.value.lastErrorAt, isNotNull);

      final secondRun = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(secondRun.isOk(), isTrue);
      expect(secondRun.value.outcome, ScheduledBackupRunOutcome.cooldownActive);
    });

    test('runScheduledBackupIfDue on iOS cancels schedule when disabled and syncs when enabled', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db, name: 'iOS User');

      final scheduler = FakeBackupSchedulerClient();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: scheduler),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.iCloud: FakeBackupDestination(BackupProvider.iCloud),
        },
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
        isIos: true,
      );

      // No config persisted yet (disabled) -> background run cancels schedule.
      final disabledRun = await repo.runScheduledBackupIfDue(
        isBackground: true,
        nativeLockAlreadyHeld: true,
      );
      expect(disabledRun.isOk(), isTrue);
      expect(disabledRun.value.outcome, ScheduledBackupRunOutcome.disabled);
      expect(scheduler.cancelCalls, 1);
      expect(scheduler.syncCalls, 0);

      // Enable scheduled backups -> background run syncs schedule in finally.
      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.iCloud,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );
      scheduler.syncCalls = 0;
      scheduler.cancelCalls = 0;

      final enabledRun = await repo.runScheduledBackupIfDue(
        isBackground: true,
        nativeLockAlreadyHeld: true,
      );
      expect(enabledRun.isOk(), isTrue);
      expect(enabledRun.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(scheduler.syncCalls, 1);
      expect(scheduler.cancelCalls, 0);
    });

    test('scheduled backup stages under exports/scheduled and survives manual cleanupExportFiles', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db, name: 'Scheduled Isolation User');

      File? stagedDuringUpload;
      var stagedExistedAfterManualCleanup = false;
      final destination = _CleanupObservingBackupDestination(
        BackupProvider.googleDrive,
        onBeforeUpload: (stagedFile) async {
          stagedDuringUpload = stagedFile;
          await storage.cleanupExportFiles();
          stagedExistedAfterManualCleanup = await stagedFile.exists();
        },
      );

      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: destination},
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
      );

      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );

      final runRes = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(runRes.isOk(), isTrue);
      expect(runRes.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(stagedDuringUpload, isNotNull);
      expect(
        stagedDuringUpload!.parent.path,
        endsWith(
          '${Platform.pathSeparator}exports${Platform.pathSeparator}scheduled',
        ),
      );
      expect(stagedExistedAfterManualCleanup, isTrue);
      expect(await stagedDuringUpload!.exists(), isFalse);
    });

    test('scheduled pruning ignores manual exports and removes only oldest scheduled backup', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db, name: 'Prune Safety User');

      final destination = FakeBackupDestination(BackupProvider.googleDrive);
      const manualFileId = 'manual-1';
      const manualFileName =
          'my_fitness_tale_backup_1766298123456789_abcde.emftbackup';
      destination.files.add(
        RemoteBackupFileDto(
          id: manualFileId,
          fileName: manualFileName,
          sizeBytes: 512,
          modifiedAt: DateTime.utc(2020, 1, 1),
          isEncrypted: true,
        ),
      );
      for (var i = 1; i <= 7; i++) {
        final day = i.toString().padLeft(2, '0');
        destination.files.add(
          RemoteBackupFileDto(
            id: 'file-$i',
            fileName: 'my_fitness_tale_backup_202612${day}_100000.umftbackup',
            sizeBytes: 1024,
            modifiedAt: DateTime.utc(2026, 12, i, 10, 0),
            isEncrypted: false,
          ),
        );
      }

      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: destination},
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
      );
      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );

      final runRes = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(runRes.isOk(), isTrue);
      expect(runRes.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(destination.deletedIds, ['file-1']);
      expect(destination.files.any((f) => f.id == manualFileId), isTrue);
      expect(destination.files.any((f) => f.id == 'file-1'), isFalse);
    });

    test('encodeRawExportToFileInIsolate throws BackupImportValidationException when exceeding maxUtf8Bytes', () async {
      final outPath =
          '${tempDir.path}${Platform.pathSeparator}oversized_export.json';
      final snapshot = BackupRawSnapshot(
        latestMigration: const Migration(
          id: 1,
          version: 1,
          name: 'initial',
          status: MigrationStatus.applied,
          direction: MigrationDirection.up,
          appliedAt: 1764840000,
          createdAt: 1764840000,
          updatedAt: 1764840000,
        ),
        tables: [
          BackupRawTableRows(Profile.table, [
            {'id': 1, 'name': 'A very long name for size limit check'},
          ]),
        ],
      );

      await expectLater(
        () => BackupJsonCodec.encodeRawExportToFileInIsolate(
          snapshot,
          outPath,
          maxUtf8Bytes: 32,
        ),
        throwsA(isA<BackupImportValidationException>()),
      );
      expect(File(outPath).existsSync(), isFalse);
    });

    test('importBackupFromStagedFile preserves encrypted staged file and deletes unencrypted when lock is held', () async {
      final importsDir = Directory(
        '${tempDir.path}${Platform.pathSeparator}imports',
      );
      await importsDir.create(recursive: true);
      final encryptedFile = File(
        '${importsDir.path}${Platform.pathSeparator}locked.emftbackup',
      );
      final unencryptedFile = File(
        '${importsDir.path}${Platform.pathSeparator}locked.umftbackup',
      );
      await encryptedFile.writeAsBytes(const [1, 2, 3, 4]);
      await unencryptedFile.writeAsBytes(const [1, 2, 3, 4]);

      final schedulerClient = FakeBackupSchedulerClient()..lockAcquired = false;
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: const {},
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
      );

      final encryptedResult = await repo.importBackupFromStagedFile(
        staged: StagedImportDto(
          filePath: encryptedFile.path,
          originalFileName: 'locked.emftbackup',
          format: BackupFileFormat.encryptedBackup,
        ),
        password: 'pw',
      );
      expect(encryptedResult.isErr(), isTrue);
      expect(
        encryptedResult.error.type,
        BackupImportErrorTypes.backupInProgress,
      );
      expect(await encryptedFile.exists(), isTrue);

      final unencryptedResult = await repo.importBackupFromStagedFile(
        staged: StagedImportDto(
          filePath: unencryptedFile.path,
          originalFileName: 'locked.umftbackup',
          format: BackupFileFormat.unencryptedBackup,
        ),
      );
      expect(unencryptedResult.isErr(), isTrue);
      expect(
        unencryptedResult.error.type,
        BackupImportErrorTypes.backupInProgress,
      );
      expect(await unencryptedFile.exists(), isFalse);
    });

    test('transient secure storage read failure returns BackupErrorCode.unknown instead of passkeyMissing', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db, name: 'Keychain Error User');

      final secureStorage = InMemoryFlutterSecureStorage();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(storage: secureStorage),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.googleDrive: FakeBackupDestination(
            BackupProvider.googleDrive,
          ),
        },
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
      );

      final saveRes = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: true,
          passkey: 'valid-passkey-123',
        ),
      );
      expect(saveRes.isOk(), isTrue);

      secureStorage.throwOnRead = true;
      final runRes = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(runRes.isErr(), isTrue);
      expect(runRes.error.type, BackupErrorCode.unknown);

      final configRes = await repo.getBackupConfig();
      expect(configRes.isOk(), isTrue);
      expect(configRes.value.lastErrorCode, BackupErrorCode.unknown);
    });

    test(
      'iOS local folder bookmark stays intact when replacement save fails',
      () async {
        final db = await DatabaseHelper().db;
        await seedProfile(db, name: 'Bookmark Rollback User');

        final secureMap = InMemoryFlutterSecureStorage();
        final secure = SecureStorageService(storage: secureMap);
        final schedulerClient = FakeBackupSchedulerClient();
        final client = _ScriptedLocalFolderClient();
        final localDest = LocalFolderBackupDestination(
          client: client,
          secureStorageService: secure,
          isIos: true,
        );
        final repo = BackupRepository.create(
          databaseHelper: DatabaseHelper(),
          fileStorageService: storage,
          secureStorageService: secure,
          schedulerService: BackupSchedulerService(client: schedulerClient),
          connectivityService: NetworkConnectivityService(
            client: FakeNetworkConnectivityClient(),
          ),
          destinations: {BackupProvider.localFile: localDest},
          nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
          isIos: true,
        );

        // Save Folder A.
        client.pickedFolder = {
          'uri': 'ios_bookmark',
          'bookmark': 'bookmark-A',
          'displayName': 'Folder A',
        };
        final setupA = await repo.connectBackupProvider(
          BackupProvider.localFile,
        );
        expect(setupA.isOk(), isTrue);
        final saveA = await repo.saveBackupConfig(
          BackupConfigInput(
            provider: BackupProvider.localFile,
            schedule: BackupSchedule.daily,
            backupsOn: true,
            encrypted: false,
            destinationUri: setupA.value.destinationUri,
            destinationLabel: setupA.value.destinationLabel,
          ),
        );
        expect(saveA.isOk(), isTrue);
        expect(await secure.readLocalFolderBookmark(), 'bookmark-A');

        // Pick Folder B, fail availability check -> bookmark-A preserved.
        client.pickedFolder = {
          'uri': 'ios_bookmark',
          'bookmark': 'bookmark-B',
          'displayName': 'Folder B',
        };
        client.accessible = false;
        final setupB1 = await repo.connectBackupProvider(
          BackupProvider.localFile,
        );
        expect(setupB1.isOk(), isTrue);
        final saveB1 = await repo.saveBackupConfig(
          BackupConfigInput(
            provider: BackupProvider.localFile,
            schedule: BackupSchedule.daily,
            backupsOn: true,
            encrypted: false,
            destinationUri: setupB1.value.destinationUri,
            destinationLabel: setupB1.value.destinationLabel,
          ),
        );
        expect(saveB1.isErr(), isTrue);
        expect(await secure.readLocalFolderBookmark(), 'bookmark-A');
        expect(localDest.hasStagedBookmark, isFalse);

        // Pick Folder B, fail scheduler sync -> rollback restores bookmark-A.
        client.accessible = true;
        schedulerClient.throwOnSync = true;
        final setupB2 = await repo.connectBackupProvider(
          BackupProvider.localFile,
        );
        expect(setupB2.isOk(), isTrue);
        final saveB2 = await repo.saveBackupConfig(
          BackupConfigInput(
            provider: BackupProvider.localFile,
            schedule: BackupSchedule.daily,
            backupsOn: true,
            encrypted: false,
            destinationUri: setupB2.value.destinationUri,
            destinationLabel: setupB2.value.destinationLabel,
          ),
        );
        expect(saveB2.isErr(), isTrue);
        expect(await secure.readLocalFolderBookmark(), 'bookmark-A');
        expect(
          (await repo.getBackupConfig()).value.destinationLabel,
          'Folder A',
        );

        // Subsequent scheduled upload writes using bookmark-A.
        schedulerClient.throwOnSync = false;
        final runRes = await repo.runScheduledBackupIfDue(isBackground: false);
        expect(runRes.isOk(), isTrue);
        expect(client.lastWriteFolderRef, 'bookmark-A');
      },
    );

    test('provider switch during upload prevents stale native completion timestamp publication', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db, name: 'Race Guard User');

      final schedulerClient = FakeBackupSchedulerClient();
      late BackupRepository repo;
      final driveDest = _CleanupObservingBackupDestination(
        BackupProvider.googleDrive,
        onBeforeUpload: (_) async {
          await repo.saveBackupConfig(
            const BackupConfigInput(
              provider: BackupProvider.localFile,
              schedule: BackupSchedule.daily,
              backupsOn: true,
              encrypted: false,
              destinationUri: 'folder-new',
              destinationLabel: 'New Local Folder',
            ),
          );
        },
      );
      repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.googleDrive: driveDest,
          BackupProvider.localFile: FakeBackupDestination(
            BackupProvider.localFile,
          ),
        },
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
        isIos: false,
      );

      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );
      schedulerClient.lastRecordedCompletedAt = null;

      final runRes = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(runRes.isOk(), isTrue);
      expect(runRes.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(schedulerClient.lastRecordedCompletedAt, isNull);
      expect(driveDest.deletedIds, isEmpty);
      final cfg = (await repo.getBackupConfig()).value;
      expect(cfg.provider, BackupProvider.localFile);
      expect(cfg.destinationLabel, 'New Local Folder');
    });

    test('decodeImportFileInIsolate throws BackupImportValidationException when plain JSON exceeds maxFileBytes', () async {
      final jsonPath =
          '${tempDir.path}${Platform.pathSeparator}oversized_import.json';
      await File(jsonPath).writeAsString('{"a":"${'x' * 200}"}');

      await expectLater(
        () => BackupJsonCodec.decodeImportFileInIsolate(
          jsonPath,
          1,
          maxFileBytes: 64,
        ),
        throwsA(isA<BackupImportValidationException>()),
      );
    });

    test('reaping an orphaned in_progress backup refreshes config so completed run clears error and records timestamp', () async {
      final db = await DatabaseHelper().db;
      await seedProfile(db, name: 'Orphan Reap User');

      final schedulerClient = FakeBackupSchedulerClient();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.googleDrive: FakeBackupDestination(
            BackupProvider.googleDrive,
          ),
        },
        nowProvider: () => DateTime.utc(2026, 12, 18, 12, 0, 0),
      );
      await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );
      const now = 1764840000;
      await db.insert(
        Backup.table,
        Backup(
          provider: BackupProvider.googleDrive,
          status: BackupRunStatus.inProgress,
          startedAt: now - 3600,
          path: 'orphan.umftbackup',
          encrypted: false,
          schemaVersion: 1,
          createdAt: now - 3600,
          updatedAt: now - 3600,
        ).toMap(),
      );
      schedulerClient.lastRecordedCompletedAt = null;

      final runRes = await repo.runScheduledBackupIfDue(
        isBackground: true,
        nativeLockAlreadyHeld: true,
      );
      expect(runRes.isOk(), isTrue);
      expect(runRes.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(schedulerClient.lastRecordedCompletedAt, isNotNull);
      final cfg = (await repo.getBackupConfig()).value;
      expect(cfg.lastError, isNull);
    });

    test('encodeRawUnencryptedToFileInIsolate throws BackupImportValidationException and deletes file on size limit', () async {
      final outPath =
          '${tempDir.path}${Platform.pathSeparator}oversized_stream.umftbackup';
      final snapshot = BackupRawSnapshot(
        latestMigration: const Migration(
          id: 1,
          version: 1,
          name: 'initial',
          status: MigrationStatus.applied,
          direction: MigrationDirection.up,
          appliedAt: 1764840000,
          createdAt: 1764840000,
          updatedAt: 1764840000,
        ),
        tables: [
          BackupRawTableRows(Profile.table, [
            for (var i = 0; i < 200; i++)
              {'id': i, 'name': 'User $i with extra repeating payload $i'},
          ]),
        ],
      );

      await expectLater(
        () => BackupBinaryCodec.encodeRawUnencryptedToFileInIsolate(
          snapshot,
          outPath,
          maxFileBytes: 64,
        ),
        throwsA(isA<BackupImportValidationException>()),
      );
      expect(File(outPath).existsSync(), isFalse);
    });

    test('encodeRawEncryptedToFileInIsolate throws BackupImportValidationException when compressed payload exceeds limit', () async {
      final outPath =
          '${tempDir.path}${Platform.pathSeparator}oversized_stream.emftbackup';
      final snapshot = BackupRawSnapshot(
        latestMigration: const Migration(
          id: 1,
          version: 1,
          name: 'initial',
          status: MigrationStatus.applied,
          direction: MigrationDirection.up,
          appliedAt: 1764840000,
          createdAt: 1764840000,
          updatedAt: 1764840000,
        ),
        tables: [
          BackupRawTableRows(Profile.table, [
            for (var i = 0; i < 200; i++)
              {'id': i, 'name': 'User $i with extra repeating payload $i'},
          ]),
        ],
      );

      await expectLater(
        () => BackupBinaryCodec.encodeRawEncryptedToFileInIsolate(
          snapshot,
          'passkey-123',
          outPath,
          maxFileBytes: 64,
          cryptoParamsOverride: fastCrypto.params,
        ),
        throwsA(
          isA<BackupImportValidationException>().having(
            (e) => e.message,
            'message',
            contains('maximum supported file size'),
          ),
        ),
      );
      expect(File(outPath).existsSync(), isFalse);
    });

    test('switching local folder destination does not inherit prior destination completion timestamp', () async {
      final db = await database.db;
      await seedProfile(db, name: 'Dest History User');
      final folderDest = FakeBackupDestination(BackupProvider.localFile);
      final schedulerClient = FakeBackupSchedulerClient();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.localFile: folderDest},
        nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        isIos: false,
      );

      final savedA = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          destinationUri: 'content://folder-a',
          destinationLabel: 'Folder A',
        ),
      );
      expect(savedA.isOk(), isTrue);

      final runA = await repo.runBackupNowWithOutcome();
      expect(runA.isOk(), isTrue);
      expect(runA.value.outcome, ScheduledBackupRunOutcome.completed);

      final savedB = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          destinationUri: 'content://folder-b',
          destinationLabel: 'Folder B',
        ),
      );
      expect(savedB.isOk(), isTrue);
      expect(savedB.value.lastCompletedBackup, isNull);

      final dueRunB = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(dueRunB.isOk(), isTrue);
      expect(dueRunB.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(folderDest.files, hasLength(2));
    });

    test('transient secure storage read error fails closed before passkey delete or rotation', () async {
      final db = await database.db;
      await seedProfile(db, name: 'Passkey Guard User');
      final rawStorage = InMemoryFlutterSecureStorage();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(storage: rawStorage),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {
          BackupProvider.googleDrive: FakeBackupDestination(
            BackupProvider.googleDrive,
          ),
        },
        nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        isIos: false,
      );

      final enabled = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: true,
          passkey: 'original-pass-123',
        ),
      );
      expect(enabled.isOk(), isTrue);

      rawStorage.throwOnRead = true;

      final disableEncryption = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );
      expect(disableEncryption.isErr(), isTrue);

      final disableBackups = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: false,
          encrypted: false,
        ),
      );
      expect(disableBackups.isErr(), isTrue);

      final rotated = await repo.updateScheduledBackupPasskey(
        'new-passkey-456',
      );
      expect(rotated.isErr(), isTrue);

      rawStorage.throwOnRead = false;
      expect(
        await SecureStorageService(storage: rawStorage)
            .readScheduledBackupPasskey(),
        'original-pass-123',
      );
    });

    test('failed Android SAF save releases newly acquired grant without disconnecting active grant', () async {
      final db = await database.db;
      await seedProfile(db, name: 'SAF Grant User');
      final releasedUris = <String>[];
      final localDest = _TrackingDisconnectDestination(
        BackupProvider.localFile,
        onDisconnect: (uri) {
          if (uri != null) releasedUris.add(uri);
        },
      );
      final schedulerClient = FakeBackupSchedulerClient();
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(client: schedulerClient),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.localFile: localDest},
        nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        isIos: false,
      );

      final savedA = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          destinationUri: 'content://folder-a',
          destinationLabel: 'Folder A',
        ),
      );
      expect(savedA.isOk(), isTrue);

      schedulerClient.throwOnSync = true;
      final savedB = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          destinationUri: 'content://folder-b',
          destinationLabel: 'Folder B',
        ),
      );
      expect(savedB.isErr(), isTrue);
      expect(releasedUris, ['content://folder-b']);
    });

    test('mismatched iOS staged bookmark token fails isAvailable and saveBackupConfig', () async {
      final db = await database.db;
      await seedProfile(db, name: 'iOS Staged Token User');
      final rawStorage = InMemoryFlutterSecureStorage();
      final secureStorage = SecureStorageService(storage: rawStorage);
      final client = _ScriptedLocalFolderClient()
        ..pickedFolder = {
          'uri': 'ios_bookmark',
          'displayName': 'Folder A',
          'bookmark': 'bm-a',
        };
      final localDest = LocalFolderBackupDestination(
        secureStorageService: secureStorage,
        client: client,
        isIos: true,
      );
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: secureStorage,
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.localFile: localDest},
        nowProvider: () => DateTime.utc(2026, 12, 20, 12, 0),
        isIos: true,
      );

      final setupA = await repo.connectBackupProvider(BackupProvider.localFile);
      expect(setupA.isOk(), isTrue);
      final savedA = await repo.saveBackupConfig(
        BackupConfigInput(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          destinationUri: setupA.value.destinationUri,
          destinationLabel: setupA.value.destinationLabel,
        ),
      );
      expect(savedA.isOk(), isTrue);

      expect(
        await localDest.isAvailable(destinationUri: 'ios_bookmark_staged:999'),
        isFalse,
      );
      final savedStale = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
          destinationUri: 'ios_bookmark_staged:999',
          destinationLabel: 'Folder B',
        ),
      );
      expect(savedStale.isErr(), isTrue);
      expect(await secureStorage.readLocalFolderBookmark(), 'bm-a');
    });

    test('foreground due check after reaping orphaned in_progress run proceeds instead of self-tripping cooldown', () async {
      final db = await database.db;
      await seedProfile(db, name: 'Orphan FG Recovery');
      const now = 1764840000;
      final dest = FakeBackupDestination(BackupProvider.googleDrive);
      final repo = BackupRepository.create(
        databaseHelper: DatabaseHelper(),
        fileStorageService: storage,
        backupCrypto: fastCrypto,
        secureStorageService: SecureStorageService(
          storage: InMemoryFlutterSecureStorage(),
        ),
        schedulerService: BackupSchedulerService(
          client: FakeBackupSchedulerClient(),
        ),
        connectivityService: NetworkConnectivityService(
          client: FakeNetworkConnectivityClient(),
        ),
        destinations: {BackupProvider.googleDrive: dest},
        nowProvider: () =>
            DateTime.fromMillisecondsSinceEpoch(now * 1000, isUtc: true),
        isIos: false,
      );

      final saved = await repo.saveBackupConfig(
        const BackupConfigInput(
          provider: BackupProvider.googleDrive,
          schedule: BackupSchedule.daily,
          backupsOn: true,
          encrypted: false,
        ),
      );
      expect(saved.isOk(), isTrue);
      await db.insert(
        Backup.table,
        Backup(
          provider: BackupProvider.googleDrive,
          status: BackupRunStatus.inProgress,
          startedAt: now - 3600,
          path: 'orphan_fg.umftbackup',
          encrypted: false,
          schemaVersion: 1,
          createdAt: now - 3600,
          updatedAt: now - 3600,
        ).toMap(),
      );

      final res = await repo.runScheduledBackupIfDue(isBackground: false);
      expect(res.isOk(), isTrue);
      expect(res.value.outcome, ScheduledBackupRunOutcome.completed);
      expect(dest.files, hasLength(1));
    });
  });
}

class _TrackingDisconnectDestination extends FakeBackupDestination {
  final void Function(String? uri) onDisconnect;

  _TrackingDisconnectDestination(super.provider, {required this.onDisconnect});

  @override
  Future<void> disconnect({String? destinationUri}) async {
    onDisconnect(destinationUri);
    await super.disconnect(destinationUri: destinationUri);
  }
}

class _ScriptedLocalFolderClient implements LocalFolderBackupClient {
  Map<String, dynamic>? pickedFolder;
  bool accessible = true;
  String? lastWriteFolderRef;

  @override
  Future<Map<String, dynamic>?> pickFolder() async => pickedFolder;

  @override
  Future<bool> isFolderAccessible({required String folderRef}) async =>
      accessible;

  @override
  Future<Map<String, dynamic>> writeFile({
    required String folderRef,
    required String sourcePath,
    required String fileName,
  }) async {
    lastWriteFolderRef = folderRef;
    return {
      'id': 'doc-$fileName',
      'fileName': fileName,
      'sizeBytes': await File(sourcePath).length(),
    };
  }

  @override
  Future<List<Map<String, dynamic>>> listFiles({
    required String folderRef,
  }) async => const [];

  @override
  Future<void> deleteFiles({
    required String folderRef,
    required List<String> fileRefs,
  }) async {}

  @override
  Future<void> releaseFolder({required String folderRef}) async {}
}

class _CleanupObservingBackupDestination extends FakeBackupDestination {
  final Future<void> Function(File stagedFile) onBeforeUpload;

  _CleanupObservingBackupDestination(
    super.provider, {
    required this.onBeforeUpload,
  });

  @override
  Future<UploadedBackupFile> uploadBackup({
    required File stagedFile,
    required String fileName,
    required bool encrypted,
    required int schemaVersion,
    String? destinationUri,
  }) async {
    await onBeforeUpload(stagedFile);
    return super.uploadBackup(
      stagedFile: stagedFile,
      fileName: fileName,
      encrypted: encrypted,
      schemaVersion: schemaVersion,
      destinationUri: destinationUri,
    );
  }
}
