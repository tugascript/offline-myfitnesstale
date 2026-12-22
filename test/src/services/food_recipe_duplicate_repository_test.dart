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

import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_portion_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/day_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_item_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/recipes/view_models/recipe_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/utils/errors.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final foodRepo = FoodRepository.create();
  final recipeRepo = RecipeRepository.create();
  final macroRepo = MacroTrackingRepository.create();

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  test('duplicateFood clones portions and micros, clears barcode, works on system food, and resolves collisions', () async {
    final created = await foodRepo.createFood(
      const FoodInput(
        name: 'Dup Oats',
        category: FoodCategory.grainsAndCereals,
        brand: Nullable('Farm Brand'),
        barcode: Nullable('1234567890123'),
        servingSizeBaseGrams: 100,
        caloriesBase: 389,
        proteinBase: 17,
        carbsBase: 66,
        fatBase: 7,
        fiberBase: Nullable(11),
        sodiumBase: Nullable(2),
        micros: Nullable(
          Micronutrients(ironMg: 5, calciumMg: 54, potassiumMg: 429),
        ),
        isFavorite: true,
        portions: [
          FoodPortionInput(portionName: 'Cup', gramWeight: 80),
          FoodPortionInput(portionName: 'Tbsp', gramWeight: 10),
        ],
      ),
      CreatedBy.system,
    );
    expect(created.isOk(), isTrue);
    final source = created.value;

    final copy1 = await foodRepo.duplicateFood(source.id);
    expect(copy1.isOk(), isTrue);
    expect(copy1.value.id, isNot(source.id));
    expect(copy1.value.name, '(Duplicated) Dup Oats');
    expect(copy1.value.category, FoodCategory.grainsAndCereals);
    expect(copy1.value.brand, 'Farm Brand');
    expect(copy1.value.barcode, isNull);
    expect(copy1.value.isFavorite, isFalse);
    expect(copy1.value.createdBy, CreatedBy.user);
    expect(copy1.value.caloriesBase, 389);
    expect(copy1.value.proteinBase, 17);
    expect(copy1.value.carbsBase, 66);
    expect(copy1.value.fatBase, 7);
    expect(copy1.value.fiberBase, 11);
    expect(copy1.value.sodiumBase, 2);
    expect(copy1.value.micros?.ironMg, 5);
    expect(copy1.value.micros?.calciumMg, 54);
    expect(copy1.value.micros?.potassiumMg, 429);
    expect(
      copy1.value.portions.map((p) => (p.portionName, p.gramWeight)).toList(),
      [('Cup', 80), ('Tbsp', 10)],
    );

    final copy2 = await foodRepo.duplicateFood(source.id);
    expect(copy2.isOk(), isTrue);
    expect(copy2.value.name, '(Duplicated 2) Dup Oats');

    final customNamed = await foodRepo.duplicateFood(
      source.id,
      name: 'My Steel Oats',
    );
    expect(customNamed.isOk(), isTrue);
    expect(customNamed.value.name, 'My Steel Oats');

    final missing = await foodRepo.duplicateFood(999999);
    expect(missing.isErr(), isTrue);
    expect(missing.error.type, SingleErrorTypes.notFound);
  });

  test(
    'FoodCubit.duplicateFood returns typed DuplicateEntityOutcome',
    () async {
      final created = await foodRepo.createFood(
        const FoodInput(
          name: 'Cubit Food',
          category: FoodCategory.meatAndPoultry,
          servingSizeBaseGrams: 100,
          caloriesBase: 165,
          proteinBase: 31,
          carbsBase: 0,
          fatBase: 4,
          portions: [FoodPortionInput(portionName: 'Breast', gramWeight: 150)],
        ),
      );
      expect(created.isOk(), isTrue);

      final cubit = FoodCubit(foodRepository: foodRepo);
      addTearDown(cubit.close);

      final okOutcome = await cubit.duplicateFood(created.value.id);
      expect(okOutcome.value, isNotNull);
      expect(okOutcome.errorMessage, isNull);
      expect(okOutcome.value?.name, '(Duplicated) Cubit Food');

      final missingOutcome = await cubit.duplicateFood(999999);
      expect(missingOutcome.value, isNull);
      expect(missingOutcome.errorMessage, isNotNull);
    },
  );

  test('duplicateRecipe clones items, macros, and micros, works on system recipe, and resolves collisions', () async {
    final foodResult = await foodRepo.createFood(
      const FoodInput(
        name: 'Dup Chicken',
        category: FoodCategory.meatAndPoultry,
        servingSizeBaseGrams: 100,
        caloriesBase: 165,
        proteinBase: 31,
        carbsBase: 0,
        fatBase: 4,
        fiberBase: Nullable(1),
        sodiumBase: Nullable(74),
        micros: Nullable(Micronutrients(ironMg: 2, potassiumMg: 256)),
        portions: [FoodPortionInput(portionName: 'Piece', gramWeight: 100)],
      ),
    );
    expect(foodResult.isOk(), isTrue);
    final food = foodResult.value;
    final portionId = food.portions.first.id;

    final recipeResult = await recipeRepo.createRecipe(
      RecipeInput(
        name: 'Dup Bowl',
        description: const Nullable('Simple protein bowl'),
        servingsYield: 2,
        items: [
          RecipeItemInput(foodId: food.id, portionId: portionId, amount: 2),
        ],
      ),
      CreatedBy.system,
    );
    expect(recipeResult.isOk(), isTrue);
    final source = recipeResult.value;

    // Mark source as favorite to confirm duplicate clears it.
    final favResult = await recipeRepo.toggleFavorite(source.id);
    expect(favResult.isOk(), isTrue);

    final copy1 = await recipeRepo.duplicateRecipe(source.id);
    expect(copy1.isOk(), isTrue);
    expect(copy1.value.id, isNot(source.id));
    expect(copy1.value.name, '(Duplicated) Dup Bowl');
    expect(copy1.value.description, 'Simple protein bowl');
    expect(copy1.value.servingsYield, 2);
    expect(copy1.value.isFavorite, isFalse);
    expect(copy1.value.createdBy, CreatedBy.user);
    expect(copy1.value.servingCalories, source.servingCalories);
    expect(copy1.value.servingProtein, source.servingProtein);
    expect(copy1.value.servingCarbs, source.servingCarbs);
    expect(copy1.value.servingFat, source.servingFat);
    expect(copy1.value.servingMicros?.ironMg, source.servingMicros?.ironMg);
    expect(
      copy1.value.servingMicros?.potassiumMg,
      source.servingMicros?.potassiumMg,
    );
    expect(copy1.value.items.length, 1);
    expect(copy1.value.items.first.foodId, food.id);
    expect(copy1.value.items.first.portionId, portionId);
    expect(copy1.value.items.first.amount, 2);

    final copy2 = await recipeRepo.duplicateRecipe(source.id);
    expect(copy2.isOk(), isTrue);
    expect(copy2.value.name, '(Duplicated 2) Dup Bowl');

    final customNamed = await recipeRepo.duplicateRecipe(
      source.id,
      name: 'Meal Prep Bowl',
    );
    expect(customNamed.isOk(), isTrue);
    expect(customNamed.value.name, 'Meal Prep Bowl');

    final missing = await recipeRepo.duplicateRecipe(999999);
    expect(missing.isErr(), isTrue);
    expect(missing.error.type, SingleErrorTypes.notFound);
  });

  test(
    'RecipeCubit.duplicateRecipe returns typed DuplicateEntityOutcome',
    () async {
      final foodResult = await foodRepo.createFood(
        const FoodInput(
          name: 'Cubit Rice',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 130,
          proteinBase: 3,
          carbsBase: 28,
          fatBase: 0,
          portions: [FoodPortionInput(portionName: 'Cup', gramWeight: 150)],
        ),
      );
      expect(foodResult.isOk(), isTrue);

      final recipeResult = await recipeRepo.createRecipe(
        RecipeInput(
          name: 'Cubit Rice Bowl',
          servingsYield: 1,
          items: [RecipeItemInput(foodId: foodResult.value.id, amount: 150)],
        ),
      );
      expect(recipeResult.isOk(), isTrue);

      final cubit = RecipeCubit(recipeRepository: recipeRepo);
      addTearDown(cubit.close);

      final okOutcome = await cubit.duplicateRecipe(recipeResult.value.id);
      expect(okOutcome.value, isNotNull);
      expect(okOutcome.errorMessage, isNull);
      expect(okOutcome.value?.name, '(Duplicated) Cubit Rice Bowl');

      final missingOutcome = await cubit.duplicateRecipe(999999);
      expect(missingOutcome.value, isNull);
      expect(missingOutcome.errorMessage, isNotNull);
    },
  );

  test('getMacroGoal returns active and historical goals and notFound for missing ID', () async {
    final first = await macroRepo.createMacroGoal(
      const WeekMacroGoalInput(
        name: 'Historical Cut',
        phase: WeightGoalPhase.cut,
        goalType: MacroGoalType.flat,
        isActive: true,
        days: [
          DayMacroGoalInput(
            days: DayOfWeek.values,
            targetCalories: 1800,
            targetProtein: 160,
            targetCarbs: 150,
            targetFat: 60,
          ),
        ],
      ),
    );
    expect(first.isOk(), isTrue);

    final second = await macroRepo.createMacroGoal(
      const WeekMacroGoalInput(
        name: 'Active Maintain',
        phase: WeightGoalPhase.maintain,
        goalType: MacroGoalType.flat,
        isActive: true,
        days: [
          DayMacroGoalInput(
            days: DayOfWeek.values,
            targetCalories: 2200,
            targetProtein: 170,
            targetCarbs: 220,
            targetFat: 70,
          ),
        ],
      ),
    );
    expect(second.isOk(), isTrue);

    // Historical goal is now inactive, still retrievable by ID.
    final fetchedOld = await macroRepo.getMacroGoal(first.value.id);
    expect(fetchedOld.isOk(), isTrue);
    expect(fetchedOld.value.name, 'Historical Cut');
    expect(fetchedOld.value.isActive, isFalse);

    final fetchedActive = await macroRepo.getMacroGoal(second.value.id);
    expect(fetchedActive.isOk(), isTrue);
    expect(fetchedActive.value.name, 'Active Maintain');
    expect(fetchedActive.value.isActive, isTrue);

    final missing = await macroRepo.getMacroGoal(999999);
    expect(missing.isErr(), isTrue);
    expect(missing.error.type, SingleErrorTypes.notFound);

    final cubit = MacroTrackingCubit(macroTrackingRepository: macroRepo);
    addTearDown(cubit.close);

    final fromRepo = await cubit.getMacroGoal(first.value.id);
    expect(fromRepo?.name, 'Historical Cut');

    await cubit.getActiveMacroGoal();
    final fromCache = await cubit.getMacroGoal(second.value.id);
    expect(fromCache?.name, 'Active Maintain');

    final missingFromCubit = await cubit.getMacroGoal(999999);
    expect(missingFromCubit, isNull);
  });
}
