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
import 'package:myfitnesstale/src/ui/exercises/screens/equipment_details_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipments_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_goals_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_progress_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercises_list_screen.dart';

import '../../support/e2e_domain_fixtures.dart';
import '../../support/full_app_e2e_harness.dart';

void main() {
  testWidgets(
    'navigates equipment, exercises, goals, and progress flows',
    (tester) => runIsolatedHostE2e(tester, (harness, _) async {
      final seeded = (await tester.runAsync(() async {
        await harness.seedOnboardedUser(name: 'Gym E2E');
        return seedExerciseGoals(
          equipmentName: 'A1 E2E Kettlebell',
          // Prefixed so it sorts onto page 1 (limit: 20) of ExercisesListScreen.
          strengthExerciseName: 'A1 E2E Kettlebell Press',
          cardioExerciseName: 'E2E Assault Bike',
          strengthGoalName: 'KB Press Goal',
          cardioGoalName: 'Bike Goal',
          targetWeightGrams: 32000,
          targetReps: 8,
          targetMaxStrengthGrams: 40000,
          targetDurationSecs: 600,
          cardioUnit: 'km',
          // Below target so KB Press Goal stays active instead of auto-completing.
          recordedWeightGrams: 28000,
          recordedReps: 8,
        );
      }))!;

      await harness.launch(tester);
      await harness.waitForHomeReady(tester, userName: 'Gym E2E');

      await harness.goAndWait(
        tester,
        location: '/equipments',
        destination: find.descendant(
          of: find.byType(EquipmentsListScreen),
          matching: find.text('A1 E2E Kettlebell'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/equipments/${seeded.equipmentId}',
        destination: find.descendant(
          of: find.byType(EquipmentDetailsScreen),
          matching: find.text('A1 E2E Kettlebell Press'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/exercises',
        destination: find.descendant(
          of: find.byType(ExercisesListScreen),
          matching: find.text('A1 E2E Kettlebell Press'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/exercise-goals',
        destination: find.descendant(
          of: find.byType(ExerciseGoalsListScreen),
          matching: find.textContaining('KB Press Goal'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/exercise-goals?type=cardio',
        destination: find.descendant(
          of: find.byType(ExerciseGoalsListScreen),
          matching: find.textContaining('Bike Goal'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/exercises/progress',
        destination: find.descendant(
          of: find.byType(ExerciseProgressScreen),
          matching: find.textContaining('A1 E2E Kettlebell Press'),
        ),
      );
    }),
  );
}
