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
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_details_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goals_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_tracker_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_details_screen.dart';

import '../../support/e2e_domain_fixtures.dart';
import '../../support/full_app_e2e_harness.dart';

void main() {
  testWidgets(
    'navigates foods, recipes, macro goals, and daily tracker',
    (tester) => runIsolatedHostE2e(tester, (harness, _) async {
      final seeded = (await tester.runAsync(() async {
        await harness.seedOnboardedUser(name: 'Nutrition E2E');
        final created = await createFoodAndRecipe(
          foodName: 'E2E Oats',
          category: FoodCategory.grainsAndCereals,
          caloriesBase: 389,
          proteinBase: 17,
          carbsBase: 66,
          fatBase: 7,
          portionName: '1 bowl',
          portionGrams: 80,
          recipeName: 'E2E Oatmeal',
        );
        await seedMacroGoalAndQuickLog(
          goalName: 'E2E Lean Bulk',
          targetCalories: 2400,
          targetProtein: 170,
          targetCarbs: 280,
          targetFat: 65,
          targetWaterMl: 3000,
          quickFoodName: 'E2E Shake',
          logCalories: 300,
          logProtein: 30,
          logCarbs: 25,
          logFat: 8,
        );
        return (foodId: created.food.id, recipeId: created.recipe.id);
      }))!;

      await harness.launch(tester);
      await harness.waitForHomeReady(tester, userName: 'Nutrition E2E');

      await harness.goAndWait(
        tester,
        location: '/foods/${seeded.foodId}',
        destination: find.descendant(
          of: find.byType(FoodDetailsScreen),
          matching: find.textContaining('E2E OATS'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/recipes/${seeded.recipeId}',
        destination: find.descendant(
          of: find.byType(RecipeDetailsScreen),
          matching: find.textContaining('E2E OATMEAL'),
        ),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(RecipeDetailsScreen),
          matching: find.text('E2E Oats'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/macro-goals',
        destination: find.descendant(
          of: find.byType(MacroGoalsScreen),
          matching: find.text('E2E Lean Bulk'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/macro-tracker',
        destination: find.descendant(
          of: find.byType(MacroTrackerScreen),
          matching: find.textContaining('300 / 2400 kcal'),
        ),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(MacroTrackerScreen),
          matching: find.textContaining('E2E Shake'),
        ),
      );
    }),
  );
}
