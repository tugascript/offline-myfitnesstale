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

import 'dart:async';

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/seeds/exercise_seed.dart';
import '../../models/seeds/seed_asset_loader.dart';
import '../../models/seeds/workout_seed.dart';
import '../../models/sqlite/seed_pack_model.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import '../exercises/dtos/equipment_dto.dart';
import '../exercises/dtos/exercise_dto.dart';
import '../exercises/exercise_repository.dart';
import '../exercises/inputs/equipment_input.dart';
import '../exercises/inputs/exercise_input.dart';
import '../foods/dtos/food_dto.dart';
import '../foods/food_repository.dart';
import '../foods/inputs/food_input.dart';
import '../foods/inputs/food_portion_input.dart';
import '../recipes/inputs/recipe_input.dart';
import '../recipes/inputs/recipe_item_input.dart';
import '../recipes/recipe_repository.dart';
import '../workout_plans/inputs/workout_plan_day_registration_input.dart';
import '../workout_plans/inputs/workout_plan_registration_input.dart';
import '../workout_plans/inputs/workout_plan_week_registration_input.dart';
import '../workout_plans/inputs/workout_plan_workout_registration_input.dart';
import '../workout_plans/workout_plan_repository.dart';
import '../workouts/dtos/workout_dto.dart';
import '../workouts/inputs/workout_cardio_set_exercise_registration_input.dart';
import '../workouts/inputs/workout_cardio_set_registration_input.dart';
import '../workouts/inputs/workout_registration_input.dart';
import '../workouts/inputs/workout_set_exercise_registration_input.dart';
import '../workouts/inputs/workout_set_registration_input.dart';
import '../workouts/workout_repository.dart';
import 'dtos/seed_pack_status_dto.dart';

typedef SeedPackCallback = FutureOr<void> Function(SeedPack pack);

final class SeedRepository implements Repository {
  final Dao<SeedPackRecord> _seedPackDao;
  final SeedAssetLoader _assetLoader;
  final ExerciseRepository _exerciseRepository;
  final WorkoutRepository _workoutRepository;
  final WorkoutPlanRepository _workoutPlanRepository;
  final FoodRepository _foodRepository;
  final RecipeRepository _recipeRepository;

  final Logger _logger = Logger('SeedRepository');

  SeedRepository({
    required this._seedPackDao,
    required this._assetLoader,
    required this._exerciseRepository,
    required this._workoutRepository,
    required this._workoutPlanRepository,
    required this._foodRepository,
    required this._recipeRepository,
  });

  factory SeedRepository.create({
    DatabaseHelper? databaseHelper,
    SeedAssetLoader? assetLoader,
    ExerciseRepository? exerciseRepository,
    WorkoutRepository? workoutRepository,
    WorkoutPlanRepository? workoutPlanRepository,
    FoodRepository? foodRepository,
    RecipeRepository? recipeRepository,
  }) {
    final helper = databaseHelper ?? DatabaseHelper();
    return SeedRepository(
      seedPackDao: Dao<SeedPackRecord>(
        databaseHelper: helper,
        tableName: SeedPackRecord.table,
        fromMap: SeedPackRecord.fromMap,
      ),
      assetLoader: assetLoader ?? BundleSeedAssetLoader(),
      exerciseRepository:
          exerciseRepository ?? ExerciseRepository.create(helper),
      workoutRepository: workoutRepository ?? WorkoutRepository.create(helper),
      workoutPlanRepository:
          workoutPlanRepository ?? WorkoutPlanRepository.create(helper),
      foodRepository: foodRepository ?? FoodRepository.create(helper),
      recipeRepository: recipeRepository ?? RecipeRepository.create(helper),
    );
  }

  Future<Result<List<SeedPackStatusDto>, ServiceError<OperationErrorTypes>>>
  getSeedPackStatuses([Transaction? transaction]) async {
    try {
      final rows = await _seedPackDao.selectMany(trx: transaction);
      final byPack = <SeedPack, SeedPackRecord>{
        for (final row in rows) row.packKey: row,
      };
      final statuses = <SeedPackStatusDto>[];
      for (final pack in SeedPack.installOrder) {
        final latestVersion = await _assetLoader.getPackVersion(pack);
        final record = byPack[pack];
        statuses.add(
          SeedPackStatusDto(
            pack: pack,
            latestVersion: latestVersion,
            installedVersion: record?.version,
            source: record?.source,
            installedAt: record?.installedAt,
          ),
        );
      }
      return ok(statuses);
    } catch (error, stackTrace) {
      _logger.severe('Failed to load seed pack statuses', error, stackTrace);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to load starter data pack status.',
        ),
      );
    }
  }

  Future<Result<List<SeedPackStatusDto>, ServiceError<OperationErrorTypes>>>
  installSeedPacks(
    Set<SeedPack> requestedPacks, {
    required Units units,
    SeedSource source = SeedSource.localJson,
    Transaction? transaction,
    bool assumeEmpty = false,
    SeedPackCallback? beforePack,
    SeedPackCallback? afterPack,
  }) async {
    final packsToInstall = SeedPack.expandDependencies(requestedPacks);

    try {
      final precheckedRows = assumeEmpty
          ? const <SeedPackRecord>[]
          : await _seedPackDao.selectMany(trx: transaction);
      final precheckedByPack = <SeedPack, SeedPackRecord>{
        for (final row in precheckedRows) row.packKey: row,
      };
      final pendingPacks = <SeedPack>{};
      for (final pack in SeedPack.installOrder) {
        if (!packsToInstall.contains(pack)) continue;
        final latestVersion = await _assetLoader.getPackVersion(pack);
        final existing = precheckedByPack[pack];
        if (existing == null || existing.version < latestVersion) {
          pendingPacks.add(pack);
        }
      }
      if (pendingPacks.isEmpty) {
        return ok(await _buildStatuses(precheckedByPack));
      }

      // Pre-load only pending JSON seed bundles in parallel before opening the SQLite
      // write transaction so WAL write locks are never held during asset I/O/decoding.
      await _preloadBundles(pendingPacks);

      Future<Result<List<SeedPackStatusDto>, ServiceError<OperationErrorTypes>>>
      run(Transaction txn) async {
        try {
          final existingRows = assumeEmpty
              ? const <SeedPackRecord>[]
              : await _seedPackDao.selectMany(trx: txn);
          final installedByPack = <SeedPack, SeedPackRecord>{
            for (final row in existingRows) row.packKey: row,
          };
          final newPackRecords = <SeedPackRecord>[];

          // Thread lookup maps across dependent packs to avoid re-querying
          // exercises and foods (with portions) immediately after inserting them.
          Map<String, ExerciseDto>? cachedExercisesByName;
          Map<String, FoodDto>? cachedFoodsByName;

          for (final pack in SeedPack.installOrder) {
            if (!packsToInstall.contains(pack)) continue;

            final latestVersion = await _assetLoader.getPackVersion(pack);
            final existing = installedByPack[pack];
            if (existing != null && existing.version >= latestVersion) {
              continue;
            }

            if (beforePack != null) {
              await beforePack(pack);
            }

            final Result<void, ServiceError<OperationErrorTypes>> installResult;
            switch (pack) {
              case SeedPack.fitnessLibrary:
                final res = await _installFitnessLibrary(
                  txn,
                  units: units,
                  assumeEmpty: assumeEmpty,
                );
                if (res.isOk()) cachedExercisesByName = res.value;
                installResult = res.isErr() ? err(res.error) : ok(null);
              case SeedPack.workoutsAndPlans:
                installResult = await _installWorkoutsAndPlans(
                  txn,
                  units: units,
                  assumeEmpty: assumeEmpty,
                  preloadedExercises: cachedExercisesByName,
                );
              case SeedPack.foods:
                final res = await _installFoods(txn, assumeEmpty: assumeEmpty);
                if (res.isOk()) cachedFoodsByName = res.value;
                installResult = res.isErr() ? err(res.error) : ok(null);
              case SeedPack.recipes:
                installResult = await _installRecipes(
                  txn,
                  assumeEmpty: assumeEmpty,
                  preloadedFoods: cachedFoodsByName,
                );
            }
            if (installResult.isErr()) return err(installResult.error);

            if (existing == null) {
              final record = SeedPackRecord.create(
                packKey: pack,
                version: latestVersion,
                source: source,
              );
              newPackRecords.add(record);
              installedByPack[pack] = record;
            } else {
              final now = DateUtilities.getNowUtcUnix();
              final updated = existing.copyWith(
                version: latestVersion,
                source: source,
                installedAt: now,
                updatedAt: now,
              );
              await _seedPackDao.update(updated, txn);
              installedByPack[pack] = updated;
            }

            if (afterPack != null) {
              await afterPack(pack);
            }
          }

          if (newPackRecords.isNotEmpty) {
            await _seedPackDao.insertMany(newPackRecords, txn);
          }

          return ok(await _buildStatuses(installedByPack));
        } on ServiceError<OperationErrorTypes> catch (error) {
          return err(error);
        } catch (error, stackTrace) {
          _logger.severe('Failed to install seed packs', error, stackTrace);
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description: 'Failed to install starter data pack.',
            ),
          );
        }
      }

      return await runInTransactionOrSavepoint(
        dao: _seedPackDao,
        savepoint: 'mft_install_seed_packs',
        transaction: transaction,
        action: run,
      );
    } on ServiceError<OperationErrorTypes> catch (error) {
      return err(error);
    } catch (error, stackTrace) {
      _logger.severe('Seed pack installation failed', error, stackTrace);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to install starter data pack.',
        ),
      );
    } finally {
      _assetLoader.clearCache();
    }
  }

  Future<void> _preloadBundles(Set<SeedPack> packs) async {
    final futures = <Future<Object>>[];
    if (packs.contains(SeedPack.fitnessLibrary)) {
      futures.add(_assetLoader.loadEquipment());
      futures.add(_assetLoader.loadExercises());
    }
    if (packs.contains(SeedPack.workoutsAndPlans)) {
      futures.add(_assetLoader.loadWorkouts());
      futures.add(_assetLoader.loadWorkoutPlans());
    }
    if (packs.contains(SeedPack.foods)) {
      futures.add(_assetLoader.loadFoods());
    }
    if (packs.contains(SeedPack.recipes)) {
      futures.add(_assetLoader.loadRecipes());
    }
    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  Future<List<SeedPackStatusDto>> _buildStatuses(
    Map<SeedPack, SeedPackRecord> byPack,
  ) async {
    final statuses = <SeedPackStatusDto>[];
    for (final pack in SeedPack.installOrder) {
      final latestVersion = await _assetLoader.getPackVersion(pack);
      final record = byPack[pack];
      statuses.add(
        SeedPackStatusDto(
          pack: pack,
          latestVersion: latestVersion,
          installedVersion: record?.version,
          source: record?.source,
          installedAt: record?.installedAt,
        ),
      );
    }
    return statuses;
  }

  Future<Result<Map<String, ExerciseDto>, ServiceError<OperationErrorTypes>>>
  _installFitnessLibrary(
    Transaction txn, {
    required Units units,
    required bool assumeEmpty,
  }) async {
    final (equipmentBundle, exerciseBundle) = await (
      _assetLoader.loadEquipment(),
      _assetLoader.loadExercises(),
    ).wait;

    final equipmentByName = <String, EquipmentDto>{};
    if (!assumeEmpty) {
      final eqNames = equipmentBundle.items.map((e) => e.name).toSet();
      final existingEqResult = await _exerciseRepository.getEquipmentsByNames(
        eqNames,
        transaction: txn,
      );
      if (existingEqResult.isErr()) return err(existingEqResult.error);
      equipmentByName.addAll(existingEqResult.value);
    }

    final missingEquipments = equipmentBundle.items
        .where((item) => !equipmentByName.containsKey(item.name))
        .map((item) => EquipmentInput(name: item.name, rarity: item.rarity))
        .toList();

    if (missingEquipments.isNotEmpty) {
      final createdEqResult = await _exerciseRepository.createEquipmentItems(
        missingEquipments,
        createdBy: CreatedBy.system,
        transaction: txn,
      );
      if (createdEqResult.isErr()) return err(createdEqResult.error);
      for (final eq in createdEqResult.value) {
        equipmentByName[eq.name] = eq;
      }
    }

    final exerciseByName = <String, ExerciseDto>{};
    if (!assumeEmpty) {
      final exNames = exerciseBundle.items.map((e) => e.name).toSet();
      final existingExResult = await _exerciseRepository.getExercisesByNames(
        exNames,
        transaction: txn,
      );
      if (existingExResult.isErr()) return err(existingExResult.error);
      exerciseByName.addAll(existingExResult.value);
    }

    final missingExercises = <ExerciseInput>[];
    for (final exercise in exerciseBundle.items) {
      if (exerciseByName.containsKey(exercise.name)) continue;
      final equipmentIds = exercise.equipments
          .map((name) => equipmentByName[name]?.id)
          .nonNulls
          .toSet();
      final ExerciseDetails details = switch (exercise) {
        final StrengthExerciseSeedData strength => StrengthExerciseDetails(
          muscleGroup: strength.muscleGroup,
          muscles: strength.muscles,
          weightProgress: strength.weightProgress,
        ),
        final CardioExerciseSeedData cardio => CardioExerciseDetails(
          defaultMode: cardio.defaultMode,
          unitType: cardio.unitType,
          unit: cardio.unitFor(units),
        ),
      };
      missingExercises.add(
        ExerciseInput(
          name: exercise.name,
          details: details,
          equipmentIds: equipmentIds,
          difficulty: Nullable(exercise.difficulty),
        ),
      );
    }

    if (missingExercises.isNotEmpty) {
      final createdExResult = await _exerciseRepository.createExercises(
        missingExercises,
        createdBy: CreatedBy.system,
        transaction: txn,
      );
      if (createdExResult.isErr()) return err(createdExResult.error);
      for (final ex in createdExResult.value) {
        exerciseByName[ex.name] = ex;
      }
    }

    return ok(exerciseByName);
  }

  Future<Result<void, ServiceError<OperationErrorTypes>>>
  _installWorkoutsAndPlans(
    Transaction txn, {
    required Units units,
    required bool assumeEmpty,
    Map<String, ExerciseDto>? preloadedExercises,
  }) async {
    final (workoutBundle, planBundle) = await (
      _assetLoader.loadWorkouts(),
      _assetLoader.loadWorkoutPlans(),
    ).wait;

    final Map<String, ExerciseDto> exerciseByName;
    if (preloadedExercises != null) {
      exerciseByName = preloadedExercises;
    } else {
      final neededExerciseNames = <String>{};
      for (final workout in workoutBundle.items) {
        switch (workout) {
          case final StrengthWorkoutSeedData strength:
            for (final set in strength.sets) {
              for (final ex in set.exercises) {
                neededExerciseNames.add(ex.exerciseName);
                neededExerciseNames.addAll(ex.exerciseOptionsNames);
              }
            }
          case final CardioWorkoutSeedData cardio:
            for (final set in cardio.cardioSets) {
              for (final ex in set.exercises) {
                neededExerciseNames.add(ex.exerciseName);
              }
            }
        }
      }

      final exercisesResult = await _exerciseRepository.getExercisesByNames(
        neededExerciseNames,
        transaction: txn,
      );
      if (exercisesResult.isErr()) return err(exercisesResult.error);
      exerciseByName = exercisesResult.value;
    }

    final workoutByName = <String, WorkoutDto>{};
    if (!assumeEmpty) {
      final workoutNames = workoutBundle.items.map((w) => w.name).toSet();
      final existingWorkoutsResult = await _workoutRepository
          .getWorkoutsByNames(workoutNames, transaction: txn);
      if (existingWorkoutsResult.isErr()) {
        return err(existingWorkoutsResult.error);
      }
      workoutByName.addAll(existingWorkoutsResult.value);
    }

    final missingWorkoutInputs = <WorkoutRegistrationInput>[];
    for (final workout in workoutBundle.items) {
      if (workoutByName.containsKey(workout.name)) continue;
      switch (workout) {
        case final StrengthWorkoutSeedData strength:
          final setInputs = <WorkoutSetRegistrationInput>[];
          var canCreate = true;
          for (final set in strength.sets) {
            final exInputs = <WorkoutSetExerciseRegistrationInput>[];
            for (final ex in set.exercises) {
              final primary = exerciseByName[ex.exerciseName];
              if (primary == null || primary.type != ExerciseType.strength) {
                _logger.warning(
                  'Skipping seeded workout "${strength.name}": missing or non-strength exercise "${ex.exerciseName}"',
                );
                canCreate = false;
                break;
              }
              final options = ex.exerciseOptionsNames
                  .map((n) => exerciseByName[n])
                  .whereType<ExerciseDto>()
                  .where((e) => e.type == ExerciseType.strength)
                  .toList();
              exInputs.add(
                WorkoutSetExerciseRegistrationInput(
                  exercise: primary,
                  minReps: ex.minReps,
                  maxReps: ex.maxReps,
                  difficulty: ex.difficulty,
                  alternativeExercises: options,
                ),
              );
            }
            if (!canCreate) break;
            setInputs.add(
              WorkoutSetRegistrationInput(
                setType: set.setType,
                minSets: set.minSets,
                maxSets: set.maxSets,
                recommendedRestSecs: set.recommendedRestSecs ?? 0,
                maxRestSecs: set.maxRestSecs,
                exercises: exInputs,
              ),
            );
          }
          if (canCreate && setInputs.isNotEmpty) {
            missingWorkoutInputs.add(
              WorkoutRegistrationInput(
                name: strength.name,
                description: strength.description,
                difficulty: strength.difficulty,
                phase: strength.phase,
                editorType: strength.editorType,
                sets: setInputs,
              ),
            );
          }
        case final CardioWorkoutSeedData cardio:
          final cardioSetInputs = <WorkoutCardioSetRegistrationInput>[];
          var canCreate = true;
          for (final set in cardio.cardioSets) {
            final exInputs = <WorkoutCardioSetExerciseRegistrationInput>[];
            for (final ex in set.exercises) {
              final exerciseDto = exerciseByName[ex.exerciseName];
              if (exerciseDto == null ||
                  exerciseDto.type != ExerciseType.cardio) {
                _logger.warning(
                  'Skipping seeded workout "${cardio.name}": missing or non-cardio exercise "${ex.exerciseName}"',
                );
                canCreate = false;
                break;
              }
              exInputs.add(
                WorkoutCardioSetExerciseRegistrationInput(
                  exercise: exerciseDto,
                  restSecs: ex.restSecs,
                  mode: ex.mode,
                  quantity: ex.quantityFor(units),
                ),
              );
            }
            if (!canCreate) break;
            cardioSetInputs.add(
              WorkoutCardioSetRegistrationInput(
                setType: set.setType,
                restSecs: set.restSecs,
                rounds: set.rounds,
                exercises: exInputs,
              ),
            );
          }
          if (canCreate && cardioSetInputs.isNotEmpty) {
            missingWorkoutInputs.add(
              WorkoutRegistrationInput(
                name: cardio.name,
                description: cardio.description,
                difficulty: cardio.difficulty,
                phase: cardio.phase,
                editorType: EditorType.cardio,
                cardioSets: cardioSetInputs,
              ),
            );
          }
      }
    }

    if (missingWorkoutInputs.isNotEmpty) {
      final createdWorkoutsResult = await _workoutRepository.createWorkouts(
        missingWorkoutInputs,
        createdBy: CreatedBy.system,
        transaction: txn,
      );
      if (createdWorkoutsResult.isErr()) {
        return err(createdWorkoutsResult.error);
      }
      for (final w in createdWorkoutsResult.value) {
        workoutByName[w.name] = w;
      }
    }

    final existingPlanNames = <String>{};
    if (!assumeEmpty) {
      final planNames = planBundle.items.map((p) => p.name).toSet();
      final existingPlansResult = await _workoutPlanRepository
          .getWorkoutPlanNames(planNames, transaction: txn);
      if (existingPlansResult.isErr()) return err(existingPlansResult.error);
      existingPlanNames.addAll(existingPlansResult.value);
    }

    final missingPlanInputs = <WorkoutPlanRegistrationInput>[];
    for (final plan in planBundle.items) {
      if (existingPlanNames.contains(plan.name)) continue;
      final weekInputs = <WorkoutPlanWeekRegistrationInput>[];
      var canCreatePlan = true;

      for (final week in plan.weeks) {
        final dayInputs = <WorkoutPlanDayRegistrationInput>[];
        for (final day in week.days) {
          final slotInputs = <WorkoutPlanWorkoutRegistrationInput>[];
          for (final slot in day.workouts) {
            final workout = workoutByName[slot.workoutName];
            if (workout == null) {
              _logger.warning(
                'Skipping seeded workout plan "${plan.name}": missing workout "${slot.workoutName}"',
              );
              canCreatePlan = false;
              break;
            }
            slotInputs.add(
              WorkoutPlanWorkoutRegistrationInput(
                workout: workout,
                timeOfDay: slot.timeOfDay,
                isOptional: slot.isOptional,
              ),
            );
          }
          if (!canCreatePlan) break;
          dayInputs.add(
            WorkoutPlanDayRegistrationInput(
              isRestDay: day.isRestDay,
              isOptional: day.isOptional,
              workouts: slotInputs,
            ),
          );
        }
        if (!canCreatePlan) break;
        weekInputs.add(
          WorkoutPlanWeekRegistrationInput(
            startWeek: week.startWeek,
            endWeek: week.endWeek,
            phase: week.phase,
            scheduleMode: week.scheduleMode,
            days: dayInputs,
          ),
        );
      }

      if (canCreatePlan && weekInputs.isNotEmpty) {
        missingPlanInputs.add(
          WorkoutPlanRegistrationInput(
            name: plan.name,
            description: plan.description,
            difficulty: plan.difficulty,
            scheduleType: plan.scheduleType,
            weeks: weekInputs,
          ),
        );
      }
    }

    if (missingPlanInputs.isNotEmpty) {
      final createdPlansResult = await _workoutPlanRepository
          .createWorkoutPlans(
            missingPlanInputs,
            createdBy: CreatedBy.system,
            transaction: txn,
          );
      if (createdPlansResult.isErr()) return err(createdPlansResult.error);
    }

    return ok(null);
  }

  Future<Result<Map<String, FoodDto>, ServiceError<OperationErrorTypes>>>
  _installFoods(Transaction txn, {required bool assumeEmpty}) async {
    final foodBundle = await _assetLoader.loadFoods();
    final foodByName = <String, FoodDto>{};
    if (!assumeEmpty) {
      final foodNames = foodBundle.items.map((f) => f.name).toSet();
      final existingResult = await _foodRepository.getFoodsByNames(
        foodNames,
        transaction: txn,
      );
      if (existingResult.isErr()) return err(existingResult.error);
      foodByName.addAll(existingResult.value);
    }

    final missingInputs = foodBundle.items
        .where((item) => !foodByName.containsKey(item.name))
        .map(
          (item) => FoodInput(
            name: item.name,
            category: item.category,
            brand: Nullable(item.brand),
            barcode: Nullable(item.barcode),
            servingSizeBaseGrams: item.servingSizeBaseGrams,
            caloriesBase: item.caloriesBase,
            proteinBase: item.proteinBase,
            carbsBase: item.carbsBase,
            fatBase: item.fatBase,
            fiberBase: Nullable(item.fiberBase),
            sodiumBase: Nullable(item.sodiumBase),
            micros: Nullable(item.micros),
            portions: [
              for (final p in item.portions)
                FoodPortionInput(
                  portionName: p.portionName,
                  gramWeight: p.gramWeight,
                ),
            ],
          ),
        )
        .toList();

    if (missingInputs.isNotEmpty) {
      final createdResult = await _foodRepository.createFoods(
        missingInputs,
        createdBy: CreatedBy.system,
        transaction: txn,
      );
      if (createdResult.isErr()) return err(createdResult.error);
      for (final food in createdResult.value) {
        foodByName[food.name] = food;
      }
    }

    return ok(foodByName);
  }

  Future<Result<void, ServiceError<OperationErrorTypes>>> _installRecipes(
    Transaction txn, {
    required bool assumeEmpty,
    Map<String, FoodDto>? preloadedFoods,
  }) async {
    final recipeBundle = await _assetLoader.loadRecipes();
    final Map<String, FoodDto> foodByName;
    if (preloadedFoods != null) {
      foodByName = preloadedFoods;
    } else {
      final neededFoodNames = <String>{
        for (final recipe in recipeBundle.items)
          for (final item in recipe.items) item.foodName,
      };

      final foodsResult = await _foodRepository.getFoodsByNames(
        neededFoodNames,
        transaction: txn,
      );
      if (foodsResult.isErr()) return err(foodsResult.error);
      foodByName = foodsResult.value;
    }

    final existingRecipeNames = <String>{};
    if (!assumeEmpty) {
      final recipeNames = recipeBundle.items.map((r) => r.name).toSet();
      final existingRecipesResult = await _recipeRepository.getRecipeNames(
        recipeNames,
        transaction: txn,
      );
      if (existingRecipesResult.isErr()) {
        return err(existingRecipesResult.error);
      }
      existingRecipeNames.addAll(existingRecipesResult.value);
    }

    final missingRecipeInputs = <RecipeInput>[];
    for (final recipe in recipeBundle.items) {
      if (existingRecipeNames.contains(recipe.name)) continue;
      final itemInputs = <RecipeItemInput>[];
      var canCreate = true;

      for (final item in recipe.items) {
        final food = foodByName[item.foodName];
        if (food == null) {
          _logger.warning(
            'Skipping seeded recipe "${recipe.name}": missing food "${item.foodName}"',
          );
          canCreate = false;
          break;
        }
        int? portionId;
        var amount = item.amount;
        if (item.portionName != null) {
          final matchingPortion = food.portions
              .where((p) => p.portionName == item.portionName)
              .firstOrNull;
          if (matchingPortion != null) {
            portionId = matchingPortion.id;
          } else {
            // Colliding user-created food lacks this seeded portion: fall back to grams.
            portionId = null;
            amount = item.fallbackGrams;
          }
        }
        itemInputs.add(
          RecipeItemInput(
            foodId: food.id,
            portionId: portionId,
            amount: amount,
          ),
        );
      }

      if (canCreate && itemInputs.isNotEmpty) {
        missingRecipeInputs.add(
          RecipeInput(
            name: recipe.name,
            description: Nullable(recipe.description),
            servingsYield: recipe.servingsYield,
            items: itemInputs,
          ),
        );
      }
    }

    if (missingRecipeInputs.isNotEmpty) {
      final createdResult = await _recipeRepository.createRecipes(
        missingRecipeInputs,
        createdBy: CreatedBy.system,
        transaction: txn,
      );
      if (createdResult.isErr()) return err(createdResult.error);
    }

    return ok(null);
  }
}
