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
import 'package:myfitnesstale/src/data/models/sqlite/cardio_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/strength_goal_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/strength_goal_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipment_details_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/equipments_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_goals_list_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercise_progress_screen.dart';
import 'package:myfitnesstale/src/ui/exercises/screens/exercises_list_screen.dart';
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
      await txn.delete(ExerciseRecord.table);
      await txn.delete(StrengthGoal.table);
      await txn.delete(CardioGoal.table);
    });
    await testDatabase.clearOnboardingTables();
  });

  tearDownAll(() async {
    await testDatabase.destroy();
  });

  testWidgets('navigates equipment, exercises, goals, and progress flows', (
    tester,
  ) async {
    final seeded = (await tester.runAsync(() async {
      await harness.seedOnboardedUser(name: 'Gym E2E');

      final exerciseRepo = ExerciseRepository.create();
      final recordRepo = ExerciseRecordRepository.create();

      final eqResult = await exerciseRepo.createEquipments(['E2E Kettlebell']);
      expect(eqResult.isOk(), isTrue);
      final eqId = eqResult.value.first.id;

      final strengthResult = await exerciseRepo.createExercises([
        ExerciseInput(
          name: 'E2E Kettlebell Press',
          difficulty: const Nullable(Difficulty.intermediate),
          equipmentIds: {eqId},
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(
              primary: {Muscle.frontDelts},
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
          name: 'E2E Assault Bike',
          difficulty: Nullable(Difficulty.intermediate),
          details: CardioExerciseDetails(
            defaultMode: CardioBaseMode.time,
            unitType: CardioUnitType.distance,
            unit: 'km',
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
            targetWeight: 32000,
            targetReps: 8,
            targetMaxStrength: 40000,
            startDate: startDate,
            name: const Nullable('Press 32kg'),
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
            targetDurationSecs: 600,
            startDate: startDate,
            name: const Nullable('Bike 10 min'),
          ),
        )).isOk(),
        isTrue,
      );
      expect(
        (await recordRepo.createExerciseRecord(
          ExerciseRecordInput(
            exerciseId: strengthId,
            weight: 28000,
            reps: 8,
            recordDate: recordDate,
          ),
        )).isOk(),
        isTrue,
      );
      return eqId;
    }))!;
    final eqId = seeded;

    await harness.launch(tester);
    await harness.pumpUntilFound(
      tester,
      find.textContaining('Welcome back Gym E2E!'),
    );

    await harness.openQuickAction(
      tester,
      category: 'exercises',
      destination: 'equipments',
      expectedDestination: find.byType(EquipmentsListScreen),
    );
    await harness.goTo(
      tester,
      '/equipments/$eqId',
      expected: find.byType(EquipmentDetailsScreen),
    );
    await harness.pumpUntilFound(
      tester,
      find.textContaining('E2E Kettlebell Press'),
    );

    await harness.goTo(
      tester,
      '/exercises',
      expected: find.byType(ExercisesListScreen),
    );
    await harness.goTo(
      tester,
      '/exercise-goals',
      expected: find.byType(ExerciseGoalsListScreen),
    );
    await harness.pumpUntilFound(tester, find.text('Press 32kg'));

    await harness.goTo(
      tester,
      '/exercise-goals?type=cardio',
      expected: find.byType(ExerciseGoalsListScreen),
    );
    await harness.pumpUntilFound(tester, find.text('Bike 10 min'));

    await harness.goTo(
      tester,
      '/exercises/progress',
      expected: find.byType(ExerciseProgressScreen),
    );
    await harness.pumpUntilFound(
      tester,
      find.textContaining('E2E Kettlebell Press'),
    );
    await harness.disposeWidgetTree(tester);
  });
}
