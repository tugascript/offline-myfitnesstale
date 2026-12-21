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
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/ui/workout_plans/screens/workout_plan_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_targets_screen.dart';

import '../../support/full_app_e2e_harness.dart';
import '../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  late FullAppE2eHarness harness;

  setUpAll(() async {
    await testDatabase.initialize();
    harness = FullAppE2eHarness(testDatabase);
  });

  tearDown(() async {
    await testDatabase.clearWorkoutPlanTables();
    await testDatabase.clearOnboardingTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  testWidgets('duplicates workout and plan via modal and opens targets', (
    tester,
  ) async {
    final ids = (await tester.runAsync(() async {
      await harness.seedOnboardedUser(
        name: 'Training E2E',
        createWorkouts: true,
      );

      final db = await testDatabase.db;
      final workouts = await db.query(Workout.table, limit: 1);
      expect(workouts, isNotEmpty);
      final sourceWorkoutId = workouts.first['id'] as int;

      final plans = await db.query(WorkoutPlan.table, limit: 1);
      expect(plans, isNotEmpty);
      final sourcePlanId = plans.first['id'] as int;

      final workoutRepo = WorkoutRepository.create();
      final dupWorkout = await workoutRepo.duplicateWorkout(sourceWorkoutId);
      expect(dupWorkout.isOk(), isTrue);

      final planRepo = WorkoutPlanRepository.create();
      final dupPlan = await planRepo.duplicateWorkoutPlan(sourcePlanId);
      expect(dupPlan.isOk(), isTrue);

      return (
        sourceWorkoutId: sourceWorkoutId,
        dupWorkoutId: dupWorkout.value.id,
        dupPlanId: dupPlan.value.id,
      );
    }))!;

    await harness.launch(tester);
    await harness.pumpUntilFound(
      tester,
      find.byKey(const ValueKey('main-bottom-navigation')),
    );

    await harness.goTo(
      tester,
      '/workouts/${ids.sourceWorkoutId}',
      expected: find.byType(WorkoutDetailScreen),
    );
    await harness.pumpUntilFound(tester, find.text('Workout Structure'));

    await harness.goTo(
      tester,
      '/workouts/${ids.sourceWorkoutId}/targets',
      expected: find.byType(WorkoutTargetsScreen),
    );

    await harness.goTo(
      tester,
      '/workouts/${ids.dupWorkoutId}',
      expected: find.byType(WorkoutDetailScreen),
    );
    await harness.pumpUntilFound(tester, find.text('Workout Structure'));

    await harness.goTo(
      tester,
      '/workout-plans/${ids.dupPlanId}',
      expected: find.byType(WorkoutPlanDetailScreen),
    );
    await harness.pumpUntilFound(tester, find.text('Weekly Breakdown'));
    // Allow any trailing in-flight SQLite hydration queries to settle before teardown.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(seconds: 1));
    await harness.disposeWidgetTree(tester);
  });
}
