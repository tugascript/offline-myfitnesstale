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
import 'package:myfitnesstale/src/ui/workout_plans/screens/workout_plan_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_targets_screen.dart';

import '../test/support/e2e_domain_fixtures.dart';
import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets('opens duplicated starter workout, targets, and plan details', (
    tester,
  ) async {
    addTearDown(() => harness.dispose(tester));
    await harness.launchFresh(tester);
    await harness.onboard(
      tester,
      name: 'Duplicate Targets Journey',
      preloadWorkouts: true,
    );

    final data = await duplicateStarterWorkoutAndPlan();

    await harness.goAndWait(
      tester,
      location: '/workouts/${data.duplicatedWorkoutId}',
      destination: find.textContaining(
        data.duplicatedWorkoutName.toUpperCase(),
      ),
    );
    await harness.pumpUntilFound(
      tester,
      find.descendant(
        of: find.byType(WorkoutDetailScreen),
        matching: find.text(data.firstExerciseName),
      ),
    );

    await harness.goAndWait(
      tester,
      location: '/workouts/${data.duplicatedWorkoutId}/targets',
      destination: find.textContaining(
        '${data.duplicatedWorkoutName.toUpperCase()} TARGETS',
      ),
    );
    await harness.pumpUntilFound(
      tester,
      find.descendant(
        of: find.byType(WorkoutTargetsScreen),
        matching: find.text(data.firstExerciseName),
      ),
    );

    await harness.goAndWait(
      tester,
      location: '/workout-plans/${data.duplicatedPlanId}',
      destination: find.textContaining(data.duplicatedPlanName.toUpperCase()),
    );
    await harness.pumpUntilFound(
      tester,
      find.descendant(
        of: find.byType(WorkoutPlanDetailScreen),
        matching: find.text('Weekly Breakdown'),
      ),
    );
  });
}
