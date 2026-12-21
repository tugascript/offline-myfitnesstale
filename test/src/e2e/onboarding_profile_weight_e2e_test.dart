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
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/weight_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/home/screens/profile/profile_screen.dart';
import 'package:myfitnesstale/src/ui/weight/screens/weight_goals_screen.dart';
import 'package:myfitnesstale/src/ui/weight/screens/weight_records_screen.dart';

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
          matching: find.textContaining('78.50KG'),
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
}
