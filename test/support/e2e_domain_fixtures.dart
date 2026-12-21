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

// WARNING: Imported by `integration_test/` device journeys. Do NOT import
// `sqflite_common_ffi`, `test_database.dart`, or other host-only helpers here.
// Under host `testWidgets`, call these helpers inside `tester.runAsync(...)`.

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
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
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
    expect(
      eqResult.isOk(),
      isTrue,
      reason: eqResult.isErr() ? eqResult.error.description : null,
    );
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
  expect(
    strengthResult.isOk(),
    isTrue,
    reason: strengthResult.isErr() ? strengthResult.error.description : null,
  );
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
  expect(
    cardioResult.isOk(),
    isTrue,
    reason: cardioResult.isErr() ? cardioResult.error.description : null,
  );
  final cardioExerciseId = cardioResult.value.first.id;

  final now = DateTime.now();
  final startDate = DateTime(now.year, now.month, now.day - 20);
  final recordDate = DateTime(now.year, now.month, now.day - 1);

  final strengthGoalResult = await recordRepo.createStrengthGoal(
    StrengthGoalInput(
      exerciseId: strengthExerciseId,
      targetWeight: targetWeightGrams,
      targetReps: targetReps,
      targetMaxStrength: targetMaxStrengthGrams,
      startDate: startDate,
      name: Nullable(strengthGoalName),
    ),
  );
  expect(
    strengthGoalResult.isOk(),
    isTrue,
    reason: strengthGoalResult.isErr()
        ? strengthGoalResult.error.description
        : null,
  );

  final cardioGoalResult = await recordRepo.createCardioGoal(
    CardioGoalInput(
      exerciseId: cardioExerciseId,
      mode: CardioBaseMode.time,
      targetQuantity: 0,
      targetDurationSecs: targetDurationSecs,
      startDate: startDate,
      name: Nullable(cardioGoalName),
    ),
  );
  expect(
    cardioGoalResult.isOk(),
    isTrue,
    reason: cardioGoalResult.isErr()
        ? cardioGoalResult.error.description
        : null,
  );

  final recordResult = await recordRepo.createExerciseRecord(
    ExerciseRecordInput(
      exerciseId: strengthExerciseId,
      weight: recordedWeightGrams,
      reps: recordedReps,
      recordDate: recordDate,
    ),
  );
  expect(
    recordResult.isOk(),
    isTrue,
    reason: recordResult.isErr() ? recordResult.error.description : null,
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
  expect(
    foodResult.isOk(),
    isTrue,
    reason: foodResult.isErr() ? foodResult.error.description : null,
  );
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
  expect(
    recipeResult.isOk(),
    isTrue,
    reason: recipeResult.isErr() ? recipeResult.error.description : null,
  );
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
  DateTime? logTime,
}) async {
  final macroRepo = MacroTrackingRepository.create();
  final goalResult = await macroRepo.createMacroGoal(
    WeekMacroGoalInput(
      name: goalName,
      targetCalories: targetCalories,
      targetProtein: targetProtein,
      targetCarbs: targetCarbs,
      targetFat: targetFat,
      targetWaterIntakeMl: Nullable(targetWaterMl),
    ),
  );
  expect(
    goalResult.isOk(),
    isTrue,
    reason: goalResult.isErr() ? goalResult.error.description : null,
  );

  final now = DateTime.now();
  final effectiveLogTime =
      logTime ?? DateTime(now.year, now.month, now.day, 12);
  final logResult = await macroRepo.logQuickFood(
    QuickFoodLogInput(
      name: quickFoodName,
      calories: logCalories,
      protein: logProtein,
      carbs: logCarbs,
      fat: logFat,
    ),
    logTime: effectiveLogTime,
  );
  expect(
    logResult.isOk(),
    isTrue,
    reason: logResult.isErr() ? logResult.error.description : null,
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
    String duplicatedPlanName,
  })
>
duplicateStarterWorkoutAndPlan() async {
  final db = await DatabaseHelper().db;
  final workouts = await db.query(
    Workout.table,
    where:
        '${WorkoutColumns.createdBy.equal} AND ${WorkoutColumns.editorType.notEqual}',
    whereArgs: [CreatedBy.system.value, EditorType.cardio.value],
    orderBy: WorkoutColumns.id.orderAsc,
    limit: 1,
  );
  expect(workouts, isNotEmpty, reason: 'Expected a seeded strength workout');
  final sourceWorkoutId = workouts.first[WorkoutColumns.id.value] as int;
  final sourceWorkoutName = workouts.first[WorkoutColumns.name.value] as String;

  final plans = await db.query(
    WorkoutPlan.table,
    where: WorkoutPlanColumns.createdBy.equal,
    whereArgs: [CreatedBy.system.value],
    orderBy: WorkoutPlanColumns.id.orderAsc,
    limit: 1,
  );
  expect(plans, isNotEmpty, reason: 'Expected a seeded workout plan');
  final sourcePlanId = plans.first[WorkoutPlanColumns.id.value] as int;

  final workoutRepo = WorkoutRepository.create();
  final dupWorkout = await workoutRepo.duplicateWorkout(sourceWorkoutId);
  expect(
    dupWorkout.isOk(),
    isTrue,
    reason: dupWorkout.isErr() ? dupWorkout.error.description : null,
  );

  final planRepo = WorkoutPlanRepository.create();
  final dupPlan = await planRepo.duplicateWorkoutPlan(sourcePlanId);
  expect(
    dupPlan.isOk(),
    isTrue,
    reason: dupPlan.isErr() ? dupPlan.error.description : null,
  );

  final fullDupWorkout = await workoutRepo.getWorkout(dupWorkout.value.id);
  expect(
    fullDupWorkout.isOk(),
    isTrue,
    reason: fullDupWorkout.isErr() ? fullDupWorkout.error.description : null,
  );
  final firstExerciseName =
      fullDupWorkout.value.sets
          ?.expand((set) => set.exercises ?? const <WorkoutSetExerciseDto>[])
          .firstOrNull
          ?.exercise
          ?.name ??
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
    duplicatedPlanName: dupPlan.value.name,
  );
}
