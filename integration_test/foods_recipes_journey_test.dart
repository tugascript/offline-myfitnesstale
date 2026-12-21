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
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_details_screen.dart';

import '../test/support/e2e_domain_fixtures.dart';
import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'persists seeded food and recipe across restart and renders details',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Foods Recipes Journey',
        preloadWorkouts: false,
      );

      final created = await createFoodAndRecipe(
        foodName: 'Journey Chicken',
        category: FoodCategory.meatAndPoultry,
        caloriesBase: 165,
        proteinBase: 31,
        carbsBase: 0,
        fatBase: 4,
        portionName: '1 breast',
        portionGrams: 150,
        recipeName: 'Journey Grill Bowl',
      );
      final food = created.food;
      final recipe = created.recipe;

      await harness.openQuickAction(
        tester,
        category: 'nutrition',
        destination: 'food',
        page: find.textContaining('Foods'),
      );
      await harness.pumpUntilFound(tester, find.text('Journey Chicken'));
      await harness.goAndWait(
        tester,
        location: '/foods/${food.id}',
        destination: find.textContaining('JOURNEY CHICKEN'),
      );

      await harness.restartPreservingData(tester);
      await harness.waitForHomeReady(tester, userName: 'Foods Recipes Journey');
      final db = await DatabaseHelper().db;
      expect(await db.query(Food.table), isNotEmpty);
      expect(await db.query(Recipe.table), isNotEmpty);

      await harness.goAndWait(
        tester,
        location: '/recipes/${recipe.id}',
        destination: find.textContaining('JOURNEY GRILL BOWL'),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(RecipeDetailsScreen),
          matching: find.text('Journey Chicken'),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(RecipeDetailsScreen),
          matching: find.byIcon(Icons.restaurant),
        ),
        findsWidgets,
      );
    },
  );
}
