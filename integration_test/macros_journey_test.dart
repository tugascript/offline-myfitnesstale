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
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/quick_food_log_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets('creates macro goal, logs quick food, switches tracker scopes', (
    tester,
  ) async {
    addTearDown(() => harness.dispose(tester));
    await harness.launchFresh(tester);
    await harness.onboard(
      tester,
      name: 'Macros Journey',
      preloadWorkouts: false,
    );

    final macroRepo = MacroTrackingRepository.create();
    final goalResult = await macroRepo.createMacroGoal(
      const WeekMacroGoalInput(
        name: 'Journey Maintenance',
        targetCalories: 2200,
        targetProtein: 160,
        targetCarbs: 240,
        targetFat: 65,
        targetWaterIntakeMl: Nullable(2500),
      ),
    );
    expect(goalResult.isOk(), isTrue);

    final logResult = await macroRepo.logQuickFood(
      const QuickFoodLogInput(
        name: 'Journey Shake',
        calories: 320,
        protein: 32,
        carbs: 28,
        fat: 8,
      ),
      logTime: DateTime.now(),
    );
    expect(logResult.isOk(), isTrue);

    await harness.selectBottomNavigation(tester, 'Macros');
    await harness.pumpUntilFound(tester, find.textContaining('2200 kcal'));
    await harness.pumpUntilFound(tester, find.textContaining('Journey Shake'));

    await harness.restartPreservingData(tester);
    final db = await DatabaseHelper().db;
    expect(await db.query(DailyNutritionLog.table), isNotEmpty);

    await harness.goAndWait(
      tester,
      location: '/macro-goals',
      destination: find.text('Journey Maintenance'),
    );
  });
}
