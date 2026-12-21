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
import 'package:myfitnesstale/src/data/models/sqlite/workout_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_plan_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/exercise_repository.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/cardio_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/exercise_record_input.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/inputs/strength_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/dtos/food_dto.dart';
import 'package:myfitnesstale/src/data/repositories/foods/food_repository.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_input.dart';
import 'package:myfitnesstale/src/data/repositories/foods/inputs/food_portion_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/quick_food_log_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/inputs/week_macro_goal_input.dart';
import 'package:myfitnesstale/src/data/repositories/macros/macro_tracking_repository.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/dtos/recipe_dto.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/inputs/recipe_item_input.dart';
import 'package:myfitnesstale/src/data/repositories/recipes/recipe_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

Future<({int? equipmentId, int strengthExerciseId, int cardioExerciseId})>
seedExerciseGoals({
  String? equipmentName,
  required String strengthExerciseName,
  required String cardioExerciseName,
  required String strengthGoalName,
  required String cardioGoalName,
  required int targetWeightGrams,
  required int targetReps,
  required int targetMaxStrengthGrams,
  required int targetDurationSecs,
  required String cardioUnit,
  required int recordedWeightGrams,
  required int recordedReps,
}) async {
  final exerciseRepo = ExerciseRepository.create();
  final recordRepo = ExerciseRecordRepository.create();

  int? equipmentId;
  if (equipmentName != null) {
    final eqResult = await exerciseRepo.createEquipments([equipmentName]);
    expect(eqResult.isOk(), isTrue);
    equipmentId = eqResult.value.first.id;
  }

  final strengthResult = await exerciseRepo.createExercises([
    ExerciseInput(
      name: strengthExerciseName,
      difficulty: const Nullable(Difficulty.intermediate),
      equipmentIds: equipmentId == null ? const {} : {equipmentId},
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
  expect(strengthResult.isOk(), isTrue);
  final strengthExerciseId = strengthResult.value.first.id;

  final cardioResult = await exerciseRepo.createExercises([
    ExerciseInput(
      name: cardioExerciseName,
      difficulty: const Nullable(Difficulty.intermediate),
      details: CardioExerciseDetails(
        defaultMode: CardioBaseMode.time,
        unitType: CardioUnitType.distance,
        unit: cardioUnit,
      ),
    ),
  ]);
  expect(cardioResult.isOk(), isTrue);
  final cardioExerciseId = cardioResult.value.first.id;

  final now = DateTime.now();
  final startDate = now.subtract(const Duration(days: 20));
  final recordDate = now.subtract(const Duration(days: 1));

  expect(
    (await recordRepo.createStrengthGoal(
      StrengthGoalInput(
        exerciseId: strengthExerciseId,
        targetWeight: targetWeightGrams,
        targetReps: targetReps,
        targetMaxStrength: targetMaxStrengthGrams,
        startDate: startDate,
        name: Nullable(strengthGoalName),
      ),
    )).isOk(),
    isTrue,
  );
  expect(
    (await recordRepo.createCardioGoal(
      CardioGoalInput(
        exerciseId: cardioExerciseId,
        mode: CardioBaseMode.time,
        targetQuantity: 0,
        targetDurationSecs: targetDurationSecs,
        startDate: startDate,
        name: Nullable(cardioGoalName),
      ),
    )).isOk(),
    isTrue,
  );
  expect(
    (await recordRepo.createExerciseRecord(
      ExerciseRecordInput(
        exerciseId: strengthExerciseId,
        weight: recordedWeightGrams,
        reps: recordedReps,
        recordDate: recordDate,
      ),
    )).isOk(),
    isTrue,
  );

  return (
    equipmentId: equipmentId,
    strengthExerciseId: strengthExerciseId,
    cardioExerciseId: cardioExerciseId,
  );
}

Future<({FoodDto food, RecipeDto recipe})> createFoodAndRecipe({
  required String foodName,
  required FoodCategory category,
  required int caloriesBase,
  required int proteinBase,
  required int carbsBase,
  required int fatBase,
  required String portionName,
  required int portionGrams,
  required String recipeName,
}) async {
  final foodResult = await FoodRepository.create().createFood(
    FoodInput(
      name: foodName,
      category: category,
      servingSizeBaseGrams: 100,
      caloriesBase: caloriesBase,
      proteinBase: proteinBase,
      carbsBase: carbsBase,
      fatBase: fatBase,
      portions: [
        FoodPortionInput(portionName: portionName, gramWeight: portionGrams),
      ],
    ),
  );
  expect(foodResult.isOk(), isTrue);
  final food = foodResult.value;

  final recipeResult = await RecipeRepository.create().createRecipe(
    RecipeInput(
      name: recipeName,
      servingsYield: 1,
      items: [
        RecipeItemInput(
          foodId: food.id,
          portionId: food.portions.first.id,
          amount: 1,
        ),
      ],
    ),
  );
  expect(recipeResult.isOk(), isTrue);
  return (food: food, recipe: recipeResult.value);
}

Future<void> seedMacroGoalAndQuickLog({
  required String goalName,
  required int targetCalories,
  required int targetProtein,
  required int targetCarbs,
  required int targetFat,
  required int targetWaterMl,
  required String quickFoodName,
  required int logCalories,
  required int logProtein,
  required int logCarbs,
  required int logFat,
}) async {
  final macroRepo = MacroTrackingRepository.create();
  expect(
    (await macroRepo.createMacroGoal(
      WeekMacroGoalInput(
        name: goalName,
        targetCalories: targetCalories,
        targetProtein: targetProtein,
        targetCarbs: targetCarbs,
        targetFat: targetFat,
        targetWaterIntakeMl: Nullable(targetWaterMl),
      ),
    )).isOk(),
    isTrue,
  );
  expect(
    (await macroRepo.logQuickFood(
      QuickFoodLogInput(
        name: quickFoodName,
        calories: logCalories,
        protein: logProtein,
        carbs: logCarbs,
        fat: logFat,
      ),
      logTime: DateTime.now(),
    )).isOk(),
    isTrue,
  );
}

Future<
  ({
    int sourceWorkoutId,
    String sourceWorkoutName,
    int duplicatedWorkoutId,
    String duplicatedWorkoutName,
    String firstExerciseName,
    int sourcePlanId,
    int duplicatedPlanId,
  })
>
duplicateStarterWorkoutAndPlan() async {
  final db = await DatabaseHelper().db;
  final workouts = await db.query(Workout.table, limit: 1);
  expect(workouts, isNotEmpty);
  final sourceWorkoutId = workouts.first['id'] as int;
  final sourceWorkoutName = workouts.first['name'] as String;

  final plans = await db.query(WorkoutPlan.table, limit: 1);
  expect(plans, isNotEmpty);
  final sourcePlanId = plans.first['id'] as int;

  final workoutRepo = WorkoutRepository.create();
  final dupWorkout = await workoutRepo.duplicateWorkout(sourceWorkoutId);
  expect(dupWorkout.isOk(), isTrue);

  final planRepo = WorkoutPlanRepository.create();
  final dupPlan = await planRepo.duplicateWorkoutPlan(sourcePlanId);
  expect(dupPlan.isOk(), isTrue);

  final fullDupWorkout = await workoutRepo.getWorkout(dupWorkout.value.id);
  expect(fullDupWorkout.isOk(), isTrue);
  final String firstExerciseName =
      fullDupWorkout.value.sets
              ?.expand((set) => set.exercises ?? const [])
              .firstOrNull
              ?.exercise
              ?.name
          as String? ??
      '';
  expect(firstExerciseName, isNotEmpty);

  return (
    sourceWorkoutId: sourceWorkoutId,
    sourceWorkoutName: sourceWorkoutName,
    duplicatedWorkoutId: dupWorkout.value.id,
    duplicatedWorkoutName: dupWorkout.value.name,
    firstExerciseName: firstExerciseName,
    sourcePlanId: sourcePlanId,
    duplicatedPlanId: dupPlan.value.id,
  );
}
