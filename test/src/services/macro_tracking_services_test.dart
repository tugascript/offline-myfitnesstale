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
import 'package:myfitnesstale/src/data/models/sqlite/day_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_portion_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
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
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final foodService = FoodRepository.create();
  final recipeService = RecipeRepository.create();
  final macroTrackingService = MacroTrackingRepository.create();

  setUpAll(() async {
    await testDatabase.initialize();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  group('FoodRepository', () {
    test('food create, search, and delete, including rejection of CreatedBy.system', () async {
      // 1. Create food with portion
      final createResult = await foodService.createFood(
        FoodInput(
          name: 'Greek Yogurt 0%',
          category: FoodCategory.dairyAndEggs,
          caloriesBase: 59,
          proteinBase: 10,
          carbsBase: 4,
          fatBase: 0,
          portions: const [
            FoodPortionInput(portionName: '1 cup (170g)', gramWeight: 170),
          ],
          servingSizeBaseGrams: 100,
        ),
      );
      expect(createResult.isOk(), isTrue);
      final foodDto = createResult.value;
      expect(foodDto.name, 'Greek Yogurt 0%');
      expect(foodDto.portions.length, 1);
      expect(foodDto.portions.first.gramWeight, 170);

      // 2. Search food & verify portions are hydrated
      final searchResult = await foodService.getFoods(name: 'Greek Yogurt');
      expect(searchResult.isOk(), isTrue);
      final searchedFood = searchResult.value.data.firstWhere(
        (f) => f.id == foodDto.id,
      );
      expect(searchedFood.portions, hasLength(1));
      expect(searchedFood.portions.first.id, foodDto.portions.first.id);
      expect(searchedFood.portions.first.gramWeight, 170);

      final byIdsResult = await foodService.getFoodsByIds([foodDto.id]);
      expect(byIdsResult.isOk(), isTrue);
      expect(byIdsResult.value, hasLength(1));
      expect(byIdsResult.value.first.portions, hasLength(1));
      expect(byIdsResult.value.first.portions.first.gramWeight, 170);

      // 3. System food rejection
      final db = await testDatabase.db;
      final systemFood = Food.create(
        name: 'System Apple',
        servingSizeBaseGrams: 100,
        category: FoodCategory.fruits,
        caloriesBase: 52,
        proteinBase: 0,
        carbsBase: 14,
        fatBase: 0,
        createdBy: CreatedBy.system,
      );
      final systemFoodId = await db.insert(Food.table, systemFood.toMap());

      // Try update system food
      final updateSysResult = await foodService.updateFood(
        systemFoodId,
        FoodInput(
          name: 'Hacked Apple',
          category: FoodCategory.fruits,
          caloriesBase: 52,
          proteinBase: 0,
          carbsBase: 14,
          fatBase: 0,
          servingSizeBaseGrams: 100,
          portions: const [],
        ),
      );
      expect(updateSysResult.isErr(), isTrue);
      expect(updateSysResult.error.type, SingleErrorTypes.invalidInput);

      // Try delete system food
      final deleteSysResult = await foodService.deleteFood(systemFoodId);
      expect(deleteSysResult.isErr(), isTrue);
      expect(deleteSysResult.error.type, SingleErrorTypes.invalidInput);

      // 4. Delete user food succeeds
      final deleteResult = await foodService.deleteFood(foodDto.id);
      expect(deleteResult.isOk(), isTrue);

      // Verify cascading delete of portions
      final portions = await db.query(
        FoodPortion.table,
        where: '${FoodPortionColumns.foodId.value} = ?',
        whereArgs: [foodDto.id],
      );
      expect(portions, isEmpty);
    });
  });

  group('RecipeRepository', () {
    test('recipe create with items and recomputed serving macros', () async {
      // Create ingredients
      final food1Result = await foodService.createFood(
        FoodInput(
          name: 'Rolled Oats',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 380,
          proteinBase: 13,
          carbsBase: 68,
          fatBase: 7,
          portions: const [],
        ),
      );
      expect(food1Result.isOk(), isTrue);
      final oats = food1Result.value;

      final food2Result = await foodService.createFood(
        FoodInput(
          name: 'Whey Protein Powder',
          category: FoodCategory.supplements,
          servingSizeBaseGrams: 100,
          caloriesBase: 400,
          proteinBase: 80,
          carbsBase: 5,
          fatBase: 3,
          portions: const [],
        ),
      );
      expect(food2Result.isOk(), isTrue);
      final whey = food2Result.value;

      // Recipe: 2 servings
      // Oats: 100g (380 cals, 13g P, 68g C, 7g F)
      // Whey: 50g (200 cals, 40g P, 2.5g -> 3g C, 1.5g -> 2g F)
      // Total cals: 580 -> per serving (yield=2): 290 cals
      // Total protein: 53 -> per serving: 27g
      // Total carbs: 71 -> per serving: 36g
      // Total fat: 9 -> per serving: 5g
      final recipeResult = await recipeService.createRecipe(
        RecipeInput(
          name: 'Proats',
          servingsYield: 2,
          items: [
            RecipeItemInput(foodId: oats.id, amount: 100),
            RecipeItemInput(foodId: whey.id, amount: 50),
          ],
        ),
      );
      expect(recipeResult.isOk(), isTrue);
      final recipe = recipeResult.value;

      expect(recipe.name, 'Proats');
      expect(recipe.servingsYield, 2);
      expect(recipe.servingCalories, 290);
      expect(recipe.servingProtein, 27);
      expect(recipe.servingCarbs, 36);
      expect(recipe.servingFat, 5);
      expect(recipe.items.length, 2);
    });
  });

  group('MacroTrackingRepository', () {
    test('one active macro goal, and a meal log that get-or-creates the daily log and rolls totals up', () async {
      // 1. Create first goal (active)
      final goal1 = await macroTrackingService.createMacroGoal(
        WeekMacroGoalInput(
          name: 'Bulk Goal',
          targetCalories: 3000,
          targetProtein: 200,
          targetCarbs: 350,
          targetFat: 80,
          phase: WeightGoalPhase.bulk,
          isActive: true,
        ),
      );
      expect(goal1.isOk(), isTrue);
      expect(goal1.value.isActive, isTrue);

      // Create second goal (active) -> clears first goal
      final goal2 = await macroTrackingService.createMacroGoal(
        WeekMacroGoalInput(
          name: 'Cut Goal',
          targetCalories: 2000,
          targetProtein: 180,
          targetCarbs: 180,
          targetFat: 50,
          phase: WeightGoalPhase.cut,
          isActive: true,
        ),
      );
      expect(goal2.isOk(), isTrue);
      expect(goal2.value.isActive, isTrue);

      // Verify only goal2 is active
      final activeGoal = await macroTrackingService.getActiveMacroGoal();
      expect(activeGoal.isOk(), isTrue);
      expect(activeGoal.value.id, goal2.value.id);

      final db = await testDatabase.db;
      final g1Rows = await db.query(
        WeekMacroGoal.table,
        where: '${WeekMacroGoalColumns.id.value} = ?',
        whereArgs: [goal1.value.id],
      );
      expect(g1Rows.first[WeekMacroGoalColumns.isActive.value], 0);

      // 2. Log food item for a specific date
      final date = DateTime(2026, 10, 12, 12, 30);
      final foodResult = await foodService.createFood(
        FoodInput(
          name: 'Chicken Breast Raw',
          category: FoodCategory.meatAndPoultry,
          caloriesBase: 165,
          proteinBase: 31,
          carbsBase: 0,
          fatBase: 4,
          servingSizeBaseGrams: 100,
          portions: const [],
        ),
      );
      final chicken = foodResult.value;

      final mealResult = await macroTrackingService.logFoodItem(
        logTime: date,
        mealType: MealType.lunch,
        foodId: chicken.id,
        amount: 200, // 200g: 330 cals, 62g protein, 0g carbs, 8g fat
      );
      expect(mealResult.isOk(), isTrue);
      final mealLog = mealResult.value;
      expect(mealLog.totalCalories, 330);
      expect(mealLog.totalProtein, 62);
      expect(mealLog.totalFat, 8);

      // Daily log was created and rolled up
      final dailyLogResult = await macroTrackingService.getDailyLogByDate(date);
      expect(dailyLogResult.isOk(), isTrue);
      final dailyLog = dailyLogResult.value;
      expect(dailyLog.date, 20261012);
      expect(dailyLog.totalCalories, 330);
      expect(dailyLog.totalProtein, 62);
      expect(dailyLog.meals.length, 1);
    });

    test('creates calorie cycling goal with day groups, resolves date targets, and rejects incomplete week', () async {
      final cyclingResult = await macroTrackingService.createMacroGoal(
        const WeekMacroGoalInput(
          name: 'Weekend Refeed',
          goalType: MacroGoalType.calorieCycling,
          phase: WeightGoalPhase.cut,
          days: [
            DayMacroGoalInput(
              name: 'Weekdays',
              days: [
                DayOfWeek.monday,
                DayOfWeek.tuesday,
                DayOfWeek.wednesday,
                DayOfWeek.thursday,
                DayOfWeek.friday,
              ],
              targetCalories: 1800,
              targetProtein: 160,
              targetCarbs: 150,
              targetFat: 60,
              targetWaterIntakeMl: Nullable(2500),
            ),
            DayMacroGoalInput(
              name: 'Weekend Cheat',
              days: [DayOfWeek.saturday, DayOfWeek.sunday],
              targetCalories: 2500,
              targetProtein: 160,
              targetCarbs: 300,
              targetFat: 70,
              targetWaterIntakeMl: Nullable(3000),
            ),
          ],
        ),
      );
      expect(cyclingResult.isOk(), isTrue);
      final cycling = cyclingResult.value;
      expect(cycling.goalType, MacroGoalType.calorieCycling);
      expect(cycling.totalTargetCalories, 14000);
      expect(cycling.targetCalories, 2000);
      expect(cycling.days.length, 2);

      // Monday (2026-10-12) -> 1800 kcal
      final mondayGoal = cycling.effectiveGoalForDate(DateTime(2026, 10, 12));
      expect(mondayGoal.targetCalories, 1800);
      expect(mondayGoal.name, 'Weekdays');

      // Saturday (2026-10-17) -> 2500 kcal
      final saturdayGoal = cycling.effectiveGoalForDate(DateTime(2026, 10, 17));
      expect(saturdayGoal.targetCalories, 2500);
      expect(saturdayGoal.name, 'Weekend Cheat');

      // Incomplete 7-day coverage is rejected
      final invalidResult = await macroTrackingService.createMacroGoal(
        const WeekMacroGoalInput(
          name: 'Invalid Cycling',
          goalType: MacroGoalType.calorieCycling,
          days: [
            DayMacroGoalInput(
              name: 'Only Monday',
              days: [DayOfWeek.monday],
              targetCalories: 1800,
              targetProtein: 150,
              targetCarbs: 200,
              targetFat: 50,
            ),
          ],
        ),
      );
      expect(invalidResult.isErr(), isTrue);
      expect(invalidResult.error.type, SingleErrorTypes.invalidInput);

      // Flat goal with multiple day groups is rejected
      final invalidFlatResult = await macroTrackingService.createMacroGoal(
        const WeekMacroGoalInput(
          name: 'Invalid Flat',
          goalType: MacroGoalType.flat,
          days: [
            DayMacroGoalInput(
              days: [
                DayOfWeek.monday,
                DayOfWeek.tuesday,
                DayOfWeek.wednesday,
                DayOfWeek.thursday,
                DayOfWeek.friday,
              ],
              targetCalories: 1800,
              targetProtein: 150,
              targetCarbs: 200,
              targetFat: 50,
            ),
            DayMacroGoalInput(
              days: [DayOfWeek.saturday, DayOfWeek.sunday],
              targetCalories: 2200,
              targetProtein: 150,
              targetCarbs: 250,
              targetFat: 60,
            ),
          ],
        ),
      );
      expect(invalidFlatResult.isErr(), isTrue);
      expect(invalidFlatResult.error.type, SingleErrorTypes.invalidInput);

      // History pagination loads day goals in batch
      final historyResult = await macroTrackingService.getMacroGoals();
      expect(historyResult.isOk(), isTrue);
      final loadedCycling = historyResult.value.data.firstWhere(
        (g) => g.id == cycling.id,
      );
      expect(loadedCycling.days.length, 2);
      for (final d in loadedCycling.days) {
        expect(d.phase, WeightGoalPhase.cut);
        expect(d.isActive, isTrue);
      }

      // Overlapping days across groups is rejected
      final overlappingResult = await macroTrackingService.createMacroGoal(
        const WeekMacroGoalInput(
          name: 'Overlapping Days',
          goalType: MacroGoalType.calorieCycling,
          days: [
            DayMacroGoalInput(
              days: [
                DayOfWeek.monday,
                DayOfWeek.tuesday,
                DayOfWeek.wednesday,
                DayOfWeek.thursday,
                DayOfWeek.friday,
              ],
              targetCalories: 1800,
              targetProtein: 150,
              targetCarbs: 200,
              targetFat: 50,
            ),
            DayMacroGoalInput(
              days: [DayOfWeek.monday, DayOfWeek.saturday],
              targetCalories: 2200,
              targetProtein: 150,
              targetCarbs: 250,
              targetFat: 60,
            ),
          ],
        ),
      );
      expect(overlappingResult.isErr(), isTrue);
      expect(overlappingResult.error.type, SingleErrorTypes.invalidInput);

      // Update cycling goal replaces day groups and syncs phase/isActive
      final updatedCyclingResult = await macroTrackingService.updateMacroGoal(
        cycling.id,
        const WeekMacroGoalInput(
          name: 'Updated Cycling',
          goalType: MacroGoalType.calorieCycling,
          phase: WeightGoalPhase.bulk,
          isActive: true,
          days: [
            DayMacroGoalInput(
              name: 'Mon-Thu',
              days: [
                DayOfWeek.monday,
                DayOfWeek.tuesday,
                DayOfWeek.wednesday,
                DayOfWeek.thursday,
              ],
              targetCalories: 2600,
              targetProtein: 180,
              targetCarbs: 300,
              targetFat: 75,
              targetFiber: Nullable(35),
              targetSodium: Nullable(2400),
              phase: WeightGoalPhase.maintain,
            ),
            DayMacroGoalInput(
              name: 'Fri-Sun',
              days: [DayOfWeek.friday, DayOfWeek.saturday, DayOfWeek.sunday],
              targetCalories: 3000,
              targetProtein: 180,
              targetCarbs: 380,
              targetFat: 85,
              targetFiber: Nullable(42),
              targetSodium: Nullable(2800),
            ),
          ],
        ),
      );
      expect(updatedCyclingResult.isOk(), isTrue);
      final updatedCycling = updatedCyclingResult.value;
      expect(updatedCycling.name, 'Updated Cycling');
      expect(updatedCycling.phase, WeightGoalPhase.bulk);
      expect(updatedCycling.totalTargetCalories, 2600 * 4 + 3000 * 3);
      expect(updatedCycling.days.length, 2);
      expect(updatedCycling.days[0].phase, WeightGoalPhase.maintain);
      expect(updatedCycling.days[1].phase, WeightGoalPhase.bulk);
      expect(updatedCycling.days[0].targetFiber, 35);
      expect(updatedCycling.days[1].targetSodium, 2800);

      // Completing goal deactivates both week and child day rows
      final completedResult = await macroTrackingService.completeMacroGoal(
        cycling.id,
      );
      expect(completedResult.isOk(), isTrue);
      expect(completedResult.value.isActive, isFalse);
      expect(completedResult.value.days.every((d) => !d.isActive), isTrue);

      final db = await testDatabase.db;
      final dayRowsBeforeDelete = await db.query(
        DayMacroGoal.table,
        where: '${DayMacroGoalColumns.weekMacroGoalId.value} = ?',
        whereArgs: [cycling.id],
      );
      expect(dayRowsBeforeDelete.length, 2);
      expect(
        dayRowsBeforeDelete.every(
          (r) => r[DayMacroGoalColumns.isActive.value] == 0,
        ),
        isTrue,
      );

      // Deleting week goal cascades to day_macro_goals
      final deleteResult = await macroTrackingService.deleteMacroGoal(
        cycling.id,
      );
      expect(deleteResult.isOk(), isTrue);
      final dayRowsAfterDelete = await db.query(
        DayMacroGoal.table,
        where: '${DayMacroGoalColumns.weekMacroGoalId.value} = ?',
        whereArgs: [cycling.id],
      );
      expect(dayRowsAfterDelete, isEmpty);
    });

    test('computes and aggregates micronutrients across foods, recipes, and meal logs', () async {
      final spinach = (await foodService.createFood(
        const FoodInput(
          name: 'Spinach',
          category: FoodCategory.vegetables,
          servingSizeBaseGrams: 100,
          caloriesBase: 23,
          proteinBase: 3,
          carbsBase: 4,
          fatBase: 0,
          micros: Nullable(
            Micronutrients(potassiumMg: 558, ironMg: 3, vitaminCMg: 28),
          ),
          portions: [FoodPortionInput(portionName: 'Cup', gramWeight: 30)],
        ),
      )).value;

      final milk = (await foodService.createFood(
        const FoodInput(
          name: 'Fortified Milk',
          category: FoodCategory.dairyAndEggs,
          servingSizeBaseGrams: 100,
          caloriesBase: 50,
          proteinBase: 3,
          carbsBase: 5,
          fatBase: 2,
          micros: Nullable(
            Micronutrients(potassiumMg: 150, calciumMg: 120, vitaminDIu: 40),
          ),
          portions: [],
        ),
      )).value;

      // Reject non-positive recipe item amount.
      final invalidRecipe = await recipeService.createRecipe(
        RecipeInput(
          name: 'Invalid Recipe',
          servingsYield: 1,
          items: [RecipeItemInput(foodId: spinach.id, amount: 0)],
        ),
      );
      expect(invalidRecipe.isErr(), isTrue);
      expect(invalidRecipe.error.type, SingleErrorTypes.invalidInput);

      // 2 cups spinach = 60g (scale 0.6 -> raw: K: 334.8, Fe: 1.8, VitC: 16.8;
      //   itemMicros rounded: K: 335, Fe: 2, VitC: 17)
      // 200g milk = 200g (scale 2.0 -> K: 300, Ca: 240, VitD: 80)
      // Total recipe micros (fractional sum): K: 634.8, Fe: 1.8, VitC: 16.8, Ca: 240, VitD: 80
      // Servings yield 2 -> per serving: K: 317, Fe: 1, VitC: 8, Ca: 120, VitD: 40
      final recipeResult = await recipeService.createRecipe(
        RecipeInput(
          name: 'Green Smoothie',
          servingsYield: 2,
          items: [
            RecipeItemInput(
              foodId: spinach.id,
              portionId: spinach.portions.single.id,
              amount: 2,
            ),
            RecipeItemInput(foodId: milk.id, amount: 200),
          ],
        ),
      );
      expect(recipeResult.isOk(), isTrue);
      final recipe = recipeResult.value;
      expect(
        recipe.items[0].totalMicros,
        const Micronutrients(potassiumMg: 335, ironMg: 2, vitaminCMg: 17),
      );
      expect(
        recipe.items[1].totalMicros,
        const Micronutrients(potassiumMg: 300, calciumMg: 240, vitaminDIu: 80),
      );
      expect(
        recipe.servingMicros,
        const Micronutrients(
          potassiumMg: 317,
          ironMg: 1,
          vitaminCMg: 8,
          calciumMg: 120,
          vitaminDIu: 40,
        ),
      );

      final reloadedRecipe = (await recipeService.getRecipe(recipe.id)).value;
      expect(reloadedRecipe, recipe);

      // Reject non-positive logFoodItem amount.
      final invalidLog = await macroTrackingService.logFoodItem(
        logTime: DateTime(2026, 11, 1, 8, 0),
        mealType: MealType.breakfast,
        foodId: spinach.id,
        amount: 0,
      );
      expect(invalidLog.isErr(), isTrue);
      expect(invalidLog.error.type, SingleErrorTypes.invalidInput);

      final logDate = DateTime(2026, 11, 1, 9, 0);
      final foodLog = (await macroTrackingService.logFoodItem(
        logTime: logDate,
        mealType: MealType.breakfast,
        foodId: spinach.id,
        portionId: spinach.portions.single.id,
        amount: 1, // 30g -> scale 0.3 -> K: 167, Fe: 1, VitC: 8
      )).value;
      expect(
        foodLog.items.single.loggedMicros,
        const Micronutrients(potassiumMg: 167, ironMg: 1, vitaminCMg: 8),
      );
      expect(foodLog.totalMicros, foodLog.items.single.loggedMicros);

      final recipeLog = (await macroTrackingService.logRecipe(
        logTime: DateTime(2026, 11, 1, 13, 0),
        mealType: MealType.lunch,
        recipeId: recipe.id,
        servings: 2, // 2x servingMicros
      )).value;
      expect(
        recipeLog.items.single.loggedMicros,
        const Micronutrients(
          potassiumMg: 634,
          ironMg: 2,
          vitaminCMg: 16,
          calciumMg: 240,
          vitaminDIu: 80,
        ),
      );

      var dailyLog = (await macroTrackingService.getDailyLogByDate(logDate))
          .value;
      expect(
        dailyLog.totalMicros,
        const Micronutrients(
          potassiumMg: 801,
          ironMg: 3,
          vitaminCMg: 24,
          calciumMg: 240,
          vitaminDIu: 80,
        ),
      );

      await macroTrackingService.deleteMealLogItem(foodLog.items.single.id);
      dailyLog = (await macroTrackingService.getDailyLogByDate(logDate)).value;
      expect(dailyLog.totalMicros, recipeLog.items.single.loggedMicros);

      // Updating recipe with a food without micronutrients clears micros.
      final plainFood = (await foodService.createFood(
        const FoodInput(
          name: 'Sugar',
          category: FoodCategory.snacksAndSweets,
          servingSizeBaseGrams: 100,
          caloriesBase: 400,
          proteinBase: 0,
          carbsBase: 100,
          fatBase: 0,
          micros: Nullable(Micronutrients()),
          portions: [],
        ),
      )).value;
      expect(plainFood.micros, isNull);

      final clearedRecipe = (await recipeService.updateRecipe(
        recipe.id,
        RecipeInput(
          name: 'Plain Syrup',
          servingsYield: 1,
          items: [RecipeItemInput(foodId: plainFood.id, amount: 50)],
        ),
      )).value;
      expect(clearedRecipe.servingMicros, isNull);
      expect(clearedRecipe.items.single.totalMicros, isNull);
    });

    test('preserves fractional micronutrient precision across split recipe ingredients before rounding', () async {
      final traceIronFood = (await foodService.createFood(
        const FoodInput(
          name: 'Trace Iron Oat Flour',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 380,
          proteinBase: 13,
          carbsBase: 66,
          fatBase: 7,
          micros: Nullable(Micronutrients(ironMg: 1)),
          portions: [],
        ),
      )).value;

      final recipeResult = await recipeService.createRecipe(
        RecipeInput(
          name: 'Split Iron Recipe',
          servingsYield: 1,
          items: [
            RecipeItemInput(foodId: traceIronFood.id, amount: 25),
            RecipeItemInput(foodId: traceIronFood.id, amount: 25),
            RecipeItemInput(foodId: traceIronFood.id, amount: 25),
            RecipeItemInput(foodId: traceIronFood.id, amount: 25),
          ],
        ),
      );

      expect(recipeResult.isOk(), isTrue);
      expect(recipeResult.value.servingMicros, const Micronutrients(ironMg: 1));
    });
  });
}
