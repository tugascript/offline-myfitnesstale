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
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/day_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_portion_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_portion_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/quick_food_log_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_item_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_details_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goals_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_tracker_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_details_screen.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/full_app_e2e_harness.dart';
import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  late FullAppE2eHarness harness;

  setUpAll(() async {
    await testDatabase.initialize();
    harness = FullAppE2eHarness(testDatabase);
  });

  tearDown(() async {
    final db = await testDatabase.db;
    await db.transaction((txn) async {
      await txn.delete(MealLogItem.table);
      await txn.delete(MealLog.table);
      await txn.delete(DailyNutritionLog.table);
      await txn.delete(DayMacroGoal.table);
      await txn.delete(WeekMacroGoal.table);
      await txn.delete(RecipeItem.table);
      await txn.delete(Recipe.table);
      await txn.delete(FoodPortion.table);
      await txn.delete(Food.table);
    });
    await testDatabase.clearOnboardingTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  testWidgets('navigates foods, recipes, macro goals, and daily tracker', (
    tester,
  ) async {
    final seeded = (await tester.runAsync(() async {
      await harness.seedOnboardedUser(name: 'Nutrition E2E');

      final foodRepo = FoodRepository.create();
      final recipeRepo = RecipeRepository.create();
      final macroRepo = MacroTrackingRepository.create();

      final foodResult = await foodRepo.createFood(
        const FoodInput(
          name: 'E2E Oats',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 389,
          proteinBase: 17,
          carbsBase: 66,
          fatBase: 7,
          portions: [FoodPortionInput(portionName: '1 bowl', gramWeight: 80)],
        ),
      );
      expect(foodResult.isOk(), isTrue);
      final food = foodResult.value;

      final recipeResult = await recipeRepo.createRecipe(
        RecipeInput(
          name: 'E2E Oatmeal',
          servingsYield: 1,
          items: [
            RecipeItemInput(
              foodId: food.id,
              portionId: food.portions.first.id,
              amount: 1,
            ),
          ],
        ),
      );
      expect(recipeResult.isOk(), isTrue);
      final recipe = recipeResult.value;

      final goalResult = await macroRepo.createMacroGoal(
        const WeekMacroGoalInput(
          name: 'E2E Lean Bulk',
          targetCalories: 2400,
          targetProtein: 170,
          targetCarbs: 280,
          targetFat: 65,
          targetWaterIntakeMl: Nullable(3000),
        ),
      );
      expect(goalResult.isOk(), isTrue);

      final logResult = await macroRepo.logQuickFood(
        const QuickFoodLogInput(
          name: 'E2E Shake',
          calories: 300,
          protein: 30,
          carbs: 25,
          fat: 8,
        ),
        logTime: DateTime.now(),
      );
      expect(logResult.isOk(), isTrue);
      return (foodId: food.id, recipeId: recipe.id);
    }))!;

    await harness.launch(tester);
    await harness.pumpUntilFound(
      tester,
      find.byKey(const ValueKey('main-bottom-navigation')),
    );

    await harness.goTo(
      tester,
      '/foods/${seeded.foodId}',
      expected: find.byType(FoodDetailsScreen),
    );
    await harness.pumpUntilFound(tester, find.textContaining('E2E OATS'));

    await harness.goTo(
      tester,
      '/recipes/${seeded.recipeId}',
      expected: find.byType(RecipeDetailsScreen),
    );
    await harness.pumpUntilFound(tester, find.textContaining('E2E OATMEAL'));

    await harness.goTo(
      tester,
      '/macro-goals',
      expected: find.byType(MacroGoalsScreen),
    );
    await harness.pumpUntilFound(tester, find.text('E2E Lean Bulk'));

    await harness.goTo(
      tester,
      '/macro-tracker',
      expected: find.byType(MacroTrackerScreen),
    );
    await harness.pumpUntilFound(tester, find.textContaining('2400 kcal'));
    await harness.disposeWidgetTree(tester);
  });
}
