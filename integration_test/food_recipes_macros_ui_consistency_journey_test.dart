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
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/recipe_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_details_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_edit_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/foods_screen.dart';
import 'package:myfitnesstale/src/ui/foods/widgets/food_list_item_widget.dart';
import 'package:myfitnesstale/src/ui/macros/screens/log_nutrition_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goal_edit_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_goals_screen.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/goals/empty_active_macro_goal.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tracker_day_widget.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_details_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipe_edit_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/screens/recipes_screen.dart';
import 'package:myfitnesstale/src/ui/recipes/widgets/recipe_list_item_widget.dart';
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'walks through Phase 4 foods, recipes, macro goals, and macro tracker UI consistency flows',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Phase 4 Demo',
        preloadWorkouts: false,
      );

      // 1. Foods — collapsible filters, draft autosave/resume, detail favorite, duplicate, no list hearts
      await harness.openQuickAction(
        tester,
        category: 'nutrition',
        destination: 'food',
        page: find.byType(FoodsScreen),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('foods-filters-toggle')),
      );
      await tester.tap(find.byKey(const ValueKey('foods-filters-toggle')));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.byKey(const ValueKey('foods-filters-toggle')));
      await tester.pump(const Duration(milliseconds: 350));

      // Create Food draft and keep draft on leave
      await tester.tap(find.byKey(const ValueKey('foods-add-fab')));
      await harness.pumpUntilFound(tester, find.byType(FoodEditScreen));
      await _enterByKey(
        tester,
        const ValueKey('food-form-name-input'),
        'Phase 4 Oats',
      );
      await _enterByKey(
        tester,
        const ValueKey('food-form-calories-input'),
        '380',
      );
      await _enterByKey(
        tester,
        const ValueKey('food-form-protein-input'),
        '14',
      );
      await _dismissKeyboardAndTap(tester, find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.text('KEEP DRAFT AND LEAVE'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('KEEP DRAFT AND LEAVE'));
      await harness.pumpUntilFound(tester, find.byType(FoodsScreen));
      await harness.pumpUntilFound(tester, find.text('RESUME PHASE 4 OATS'));
      expect(find.byType(UnpublishedEditors), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));

      // Resume Food draft and save
      await tester.tap(find.text('RESUME PHASE 4 OATS'));
      await harness.pumpUntilFound(tester, find.byType(FoodEditScreen));
      await harness.pumpUntilFound(tester, find.text('Phase 4 Oats'));
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await harness.pumpUntilFound(tester, find.byType(FoodDetailsScreen));
      await harness.pumpUntilFound(tester, find.textContaining('PHASE 4 OATS'));
      await tester.pump(const Duration(milliseconds: 350));

      // Detail-only favorite toggle
      final foodFavOff = find.descendant(
        of: find.byType(FoodDetailsScreen),
        matching: find.byIcon(Icons.favorite_border),
      );
      await tester.tap(foodFavOff.first);
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(FoodDetailsScreen),
          matching: find.byIcon(Icons.favorite),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Duplicate Food via modal -> pushReplacement
      final duplicateFoodBtn = find.byKey(
        const ValueKey('food-duplicate-button'),
      );
      await tester.ensureVisible(duplicateFoodBtn);
      await tester.tap(duplicateFoodBtn);
      await harness.pumpUntilFound(tester, find.text('Duplicate Food'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('DUPLICATE').last);
      await harness.pumpUntilFound(
        tester,
        find.textContaining('(DUPLICATED) PHASE 4 OATS'),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Return to FoodsScreen and verify no inline favorite hearts on list cards
      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.byType(FoodsScreen));
      await harness.pumpUntilFound(tester, find.byType(FoodListItemWidget));
      expect(
        find.descendant(
          of: find.byType(FoodListItemWidget),
          matching: find.byIcon(Icons.favorite),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(FoodListItemWidget),
          matching: find.byIcon(Icons.favorite_border),
        ),
        findsNothing,
      );
      await harness.pumpUntilAbsent(tester, find.text('RESUME PHASE 4 OATS'));
      expect(find.text('RESUME PHASE 4 OATS'), findsNothing);
      await tester.pump(const Duration(milliseconds: 350));

      // Return Home
      await tester.tap(find.byTooltip('Back'));
      await harness.waitForHomeReady(tester, userName: 'Phase 4 Demo');

      // 2. Recipes — collapsible filters, draft autosave/resume, detail favorite, duplicate, no list hearts
      await harness.openQuickAction(
        tester,
        category: 'nutrition',
        destination: 'recipe',
        page: find.byType(RecipesScreen),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('search-favorite-filters-toggle')),
      );
      await tester.tap(
        find.byKey(const ValueKey('search-favorite-filters-toggle')),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(
        find.byKey(const ValueKey('search-favorite-filters-toggle')),
      );
      await tester.pump(const Duration(milliseconds: 350));

      // Create Recipe draft and keep draft on leave
      await tester.tap(find.byKey(const ValueKey('recipes-add-fab')));
      await harness.pumpUntilFound(tester, find.byType(RecipeEditScreen));
      await _enterByKey(
        tester,
        const ValueKey('recipe-form-name-input'),
        'Phase 4 Bowl',
      );
      final addIngredientBtn = find.byKey(
        const ValueKey('recipe-form-add-item-btn'),
      );
      await _dismissKeyboardAndTap(tester, addIngredientBtn);
      await tester.pump(const Duration(milliseconds: 350));
      await _dismissKeyboardAndTap(tester, find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.text('KEEP DRAFT AND LEAVE'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('KEEP DRAFT AND LEAVE'));
      await harness.pumpUntilFound(tester, find.byType(RecipesScreen));
      await harness.pumpUntilFound(tester, find.text('RESUME PHASE 4 BOWL'));
      await tester.pump(const Duration(milliseconds: 400));

      // Resume Recipe draft and save
      await tester.tap(find.text('RESUME PHASE 4 BOWL'));
      await harness.pumpUntilFound(tester, find.byType(RecipeEditScreen));
      await harness.pumpUntilFound(tester, find.text('Phase 4 Bowl'));
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await harness.pumpUntilFound(tester, find.byType(RecipeDetailsScreen));
      await harness.pumpUntilFound(tester, find.textContaining('PHASE 4 BOWL'));
      await tester.pump(const Duration(milliseconds: 350));

      // Detail-only favorite toggle
      final recipeFavOff = find.descendant(
        of: find.byType(RecipeDetailsScreen),
        matching: find.byIcon(Icons.favorite_border),
      );
      await tester.tap(recipeFavOff.first);
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(RecipeDetailsScreen),
          matching: find.byIcon(Icons.favorite),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Duplicate Recipe via modal -> pushReplacement
      final duplicateRecipeBtn = find.byKey(
        const ValueKey('recipe-duplicate-button'),
      );
      await tester.ensureVisible(duplicateRecipeBtn);
      await tester.tap(duplicateRecipeBtn);
      await harness.pumpUntilFound(tester, find.text('Duplicate Recipe'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('DUPLICATE').last);
      await harness.pumpUntilFound(
        tester,
        find.textContaining('(DUPLICATED) PHASE 4 BOWL'),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Return to RecipesScreen and verify no inline favorite hearts on list cards
      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.byType(RecipesScreen));
      await harness.pumpUntilFound(tester, find.byType(RecipeListItemWidget));
      expect(
        find.descendant(
          of: find.byType(RecipeListItemWidget),
          matching: find.byIcon(Icons.favorite),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(RecipeListItemWidget),
          matching: find.byIcon(Icons.favorite_border),
        ),
        findsNothing,
      );
      await tester.pump(const Duration(milliseconds: 350));

      // Return Home
      await tester.tap(find.byTooltip('Back'));
      await harness.waitForHomeReady(tester, userName: 'Phase 4 Demo');

      // 3. Macro Goals — empty state, draft autosave/resume, create, edit
      await harness.openQuickAction(
        tester,
        category: 'nutrition',
        destination: 'macro-goals',
        page: find.byType(MacroGoalsScreen),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(EmptyActiveMacroGoal),
          matching: find.byType(AppIllustration),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      // Start create flow and keep draft on leave
      await tester.tap(find.text('CREATE A MACRO GOAL'));
      await harness.pumpUntilFound(tester, find.byType(MacroGoalEditScreen));
      await _enterByKey(
        tester,
        const ValueKey('macro-goal-name-input'),
        'Phase 4 Maintenance',
      );
      await _dismissKeyboardAndTap(tester, find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.text('KEEP DRAFT AND LEAVE'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('KEEP DRAFT AND LEAVE'));
      await harness.pumpUntilFound(tester, find.byType(MacroGoalsScreen));
      await harness.pumpUntilFound(
        tester,
        find.text('RESUME PHASE 4 MAINTENANCE'),
      );
      await tester.pump(const Duration(milliseconds: 400));

      // Resume Macro Goal draft and save
      await tester.tap(find.text('RESUME PHASE 4 MAINTENANCE'));
      await harness.pumpUntilFound(tester, find.byType(MacroGoalEditScreen));
      await harness.pumpUntilFound(tester, find.text('Phase 4 Maintenance'));
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await harness.pumpUntilFound(tester, find.byType(MacroGoalsScreen));
      await harness.pumpUntilFound(tester, find.text('Phase 4 Maintenance'));
      await tester.pump(const Duration(milliseconds: 350));

      // Edit active macro goal
      await tester.tap(find.byKey(const ValueKey('macro-goal-edit-btn')));
      await harness.pumpUntilFound(tester, find.byType(MacroGoalEditScreen));
      await _enterByKey(
        tester,
        const ValueKey('macro-goal-name-input'),
        'Phase 4 Cut',
      );
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('draft-form-save')),
      );
      await harness.pumpUntilFound(tester, find.byType(MacroGoalsScreen));
      await harness.pumpUntilFound(tester, find.text('Phase 4 Cut'));
      await tester.pump(const Duration(milliseconds: 350));

      // Return Home
      await tester.tap(find.byTooltip('Back'));
      await harness.waitForHomeReady(tester, userName: 'Phase 4 Demo');

      // 4. Macro Tracker — compact timeline default + toggle, guarded LogFoodModal, Quick Add persistence
      await harness.selectBottomNavigation(tester, 'Macros');
      await harness.pumpUntilFound(tester, find.byType(MacroTrackerDayWidget));

      final currentHour = DateTime.now().hour;
      final hiddenHour = (currentHour + 6) % 24;
      final toggleHours = find.byKey(
        const ValueKey('nutrition-timeline-toggle-hours'),
      );
      final dayScrollable = find
          .descendant(
            of: find.byType(MacroTrackerDayWidget),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        toggleHours,
        200,
        scrollable: dayScrollable,
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        find.byKey(ValueKey('nutrition-hour-$currentHour')),
        findsOneWidget,
      );
      expect(find.byKey(ValueKey('nutrition-hour-$hiddenHour')), findsNothing);
      expect(find.text('Show all 24h'), findsOneWidget);

      await tester.tap(toggleHours);
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Hide empty'), findsOneWidget);
      await tester.tap(toggleHours);
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Show all 24h'), findsOneWidget);

      // Guarded LogNutritionScreen close on Quick Add tab
      await tester.tap(
        find.byKey(const ValueKey('macro-tracker-log-food-fab')),
      );
      await harness.pumpUntilFound(tester, find.byType(LogNutritionScreen));
      await tester.tap(
        find.descendant(
          of: find.byType(LogNutritionScreen),
          matching: find.text('Quick Add'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await _enterByKey(
        tester,
        const ValueKey('quick-add-name-input'),
        'Phase 4 Shake',
      );
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('log-nutrition-done-btn')),
      );
      await harness.pumpUntilFound(tester, find.text('DISCARD CHANGES?'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('DISCARD'));
      await harness.pumpUntilAbsent(tester, find.byType(LogNutritionScreen));
      await tester.pump(const Duration(milliseconds: 350));

      // Log Quick Add entry (stays on screen for multi-item logging)
      await tester.tap(
        find.byKey(const ValueKey('macro-tracker-log-food-fab')),
      );
      await harness.pumpUntilFound(tester, find.byType(LogNutritionScreen));
      await tester.tap(
        find.descendant(
          of: find.byType(LogNutritionScreen),
          matching: find.text('Quick Add'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await _enterByKey(
        tester,
        const ValueKey('quick-add-name-input'),
        'Phase 4 Shake',
      );
      await _enterByKey(
        tester,
        const ValueKey('quick-add-protein-input'),
        '30',
      );
      await _enterByKey(tester, const ValueKey('quick-add-carbs-input'), '25');
      await _enterByKey(tester, const ValueKey('quick-add-fat-input'), '6');
      await _dismissKeyboardAndTap(
        tester,
        find.byKey(const ValueKey('quick-add-confirm-btn')),
      );
      await harness.pumpUntilFound(tester, find.text('Logged Phase 4 Shake'));
      await tester.tap(find.byKey(const ValueKey('log-nutrition-done-btn')));
      await harness.pumpUntilAbsent(tester, find.byType(LogNutritionScreen));
      await harness.pumpUntilFound(
        tester,
        find.textContaining('Phase 4 Shake'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Verify SQLite persistence
      final db = await DatabaseHelper().db;
      expect(await _count(db, Food.table), greaterThanOrEqualTo(2));
      expect(await _count(db, Recipe.table), greaterThanOrEqualTo(2));
      expect(await _count(db, WeekMacroGoal.table), 1);
      expect(await _count(db, DailyNutritionLog.table), 1);
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}

Future<void> _enterByKey(WidgetTester tester, Key key, String value) async {
  final field = find.descendant(
    of: find.byKey(key),
    matching: find.byType(TextFormField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<void> _dismissKeyboardAndTap(WidgetTester tester, Finder target) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pump();
}

Future<int> _count(Database db, String table) async {
  return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM $table'),
      ) ??
      0;
}
