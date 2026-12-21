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
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_registration_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipment_details_screen.dart';
import 'package:myfitnesstale/src/ui/macros/screens/macro_tracker_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_detail_screen.dart';
import 'package:myfitnesstale/src/ui/workouts/screens/workout_targets_screen.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/e2e_domain_fixtures.dart';
import '../../support/full_app_e2e_harness.dart';

void main() {
  Future<({int equipmentId, int workoutId})> seedStressData() async {
    final exerciseRepo = ExerciseRepository.create();
    final eqResult = await exerciseRepo.createEquipments(['Stress Rack']);
    expect(
      eqResult.isOk(),
      isTrue,
      reason: eqResult.isErr() ? eqResult.error.description : null,
    );
    final equipmentId = eqResult.value.first.id;

    final exercisesResult = await exerciseRepo.createExercises([
      for (var i = 0; i < 40; i++)
        ExerciseInput(
          name: 'Stress Lift $i',
          difficulty: const Nullable(Difficulty.intermediate),
          equipmentIds: {equipmentId},
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(
              primary: {Muscle.chest},
              secondary: {Muscle.triceps},
            ),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
    ]);
    expect(
      exercisesResult.isOk(),
      isTrue,
      reason: exercisesResult.isErr()
          ? exercisesResult.error.description
          : null,
    );
    final exercises = exercisesResult.value;

    final workoutResult = await WorkoutRepository.create().createWorkouts([
      WorkoutRegistrationInput(
        name: 'Stress 40-Set Workout',
        description: '40-set stress workload',
        difficulty: Difficulty.advanced,
        sets: [
          for (final ex in exercises)
            WorkoutSetRegistrationInput(
              setType: WorkoutSetType.standard,
              minSets: 3,
              maxSets: 3,
              recommendedRestSecs: 90,
              exercises: [
                WorkoutSetExerciseRegistrationInput(
                  exercise: ex,
                  minReps: 10,
                  maxReps: 10,
                ),
              ],
            ),
        ],
      ),
    ]);
    expect(
      workoutResult.isOk(),
      isTrue,
      reason: workoutResult.isErr() ? workoutResult.error.description : null,
    );
    return (equipmentId: equipmentId, workoutId: workoutResult.value.first.id);
  }

  testWidgets(
    'large-data smoke: duplicates 40-set workout and renders large detail, targets, equipment, and tracker screens',
    (tester) => runIsolatedHostE2e(tester, (harness, _) async {
      final seeded = (await tester.runAsync(() async {
        await harness.seedOnboardedUser(name: 'Perf E2E');
        final data = await seedStressData();

        final sw = Stopwatch()..start();
        final dup = await WorkoutRepository.create().duplicateWorkout(
          data.workoutId,
        );
        sw.stop();
        expect(
          dup.isOk(),
          isTrue,
          reason: dup.isErr() ? dup.error.description : null,
        );
        expect(dup.value.totalSets, 120);
        expect(dup.value.totalReps, 1200);
        expect(sw.elapsedMilliseconds, lessThan(10000));

        await seedMacroGoalAndQuickLog(
          goalName: 'Perf Goal',
          targetCalories: 2200,
          targetProtein: 160,
          targetCarbs: 250,
          targetFat: 60,
          targetWaterMl: 2500,
          quickFoodName: 'Perf Shake',
          logCalories: 350,
          logProtein: 30,
          logCarbs: 35,
          logFat: 8,
        );
        return data;
      }))!;

      await harness.launch(tester);
      await harness.waitForHomeReady(tester, userName: 'Perf E2E');

      await harness.goAndWait(
        tester,
        location: '/workouts/${seeded.workoutId}',
        destination: find.textContaining('STRESS 40-SET WORKOUT'),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WorkoutDetailScreen),
          matching: find.text('Stress Lift 0'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/workouts/${seeded.workoutId}/targets',
        destination: find.textContaining('STRESS 40-SET WORKOUT TARGETS'),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(WorkoutTargetsScreen),
          matching: find.text('Stress Lift 0'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/equipments/${seeded.equipmentId}',
        destination: find.textContaining('STRESS RACK'),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(EquipmentDetailsScreen),
          matching: find.text('Stress Lift 0'),
        ),
      );

      await harness.goAndWait(
        tester,
        location: '/macro-tracker',
        destination: find.descendant(
          of: find.byType(MacroTrackerScreen),
          matching: find.textContaining('350 / 2200 kcal'),
        ),
      );
      await harness.pumpUntilFound(
        tester,
        find.descendant(
          of: find.byType(MacroTrackerScreen),
          matching: find.textContaining('Perf Shake'),
        ),
      );
    }),
  );
}
