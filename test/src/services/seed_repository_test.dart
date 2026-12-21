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

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/models/seeds/equipment_seed.dart';
import 'package:myfitnesstale/src/data/models/seeds/exercise_seed.dart';
import 'package:myfitnesstale/src/data/models/seeds/food_seed.dart';
import 'package:myfitnesstale/src/data/models/seeds/recipe_seed.dart';
import 'package:myfitnesstale/src/data/models/seeds/seed_asset_loader.dart';
import 'package:myfitnesstale/src/data/models/seeds/workout_plan_seed.dart';
import 'package:myfitnesstale/src/data/models/seeds/workout_seed.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/seed_pack_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/equipment_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/repositories/seeds/seed_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/inputs/workout_plan_input.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

final class _VersionOverrideSeedLoader implements SeedAssetLoader {
  final SeedAssetLoader _inner;
  final Map<SeedPack, int> _versions;

  _VersionOverrideSeedLoader(this._inner, this._versions);

  @override
  Future<int> getPackVersion(SeedPack pack) async =>
      _versions[pack] ?? await _inner.getPackVersion(pack);

  @override
  Future<EquipmentSeedBundle> loadEquipment() => _inner.loadEquipment();

  @override
  Future<ExerciseSeedBundle> loadExercises() => _inner.loadExercises();

  @override
  Future<FoodSeedBundle> loadFoods() => _inner.loadFoods();

  @override
  Future<RecipeSeedBundle> loadRecipes() => _inner.loadRecipes();

  @override
  Future<WorkoutPlanSeedBundle> loadWorkoutPlans() => _inner.loadWorkoutPlans();

  @override
  Future<WorkoutSeedBundle> loadWorkouts() => _inner.loadWorkouts();

  @override
  void clearCache() => _inner.clearCache();
}

final class _FoodOverrideSeedLoader implements SeedAssetLoader {
  final SeedAssetLoader _inner;
  final FoodSeedBundle _foods;

  _FoodOverrideSeedLoader(this._inner, this._foods);

  @override
  Future<int> getPackVersion(SeedPack pack) async => pack == SeedPack.foods
      ? _foods.version
      : await _inner.getPackVersion(pack);

  @override
  Future<EquipmentSeedBundle> loadEquipment() => _inner.loadEquipment();

  @override
  Future<ExerciseSeedBundle> loadExercises() => _inner.loadExercises();

  @override
  Future<FoodSeedBundle> loadFoods() async => _foods;

  @override
  Future<RecipeSeedBundle> loadRecipes() => _inner.loadRecipes();

  @override
  Future<WorkoutPlanSeedBundle> loadWorkoutPlans() => _inner.loadWorkoutPlans();

  @override
  Future<WorkoutSeedBundle> loadWorkouts() => _inner.loadWorkouts();

  @override
  void clearCache() => _inner.clearCache();
}

final class _InMemoryAssetBundle extends AssetBundle {
  final Map<String, String> _files;

  _InMemoryAssetBundle(this._files);

  @override
  Future<ByteData> load(String key) => throw UnimplementedError(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final value = _files[key];
    if (value == null) throw StateError('Missing asset: $key');
    return value;
  }
}

void main() {
  final testDatabase = TestDatabase();

  Future<int> count(String table) async {
    final db = await testDatabase.db;
    return Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM $table'),
        ) ??
        0;
  }

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  test('installs recipes with automatic foods dependency and records local_json source', () async {
    final repo = SeedRepository.create();
    final result = await repo.installSeedPacks({
      SeedPack.recipes,
    }, units: Units.metric);

    expect(result.isOk(), isTrue);
    final statuses = {for (final s in result.value) s.pack: s};
    expect(statuses[SeedPack.foods]!.isInstalled, isTrue);
    expect(statuses[SeedPack.foods]!.source, SeedSource.localJson);
    expect(statuses[SeedPack.recipes]!.isInstalled, isTrue);
    expect(statuses[SeedPack.recipes]!.source, SeedSource.localJson);
    expect(statuses[SeedPack.fitnessLibrary]!.isInstalled, isFalse);
    expect(statuses[SeedPack.workoutsAndPlans]!.isInstalled, isFalse);

    expect(await count(Food.table), greaterThanOrEqualTo(120));
    expect(await count(Recipe.table), greaterThanOrEqualTo(15));
    expect(await count(SeedPackRecord.table), 2);
    expect(
      await (await testDatabase.db).rawQuery('PRAGMA foreign_key_check'),
      isEmpty,
    );
  });

  test('adapts cardio distance units for imperial users', () async {
    final repo = SeedRepository.create();
    final result = await repo.installSeedPacks({
      SeedPack.fitnessLibrary,
    }, units: Units.imperial);
    expect(result.isOk(), isTrue);

    final db = await testDatabase.db;
    final rows = await db.rawQuery('''
      SELECT e.name, c.unit
      FROM ${Exercise.table} e
      JOIN ${CardioExercise.table} c ON c.exercise_id = e.id
    ''');
    final unitByName = {
      for (final row in rows) row['name'] as String: row['unit'] as String,
    };

    expect(unitByName['Running'], 'mi');
    expect(unitByName['Treadmill'], 'mi');
    expect(unitByName['Cycling'], 'mi');
    expect(unitByName['Indoor Cycling'], 'mi');
    expect(unitByName['Rowing Machine'], 'm');
    expect(unitByName['Skipping'], 'skips');
    expect(unitByName['Stair Master'], 'floors');
  });

  test('skips colliding user-created names and reuses IDs with recipe fallbackGrams', () async {
    final db = await testDatabase.db;
    await db.insert(
      Equipment.table,
      Equipment.create(
        name: 'Barbell',
        createdBy: CreatedBy.user,
        rarity: EquipmentRarity.legendary,
      ).toMap(),
    );
    final foodRepo = FoodRepository.create();
    final customFoodResult = await foodRepo.createFood(
      const FoodInput(
        name: 'Rolled Oats',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 380,
        proteinBase: 14,
        carbsBase: 65,
        fatBase: 7,
        portions: [],
      ),
    );
    expect(customFoodResult.isOk(), isTrue);

    final seedRepo = SeedRepository.create();
    final installResult = await seedRepo.installSeedPacks(
      SeedPack.all,
      units: Units.metric,
    );
    expect(installResult.isOk(), isTrue);

    // Colliding user equipment & food preserved without duplication.
    final barbellRows = await db.query(
      Equipment.table,
      where: '${EquipmentColumns.name.value} = ?',
      whereArgs: ['Barbell'],
    );
    expect(barbellRows, hasLength(1));
    expect(Equipment.fromMap(barbellRows.single).createdBy, CreatedBy.user);
    expect(
      Equipment.fromMap(barbellRows.single).rarity,
      EquipmentRarity.legendary,
    );

    final oatsRows = await db.query(
      Food.table,
      where: '${FoodColumns.name.value} = ?',
      whereArgs: ['Rolled Oats'],
    );
    expect(oatsRows, hasLength(1));
    expect(Food.fromMap(oatsRows.single).createdBy, CreatedBy.user);

    final oatsId = oatsRows.single[FoodColumns.id.value]! as int;
    final oatsRecipeItems = await db.query(
      'recipe_items',
      where: 'food_id = ?',
      whereArgs: [oatsId],
    );
    expect(
      oatsRecipeItems.any(
        (row) => row['portion_id'] == null && row['amount'] == 45,
      ),
      isTrue,
      reason: 'Expected colliding Rolled Oats recipe item to fall back to 45g',
    );

    // Re-installing is idempotent.
    final workoutCountBefore = await count(Workout.table);
    final planCountBefore = await count(WorkoutPlan.table);
    final retryResult = await seedRepo.installSeedPacks(
      SeedPack.all,
      units: Units.metric,
    );
    expect(retryResult.isOk(), isTrue);
    expect(await count(Workout.table), workoutCountBefore);
    expect(await count(WorkoutPlan.table), planCountBefore);
    expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  test('rolls back atomically if a pack fails mid-install', () async {
    final seedRepo = SeedRepository.create();
    final failure = await seedRepo.installSeedPacks(
      {SeedPack.workoutsAndPlans},
      units: Units.metric,
      afterPack: (pack) {
        if (pack == SeedPack.workoutsAndPlans) {
          throw StateError('Simulated mid-install failure');
        }
      },
    );

    expect(failure.isErr(), isTrue);
    expect(await count(SeedPackRecord.table), 0);
    expect(await count(Equipment.table), 0);
    expect(await count(Exercise.table), 0);
    expect(await count(Workout.table), 0);
    expect(await count(WorkoutPlan.table), 0);
  });

  test(
    'upgrades installed pack version and refreshes installedAt and updatedAt',
    () async {
      final db = await testDatabase.db;
      final v1Loader = _VersionOverrideSeedLoader(BundleSeedAssetLoader(), {
        SeedPack.foods: 1,
      });
      final v1Repo = SeedRepository.create(assetLoader: v1Loader);
      final initialResult = await v1Repo.installSeedPacks({
        SeedPack.foods,
      }, units: Units.metric);
      expect(initialResult.isOk(), isTrue);

      const oldTimestamp = 1700000000;
      await db.update(
        SeedPackRecord.table,
        {
          SeedPackColumns.installedAt.value: oldTimestamp,
          SeedPackColumns.updatedAt.value: oldTimestamp,
        },
        where: '${SeedPackColumns.packKey.value} = ?',
        whereArgs: [SeedPack.foods.value],
      );

      final v1Foods = await BundleSeedAssetLoader().loadFoods();
      final v2Loader = _FoodOverrideSeedLoader(
        BundleSeedAssetLoader(),
        FoodSeedBundle(version: 2, items: v1Foods.items),
      );
      final v2Repo = SeedRepository.create(assetLoader: v2Loader);
      final upgradeResult = await v2Repo.installSeedPacks({
        SeedPack.foods,
      }, units: Units.metric);
      expect(upgradeResult.isOk(), isTrue);

      final rows = await db.query(
        SeedPackRecord.table,
        where: '${SeedPackColumns.packKey.value} = ?',
        whereArgs: [SeedPack.foods.value],
      );
      expect(rows, hasLength(1));
      final record = SeedPackRecord.fromMap(rows.single);
      expect(record.version, 2);
      expect(record.installedAt, greaterThan(oldTimestamp));
      expect(record.updatedAt, greaterThan(oldTimestamp));
    },
  );

  test(
    'preserves colliding user-created exercises, workouts, plans, and recipes',
    () async {
      final db = await testDatabase.db;
      final exerciseRepo = ExerciseRepository.create();
      final workoutRepo = WorkoutRepository.create();
      final planRepo = WorkoutPlanRepository.create();
      final foodRepo = FoodRepository.create();
      final recipeRepo = RecipeRepository.create();

      final baseLoader = BundleSeedAssetLoader();
      final exerciseBundle = await baseLoader.loadExercises();
      final firstStrength = exerciseBundle.items
          .whereType<StrengthExerciseSeedData>()
          .first;
      final firstCardio = exerciseBundle.items
          .whereType<CardioExerciseSeedData>()
          .first;
      final workoutBundle = await baseLoader.loadWorkouts();
      final firstWorkoutName = workoutBundle.items.first.name;
      final planBundle = await baseLoader.loadWorkoutPlans();
      final firstPlanName = planBundle.items.first.name;
      final recipeBundle = await baseLoader.loadRecipes();
      final firstRecipeName = recipeBundle.items.first.name;

      // Colliding strength exercise (same type).
      expect(
        (await exerciseRepo.createExercise(
          ExerciseInput(
            name: firstStrength.name,
            description: const Nullable('User custom strength'),
            difficulty: const Nullable(Difficulty.beginner),
            isFavorite: true,
            details: const StrengthExerciseDetails(
              muscleGroup: MuscleGroup.push,
              muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
              weightProgress: ExerciseWeightProgress.positive,
            ),
          ),
        )).isOk(),
        isTrue,
      );

      // Colliding cardio exercise (opposite type: created as strength by user).
      expect(
        (await exerciseRepo.createExercise(
          ExerciseInput(
            name: firstCardio.name,
            description: const Nullable('User opposite-type exercise'),
            difficulty: const Nullable(Difficulty.beginner),
            isFavorite: false,
            details: const StrengthExerciseDetails(
              muscleGroup: MuscleGroup.legs,
              muscles: TargetMuscles(
                primary: {Muscle.quadriceps},
                secondary: {},
              ),
              weightProgress: ExerciseWeightProgress.positive,
            ),
          ),
        )).isOk(),
        isTrue,
      );

      // Colliding workout.
      expect(
        (await workoutRepo.createWorkout(
          WorkoutInput(
            name: firstWorkoutName,
            description: const Nullable('User custom workout'),
            difficulty: Difficulty.beginner,
            editorType: EditorType.basic,
            phase: const Nullable(WorkoutPhase.hypertrophy),
          ),
        )).isOk(),
        isTrue,
      );

      // Colliding workout plan.
      expect(
        (await planRepo.createWorkoutPlan(
          WorkoutPlanInput(
            name: firstPlanName,
            description: const Nullable('User custom plan'),
            difficulty: Difficulty.beginner,
            scheduleType: WorkoutPlanScheduleType.fixed,
          ),
        )).isOk(),
        isTrue,
      );

      // Dummy food + colliding recipe.
      final customFood = await foodRepo.createFood(
        const FoodInput(
          name: 'Custom Collision Ingredient',
          category: FoodCategory.other,
          servingSizeBaseGrams: 100,
          caloriesBase: 100,
          proteinBase: 10,
          carbsBase: 10,
          fatBase: 2,
          portions: [],
        ),
      );
      expect(customFood.isOk(), isTrue);
      expect(
        (await recipeRepo.createRecipe(
          RecipeInput(
            name: firstRecipeName,
            description: const Nullable('User custom recipe'),
            servingsYield: 1,
            items: const [],
          ),
        )).isOk(),
        isTrue,
      );

      final seedRepo = SeedRepository.create();
      final installResult = await seedRepo.installSeedPacks(
        SeedPack.all,
        units: Units.metric,
      );
      expect(installResult.isOk(), isTrue);

      // Verify all user-created colliding entities were kept untouched.
      final strengthRows = await db.query(
        Exercise.table,
        where: '${ExerciseColumns.name.value} = ?',
        whereArgs: [firstStrength.name],
      );
      expect(strengthRows, hasLength(1));
      expect(Exercise.fromMap(strengthRows.single).createdBy, CreatedBy.user);

      final oppositeRows = await db.query(
        Exercise.table,
        where: '${ExerciseColumns.name.value} = ?',
        whereArgs: [firstCardio.name],
      );
      expect(oppositeRows, hasLength(1));
      expect(Exercise.fromMap(oppositeRows.single).type, ExerciseType.strength);

      final workoutRows = await db.query(
        Workout.table,
        where: '${WorkoutColumns.name.value} = ?',
        whereArgs: [firstWorkoutName],
      );
      expect(workoutRows, hasLength(1));
      expect(Workout.fromMap(workoutRows.single).createdBy, CreatedBy.user);

      final planRows = await db.query(
        WorkoutPlan.table,
        where: '${WorkoutPlanColumns.name.value} = ?',
        whereArgs: [firstPlanName],
      );
      expect(planRows, hasLength(1));
      expect(WorkoutPlan.fromMap(planRows.single).createdBy, CreatedBy.user);

      final recipeRows = await db.query(
        Recipe.table,
        where: '${RecipeColumns.name.value} = ?',
        whereArgs: [firstRecipeName],
      );
      expect(recipeRows, hasLength(1));
      expect(
        Recipe.fromMap(recipeRows.single).description,
        'User custom recipe',
      );
    },
  );

  test('installs all seed packs cleanly with insertReturning disabled (<3.35 batch fallback)', () async {
    final helper = DatabaseHelper();
    helper.disableInsertReturningForTesting();
    final db = await testDatabase.db;
    try {
      final seedRepo = SeedRepository.create();
      final result = await seedRepo.installSeedPacks(
        SeedPack.all,
        units: Units.metric,
      );

      expect(result.isOk(), isTrue);
      expect(result.value.every((s) => s.isInstalled), isTrue);
      expect(await count(SeedPackRecord.table), SeedPack.all.length);
      expect(await count(Equipment.table), greaterThanOrEqualTo(40));
      expect(await count(Exercise.table), greaterThanOrEqualTo(117));
      expect(await count(Workout.table), greaterThanOrEqualTo(30));
      expect(await count(WorkoutPlan.table), greaterThanOrEqualTo(5));
      expect(await count(Food.table), greaterThanOrEqualTo(120));
      expect(await count(Recipe.table), greaterThanOrEqualTo(15));
      expect(await db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    } finally {
      // Re-initialize so SQLite capability probes are restored for later tests.
      await helper.resetForTesting();
      await testDatabase.initialize();
    }
  });

  test(
    'rolls back seed SAVEPOINT without discarding outer transaction writes',
    () async {
      final db = await testDatabase.db;
      final seedRepo = SeedRepository.create();

      await db.transaction((txn) async {
        await txn.insert(
          Equipment.table,
          Equipment.create(
            name: 'Outer Txn Equipment',
            createdBy: CreatedBy.user,
          ).toMap(),
        );

        final failure = await seedRepo.installSeedPacks(
          {SeedPack.workoutsAndPlans},
          units: Units.metric,
          transaction: txn,
          afterPack: (pack) {
            if (pack == SeedPack.workoutsAndPlans) {
              throw StateError('Simulated savepoint failure');
            }
          },
        );
        expect(failure.isErr(), isTrue);
      });

      final outerRows = await db.query(
        Equipment.table,
        where: '${EquipmentColumns.name.value} = ?',
        whereArgs: ['Outer Txn Equipment'],
      );
      expect(outerRows, hasLength(1));
      expect(await count(Equipment.table), 1);
      expect(await count(Exercise.table), 0);
      expect(await count(Workout.table), 0);
      expect(await count(WorkoutPlan.table), 0);
      expect(await count(SeedPackRecord.table), 0);
    },
  );

  test('resolves cardio workout quantity from persisted exercise unit after unit switch', () async {
    final seedRepo = SeedRepository.create();
    final workoutRepo = WorkoutRepository.create();

    final libResult = await seedRepo.installSeedPacks({
      SeedPack.fitnessLibrary,
    }, units: Units.metric);
    expect(libResult.isOk(), isTrue);

    // User switches to imperial after installing fitness library in metric.
    final workoutsResult = await seedRepo.installSeedPacks({
      SeedPack.workoutsAndPlans,
    }, units: Units.imperial);
    expect(workoutsResult.isOk(), isTrue);

    final loaded = await workoutRepo.getWorkouts(
      name: '5K Tempo Run',
      type: ExerciseType.cardio,
    );
    expect(loaded.isOk(), isTrue);
    expect(loaded.value.data, hasLength(1));
    final cardioSets = await workoutRepo.getWorkoutCardioSets(
      loaded.value.data.single.id,
    );
    expect(cardioSets.isOk(), isTrue);
    final target = cardioSets.value.single.exercises!.single;
    expect(target.mode, CardioBaseMode.units);
    expect(target.quantity, 5);
  });

  test('SeedPackRecord.fromMap defaults omitted source and rejects unknown source or invalid version', () {
    const now = 1764840000;
    final omitted = SeedPackRecord.fromMap({
      SeedPackColumns.packKey.value: SeedPack.foods.value,
      SeedPackColumns.version.value: 1,
      SeedPackColumns.installedAt.value: now,
      SeedPackColumns.createdAt.value: now,
      SeedPackColumns.updatedAt.value: now,
    });
    expect(omitted.source, SeedSource.localJson);

    expect(
      () => SeedSource.fromValue('unknown_source'),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      () => SeedPackRecord.fromMap({
        SeedPackColumns.packKey.value: SeedPack.foods.value,
        SeedPackColumns.version.value: 1,
        SeedPackColumns.source.value: 'unknown_source',
        SeedPackColumns.installedAt.value: now,
        SeedPackColumns.createdAt.value: now,
        SeedPackColumns.updatedAt.value: now,
      }),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      () => SeedPackRecord.fromMap({
        SeedPackColumns.packKey.value: SeedPack.foods.value,
        SeedPackColumns.version.value: 0,
        SeedPackColumns.source.value: SeedSource.localJson.value,
        SeedPackColumns.installedAt.value: now,
        SeedPackColumns.createdAt.value: now,
        SeedPackColumns.updatedAt.value: now,
      }),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('ExerciseRepository.createEquipmentItems resolves collided rows to existing positive IDs', () async {
    final exerciseRepo = ExerciseRepository.create();
    final first = await exerciseRepo.createEquipmentItems(const [
      EquipmentInput(name: 'Barbell'),
    ], createdBy: CreatedBy.system);
    expect(first.isOk(), isTrue);
    final barbellId = first.value.single.id;
    expect(barbellId, greaterThan(0));

    final second = await exerciseRepo.createEquipmentItems(const [
      EquipmentInput(name: 'Barbell'),
      EquipmentInput(name: 'Kettlebell'),
    ], createdBy: CreatedBy.system);
    expect(second.isOk(), isTrue);
    expect(second.value, hasLength(2));
    expect(second.value.first.id, barbellId);
    expect(second.value.last.id, greaterThan(0));
  });

  test('v1 to v2 additive upgrade adds new items while preserving existing user-edited rows', () async {
    final db = await testDatabase.db;
    final baseLoader = BundleSeedAssetLoader();
    final v1Repo = SeedRepository.create(assetLoader: baseLoader);

    final initial = await v1Repo.installSeedPacks({
      SeedPack.foods,
    }, units: Units.metric);
    expect(initial.isOk(), isTrue);

    final v1Foods = await baseLoader.loadFoods();
    final firstName = v1Foods.items.first.name;
    await db.update(
      Food.table,
      {FoodColumns.caloriesBase.value: 999},
      where: FoodColumns.name.equal,
      whereArgs: [firstName],
    );

    final v2Bundle = FoodSeedBundle(
      version: 2,
      items: [
        ...v1Foods.items,
        const FoodSeedData(
          name: 'V2 Bonus Food',
          category: FoodCategory.other,
          servingSizeBaseGrams: 100,
          caloriesBase: 123,
          proteinBase: 10,
          carbsBase: 15,
          fatBase: 3,
        ),
      ],
    );
    final v2Repo = SeedRepository.create(
      assetLoader: _FoodOverrideSeedLoader(baseLoader, v2Bundle),
    );
    final upgraded = await v2Repo.installSeedPacks({
      SeedPack.foods,
    }, units: Units.metric);
    expect(upgraded.isOk(), isTrue);

    final editedRows = await db.query(
      Food.table,
      where: FoodColumns.name.equal,
      whereArgs: [firstName],
    );
    expect(editedRows.single[FoodColumns.caloriesBase.value], 999);

    final bonusRows = await db.query(
      Food.table,
      where: FoodColumns.name.equal,
      whereArgs: ['V2 Bonus Food'],
    );
    expect(bonusRows, hasLength(1));

    final packRows = await db.query(
      SeedPackRecord.table,
      where: SeedPackColumns.packKey.equal,
      whereArgs: [SeedPack.foods.value],
    );
    expect(packRows.single[SeedPackColumns.version.value], 2);
  });

  test('BundleSeedAssetLoader reads version from injected AssetBundle and strips trailing slashes', () async {
    final loader = BundleSeedAssetLoader(
      basePath: 'custom/seeds///',
      bundle: _InMemoryAssetBundle({
        'custom/seeds/foods.json': jsonEncode({
          'version': 2,
          'items': const [],
        }),
      }),
    );
    expect(await loader.getPackVersion(SeedPack.foods), 2);
  });

  test(
    'BundleSeedAssetLoader with slash-only basePath avoids leading slash',
    () async {
      final loader = BundleSeedAssetLoader(
        basePath: '/',
        bundle: _InMemoryAssetBundle({
          'foods.json': jsonEncode({'version': 1, 'items': const []}),
        }),
      );
      expect(await loader.getPackVersion(SeedPack.foods), 1);
    },
  );

  test('SeedPackRecord.fromMap rejects explicit null source', () {
    const now = 1764840000;
    expect(
      () => SeedPackRecord.fromMap({
        SeedPackColumns.packKey.value: SeedPack.foods.value,
        SeedPackColumns.version.value: 1,
        SeedPackColumns.source.value: null,
        SeedPackColumns.installedAt.value: now,
        SeedPackColumns.createdAt.value: now,
        SeedPackColumns.updatedAt.value: now,
      }),
      throwsA(isA<ArgumentError>()),
    );
  });

  test(
    'converts cardio workout distance from km to user-created meters exercise',
    () async {
      final exerciseRepo = ExerciseRepository.create();
      final workoutRepo = WorkoutRepository.create();
      final seedRepo = SeedRepository.create();

      final created = await exerciseRepo.createExercises([
        const ExerciseInput(
          name: 'Running',
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.units,
            unitType: CardioUnitType.distance,
            unit: 'm',
          ),
        ),
      ], createdBy: CreatedBy.user);
      expect(created.isOk(), isTrue);

      final installed = await seedRepo.installSeedPacks({
        SeedPack.workoutsAndPlans,
      }, units: Units.metric);
      expect(installed.isOk(), isTrue);

      final loaded = await workoutRepo.getWorkouts(
        name: '5K Tempo Run',
        type: ExerciseType.cardio,
      );
      expect(loaded.isOk(), isTrue);
      final cardioSets = await workoutRepo.getWorkoutCardioSets(
        loaded.value.data.single.id,
      );
      expect(cardioSets.isOk(), isTrue);
      final target = cardioSets.value.single.exercises!.single;
      expect(target.mode, CardioBaseMode.units);
      expect(target.quantity, 5000);
    },
  );
}
