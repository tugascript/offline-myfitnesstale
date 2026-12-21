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
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tracker_day_widget.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tracker_month_widget.dart';
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/macro_tracker_week_widget.dart';

import '../test/support/e2e_domain_fixtures.dart';
import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'persists macro goal and quick food across restart and switches tracker scopes',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Macros Journey',
        preloadWorkouts: false,
      );

      await seedMacroGoalAndQuickLog(
        goalName: 'Journey Maintenance',
        targetCalories: 2200,
        targetProtein: 160,
        targetCarbs: 240,
        targetFat: 65,
        targetWaterMl: 2500,
        quickFoodName: 'Journey Shake',
        logCalories: 320,
        logProtein: 32,
        logCarbs: 28,
        logFat: 8,
      );

      // Restart before opening Macros so the cubit hydrates the seeded goal & log
      // cleanly from SQLite (instead of seeing stale onboarding empty state).
      await harness.restartPreservingData(tester);
      await harness.waitForHomeReady(tester, userName: 'Macros Journey');
      final db = await DatabaseHelper().db;
      expect(await db.query(DailyNutritionLog.table), isNotEmpty);

      await harness.selectBottomNavigation(tester, 'Macros');
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(MacroTrackerDayWidget),
          matching: find.textContaining('320 / 2200 kcal'),
        ),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(MacroTrackerDayWidget),
          matching: find.textContaining('Journey Shake'),
        ),
      );

      final scopeSelector = find.byKey(
        const ValueKey('macro-tracker-scope-selector'),
      );
      await tester.tap(
        find.descendant(of: scopeSelector, matching: find.text('Week')),
      );
      await tester.pump(const Duration(milliseconds: 350));
      final weekWidget = find.byType(MacroTrackerWeekWidget);
      await harness.pumpUntilFound(tester, weekWidget);
      final weekScrollable = find
          .descendant(of: weekWidget, matching: find.byType(Scrollable))
          .first;
      final weekLogText = find.descendant(
        of: weekWidget,
        matching: find.textContaining('320 / 2200 kcal'),
      );
      await tester.scrollUntilVisible(
        weekLogText,
        200,
        scrollable: weekScrollable,
      );
      expect(weekLogText, findsOneWidget);

      await tester.tap(
        find.descendant(of: scopeSelector, matching: find.text('Month')),
      );
      await tester.pump(const Duration(milliseconds: 350));
      final monthWidget = find.byType(MacroTrackerMonthWidget);
      await harness.pumpUntilFound(tester, monthWidget);
      final monthScrollable = find
          .descendant(of: monthWidget, matching: find.byType(Scrollable))
          .first;
      final monthLogText = find.descendant(
        of: monthWidget,
        matching: find.text('320 kcal'),
      );
      await tester.scrollUntilVisible(
        monthLogText,
        250,
        scrollable: monthScrollable,
      );
      expect(monthLogText, findsOneWidget);
      expect(
        find.descendant(
          of: monthWidget,
          matching: find.text('Target: 2200 kcal'),
        ),
        findsWidgets,
      );

      await harness.goAndWait(
        tester,
        location: '/macro-goals',
        destination: find.text('Journey Maintenance'),
      );
    },
  );
}
