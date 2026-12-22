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
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/equipment_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/exercises/view_models/exercise_cubit.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../../support/test_database.dart';

void main() {
  final testDatabase = TestDatabase();
  final repo = ExerciseRepository.create();

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  test('duplicateExercise clones strength and cardio exercises with equipment and resolves name collisions', () async {
    final equipmentResult = await repo.createEquipment(
      const EquipmentInput(name: 'Dup Barbell', rarity: EquipmentRarity.rare),
    );
    expect(equipmentResult.isOk(), isTrue);
    final equipmentId = equipmentResult.value.id;

    final strengthResult = await repo.createExercise(
      ExerciseInput(
        name: 'Dup Press',
        description: const Nullable('Strength press'),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(
            primary: {Muscle.chest},
            secondary: {Muscle.triceps},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        equipmentIds: {equipmentId},
        difficulty: const Nullable(Difficulty.intermediate),
        isFavorite: true,
      ),
      CreatedBy.system,
    );
    expect(strengthResult.isOk(), isTrue);
    final strengthSource = strengthResult.value;

    final copy1 = await repo.duplicateExercise(strengthSource.id);
    expect(copy1.isOk(), isTrue);
    expect(copy1.value.id, isNot(strengthSource.id));
    expect(copy1.value.name, '(Duplicated) Dup Press');
    expect(copy1.value.isFavorite, isFalse);
    expect(copy1.value.createdBy, CreatedBy.user);
    expect(copy1.value.equipments?.map((e) => e.id).toList(), [equipmentId]);
    final copy1Details = copy1.value.details as StrengthExerciseDetails;
    expect(copy1Details.muscleGroup, MuscleGroup.push);
    expect(copy1Details.muscles.primary, {Muscle.chest});
    expect(copy1Details.muscles.secondary, {Muscle.triceps});

    final copy2 = await repo.duplicateExercise(strengthSource.id);
    expect(copy2.isOk(), isTrue);
    expect(copy2.value.name, '(Duplicated 2) Dup Press');

    final customNamed = await repo.duplicateExercise(
      strengthSource.id,
      name: 'Custom Dup Press',
    );
    expect(customNamed.isOk(), isTrue);
    expect(customNamed.value.name, 'Custom Dup Press');

    final cardioResult = await repo.createExercise(
      const ExerciseInput(
        name: 'Dup Row',
        description: Nullable('Cardio row'),
        details: CardioExerciseDetails(
          defaultMode: CardioBaseMode.units,
          unitType: CardioUnitType.action,
          unit: 'strokes',
        ),
        equipmentIds: {},
        difficulty: Nullable(Difficulty.beginner),
        isFavorite: true,
      ),
    );
    expect(cardioResult.isOk(), isTrue);
    final cardioCopy = await repo.duplicateExercise(cardioResult.value.id);
    expect(cardioCopy.isOk(), isTrue);
    expect(cardioCopy.value.name, '(Duplicated) Dup Row');
    expect(cardioCopy.value.isFavorite, isFalse);
    expect(
      cardioCopy.value.details,
      const CardioExerciseDetails(
        defaultMode: CardioBaseMode.units,
        unitType: CardioUnitType.action,
        unit: 'strokes',
      ),
    );
  });

  test('ExerciseCubit mutations return typed outcomes for create, update, duplicate, and delete', () async {
    final cubit = ExerciseCubit(exerciseRepository: repo);
    addTearDown(cubit.close);

    final created = await cubit.createExercise(
      const ExerciseInput(
        name: 'Cubit Exercise',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.pull,
          muscles: TargetMuscles(primary: {Muscle.lats}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        equipmentIds: {},
        difficulty: Nullable(Difficulty.beginner),
        isFavorite: false,
      ),
    );
    expect(created, isNotNull);
    expect(created!.name, 'Cubit Exercise');

    final updated = await cubit.updateExercise(
      created.id,
      const ExerciseInput(
        name: 'Cubit Exercise Updated',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.pull,
          muscles: TargetMuscles(primary: {Muscle.lats}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
        equipmentIds: {},
        difficulty: Nullable(Difficulty.intermediate),
        isFavorite: true,
      ),
    );
    expect(updated, isTrue);

    final dupOutcome = await cubit.duplicateExercise(created.id);
    expect(dupOutcome.value, isNotNull);
    expect(dupOutcome.errorMessage, isNull);
    expect(dupOutcome.value!.name, '(Duplicated) Cubit Exercise Updated');

    final deletedDup = await cubit.deleteExercise(dupOutcome.value!.id);
    expect(deletedDup, isTrue);

    final deletedMissing = await cubit.deleteExercise(999999);
    expect(deletedMissing, isFalse);

    final equipResult = await repo.createEquipment(
      const EquipmentInput(name: 'Cubit Equip'),
    );
    expect(equipResult.isOk(), isTrue);
    final deletedEquip = await cubit.deleteEquipment(equipResult.value.id);
    expect(deletedEquip, isTrue);

    final deletedEquipMissing = await cubit.deleteEquipment(999999);
    expect(deletedEquipMissing, isFalse);
  });
}
