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
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/editor/create_weight_goal_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/editor/edit_weight_goal_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/history/weight_goal_card.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/editor/create_weight_record_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/editor/edit_weight_record_modal.dart';
import 'package:sqflite/sqflite.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'walks through Phase 1 weight records and goals UI consistency flows',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Weight UI Demo',
        preloadWorkouts: false,
      );

      // 1. Open Weight Records via Quick Actions
      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-records',
        page: find.textContaining('Weight Records'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // 2. Create first record (no pre-filled 0.00)
      await harness.pumpUntilFound(tester, find.text('No weight records'));
      await tester.tap(find.byKey(const ValueKey('weight-record-add')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateWeightRecordModal),
      );
      expect(find.text('0.00'), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));
      await _enterField(tester, 'Weight', '82.50');
      await _enterField(tester, 'Body Fat Percentage', '18.50');
      await tester.tap(find.text('LOG WEIGHT'));
      await harness.pumpUntilFound(tester, find.text('82.50 KG'));
      expect(find.text('18.50%'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('latest-weight-record-edit')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('latest-weight-record-delete')),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      // 3. Create second record (latest weight 82.50 pre-filled)
      await tester.tap(find.byKey(const ValueKey('weight-record-add')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateWeightRecordModal),
      );
      expect(find.text('82.50'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      await _enterField(tester, 'Weight', '81.25');
      await _enterField(tester, 'Body Fat Percentage', '17.50');
      await tester.tap(find.text('LOG WEIGHT'));
      await harness.pumpUntilFound(tester, find.text('81.25 KG'));
      await tester.pump(const Duration(milliseconds: 500));

      // 4. Toggle Chart -> List view and edit latest record via modal
      await tester.tap(find.byType(AppIconsSwitch));
      await tester.pump(const Duration(milliseconds: 500));
      await harness.pumpUntilFound(tester, find.text('82.50 KG'));
      expect(find.text('81.25 KG'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('latest-weight-record-edit')));
      await harness.pumpUntilFound(tester, find.byType(EditWeightRecordModal));
      await tester.pump(const Duration(milliseconds: 500));
      await _enterField(tester, 'Weight', '80.75');
      await _enterField(tester, 'Body Fat Percentage', '17.00');
      await tester.tap(find.text('UPDATE WEIGHT RECORD'));
      await harness.pumpUntilFound(tester, find.text('80.75 KG'));
      await tester.pump(const Duration(milliseconds: 500));

      // 5. Return Home and open Weight Goals
      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.selectBottomNavigation(tester, 'Home');
      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-goal',
        page: find.textContaining('Weight Goals'),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // 6. Create first weight goal (no pre-filled 0.00)
      await harness.pumpUntilFound(tester, find.text('No weight goals'));
      await tester.tap(find.byKey(const ValueKey('weight-goal-add')));
      await harness.pumpUntilFound(tester, find.byType(CreateWeightGoalModal));
      expect(find.text('0.00'), findsNothing);
      await tester.pump(const Duration(milliseconds: 500));
      await _enterField(tester, 'Weight', '75.00');
      await _enterField(tester, 'Body Fat Percentage', '14.50');
      await tester.tap(find.text('CREATE WEIGHT GOAL'));
      await harness.pumpUntilFound(tester, find.text('75.00 KG'));
      expect(find.text('14.50%'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));

      // 7. Edit active goal via EditWeightGoalModal
      await tester.tap(find.byKey(const ValueKey('active-weight-goal-edit')));
      await harness.pumpUntilFound(tester, find.byType(EditWeightGoalModal));
      await tester.pump(const Duration(milliseconds: 500));
      await _enterField(tester, 'Weight', '76.00');
      await _enterField(tester, 'Body Fat Percentage', '14.00');
      await tester.tap(find.text('UPDATE WEIGHT GOAL'));
      await harness.pumpUntilFound(tester, find.text('76.00 KG'));
      expect(find.text('14.00%'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));

      // 8. Create second goal so previous goal archives into history
      await tester.tap(find.byKey(const ValueKey('weight-goal-add')));
      await harness.pumpUntilFound(tester, find.byType(CreateWeightGoalModal));
      await _enterField(tester, 'Weight', '74.00');
      await _enterField(tester, 'Body Fat Percentage', '13.50');
      await tester.tap(find.text('CREATE WEIGHT GOAL'));
      await harness.pumpUntilFound(tester, find.text('74.00 KG'));
      expect(find.text('13.50%'), findsOneWidget);
      final archivedGoal = find.descendant(
        of: find.byType(WeightGoalCard),
        matching: find.text('76.00 KG'),
      );
      await harness.pumpUntilFound(tester, archivedGoal);
      await tester.ensureVisible(archivedGoal);
      expect(
        find.descendant(
          of: find.byType(WeightGoalCard),
          matching: find.text('14.00%'),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));

      // 9. Restart preserving data, verify DB counts, and delete active items
      await harness.restartPreservingData(tester);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      final db = await DatabaseHelper().db;
      expect(await _count(db, WeightRecord.table), 2);
      expect(await _count(db, WeightGoal.table), 2);

      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-records',
        page: find.textContaining('Weight Records'),
      );
      await harness.pumpUntilFound(tester, find.text('80.75 KG'));
      await tester.tap(
        find.byKey(const ValueKey('latest-weight-record-delete')),
      );
      await harness.pumpUntilFound(tester, find.text('DELETE WEIGHT RECORD'));
      await tester.tap(find.text('DELETE'));
      await harness.pumpUntilFound(tester, find.text('82.50 KG'));
      await tester.pump(const Duration(milliseconds: 500));

      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.selectBottomNavigation(tester, 'Home');
      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-goal',
        page: find.textContaining('Weight Goals'),
      );
      await harness.pumpUntilFound(tester, find.text('74.00 KG'));
      expect(find.text('13.50%'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('active-weight-goal-delete')));
      await harness.pumpUntilFound(tester, find.text('DELETE WEIGHT GOAL'));
      await tester.tap(find.text('DELETE'));
      await harness.pumpUntilFound(tester, find.text('No weight goals'));
      await tester.pump(const Duration(milliseconds: 500));
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}

Future<void> _enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<int> _count(Database db, String table) async {
  return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM $table'),
      ) ??
      0;
}
