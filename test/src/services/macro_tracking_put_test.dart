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
import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/strength_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_portion_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_item_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/inputs/weight_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/weight/weight_record_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/foods/view_models/food_cubit.dart';
import 'package:myfitnesstale/src/ui/weight/view_models/weight_record_cubit.dart';
import 'package:myfitnesstale/src/utils/errors.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

void main() {
  final database = TestDatabase();
  setUpAll(database.initialize);
  tearDownAll(database.destroy);

  const foodInput = FoodInput(
    name: 'Oats',
    category: FoodCategory.grainsAndCereals,
    servingSizeBaseGrams: 100,
    caloriesBase: 400,
    proteinBase: 10,
    carbsBase: 60,
    fatBase: 8,
    portions: [],
  );

  test(
    'food Cubit keeps paging and clears nullable category filters',
    () async {
      await FoodRepository.create().createFood(foodInput);
      await FoodRepository.create().createFood(foodInput);
      final cubit = FoodCubit(foodRepository: FoodRepository.create());
      addTearDown(cubit.close);
      await cubit.getFoods(
        search: 'Oats',
        category: FoodCategory.grainsAndCereals,
        limit: 1,
      );
      expect(cubit.state.foods.length, 1);
      expect(cubit.state.foodPagination.limit, 1);
      await cubit.getFoods(
        search: 'Oats',
        category: FoodCategory.grainsAndCereals,
        limit: 1,
        offset: 1,
      );
      expect(cubit.state.foods.length, 2);
      expect(cubit.state.foodPagination.offset, 1);
      await cubit.getFoods(limit: 1);
      expect(cubit.state.foodPagination.category, isNull);
      expect(cubit.state.foodPagination.name, isEmpty);
      expect(cubit.state.foodPagination.offset, 0);
      expect(cubit.state.foods.length, 1);
    },
  );

  test(
    'strength-goal create and update share input and clear completion',
    () async {
      final db = await database.db;
      final exerciseId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(name: 'Bench press'),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      final service = ExerciseRecordRepository.create();
      final created = await service.createStrengthGoal(
        StrengthGoalInput(
          exerciseId: exerciseId,
          name: const Nullable('Completed goal'),
          targetReps: 5,
          targetWeight: 80000,
          targetMaxStrength: 90000,
          startDate: DateTime(2026, 10, 1),
          status: ProgressStatus.completed,
          completedAt: Nullable(DateTime(2026, 10, 2)),
        ),
      );
      expect(created.isOk(), isTrue);
      final other = await service.createStrengthGoal(
        StrengthGoalInput(
          exerciseId: exerciseId,
          name: const Nullable('Other active goal'),
          targetReps: 5,
          targetWeight: 81000,
          targetMaxStrength: 94000,
          startDate: DateTime(2026, 10, 3),
        ),
      );
      expect(other.isOk(), isTrue);
      final updated = await service.updateStrengthGoal(
        created.value.id,
        StrengthGoalInput(
          exerciseId: exerciseId,
          name: const Nullable('Reopened'),
          targetReps: 6,
          targetWeight: 82000,
          targetMaxStrength: 95000,
          startDate: DateTime(2026, 10, 3),
        ),
      );
      expect(updated.isOk(), isTrue);
      expect(updated.value.completedAt, isNull);
      expect(updated.value.targetWeight, 82000);
      expect(
        (await service.getStrengthGoal(other.value.id)).value.status,
        ProgressStatus.abandoned,
      );
      expect(
        (await service.getStrengthGoal(created.value.id)).value,
        updated.value,
      );

      final unnamed = await service.createStrengthGoal(
        StrengthGoalInput(
          exerciseId: exerciseId,
          targetReps: 3,
          targetWeight: 90000,
          targetMaxStrength: 100000,
          startDate: DateTime(2026, 10, 4),
        ),
      );
      expect(unnamed.isOk(), isTrue);
      expect(unnamed.value.name, isNull);

      final cleared = await service.updateStrengthGoal(
        created.value.id,
        StrengthGoalInput(
          exerciseId: exerciseId,
          name: const Nullable(null),
          targetReps: 6,
          targetWeight: 82000,
          targetMaxStrength: 95000,
          startDate: DateTime(2026, 10, 3),
        ),
      );
      expect(cleared.isOk(), isTrue);
      expect(cleared.value.name, isNull);
      expect(
        (await service.getStrengthGoal(created.value.id)).value.name,
        isNull,
      );
    },
  );

  test(
    'food PUT clears nullable fields and accepts immutable portions',
    () async {
      final service = FoodRepository.create();
      final created = await service.createFood(
        const FoodInput(
          name: 'Oats',
          category: FoodCategory.grainsAndCereals,
          brand: Nullable('Mill'),
          barcode: Nullable('123'),
          servingSizeBaseGrams: 100,
          caloriesBase: 400,
          proteinBase: 10,
          carbsBase: 60,
          fatBase: 8,
          sodiumBase: Nullable(5),
          portions: [
            FoodPortionInput(portionName: 'Z cup', gramWeight: 80),
            FoodPortionInput(portionName: 'A spoon', gramWeight: 10),
          ],
        ),
      );
      expect(created.isOk(), isTrue);
      const replacement = FoodInput(
        name: 'Oats edited',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 50,
        caloriesBase: 200,
        proteinBase: 5,
        carbsBase: 30,
        fatBase: 4,
        portions: [
          FoodPortionInput(portionName: 'Z cup', gramWeight: 80),
          FoodPortionInput(portionName: 'A spoon', gramWeight: 10),
        ],
      );
      final updated = await service.updateFood(created.value.id, replacement);
      expect(updated.isOk(), isTrue);
      expect(updated.value.brand, isNull);
      expect(updated.value.barcode, isNull);
      expect(updated.value.sodiumBase, isNull);
      expect(updated.value.servingSizeBaseGrams, 50);
      expect(replacement.portions.first.portionName, 'Z cup');
      expect(
        updated.value.portions.map((p) => p.id).toSet(),
        created.value.portions.map((p) => p.id).toSet(),
      );
    },
  );

  test('food PUT keeps portion IDs stable when editing weights or adding/removing portions', () async {
    final service = FoodRepository.create();
    final created = await service.createFood(
      const FoodInput(
        name: 'Granola',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 450,
        proteinBase: 10,
        carbsBase: 65,
        fatBase: 16,
        portions: [
          FoodPortionInput(portionName: 'Cup', gramWeight: 80),
          FoodPortionInput(portionName: 'Spoon', gramWeight: 15),
        ],
      ),
    );
    expect(created.isOk(), isTrue);
    final originalCup = created.value.portions.firstWhere(
      (p) => p.portionName == 'Cup',
    );
    final updated = await service.updateFood(
      created.value.id,
      const FoodInput(
        name: 'Granola',
        category: FoodCategory.grainsAndCereals,
        servingSizeBaseGrams: 100,
        caloriesBase: 450,
        proteinBase: 10,
        carbsBase: 65,
        fatBase: 16,
        portions: [
          FoodPortionInput(portionName: 'Cup', gramWeight: 100),
          FoodPortionInput(portionName: 'Bowl', gramWeight: 150),
        ],
      ),
    );
    expect(updated.isOk(), isTrue);
    final updatedCup = updated.value.portions.firstWhere(
      (p) => p.portionName == 'Cup',
    );
    expect(updatedCup.id, originalCup.id);
    expect(updatedCup.gramWeight, 100);
    expect(
      updated.value.portions.any((p) => p.portionName == 'Spoon'),
      isFalse,
    );
    expect(updated.value.portions.any((p) => p.portionName == 'Bowl'), isTrue);
  });

  test('concurrent food PUTs never merge stale portion lists', () async {
    final service = FoodRepository.create();
    final created = await service.createFood(
      const FoodInput(
        name: 'Yogurt',
        category: FoodCategory.dairyAndEggs,
        servingSizeBaseGrams: 100,
        caloriesBase: 100,
        proteinBase: 10,
        carbsBase: 5,
        fatBase: 3,
        portions: [FoodPortionInput(portionName: 'Original', gramWeight: 100)],
      ),
    );
    expect(created.isOk(), isTrue);

    final results = await Future.wait([
      service.updateFood(
        created.value.id,
        const FoodInput(
          name: 'Yogurt A',
          category: FoodCategory.dairyAndEggs,
          servingSizeBaseGrams: 100,
          caloriesBase: 110,
          proteinBase: 11,
          carbsBase: 5,
          fatBase: 3,
          portions: [FoodPortionInput(portionName: 'A', gramWeight: 120)],
        ),
      ),
      service.updateFood(
        created.value.id,
        const FoodInput(
          name: 'Yogurt B',
          category: FoodCategory.dairyAndEggs,
          servingSizeBaseGrams: 100,
          caloriesBase: 120,
          proteinBase: 12,
          carbsBase: 6,
          fatBase: 4,
          portions: [FoodPortionInput(portionName: 'B', gramWeight: 150)],
        ),
      ),
    ]);
    expect(results.every((r) => r.isOk()), isTrue);

    final fetched = await service.getFood(created.value.id);
    expect(fetched.isOk(), isTrue);
    final portionNames = fetched.value.portions
        .map((p) => p.portionName)
        .toList();
    expect(portionNames.length, 1);
    expect(portionNames.single, anyOf('A', 'B'));
    if (fetched.value.name == 'Yogurt A') {
      expect(portionNames.single, 'A');
      expect(fetched.value.portions.single.gramWeight, 120);
    } else {
      expect(fetched.value.name, 'Yogurt B');
      expect(portionNames.single, 'B');
      expect(fetched.value.portions.single.gramWeight, 150);
    }

    // Concurrent weight updates on a surviving portion keep a single stable ID.
    final survivingId = fetched.value.portions.single.id;
    final survivingName = fetched.value.portions.single.portionName;
    final weightResults = await Future.wait([
      service.updateFood(
        created.value.id,
        FoodInput(
          name: 'Yogurt W1',
          category: FoodCategory.dairyAndEggs,
          servingSizeBaseGrams: 100,
          caloriesBase: 110,
          proteinBase: 11,
          carbsBase: 5,
          fatBase: 3,
          portions: [
            FoodPortionInput(portionName: survivingName, gramWeight: 130),
          ],
        ),
      ),
      service.updateFood(
        created.value.id,
        FoodInput(
          name: 'Yogurt W2',
          category: FoodCategory.dairyAndEggs,
          servingSizeBaseGrams: 100,
          caloriesBase: 110,
          proteinBase: 11,
          carbsBase: 5,
          fatBase: 3,
          portions: [
            FoodPortionInput(portionName: survivingName, gramWeight: 180),
          ],
        ),
      ),
    ]);
    expect(weightResults.every((r) => r.isOk()), isTrue);
    final afterWeights = await service.getFood(created.value.id);
    expect(afterWeights.isOk(), isTrue);
    expect(afterWeights.value.portions.length, 1);
    expect(afterWeights.value.portions.single.id, survivingId);
    expect(afterWeights.value.portions.single.gramWeight, anyOf(130, 180));
  });

  test(
    'recipe PUT recalculates yield, clears fields, and rolls back failure',
    () async {
      final food = (await FoodRepository.create().createFood(
        const FoodInput(
          name: 'Fortified oats',
          category: FoodCategory.grainsAndCereals,
          servingSizeBaseGrams: 100,
          caloriesBase: 400,
          proteinBase: 10,
          carbsBase: 60,
          fatBase: 8,
          micros: Nullable(Micronutrients(potassiumMg: 100)),
          portions: [],
        ),
      )).value;
      final service = RecipeRepository.create();
      final created = await service.createRecipe(
        RecipeInput(
          name: 'Porridge',
          description: const Nullable('Original'),
          servingsYield: 1,
          items: [RecipeItemInput(foodId: food.id, amount: 100)],
        ),
      );
      final replaced = await service.updateRecipe(
        created.value.id,
        RecipeInput(
          name: 'Two servings',
          servingsYield: 2,
          items: [RecipeItemInput(foodId: food.id, amount: 100)],
        ),
      );
      expect(replaced.isOk(), isTrue);
      expect(replaced.value.description, isNull);
      expect(replaced.value.servingCalories, 200);
      final failure = await service.updateRecipe(
        created.value.id,
        const RecipeInput(
          name: 'Invalid',
          servingsYield: 1,
          items: [RecipeItemInput(foodId: -1, amount: 100)],
        ),
      );
      expect(failure.error.type, SingleErrorTypes.notFound);
      final afterFailure = (await service.getRecipe(created.value.id)).value;
      expect(afterFailure, replaced.value);
      final empty = await service.updateRecipe(
        created.value.id,
        const RecipeInput(name: 'Empty', servingsYield: 1, items: []),
      );
      expect(empty.value.servingCalories, 0);
      expect(empty.value.servingMicros, isNull);
      expect(empty.value.items, isEmpty);
    },
  );

  test(
    'macro-goal PUT clears water and preserves a single active goal',
    () async {
      final service = MacroTrackingRepository.create();
      final first = (await service.createMacroGoal(
        const WeekMacroGoalInput(
          name: 'First',
          targetCalories: 2000,
          targetProtein: 100,
          targetCarbs: 200,
          targetFat: 60,
          phase: WeightGoalPhase.maintain,
          targetWaterIntakeMl: Nullable(2500),
        ),
      )).value;
      final second = (await service.createMacroGoal(
        const WeekMacroGoalInput(
          name: 'Second',
          targetCalories: 2200,
          targetProtein: 110,
          targetCarbs: 220,
          targetFat: 65,
          phase: WeightGoalPhase.bulk,
        ),
      )).value;
      final updated = await service.updateMacroGoal(
        first.id,
        const WeekMacroGoalInput(
          name: 'First edited',
          targetCalories: 1800,
          targetProtein: 120,
          targetCarbs: 150,
          targetFat: 60,
          phase: WeightGoalPhase.cut,
        ),
      );
      expect(updated.value.targetWaterIntakeMl, isNull);
      expect((await service.getActiveMacroGoal()).value.id, first.id);
      final all = (await service.getMacroGoals()).value.data;
      expect(all.singleWhere((goal) => goal.id == second.id).isActive, isFalse);
    },
  );

  test(
    'weight-goal and weight-record PUT share inputs and clear nullable fields',
    () async {
      final service = WeightRecordRepository.create();
      final createdGoal = await service.createWeightGoal(
        WeightGoalInput(
          targetWeight: 75000,
          targetFatPercentage: const Nullable(1500),
          startDate: DateTime(2026, 10, 1),
          phase: WeightGoalPhase.cut,
          status: ProgressStatus.completed,
          completedAt: Nullable(DateTime(2026, 10, 2)),
        ),
      );
      expect(createdGoal.isOk(), isTrue);

      final activeGoal = await service.createWeightGoal(
        WeightGoalInput(
          targetWeight: 78000,
          startDate: DateTime(2026, 10, 3),
          phase: WeightGoalPhase.maintain,
        ),
      );
      expect(activeGoal.isOk(), isTrue);

      final updatedGoal = await service.updateWeightGoal(
        createdGoal.value.id,
        WeightGoalInput(
          targetWeight: 74000,
          startDate: DateTime(2026, 10, 4),
          phase: WeightGoalPhase.cut,
        ),
      );
      expect(updatedGoal.isOk(), isTrue);
      expect(updatedGoal.value.targetFatPercentage, isNull);
      expect(updatedGoal.value.completedAt, isNull);
      expect(updatedGoal.value.status, ProgressStatus.inProgress);
      expect(
        (await service.getWeightGoal(activeGoal.value.id)).value.status,
        ProgressStatus.abandoned,
      );

      final cubit = WeightRecordCubit(
        weightRecordRepository: WeightRecordRepository.create(),
      );
      addTearDown(cubit.close);
      await cubit.createWeightRecord(
        WeightRecordInput(
          weight: 81000,
          recordDate: DateTime(2026, 10, 5),
          fatPercentage: const Nullable(1750),
          pictureUri: const Nullable('file:///weight.jpg'),
        ),
      );
      final createdRecord = cubit.state.selectedWeightRecord!;
      expect(createdRecord.fatPercentage, 1750);
      expect(createdRecord.pictureUri, 'file:///weight.jpg');

      await cubit.updateWeightRecord(
        createdRecord.id,
        WeightRecordInput(weight: 80500, recordDate: DateTime(2026, 10, 6)),
      );
      final updatedRecord = cubit.state.selectedWeightRecord!;
      expect(updatedRecord.weight, 80500);
      expect(updatedRecord.fatPercentage, isNull);
      expect(updatedRecord.pictureUri, isNull);
      expect(
        (await service.getWeightRecord(createdRecord.id)).value,
        updatedRecord,
      );
    },
  );
}
