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
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/strength_goal_input.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'creates strength and cardio goals and displays exercise progress',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Goals Progress Journey',
        preloadWorkouts: false,
      );

      final exerciseRepo = ExerciseRepository.create();
      final recordRepo = ExerciseRecordRepository.create();

      final strengthResult = await exerciseRepo.createExercises([
        const ExerciseInput(
          name: 'Journey Bench Goal',
          difficulty: Nullable(Difficulty.intermediate),
          details: StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(
              primary: {Muscle.chest},
              secondary: {Muscle.triceps},
            ),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        ),
      ]);
      expect(strengthResult.isOk(), isTrue);
      final strengthId = strengthResult.value.first.id;

      final cardioResult = await exerciseRepo.createExercises([
        const ExerciseInput(
          name: 'Journey Row Goal',
          difficulty: Nullable(Difficulty.intermediate),
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'm',
          ),
        ),
      ]);
      expect(cardioResult.isOk(), isTrue);
      final cardioId = cardioResult.value.first.id;

      final now = DateTime.now();
      final startDate = now.subtract(const Duration(days: 20));
      final recordDate = now.subtract(const Duration(days: 1));

      expect(
        (await recordRepo.createStrengthGoal(
          StrengthGoalInput(
            exerciseId: strengthId,
            targetWeight: 100000,
            targetReps: 5,
            targetMaxStrength: 116667,
            startDate: startDate,
            name: const Nullable('Bench 100kg'),
          ),
        )).isOk(),
        isTrue,
      );
      expect(
        (await recordRepo.createCardioGoal(
          CardioGoalInput(
            exerciseId: cardioId,
            mode: CardioBaseMode.time,
            targetQuantity: 0,
            targetDurationSecs: 300,
            startDate: startDate,
            name: const Nullable('Row 5 min'),
          ),
        )).isOk(),
        isTrue,
      );
      expect(
        (await recordRepo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: strengthId,
            weight: 100000,
            reps: 5,
            recordDate: recordDate,
          ),
        )).isOk(),
        isTrue,
      );

      final db = await DatabaseHelper().db;
      expect(await db.query(StrengthGoal.table), isNotEmpty);
      expect(await db.query(CardioGoal.table), isNotEmpty);

      await harness.goAndWait(
        tester,
        location: '/exercise-goals',
        destination: find.text('Bench 100kg'),
      );
      await harness.goAndWait(
        tester,
        location: '/exercise-goals?type=cardio',
        destination: find.text('Row 5 min'),
      );
      await harness.goAndWait(
        tester,
        location: '/exercises/progress',
        destination: find.textContaining('Journey Bench Goal'),
      );
    },
  );
}
