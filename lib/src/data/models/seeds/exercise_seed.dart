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

sealed class ExerciseSeedData extends Equatable {
  final String name;
  final Set<String> equipments;
  final Difficulty difficulty;

  const ExerciseSeedData({
    required this.name,
    required this.equipments,
    required this.difficulty,
  });

  factory ExerciseSeedData.fromJson(Map<String, dynamic> json) {
    final type = ExerciseType.fromValue(json['type'] as String);
    return switch (type) {
      ExerciseType.strength => StrengthExerciseSeedData.fromJson(json),
      ExerciseType.cardio => CardioExerciseSeedData.fromJson(json),
    };
  }
}

final class StrengthExerciseSeedData extends ExerciseSeedData {
  final MuscleGroup muscleGroup;
  final TargetMuscles muscles;
  final ExerciseWeightProgress weightProgress;

  const StrengthExerciseSeedData({
    required super.name,
    required super.equipments,
    required super.difficulty,
    required this.muscleGroup,
    required this.muscles,
    this.weightProgress = ExerciseWeightProgress.positive,
  });

  factory StrengthExerciseSeedData.fromJson(Map<String, dynamic> json) {
    final primary = (json['primary_muscles'] as List<dynamic>)
        .map((m) => Muscle.fromValue(m as String))
        .toSet();
    final secondary = (json['secondary_muscles'] as List<dynamic>)
        .map((m) => Muscle.fromValue(m as String))
        .toSet();
    return StrengthExerciseSeedData(
      name: json['name'] as String,
      muscleGroup: MuscleGroup.fromValue(json['muscle_group'] as String),
      muscles: TargetMuscles(primary: primary, secondary: secondary),
      equipments: (json['equipments'] as List<dynamic>)
          .map((e) => e as String)
          .toSet(),
      difficulty: Difficulty.fromValue(json['difficulty'] as int),
      weightProgress: ExerciseWeightProgress.fromValue(
        (json['weight_progress'] as String?) ??
            ExerciseWeightProgress.positive.value,
      ),
    );
  }

  @override
  List<Object?> get props => [
    name,
    muscleGroup,
    muscles,
    equipments,
    difficulty,
    weightProgress,
  ];
}

final class CardioExerciseSeedData extends ExerciseSeedData {
  final CardioBaseMode defaultMode;
  final CardioUnitType unitType;
  final String unitMetric;
  final String unitImperial;

  const CardioExerciseSeedData({
    required super.name,
    required super.equipments,
    required super.difficulty,
    required this.defaultMode,
    required this.unitType,
    required this.unitMetric,
    required this.unitImperial,
  });

  String unitFor(Units units) =>
      units == Units.imperial ? unitImperial : unitMetric;

  factory CardioExerciseSeedData.fromJson(Map<String, dynamic> json) {
    return CardioExerciseSeedData(
      name: json['name'] as String,
      defaultMode: CardioBaseMode.fromValue(json['default_mode'] as String),
      unitType: CardioUnitType.fromValue(json['unit_type'] as String),
      unitMetric: json['unit_metric'] as String,
      unitImperial: json['unit_imperial'] as String,
      equipments: (json['equipments'] as List<dynamic>)
          .map((e) => e as String)
          .toSet(),
      difficulty: Difficulty.fromValue(json['difficulty'] as int),
    );
  }

  @override
  List<Object?> get props => [
    name,
    defaultMode,
    unitType,
    unitMetric,
    unitImperial,
    equipments,
    difficulty,
  ];
}

final class ExerciseSeedBundle extends Equatable {
  final int version;
  final List<ExerciseSeedData> items;

  const ExerciseSeedBundle({required this.version, required this.items});

  factory ExerciseSeedBundle.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>;
    return ExerciseSeedBundle(
      version: json['version'] as int,
      items: rawItems
          .map(
            (item) => ExerciseSeedData.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [version, items];
}
