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
import 'package:myfitnesstale/src/data/models/sqlite/daily_nutrition_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/day_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_item_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/meal_log_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/week_macro_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_set_model.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipment_details_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_tracker_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_targets_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/details/workout_set_card.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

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
    final db = await testDatabase.db;
    await db.transaction((txn) async {
      await txn.delete(MealLogItem.table);
      await txn.delete(MealLog.table);
      await txn.delete(DailyNutritionLog.table);
      await txn.delete(DayMacroGoal.table);
      await txn.delete(WeekMacroGoal.table);
    });
    await testDatabase.clearWorkoutPlanTables();
    await testDatabase.clearOnboardingTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  Future<({int equipmentId, int workoutId})> seedStressData() async {
    final db = await testDatabase.db;
    final equipmentId = await db.insert(
      Equipment.table,
      Equipment.create(name: 'Stress Rack').toMap(),
    );

    final exerciseIds = <int>[];
    for (var i = 0; i < 40; i++) {
      final exId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(name: 'Stress Lift $i'),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.triceps},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      exerciseIds.add(exId);
      await db.insert(
        ExerciseEquipment.table,
        ExerciseEquipment.create(
          equipmentId: equipmentId,
          exerciseId: exId,
        ).toMap(),
      );
    }

    final workoutId = await db.insert(
      Workout.table,
      Workout.create(
        name: 'Stress 40-Set Workout',
        difficulty: Difficulty.advanced,
        totalSets: 120,
        totalReps: 1200,
      ).toMap(),
    );

    for (var i = 0; i < 40; i++) {
      final setId = await db.insert(
        WorkoutSet.table,
        WorkoutSet.create(
          position: i + 1,
          workoutId: workoutId,
          workoutVersion: 1,
          setType: WorkoutSetType.standard,
          minSets: 3,
          maxSets: 3,
          recommendedRestSecs: 90,
          totalExercises: 1,
          totalReps: 30,
        ).toMap(),
      );
      await db.insert(
        WorkoutSetExercise.table,
        WorkoutSetExercise.create(
          position: 1,
          workoutId: workoutId,
          workoutVersion: 1,
          workoutSetId: setId,
          exerciseId: exerciseIds[i],
          minReps: 10,
          maxReps: 10,
        ).toMap(),
      );
    }

    return (equipmentId: equipmentId, workoutId: workoutId);
  }

  testWidgets(
    'stress workout duplication and large detail/target/equipment screens',
    (tester) async {
      final seeded = (await tester.runAsync(() async {
        await harness.seedOnboardedUser(name: 'Perf E2E');
        final data = await seedStressData();

        final sw = Stopwatch()..start();
        final dup = await WorkoutRepository.create().duplicateWorkout(
          data.workoutId,
        );
        sw.stop();
        expect(dup.isOk(), isTrue);
        expect(sw.elapsedMilliseconds, lessThan(10000));

        final macroRepo = MacroTrackingRepository.create();
        expect(
          (await macroRepo.createMacroGoal(
            const WeekMacroGoalInput(
              name: 'Perf Goal',
              targetCalories: 2200,
              targetProtein: 160,
              targetCarbs: 250,
              targetFat: 60,
              targetWaterIntakeMl: Nullable(2500),
            ),
          )).isOk(),
          isTrue,
        );
        return data;
      }))!;
      final equipmentId = seeded.equipmentId;
      final workoutId = seeded.workoutId;

      await harness.launch(tester);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );

      await harness.goTo(
        tester,
        '/workouts/$workoutId',
        expected: find.byType(WorkoutDetailScreen),
      );
      await harness.pumpUntilFound(tester, find.byType(WorkoutSetCard));

      await harness.goTo(
        tester,
        '/workouts/$workoutId/targets',
        expected: find.byType(WorkoutTargetsScreen),
      );

      await harness.goTo(
        tester,
        '/equipments/$equipmentId',
        expected: find.byType(EquipmentDetailsScreen),
      );
      await harness.pumpUntilFound(tester, find.text('Stress Lift 0'));

      await harness.goTo(
        tester,
        '/macro-tracker',
        expected: find.byType(MacroTrackerScreen),
      );
      await harness.pumpUntilFound(tester, find.textContaining('2200 kcal'));
      await harness.disposeWidgetTree(tester);
    },
  );
}
