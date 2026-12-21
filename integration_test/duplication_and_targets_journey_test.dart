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
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets('duplicates starter workout and plan and opens targets screen', (
    tester,
  ) async {
    addTearDown(() => harness.dispose(tester));
    await harness.launchFresh(tester);
    await harness.onboard(
      tester,
      name: 'Duplicate Targets Journey',
      preloadWorkouts: true,
    );

    final db = await DatabaseHelper().db;
    final workouts = await db.query(Workout.table, limit: 1);
    expect(workouts, isNotEmpty);
    final sourceWorkoutId = workouts.first['id'] as int;

    final plans = await db.query(WorkoutPlan.table, limit: 1);
    expect(plans, isNotEmpty);
    final sourcePlanId = plans.first['id'] as int;

    final dupWorkout = await WorkoutRepository.create().duplicateWorkout(
      sourceWorkoutId,
    );
    expect(dupWorkout.isOk(), isTrue);

    final dupPlan = await WorkoutPlanRepository.create().duplicateWorkoutPlan(
      sourcePlanId,
    );
    expect(dupPlan.isOk(), isTrue);

    await harness.goAndWait(
      tester,
      location: '/workouts/${dupWorkout.value.id}',
      destination: find.text('Workout Structure'),
    );
    await harness.goAndWait(
      tester,
      location: '/workouts/${dupWorkout.value.id}/targets',
      destination: find.textContaining('Targets'),
    );
    await harness.goAndWait(
      tester,
      location: '/workout-plans/${dupPlan.value.id}',
      destination: find.text('Weekly Breakdown'),
    );
  });
}
