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

  int _cacheEpoch = 0;

  EquipmentSeedBundle? _equipment;
  Future<EquipmentSeedBundle>? _equipmentInFlight;
  ExerciseSeedBundle? _exercises;
  Future<ExerciseSeedBundle>? _exercisesInFlight;
  WorkoutSeedBundle? _workouts;
  Future<WorkoutSeedBundle>? _workoutsInFlight;
  WorkoutPlanSeedBundle? _workoutPlans;
  Future<WorkoutPlanSeedBundle>? _workoutPlansInFlight;
  FoodSeedBundle? _foods;
  Future<FoodSeedBundle>? _foodsInFlight;
  RecipeSeedBundle? _recipes;
  Future<RecipeSeedBundle>? _recipesInFlight;

  Future<String> readSeedFile(String fileName);

  Future<Map<String, dynamic>> _readJson(String fileName) async {
    final content = await readSeedFile(fileName);
    return jsonDecode(content) as Map<String, dynamic>;
  }

  Future<T> _loadCached<T>({
    required String fileName,
    required T? Function() getCached,
    required void Function(T value) setCached,
    required Future<T>? Function() getInFlight,
    required void Function(Future<T>? future) setInFlight,
    required T Function(Map<String, dynamic> json) parse,
  }) {
    final cached = getCached();
    if (cached != null) return Future.value(cached);
    final inFlight = getInFlight();
    if (inFlight != null) return inFlight;

    final epoch = _cacheEpoch;
    late final Future<T> future;
    future = _readJson(fileName)
        .then((json) {
          final parsed = parse(json);
          if (epoch == _cacheEpoch) {
            setCached(parsed);
          }
          return parsed;
        })
        .whenComplete(() {
          if (identical(getInFlight(), future)) {
            setInFlight(null);
          }
        });
    setInFlight(future);
    return future;
  }

  @override
  Future<EquipmentSeedBundle> loadEquipment() => _loadCached(
    fileName: _equipmentFile,
    getCached: () => _equipment,
    setCached: (v) => _equipment = v,
    getInFlight: () => _equipmentInFlight,
    setInFlight: (f) => _equipmentInFlight = f,
    parse: EquipmentSeedBundle.fromJson,
  );

  @override
  Future<ExerciseSeedBundle> loadExercises() => _loadCached(
    fileName: _exercisesFile,
    getCached: () => _exercises,
    setCached: (v) => _exercises = v,
    getInFlight: () => _exercisesInFlight,
    setInFlight: (f) => _exercisesInFlight = f,
    parse: ExerciseSeedBundle.fromJson,
  );

  @override
  Future<WorkoutSeedBundle> loadWorkouts() => _loadCached(
    fileName: _workoutsFile,
    getCached: () => _workouts,
    setCached: (v) => _workouts = v,
    getInFlight: () => _workoutsInFlight,
    setInFlight: (f) => _workoutsInFlight = f,
    parse: WorkoutSeedBundle.fromJson,
  );

  @override
  Future<WorkoutPlanSeedBundle> loadWorkoutPlans() => _loadCached(
    fileName: _workoutPlansFile,
    getCached: () => _workoutPlans,
    setCached: (v) => _workoutPlans = v,
    getInFlight: () => _workoutPlansInFlight,
    setInFlight: (f) => _workoutPlansInFlight = f,
    parse: WorkoutPlanSeedBundle.fromJson,
  );

  @override
  Future<FoodSeedBundle> loadFoods() => _loadCached(
    fileName: _foodsFile,
    getCached: () => _foods,
    setCached: (v) => _foods = v,
    getInFlight: () => _foodsInFlight,
    setInFlight: (f) => _foodsInFlight = f,
    parse: FoodSeedBundle.fromJson,
  );

  @override
  Future<RecipeSeedBundle> loadRecipes() => _loadCached(
    fileName: _recipesFile,
    getCached: () => _recipes,
    setCached: (v) => _recipes = v,
    getInFlight: () => _recipesInFlight,
    setInFlight: (f) => _recipesInFlight = f,
    parse: RecipeSeedBundle.fromJson,
  );

  @override
  void clearCache() {
    _cacheEpoch++;
    _equipment = null;
    _equipmentInFlight = null;
    _exercises = null;
    _exercisesInFlight = null;
    _workouts = null;
    _workoutsInFlight = null;
    _workoutPlans = null;
    _workoutPlansInFlight = null;
    _foods = null;
    _foodsInFlight = null;
    _recipes = null;
    _recipesInFlight = null;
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
  static const String defaultBasePath = 'assets/seeds';

  static const Map<SeedPack, int> currentPackVersions = {
    SeedPack.fitnessLibrary: 1,
    SeedPack.workoutsAndPlans: 1,
    SeedPack.foods: 1,
    SeedPack.recipes: 1,
  };

  final AssetBundle _bundle;
  final String _basePath;
  final bool _useDefaultVersions;

  BundleSeedAssetLoader({
    AssetBundle? bundle,
    String basePath = defaultBasePath,
  }) : _bundle = bundle ?? rootBundle,
       _basePath = basePath.replaceFirst(RegExp(r'/+$'), ''),
       _useDefaultVersions =
           bundle == null &&
           basePath.replaceFirst(RegExp(r'/+$'), '') == defaultBasePath;

  @override
  Future<String> readSeedFile(String fileName) {
    return _bundle.loadString(
      _basePath.isEmpty ? fileName : '$_basePath/$fileName',
      cache: false,
    );
  }

  @override
  Future<int> getPackVersion(SeedPack pack) {
    if (_useDefaultVersions) {
      return Future.value(currentPackVersions[pack]!);
    }
    return super.getPackVersion(pack);
  }
}
