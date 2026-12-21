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
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_goals_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_progress_screen.dart';

import '../test/support/e2e_domain_fixtures.dart';
import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'persists strength and cardio goals across restart and displays progress',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Goals Progress Journey',
        preloadWorkouts: false,
      );

      await seedExerciseGoals(
        strengthExerciseName: 'Journey Bench Goal',
        cardioExerciseName: 'Journey Row Goal',
        strengthGoalName: 'Bench 100kg',
        cardioGoalName: 'Row 5 min',
        targetWeightGrams: 100000,
        targetReps: 5,
        targetMaxStrengthGrams: 116667,
        targetDurationSecs: 300,
        cardioUnit: 'm',
        // Below target so the strength goal stays active instead of auto-completing.
        recordedWeightGrams: 90000,
        recordedReps: 5,
      );

      await harness.goAndWait(
        tester,
        location: '/exercise-goals',
        destination: find.descendant(
          of: find.byType(ExerciseGoalsListScreen),
          matching: find.textContaining('Bench 100kg'),
        ),
      );
      await harness.goAndWait(
        tester,
        location: '/exercise-goals?type=cardio',
        destination: find.descendant(
          of: find.byType(ExerciseGoalsListScreen),
          matching: find.textContaining('Row 5 min'),
        ),
      );

      await harness.restartPreservingData(tester);
      await harness.waitForHomeReady(
        tester,
        userName: 'Goals Progress Journey',
      );
      final db = await DatabaseHelper().db;
      expect(await db.query(StrengthGoal.table), isNotEmpty);
      expect(await db.query(CardioGoal.table), isNotEmpty);

      await harness.goAndWait(
        tester,
        location: '/exercise-goals',
        destination: find.descendant(
          of: find.byType(ExerciseGoalsListScreen),
          matching: find.textContaining('Bench 100kg'),
        ),
      );
      await harness.goAndWait(
        tester,
        location: '/exercises/progress',
        destination: find.descendant(
          of: find.byType(ExerciseProgressScreen),
          matching: find.textContaining('Journey Bench Goal'),
        ),
      );
    },
  );
}
