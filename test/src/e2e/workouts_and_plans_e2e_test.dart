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
import 'package:myfitnesstale/src/ui/workout_plans/screens/workout_plan_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_targets_screen.dart';

import '../../support/e2e_domain_fixtures.dart';
import '../../support/full_app_e2e_harness.dart';

void main() {
  testWidgets(
    'navigates duplicated workout, targets, and duplicated plan details',
    (tester) => runIsolatedHostE2e(tester, (harness, _) async {
      final ids = (await tester.runAsync(() async {
        await harness.seedOnboardedUser(
          name: 'Training E2E',
          createWorkouts: true,
        );
        return duplicateStarterWorkoutAndPlan();
      }))!;

      await harness.launch(tester);
      await harness.waitForHomeReady(tester, userName: 'Training E2E');

      await harness.goAndWait(
        tester,
        location: '/workouts/${ids.sourceWorkoutId}',
        destination: find.textContaining(ids.sourceWorkoutName.toUpperCase()),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WorkoutDetailScreen),
          matching: find.text(ids.firstExerciseName),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/workouts/${ids.sourceWorkoutId}/targets',
        destination: find.textContaining(
          '${ids.sourceWorkoutName.toUpperCase()} TARGETS',
        ),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WorkoutTargetsScreen),
          matching: find.text(ids.firstExerciseName),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/workouts/${ids.duplicatedWorkoutId}',
        destination: find.textContaining(
          ids.duplicatedWorkoutName.toUpperCase(),
        ),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WorkoutDetailScreen),
          matching: find.text(ids.firstExerciseName),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/workout-plans/${ids.duplicatedPlanId}',
        destination: find.textContaining(ids.duplicatedPlanName.toUpperCase()),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WorkoutPlanDetailScreen),
          matching: find.text('Weekly Breakdown'),
        ),
      );
    }),
  );
}
