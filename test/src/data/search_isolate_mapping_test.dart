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

import 'package:flutter_test/flutter_test.dart';

import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_portion_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/isolate_mapper.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';

import '../../support/test_database.dart';

void main() {
  late TestDatabase testDb;
  late ExerciseRepository exerciseRepo;
  late WorkoutRepository workoutRepo;
  late WorkoutPlanRepository workoutPlanRepo;
  late FoodRepository foodRepo;
  late RecipeRepository recipeRepo;

  setUp(() async {
    testDb = TestDatabase();
    await testDb.initialize();
    exerciseRepo = ExerciseRepository.create();
    workoutRepo = WorkoutRepository.create();
    workoutPlanRepo = WorkoutPlanRepository.create();
    foodRepo = FoodRepository.create();
    recipeRepo = RecipeRepository.create();

    final db = await testDb.db;
    await db.transaction((txn) async {
      for (var i = 0; i < 40; i++) {
        await txn.insert(
          Equipment.table,
          Equipment.create(
            name: 'Equipment $i',
            rarity: EquipmentRarity.common,
          ).toMap(),
        );
        final exId = await txn.insert(
          Exercise.table,
          Exercise.create(
            name: 'Exercise $i',
            description: 'Desc $i',
            type: i.isEven ? ExerciseType.strength : ExerciseType.cardio,
            difficulty: Difficulty.beginner,
          ).toMap(),
        );
        if (i.isEven) {
          await txn.insert(
            StrengthExercise.table,
            StrengthExercise.fromDetails(
              exerciseId: exId,
              details: const StrengthExerciseDetails(
                muscleGroup: MuscleGroup.push,
                muscles: TargetMuscles(
                  primary: {Muscle.chest},
                  secondary: {Muscle.triceps},
                ),
                weightProgress: ExerciseWeightProgress.positive,
              ),
            ).toMap(),
          );
        } else {
          await txn.insert(
            CardioExercise.table,
            CardioExercise.fromDetails(
              exerciseId: exId,
              details: const CardioExerciseDetails(
                defaultMode: CardioBaseMode.time,
                unitType: CardioUnitType.distance,
                unit: 'km',
              ),
            ).toMap(),
          );
        }
        await txn.insert(
          Workout.table,
          Workout.create(
            name: 'Workout $i',
            description: 'Desc $i',
            difficulty: Difficulty.beginner,
            muscleGroups: const {MuscleGroup.push},
            muscles: const TargetMuscles(
              primary: {Muscle.chest},
              secondary: {},
            ),
            editorType: EditorType.basic,
          ).toMap(),
        );
        await txn.insert(
          WorkoutPlan.table,
          WorkoutPlan.create(
            name: 'Plan $i',
            description: 'Desc $i',
            difficulty: Difficulty.beginner,
          ).toMap(),
        );
        final foodId = await txn.insert(
          Food.table,
          Food.create(
            name: 'Food $i',
            category: FoodCategory.meatAndPoultry,
            servingSizeBaseGrams: 100,
            caloriesBase: 100 + i,
            proteinBase: 20,
            carbsBase: 5,
            fatBase: 3,
          ).toMap(),
        );
        await txn.insert(
          FoodPortion.table,
          FoodPortion.create(
            foodId: foodId,
            portionName: 'Serving',
            gramWeight: 100,
          ).toMap(),
        );
        await txn.insert(
          Recipe.table,
          Recipe.create(
            name: 'Recipe $i',
            servingsYield: 2,
            servingCalories: 200,
            servingProtein: 15,
            servingCarbs: 20,
            servingFat: 5,
          ).toMap(),
        );
      }
    });
  });

  tearDown(() async {
    await testDb.destroy();
  });

  test('all 9 search/selection read paths return identical DTOs with Isolate.run enabled vs disabled', () async {
    Future<void> verifyParity<T>(
      String label,
      Future<T> Function() fetch,
    ) async {
      final syncResult = await runWithIsolateMapperConfig(
        fetch,
        enabled: false,
      );
      final isoResult = await runWithIsolateMapperConfig(
        fetch,
        threshold: 1,
        enabled: true,
      );
      expect(isoResult, equals(syncResult), reason: '$label parity mismatch');
    }

    await verifyParity(
      'getExercises',
      () async => (await exerciseRepo.getExercises(limit: 40)).value,
    );
    await verifyParity(
      'getAllExercises',
      () async => (await exerciseRepo.getAllExercises()).value,
    );
    await verifyParity(
      'getEquipments',
      () async => (await exerciseRepo.getEquipments(limit: 40)).value,
    );
    await verifyParity(
      'getAllEquipments',
      () async => (await exerciseRepo.getAllEquipments()).value,
    );
    await verifyParity(
      'getWorkouts',
      () async => (await workoutRepo.getWorkouts(limit: 40)).value,
    );
    await verifyParity(
      'getAllWorkouts',
      () async => (await workoutRepo.getAllWorkouts()).value,
    );
    await verifyParity(
      'getWorkoutPlans',
      () async => (await workoutPlanRepo.getWorkoutPlans(limit: 40)).value,
    );
    await verifyParity(
      'getFoods',
      () async => (await foodRepo.getFoods(limit: 40)).value,
    );
    await verifyParity(
      'getRecipes',
      () async => (await recipeRepo.getRecipes(limit: 40)).value,
    );
  });

  test(
    'search trims leading/trailing whitespace consistently across repositories',
    () async {
      final ex = await exerciseRepo.getExercises(
        name: '  Exercise 1  ',
        limit: 20,
      );
      expect(ex.isOk(), isTrue);
      expect(ex.value.data, isNotEmpty);

      final eq = await exerciseRepo.getEquipments(
        name: '  Equipment 1  ',
        limit: 20,
      );
      expect(eq.isOk(), isTrue);
      expect(eq.value.data, isNotEmpty);

      final wo = await workoutRepo.getWorkouts(
        name: '  Workout 1  ',
        limit: 20,
      );
      expect(wo.isOk(), isTrue);
      expect(wo.value.data, isNotEmpty);

      final wp = await workoutPlanRepo.getWorkoutPlans(
        name: '  Plan 1  ',
        limit: 20,
      );
      expect(wp.isOk(), isTrue);
      expect(wp.value.data, isNotEmpty);

      final fd = await foodRepo.getFoods(name: '  Food 1  ', limit: 20);
      expect(fd.isOk(), isTrue);
      expect(fd.value.data, isNotEmpty);

      final rc = await recipeRepo.getRecipes(search: '  Recipe 1  ', limit: 20);
      expect(rc.isOk(), isTrue);
      expect(rc.value.data, isNotEmpty);
    },
  );

  test('error description parity on malformed row at 15 (sync) vs 16 (isolate) rows', () async {
    final db = await testDb.db;
    await db.rawUpdate(
      "UPDATE ${Recipe.table} SET ${RecipeColumns.servingMicros.value} = '{not-json' WHERE id = 1",
    );
    final syncErr = await runWithIsolateMapperConfig(
      () => recipeRepo.getRecipes(limit: 15, offset: 0),
      enabled: false,
    );
    final isoErr = await runWithIsolateMapperConfig(
      () => recipeRepo.getRecipes(limit: 16, offset: 0),
      threshold: 16,
      enabled: true,
    );
    expect(syncErr.isErr(), isTrue);
    expect(isoErr.isErr(), isTrue);
    expect(isoErr.error.description, syncErr.error.description);
  });
}
