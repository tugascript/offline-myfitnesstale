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
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/weight_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/home/screens/profile/profile_screen.dart';
import 'package:myfitnesstale/src/ui/weight/screens/weight_goals_screen.dart';
import 'package:myfitnesstale/src/ui/weight/screens/weight_records_screen.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/editor/create_weight_goal_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/editor/edit_weight_goal_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/goal/history/weight_goal_card.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/editor/create_weight_record_modal.dart';
import 'package:myfitnesstale/src/ui/weight/widgets/records/editor/edit_weight_record_modal.dart';

import '../../support/full_app_e2e_harness.dart';

void main() {
  testWidgets(
    'switches tabs, opens weight records, and displays weight goal',
    (tester) => runIsolatedHostE2e(tester, (harness, testDatabase) async {
      await tester.runAsync(() async {
        await harness.seedOnboardedUser(name: 'Taylor Swift');
        final now = DateTime.now();
        final weightRepo = WeightRecordRepository.create();
        final goalResult = await weightRepo.createWeightGoal(
          WeightGoalInput(
            targetWeight: 75000,
            startDate: DateTime(now.year, now.month, now.day - 20),
            phase: WeightGoalPhase.cut,
          ),
        );
        expect(
          goalResult.isOk(),
          isTrue,
          reason: goalResult.isErr() ? goalResult.error.description : null,
        );

        final recordResult = await weightRepo.createWeightRecord(
          WeightRecordInput(
            weight: 78500,
            recordDate: DateTime(now.year, now.month, now.day - 1),
          ),
        );
        expect(
          recordResult.isOk(),
          isTrue,
          reason: recordResult.isErr() ? recordResult.error.description : null,
        );
      });

      await harness.launch(tester);
      await harness.waitForHomeReady(tester, userName: 'Taylor Swift');

      final profiles = await tester.runAsync(() async {
        final db = await testDatabase.db;
        return db.query(Profile.table);
      });
      expect(profiles, hasLength(1));
      expect(profiles!.first[ProfileColumns.name.value], 'Taylor Swift');

      await harness.selectBottomNavigation(tester, 'Profile');
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(ProfileScreen),
          matching: find.textContaining('Taylor Swift'),
        ),
      );

      await harness.selectBottomNavigation(tester, 'Home');
      await harness.waitForHomeReady(tester, userName: 'Taylor Swift');
      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-records',
        page: find.byType(WeightRecordsScreen),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WeightRecordsScreen),
          matching: find.textContaining('78.50 KG'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/weight-goal',
        destination: find.descendant(
          of: find.byType(WeightGoalScreen),
          matching: find.textContaining('75.00 KG'),
        ),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WeightGoalScreen),
          matching: find.text('Cut'),
        ),
      );
    }),
  );

  testWidgets(
    'exercises Phase 1 weight records and weight goals CRUD, pre-fill, modal edit, and history',
    (tester) => runIsolatedHostE2e(tester, (harness, testDatabase) async {
      await tester.runAsync(() async {
        await harness.seedOnboardedUser(name: 'Taylor Swift');
      });

      await harness.launch(tester);
      await harness.waitForHomeReady(tester, userName: 'Taylor Swift');

      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-records',
        page: find.byType(WeightRecordsScreen),
      );
      await harness.pumpUntilFound(tester, find.text('No weight records'));

      await tester.tap(find.byKey(const ValueKey('weight-record-add')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateWeightRecordModal),
      );
      expect(find.text('0.00'), findsNothing);
      await _enterField(tester, 'Weight', '82.50');
      await _enterField(tester, 'Body Fat Percentage', '18.50');
      await tester.tap(find.text('LOG WEIGHT'));
      await harness.pumpUntilFound(tester, find.text('82.50 KG'));
      expect(find.text('18.50%'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('weight-record-add')));
      await harness.pumpUntilFound(
        tester,
        find.byType(CreateWeightRecordModal),
      );
      expect(find.text('82.50'), findsOneWidget);
      await _enterField(tester, 'Weight', '81.25');
      await _enterField(tester, 'Body Fat Percentage', '17.50');
      await tester.tap(find.text('LOG WEIGHT'));
      await harness.pumpUntilFound(tester, find.text('81.25 KG'));

      await tester.tap(find.byType(AppIconsSwitch));
      await tester.pumpAndSettle();
      await harness.pumpUntilFound(tester, find.text('82.50 KG'));
      expect(find.text('81.25 KG'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('latest-weight-record-edit')));
      await harness.pumpUntilFound(tester, find.byType(EditWeightRecordModal));
      await _enterField(tester, 'Weight', '80.75');
      await tester.tap(find.text('UPDATE WEIGHT RECORD'));
      await harness.pumpUntilFound(tester, find.text('80.75 KG'));

      await tester.tap(
        find.byKey(const ValueKey('latest-weight-record-delete')),
      );
      await harness.pumpUntilFound(tester, find.text('DELETE WEIGHT RECORD'));
      await tester.tap(find.text('DELETE'));
      await harness.pumpUntilFound(tester, find.text('82.50 KG'));

      await harness.goAndWait(
        tester,
        location: '/weight-goal',
        destination: find.byType(WeightGoalScreen),
      );
      await harness.pumpUntilFound(tester, find.text('No weight goals'));

      await tester.tap(find.byKey(const ValueKey('weight-goal-add')));
      await harness.pumpUntilFound(tester, find.byType(CreateWeightGoalModal));
      expect(find.text('0.00'), findsNothing);
      await _enterField(tester, 'Weight', '75.00');
      await _enterField(tester, 'Body Fat Percentage', '14.50');
      await tester.tap(find.text('CREATE WEIGHT GOAL'));
      await harness.pumpUntilFound(tester, find.text('75.00 KG'));
      expect(find.text('14.50%'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('active-weight-goal-edit')));
      await harness.pumpUntilFound(tester, find.byType(EditWeightGoalModal));
      await _enterField(tester, 'Weight', '76.00');
      await _enterField(tester, 'Body Fat Percentage', '14.00');
      await tester.tap(find.text('UPDATE WEIGHT GOAL'));
      await harness.pumpUntilFound(tester, find.text('76.00 KG'));
      expect(find.text('14.00%'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('weight-goal-add')));
      await harness.pumpUntilFound(tester, find.byType(CreateWeightGoalModal));
      await _enterField(tester, 'Weight', '74.00');
      await _enterField(tester, 'Body Fat Percentage', '13.50');
      await tester.tap(find.text('CREATE WEIGHT GOAL'));
      await harness.pumpUntilFound(tester, find.text('74.00 KG'));
      expect(find.text('13.50%'), findsOneWidget);
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WeightGoalCard),
          matching: find.text('76.00 KG'),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(WeightGoalCard),
          matching: find.text('14.00%'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('active-weight-goal-delete')));
      await harness.pumpUntilFound(tester, find.text('DELETE WEIGHT GOAL'));
      await tester.tap(find.text('DELETE'));
      await harness.pumpUntilFound(tester, find.text('No weight goals'));
    }),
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
