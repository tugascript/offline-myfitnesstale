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

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/seeds/exercise_seed.dart';
import 'package:myfitnesstale/src/data/models/seeds/seed_asset_loader.dart';
import 'package:myfitnesstale/src/data/models/seeds/workout_seed.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final loader = BundleSeedAssetLoader();

  test(
    'BundleSeedAssetLoader.currentPackVersions matches JSON bundle versions',
    () async {
      final equipment = await loader.loadEquipment();
      final exercises = await loader.loadExercises();
      final workouts = await loader.loadWorkouts();
      final plans = await loader.loadWorkoutPlans();
      final foods = await loader.loadFoods();
      final recipes = await loader.loadRecipes();

      final expected = <SeedPack, int>{
        SeedPack.fitnessLibrary: equipment.version > exercises.version
            ? equipment.version
            : exercises.version,
        SeedPack.workoutsAndPlans: workouts.version > plans.version
            ? workouts.version
            : plans.version,
        SeedPack.foods: foods.version,
        SeedPack.recipes: recipes.version,
      };

      expect(BundleSeedAssetLoader.currentPackVersions, expected);
      for (final pack in SeedPack.installOrder) {
        expect(await loader.getPackVersion(pack), expected[pack]);
      }
    },
  );

  test(
    'equipment.json has valid unique entries and expanded gym catalog',
    () async {
      final bundle = await loader.loadEquipment();
      expect(bundle.version, greaterThanOrEqualTo(1));
      expect(bundle.items.length, greaterThanOrEqualTo(40));

      final names = <String>{};
      for (final item in bundle.items) {
        expect(item.name.trim(), isNotEmpty);
        expect(
          names.add(item.name),
          isTrue,
          reason: 'Duplicate equipment: ${item.name}',
        );
      }
      expect(
        names,
        containsAll([
          'Barbell',
          'Dumbbells',
          'Treadmill',
          'Rowing Machine',
          'Bicycle',
          'Stationary Bike',
          'Jump Rope',
          'StairMaster',
        ]),
      );
    },
  );

  test(
    'exercises.json has valid references and all 7 required cardio exercises',
    () async {
      final equipmentBundle = await loader.loadEquipment();
      final exerciseBundle = await loader.loadExercises();
      final equipmentNames = equipmentBundle.items.map((e) => e.name).toSet();

      expect(exerciseBundle.version, greaterThanOrEqualTo(1));
      final names = <String>{};
      final cardioByName = <String, CardioExerciseSeedData>{};
      var strengthCount = 0;

      for (final ex in exerciseBundle.items) {
        expect(ex.name.trim(), isNotEmpty);
        expect(
          names.add(ex.name),
          isTrue,
          reason: 'Duplicate exercise: ${ex.name}',
        );
        for (final eq in ex.equipments) {
          expect(
            equipmentNames.contains(eq),
            isTrue,
            reason: 'Exercise "${ex.name}" references unknown equipment "$eq"',
          );
        }
        if (ex is CardioExerciseSeedData) {
          expect(ex.unitMetric.trim(), isNotEmpty);
          expect(ex.unitImperial.trim(), isNotEmpty);
          cardioByName[ex.name] = ex;
        } else if (ex is StrengthExerciseSeedData) {
          strengthCount++;
          expect(ex.muscles.primary, isNotEmpty);
        }
      }

      expect(strengthCount, greaterThanOrEqualTo(145));
      expect(
        names,
        containsAll([
          'Barbell Bench Press',
          'Barbell Overhead Press',
          'Barbell Bent-Over Row',
          'Bodyweight Squat',
          'Dumbbell Drag Curl',
          'Sit-Up',
          'Jumping Jacks',
        ]),
      );
      expect(
        cardioByName.keys,
        containsAll([
          'Running',
          'Treadmill',
          'Rowing Machine',
          'Cycling',
          'Indoor Cycling',
          'Skipping',
          'Stair Master',
        ]),
      );
      expect(cardioByName['Running']!.unitMetric, 'km');
      expect(cardioByName['Running']!.unitImperial, 'mi');
      expect(cardioByName['Rowing Machine']!.unitMetric, 'm');
      expect(cardioByName['Skipping']!.unitMetric, 'skips');
      expect(cardioByName['Stair Master']!.unitMetric, 'floors');
    },
  );

  test('workouts.json has valid unique workouts referencing matching exercise types', () async {
    final exerciseBundle = await loader.loadExercises();
    final workoutBundle = await loader.loadWorkouts();

    final strengthNames = exerciseBundle.items
        .whereType<StrengthExerciseSeedData>()
        .map((e) => e.name)
        .toSet();
    final cardioNames = exerciseBundle.items
        .whereType<CardioExerciseSeedData>()
        .map((e) => e.name)
        .toSet();

    expect(workoutBundle.version, greaterThanOrEqualTo(1));
    expect(workoutBundle.items.length, greaterThanOrEqualTo(26));

    final names = <String>{};
    var cardioWorkoutCount = 0;
    var advancedWorkoutCount = 0;

    for (final workout in workoutBundle.items) {
      expect(workout.name.trim(), isNotEmpty);
      expect(
        names.add(workout.name),
        isTrue,
        reason: 'Duplicate workout: ${workout.name}',
      );
      expect(workout.name.toLowerCase(), isNot(contains('hypotrophy')));

      switch (workout) {
        case final StrengthWorkoutSeedData strength:
          if (strength.editorType == EditorType.advanced) {
            advancedWorkoutCount++;
          }
          expect(strength.sets, isNotEmpty);
          for (final set in strength.sets) {
            expect(set.exercises, isNotEmpty);
            for (final ex in set.exercises) {
              expect(
                strengthNames.contains(ex.exerciseName),
                isTrue,
                reason:
                    'Workout "${workout.name}" references unknown strength exercise "${ex.exerciseName}"',
              );
              for (final opt in ex.exerciseOptionsNames) {
                expect(
                  strengthNames.contains(opt),
                  isTrue,
                  reason:
                      'Workout "${workout.name}" references unknown option "$opt"',
                );
              }
            }
          }
        case final CardioWorkoutSeedData cardio:
          cardioWorkoutCount++;
          expect(cardio.cardioSets, isNotEmpty);
          for (final set in cardio.cardioSets) {
            expect(set.rounds, greaterThan(0));
            expect(set.exercises, isNotEmpty);
            for (final ex in set.exercises) {
              expect(
                cardioNames.contains(ex.exerciseName),
                isTrue,
                reason:
                    'Cardio workout "${workout.name}" references unknown cardio exercise "${ex.exerciseName}"',
              );
              expect(ex.quantityMetric, greaterThan(0));
            }
          }
      }
    }

    expect(cardioWorkoutCount, greaterThanOrEqualTo(5));
    expect(advancedWorkoutCount, greaterThanOrEqualTo(1));

    for (final name in [
      '5K Tempo Run',
      'Rowing 500m Sprint Intervals',
      'Jump Rope HIIT Conditioning',
    ]) {
      final workout = workoutBundle.items.firstWhere(
        (w) => w.name == name,
      ) as CardioWorkoutSeedData;
      expect(
        workout.cardioSets.first.exercises.first.mode,
        CardioBaseMode.units,
        reason: '$name must use CardioBaseMode.units, not time',
      );
    }
  });

  test('workout_plans.json has valid contiguous plans and fixes Upper/Lower Day 1', () async {
    final workoutBundle = await loader.loadWorkouts();
    final planBundle = await loader.loadWorkoutPlans();
    final workoutNames = workoutBundle.items.map((w) => w.name).toSet();

    expect(planBundle.version, greaterThanOrEqualTo(1));
    expect(planBundle.items.length, 7);

    final planNames = <String>{};
    var hasMovingPlan = false;
    var hasOptionalDay = false;

    for (final plan in planBundle.items) {
      expect(
        planNames.add(plan.name),
        isTrue,
        reason: 'Duplicate plan: ${plan.name}',
      );
      if (plan.scheduleType == WorkoutPlanScheduleType.moving) {
        hasMovingPlan = true;
      }
      var expectedStartWeek = 1;
      for (final week in plan.weeks) {
        expect(week.startWeek, expectedStartWeek);
        expect(week.endWeek, greaterThanOrEqualTo(week.startWeek));
        expectedStartWeek = week.endWeek + 1;

        for (final day in week.days) {
          if (day.isOptional) hasOptionalDay = true;
          if (day.isRestDay) {
            expect(day.workouts, isEmpty);
          } else {
            expect(day.workouts, isNotEmpty);
            for (final slot in day.workouts) {
              expect(
                workoutNames.contains(slot.workoutName),
                isTrue,
                reason:
                    'Plan "${plan.name}" references unknown workout "${slot.workoutName}"',
              );
            }
          }
        }
      }
    }

    expect(hasMovingPlan, isTrue);
    expect(hasOptionalDay, isTrue);

    expect(
      planBundle.items.map((p) => p.name),
      containsAll([
        'PHUL — Power Hypertrophy Upper/Lower',
        'StrongLifts 5x5 Beginner Plan',
        'GZCLP 4-Day Linear Progression',
        'Reddit PPL (6-Day Split)',
        'Arnold Split (6-Day Bodybuilding)',
        'Home Dumbbell & Bodyweight 3-Day Plan',
        'Hybrid Strength & Conditioning Cycle',
      ]),
    );
    final phul = planBundle.items.firstWhere(
      (p) => p.name == 'PHUL — Power Hypertrophy Upper/Lower',
    );
    expect(
      phul.weeks.first.days.first.workouts.first.workoutName,
      'PHUL — Upper Power',
    );
  });

  test('strength exercises keep primary muscles within their muscle group', () async {
    final exerciseBundle = await loader.loadExercises();
    for (final ex in exerciseBundle.items) {
      if (ex is! StrengthExerciseSeedData) continue;
      final allowed = Muscle.fromMuscleGroup(ex.muscleGroup);
      expect(
        ex.muscles.primary,
        isNotEmpty,
        reason: '${ex.name} has no primary muscles',
      );
      for (final muscle in ex.muscles.primary) {
        expect(
          allowed.contains(muscle),
          isTrue,
          reason:
              '${ex.name} (${ex.muscleGroup.value}) has primary muscle ${muscle.value} outside its muscle group',
        );
      }
    }
  });

  test('foods.json contains only positive integer micronutrient values', () async {
    final raw = jsonDecode(
      await rootBundle.loadString('assets/seeds/foods.json'),
    ) as Map<String, dynamic>;
    for (final item in (raw['items'] as List<dynamic>)) {
      final food = item as Map<String, dynamic>;
      final micros = food['micros'] as Map<String, dynamic>?;
      if (micros == null) continue;
      for (final entry in micros.entries) {
        expect(
          entry.value is int && (entry.value as int) > 0,
          isTrue,
          reason:
              '${food['name']}.${entry.key} must be a positive int, got ${entry.value} (${entry.value.runtimeType})',
        );
      }
    }
  });

  test(
    'foods.json covers all 14 categories with unique names and valid portions',
    () async {
      final bundle = await loader.loadFoods();
      expect(bundle.version, greaterThanOrEqualTo(1));
      expect(bundle.items.length, greaterThanOrEqualTo(180));

      final names = <String>{};
      final categories = <FoodCategory>{};

      for (final food in bundle.items) {
        expect(food.name.trim(), isNotEmpty);
        expect(
          names.add(food.name),
          isTrue,
          reason: 'Duplicate food: ${food.name}',
        );
        expect(food.servingSizeBaseGrams, greaterThan(0));
        expect(food.caloriesBase, greaterThanOrEqualTo(0));
        expect(food.proteinBase, greaterThanOrEqualTo(0));
        expect(food.carbsBase, greaterThanOrEqualTo(0));
        expect(food.fatBase, greaterThanOrEqualTo(0));
        categories.add(food.category);

        final portionNames = <String>{};
        for (final p in food.portions) {
          expect(p.portionName.trim(), isNotEmpty);
          expect(
            portionNames.add(p.portionName),
            isTrue,
            reason:
                'Duplicate portion "${p.portionName}" on food "${food.name}"',
          );
          expect(p.gramWeight, greaterThan(0));
        }
      }

      expect(categories, FoodCategory.values.toSet());
    },
  );

  test('recipes.json references valid seeded foods and portions', () async {
    final foodBundle = await loader.loadFoods();
    final recipeBundle = await loader.loadRecipes();

    final foodByName = {for (final f in foodBundle.items) f.name: f};
    expect(recipeBundle.version, greaterThanOrEqualTo(1));
    expect(recipeBundle.items.length, greaterThanOrEqualTo(40));

    final recipeNames = <String>{};
    for (final recipe in recipeBundle.items) {
      expect(recipe.name.trim(), isNotEmpty);
      expect(
        recipeNames.add(recipe.name),
        isTrue,
        reason: 'Duplicate recipe: ${recipe.name}',
      );
      expect(recipe.servingsYield, greaterThan(0));
      expect(recipe.items, isNotEmpty);

      for (final item in recipe.items) {
        final food = foodByName[item.foodName];
        expect(
          food,
          isNotNull,
          reason:
              'Recipe "${recipe.name}" references unknown food "${item.foodName}"',
        );
        expect(item.amount, greaterThan(0));
        expect(item.fallbackGrams, greaterThan(0));
        if (item.portionName != null) {
          final hasPortion = food!.portions.any(
            (p) => p.portionName == item.portionName,
          );
          expect(
            hasPortion,
            isTrue,
            reason:
                'Recipe "${recipe.name}" references unknown portion "${item.portionName}" on food "${item.foodName}"',
          );
        }
      }
    }
  });
}
