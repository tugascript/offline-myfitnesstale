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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/food_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_details_screen.dart';
import 'package:myfitnesstale/src/ui/foods/screens/food_edit_screen.dart';
import 'package:myfitnesstale/src/ui/home/screens/main_navigation_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/log_nutrition_screen.dart';
import 'package:myfitnesstale/src/ui/macros/view_models/macro_tracking_cubit.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/log_nutrition/log_food_quantity_sheet.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/edit_meal_log_item_sheet.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tracker_day_widget.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/water_intake_modal.dart';
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'LogNutritionScreen multi-item flow, live search, Create Food shortcut, and WaterIntakeModal persistence',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Macro UX Demo',
        preloadWorkouts: false,
      );

      final navContext = tester.element(find.byType(MainNavigationScreen));
      final goalStatus = await navContext
          .read<MacroTrackingCubit>()
          .createMacroGoal(
            const WeekMacroGoalInput(
              name: 'Cut Plan',
              targetCalories: 2000,
              targetProtein: 160,
              targetCarbs: 200,
              targetFat: 60,
              goalType: MacroGoalType.flat,
              phase: WeightGoalPhase.maintain,
              isActive: true,
            ),
          );
      expect(goalStatus, MacroGoalSaveStatus.saved);
      await tester.pump();

      await harness.selectBottomNavigation(tester, 'Macros');
      await harness.pumpUntilFound(tester, find.byType(MacroTrackerDayWidget));

      // Open custom water intake modal, add +500ml, then set total to 1200ml.
      await tester.tap(find.byKey(const ValueKey('water-intake-custom-btn')));
      await harness.pumpUntilFound(tester, find.byType(WaterIntakeModal));
      await tester.tap(find.byKey(const ValueKey('water-intake-preset-500')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('water-intake-save-btn')));
      await harness.pumpUntilAbsent(tester, find.byType(WaterIntakeModal));
      await harness.pumpUntilFound(tester, find.textContaining('500 /'));

      await tester.tap(find.byKey(const ValueKey('water-intake-custom-btn')));
      await harness.pumpUntilFound(tester, find.byType(WaterIntakeModal));
      await tester.tap(find.text('Set Total'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(
        find.byKey(const ValueKey('water-intake-total-input')),
        '1200',
      );
      await tester.tap(find.byKey(const ValueKey('water-intake-save-btn')));
      await harness.pumpUntilAbsent(tester, find.byType(WaterIntakeModal));
      await harness.pumpUntilFound(tester, find.textContaining('1200 /'));

      // Open LogNutritionScreen -> empty state Create Food shortcut -> returns refreshed.
      await tester.tap(
        find.byKey(const ValueKey('macro-tracker-log-food-fab')),
      );
      await harness.pumpUntilFound(tester, find.byType(LogNutritionScreen));
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('log-food-create-btn')),
      );
      await tester.tap(find.byKey(const ValueKey('log-food-create-btn')));
      await harness.pumpUntilFound(tester, find.byType(FoodEditScreen));

      await tester.enterText(
        find.byKey(const ValueKey('food-form-name-input')),
        'UX Test Oats',
      );
      await tester.enterText(
        find.byKey(const ValueKey('food-form-calories-input')),
        '334',
      );
      await tester.enterText(
        find.byKey(const ValueKey('food-form-protein-input')),
        '10',
      );
      await tester.enterText(
        find.byKey(const ValueKey('food-form-carbs-input')),
        '60',
      );
      await tester.enterText(
        find.byKey(const ValueKey('food-form-fat-input')),
        '6',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('draft-form-save')));
      await harness.pumpUntilFound(tester, find.byType(FoodDetailsScreen));
      await tester.tap(find.byTooltip('Back'));
      await harness.pumpUntilFound(tester, find.byType(LogNutritionScreen));
      await harness.pumpUntilFound(tester, find.text('UX Test Oats'));

      // Tap food -> live macro preview in bottom sheet -> log item.
      await tester.tap(find.text('UX Test Oats'));
      await harness.pumpUntilFound(tester, find.byType(LogFoodQuantitySheet));
      await tester.enterText(
        find.byKey(const ValueKey('log-food-amount-input')),
        '200',
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('log-food-macro-preview')), findsOne);
      await tester.tap(find.byKey(const ValueKey('log-food-confirm-btn')));
      await harness.pumpUntilAbsent(tester, find.byType(LogFoodQuantitySheet));
      await harness.pumpUntilFound(tester, find.text('1 logged'));
      await harness.pumpUntilFound(tester, find.text('Logged UX Test Oats'));

      // Close via snackbar Finish action.
      await tester.tap(find.widgetWithText(SnackBarAction, 'Finish'));
      await harness.pumpUntilAbsent(tester, find.byType(LogNutritionScreen));

      // Edit logged food entry from the timeline (200g -> 150g).
      await harness.pumpUntilFound(tester, find.text('UX Test Oats'));
      final editBtn = find.byWidgetPredicate(
        (w) =>
            w is IconButton &&
            (w.tooltip?.startsWith('Edit UX Test Oats') ?? false),
      );
      await tester.tap(editBtn.first);
      await harness.pumpUntilFound(tester, find.byType(EditMealLogItemSheet));
      await tester.enterText(
        find.byKey(const ValueKey('edit-log-amount-input')),
        '150',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('edit-log-save-btn')));
      await harness.pumpUntilAbsent(tester, find.byType(EditMealLogItemSheet));
      await harness.pumpUntilFound(tester, find.textContaining('150g'));

      // Verify persistence in SQLite.
      final db = await DatabaseHelper().db;
      final foodsCount =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM ${Food.table}'),
          ) ??
          0;
      expect(foodsCount, greaterThanOrEqualTo(1));

      final logRows = await db.query(DailyNutritionLog.table);
      expect(logRows, isNotEmpty);
      expect(logRows.first[DailyNutritionLogColumns.waterIntakeMl.value], 1200);

      final itemRows = await db.query(MealLogItem.table);
      expect(itemRows, isNotEmpty);
      expect(itemRows.first[MealLogItemColumns.amount.value], 150);
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
