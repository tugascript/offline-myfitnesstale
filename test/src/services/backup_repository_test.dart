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

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_passkeys_model.dart';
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
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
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
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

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
    WeightRecord.table,
    WeightGoal.table,
    Equipment.table,
    Exercise.table,
    ExerciseEquipment.table,
    ExerciseRecord.table,
    StrengthGoal.table,
    Workout.table,
    WorkoutSet.table,
    WorkoutSetExercise.table,
    WorkoutSetExerciseOption.table,
    WorkoutRecord.table,
    WorkoutSetRecord.table,
    WorkoutSetExerciseRecord.table,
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

  test('exportDataToJson writes expected schema, all 34 tables, and excludes backup/migration tables', () async {
    final result = await repository.exportDataToJson();

    expect(result.isOk(), isTrue);
    final dto = result.value!;
    expect(dto.migrationVersion, 1);
    expect(dto.totalRows, 0);
    expect(dto.tableCounts.keys, containsAll(expectedTableKeys));
    expect(dto.tableCounts.length, 34);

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
        muscleGroup: MuscleGroup.pull,
        muscles: TargetMuscles(
          primary: {Muscle.lats, Muscle.rhomboids},
          secondary: {Muscle.biceps},
        ),
        weightProgress: ExerciseWeightProgress.positive,
        isFavorite: true,
        difficulty: Difficulty.intermediate,
        createdBy: CreatedBy.user,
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
    expect(dto.totalRows, 9);
    expect(dto.tableCounts[Profile.table], 1);
    expect(dto.tableCounts[System.table], 1);
    expect(dto.tableCounts[Equipment.table], 1);
    expect(dto.tableCounts[Exercise.table], 1);
    expect(dto.tableCounts[ExerciseEquipment.table], 1);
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
    expect(restoredProfile.birthdate, 19940203);

    final exportedSystems = tablesData[System.table] as List<dynamic>;
    final systemJson = exportedSystems.single as Map<String, dynamic>;
    expect(systemJson[SystemColumns.notificationsOn.value], isTrue);
    expect(System.fromJson(systemJson).notificationsOn, isTrue);

    final exportedExercises = tablesData[Exercise.table] as List<dynamic>;
    final exerciseJson = exportedExercises.single as Map<String, dynamic>;
    expect(exerciseJson[ExerciseColumns.muscles.value], isA<Map>());
    expect(exerciseJson[ExerciseColumns.isFavorite.value], isTrue);
    expect(Exercise.fromJson(exerciseJson).muscles.primary, {
      Muscle.lats,
      Muscle.rhomboids,
    });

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
}
