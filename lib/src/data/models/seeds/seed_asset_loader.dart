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

import '../../utils/enums.dart';
import 'equipment_seed.dart';
import 'exercise_seed.dart';
import 'food_seed.dart';
import 'recipe_seed.dart';
import 'workout_plan_seed.dart';
import 'workout_seed.dart';

abstract interface class SeedAssetLoader {
  Future<EquipmentSeedBundle> loadEquipment();
  Future<ExerciseSeedBundle> loadExercises();
  Future<WorkoutSeedBundle> loadWorkouts();
  Future<WorkoutPlanSeedBundle> loadWorkoutPlans();
  Future<FoodSeedBundle> loadFoods();
  Future<RecipeSeedBundle> loadRecipes();
  Future<int> getPackVersion(SeedPack pack);
  void clearCache();
}

abstract class _CachedSeedAssetLoader implements SeedAssetLoader {
  static const String _equipmentFile = 'equipment.json';
  static const String _exercisesFile = 'exercises.json';
  static const String _workoutsFile = 'workouts.json';
  static const String _workoutPlansFile = 'workout_plans.json';
  static const String _foodsFile = 'foods.json';
  static const String _recipesFile = 'recipes.json';

  EquipmentSeedBundle? _equipment;
  ExerciseSeedBundle? _exercises;
  WorkoutSeedBundle? _workouts;
  WorkoutPlanSeedBundle? _workoutPlans;
  FoodSeedBundle? _foods;
  RecipeSeedBundle? _recipes;

  Future<String> readSeedFile(String fileName);

  Future<Map<String, dynamic>> _readJson(String fileName) async {
    final content = await readSeedFile(fileName);
    return jsonDecode(content) as Map<String, dynamic>;
  }

  @override
  Future<EquipmentSeedBundle> loadEquipment() async {
    return _equipment ??= EquipmentSeedBundle.fromJson(
      await _readJson(_equipmentFile),
    );
  }

  @override
  Future<ExerciseSeedBundle> loadExercises() async {
    return _exercises ??= ExerciseSeedBundle.fromJson(
      await _readJson(_exercisesFile),
    );
  }

  @override
  Future<WorkoutSeedBundle> loadWorkouts() async {
    return _workouts ??= WorkoutSeedBundle.fromJson(
      await _readJson(_workoutsFile),
    );
  }

  @override
  Future<WorkoutPlanSeedBundle> loadWorkoutPlans() async {
    return _workoutPlans ??= WorkoutPlanSeedBundle.fromJson(
      await _readJson(_workoutPlansFile),
    );
  }

  @override
  Future<FoodSeedBundle> loadFoods() async {
    return _foods ??= FoodSeedBundle.fromJson(await _readJson(_foodsFile));
  }

  @override
  Future<RecipeSeedBundle> loadRecipes() async {
    return _recipes ??= RecipeSeedBundle.fromJson(
      await _readJson(_recipesFile),
    );
  }

  @override
  void clearCache() {
    _equipment = null;
    _exercises = null;
    _workouts = null;
    _workoutPlans = null;
    _foods = null;
    _recipes = null;
  }

  @override
  Future<int> getPackVersion(SeedPack pack) async {
    return switch (pack) {
      SeedPack.fitnessLibrary => () async {
        final eq = await loadEquipment();
        final ex = await loadExercises();
        return eq.version > ex.version ? eq.version : ex.version;
      }(),
      SeedPack.workoutsAndPlans => () async {
        final w = await loadWorkouts();
        final p = await loadWorkoutPlans();
        return w.version > p.version ? w.version : p.version;
      }(),
      SeedPack.foods => (await loadFoods()).version,
      SeedPack.recipes => (await loadRecipes()).version,
    };
  }
}

final class BundleSeedAssetLoader extends _CachedSeedAssetLoader {
  static const Map<SeedPack, int> currentPackVersions = {
    SeedPack.fitnessLibrary: 1,
    SeedPack.workoutsAndPlans: 1,
    SeedPack.foods: 1,
    SeedPack.recipes: 1,
  };

  final AssetBundle _bundle;
  final String _basePath;

  BundleSeedAssetLoader({AssetBundle? bundle, this._basePath = 'assets/seeds'})
    : _bundle = bundle ?? rootBundle;

  @override
  Future<String> readSeedFile(String fileName) {
    return _bundle.loadString('$_basePath/$fileName');
  }

  @override
  Future<int> getPackVersion(SeedPack pack) {
    return Future.value(currentPackVersions[pack]!);
  }
}
