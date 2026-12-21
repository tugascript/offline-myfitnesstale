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

import 'package:equatable/equatable.dart';

import '../../utils/enums.dart';
import '../../utils/json_data.dart';
import 'seed_json_helpers.dart';

final class WorkoutSetExerciseSeedData extends Equatable {
  final String exerciseName;
  final int minReps;
  final int? maxReps;
  final WorkoutSetExerciseDifficulty difficulty;
  final List<String> exerciseOptionsNames;

  const WorkoutSetExerciseSeedData({
    required this.exerciseName,
    required this.minReps,
    this.maxReps,
    required this.difficulty,
    this.exerciseOptionsNames = const [],
  });

  factory WorkoutSetExerciseSeedData.fromJson(Map<String, dynamic> json) {
    final difficultyJson = json['difficulty'] as Map<String, dynamic>;
    return WorkoutSetExerciseSeedData(
      exerciseName: json['exercise_name'] as String,
      minReps: json['min_reps'] as int,
      maxReps: json['max_reps'] as int?,
      difficulty: WorkoutSetExerciseDifficulty(
        value: difficultyJson['value'] as int,
        type: parseStrictEnum(
          WorkoutSetExerciseDifficultyType.values,
          difficultyJson['type'],
          'difficulty.type',
          (v) => v.value,
        ),
      ),
      exerciseOptionsNames: json['exercise_options_names'] == null
          ? const []
          : List.unmodifiable(
              (json['exercise_options_names'] as List<dynamic>).map(
                (e) => e as String,
              ),
            ),
    );
  }

  @override
  List<Object?> get props => [
    exerciseName,
    minReps,
    maxReps,
    difficulty,
    exerciseOptionsNames,
  ];
}

final class WorkoutSetSeedData extends Equatable {
  final WorkoutSetType setType;
  final int minSets;
  final int? maxSets;
  final int? recommendedRestSecs;
  final int? maxRestSecs;
  final List<WorkoutSetExerciseSeedData> exercises;

  const WorkoutSetSeedData({
    required this.setType,
    required this.minSets,
    this.maxSets,
    this.recommendedRestSecs,
    this.maxRestSecs,
    required this.exercises,
  });

  factory WorkoutSetSeedData.fromJson(Map<String, dynamic> json) {
    return WorkoutSetSeedData(
      setType: parseStrictEnum(
        WorkoutSetType.values,
        json['set_type'],
        'set_type',
        (v) => v.value,
      ),
      minSets: json['min_sets'] as int,
      maxSets: json['max_sets'] as int?,
      recommendedRestSecs: json['recommended_rest_secs'] as int?,
      maxRestSecs: json['max_rest_secs'] as int?,
      exercises: List.unmodifiable(
        (json['exercises'] as List<dynamic>).map(
          (e) => WorkoutSetExerciseSeedData.fromJson(e as Map<String, dynamic>),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [
    setType,
    minSets,
    maxSets,
    recommendedRestSecs,
    maxRestSecs,
    exercises,
  ];
}

final class WorkoutCardioSetExerciseSeedData extends Equatable {
  final String exerciseName;
  final int restSecs;
  final CardioBaseMode mode;
  final int quantityMetric;
  final int? quantityImperial;

  const WorkoutCardioSetExerciseSeedData({
    required this.exerciseName,
    this.restSecs = 0,
    required this.mode,
    required this.quantityMetric,
    this.quantityImperial,
  });

  int quantityFor(Units units) => units == Units.imperial
      ? (quantityImperial ?? quantityMetric)
      : quantityMetric;

  factory WorkoutCardioSetExerciseSeedData.fromJson(Map<String, dynamic> json) {
    return WorkoutCardioSetExerciseSeedData(
      exerciseName: json['exercise_name'] as String,
      restSecs: (json['rest_secs'] as int?) ?? 0,
      mode: parseStrictEnum(
        CardioBaseMode.values,
        json['mode'],
        'mode',
        (v) => v.value,
      ),
      quantityMetric: json['quantity_metric'] as int,
      quantityImperial: json['quantity_imperial'] as int?,
    );
  }

  @override
  List<Object?> get props => [
    exerciseName,
    restSecs,
    mode,
    quantityMetric,
    quantityImperial,
  ];
}

final class WorkoutCardioSetSeedData extends Equatable {
  final CardioSetType setType;
  final int restSecs;
  final int rounds;
  final List<WorkoutCardioSetExerciseSeedData> exercises;

  const WorkoutCardioSetSeedData({
    required this.setType,
    this.restSecs = 0,
    this.rounds = 1,
    required this.exercises,
  });

  factory WorkoutCardioSetSeedData.fromJson(Map<String, dynamic> json) {
    return WorkoutCardioSetSeedData(
      setType: parseStrictEnum(
        CardioSetType.values,
        json['set_type'],
        'set_type',
        (v) => v.value,
      ),
      restSecs: (json['rest_secs'] as int?) ?? 0,
      rounds: (json['rounds'] as int?) ?? 1,
      exercises: List.unmodifiable(
        (json['exercises'] as List<dynamic>).map(
          (e) => WorkoutCardioSetExerciseSeedData.fromJson(
            e as Map<String, dynamic>,
          ),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [setType, restSecs, rounds, exercises];
}

sealed class WorkoutSeedData extends Equatable {
  final String name;
  final String description;
  final Difficulty difficulty;
  final WorkoutPhase? phase;
  final EditorType editorType;

  const WorkoutSeedData({
    required this.name,
    required this.description,
    required this.difficulty,
    this.phase,
    required this.editorType,
  });

  factory WorkoutSeedData.fromJson(Map<String, dynamic> json) {
    final editorType = parseStrictEnum(
      EditorType.values,
      json['editor_type'],
      'editor_type',
      (v) => v.value,
    );
    return switch (editorType) {
      EditorType.cardio => CardioWorkoutSeedData.fromJson(json),
      EditorType.basic ||
      EditorType.advanced => StrengthWorkoutSeedData.fromJson(json, editorType),
    };
  }
}

final class StrengthWorkoutSeedData extends WorkoutSeedData {
  final List<WorkoutSetSeedData> sets;

  const StrengthWorkoutSeedData({
    required super.name,
    required super.description,
    required super.difficulty,
    super.phase,
    required super.editorType,
    required this.sets,
  });

  factory StrengthWorkoutSeedData.fromJson(
    Map<String, dynamic> json,
    EditorType editorType,
  ) {
    final rawPhase = json['phase'] as String?;
    return StrengthWorkoutSeedData(
      name: json['name'] as String,
      description: json['description'] as String,
      difficulty: parseStrictEnum(
        Difficulty.values,
        json['difficulty'],
        'difficulty',
        (v) => v.value,
      ),
      phase: rawPhase != null
          ? parseStrictEnum(
              WorkoutPhase.values,
              rawPhase,
              'phase',
              (v) => v.value,
            )
          : null,
      editorType: editorType,
      sets: List.unmodifiable(
        (json['sets'] as List<dynamic>).map(
          (s) => WorkoutSetSeedData.fromJson(s as Map<String, dynamic>),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [
    name,
    description,
    difficulty,
    phase,
    editorType,
    sets,
  ];
}

final class CardioWorkoutSeedData extends WorkoutSeedData {
  final List<WorkoutCardioSetSeedData> cardioSets;

  const CardioWorkoutSeedData({
    required super.name,
    required super.description,
    required super.difficulty,
    super.phase,
    required this.cardioSets,
  }) : super(editorType: EditorType.cardio);

  factory CardioWorkoutSeedData.fromJson(Map<String, dynamic> json) {
    final rawPhase = json['phase'] as String?;
    return CardioWorkoutSeedData(
      name: json['name'] as String,
      description: json['description'] as String,
      difficulty: parseStrictEnum(
        Difficulty.values,
        json['difficulty'],
        'difficulty',
        (v) => v.value,
      ),
      phase: rawPhase != null
          ? parseStrictEnum(
              WorkoutPhase.values,
              rawPhase,
              'phase',
              (v) => v.value,
            )
          : null,
      cardioSets: List.unmodifiable(
        (json['cardio_sets'] as List<dynamic>).map(
          (s) => WorkoutCardioSetSeedData.fromJson(s as Map<String, dynamic>),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [
    name,
    description,
    difficulty,
    phase,
    editorType,
    cardioSets,
  ];
}

final class WorkoutSeedBundle extends Equatable {
  final int version;
  final List<WorkoutSeedData> items;

  const WorkoutSeedBundle({required this.version, required this.items});

  factory WorkoutSeedBundle.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>;
    return WorkoutSeedBundle(
      version: parsePositiveVersion(json),
      items: List.unmodifiable(
        rawItems.map(
          (item) => WorkoutSeedData.fromJson(item as Map<String, dynamic>),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [version, items];
}
