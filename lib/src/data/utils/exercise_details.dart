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
import 'package:flutter/foundation.dart';

import 'enums.dart';
import 'json_data.dart';

sealed class ExerciseDetails extends Equatable {
  const ExerciseDetails();

  ExerciseType get type => switch (this) {
    StrengthExerciseDetails() => ExerciseType.strength,
    CardioExerciseDetails() => ExerciseType.cardio,
  };
}

@immutable
final class StrengthExerciseDetails extends ExerciseDetails {
  final MuscleGroup muscleGroup;
  final TargetMuscles muscles;
  final ExerciseWeightProgress weightProgress;

  const StrengthExerciseDetails({
    required this.muscleGroup,
    required this.muscles,
    required this.weightProgress,
  });

  StrengthExerciseDetails copyWith({
    MuscleGroup? muscleGroup,
    TargetMuscles? muscles,
    ExerciseWeightProgress? weightProgress,
  }) => StrengthExerciseDetails(
    muscleGroup: muscleGroup ?? this.muscleGroup,
    muscles: muscles ?? this.muscles,
    weightProgress: weightProgress ?? this.weightProgress,
  );

  @override
  List<Object?> get props => [muscleGroup, muscles, weightProgress];
}

@immutable
final class CardioExerciseDetails extends ExerciseDetails {
  final CardioBaseMode defaultMode;
  final CardioUnitType unitType;
  final String unit;

  const CardioExerciseDetails({
    required this.defaultMode,
    required this.unitType,
    required this.unit,
  });

  CardioExerciseDetails copyWith({
    CardioBaseMode? defaultMode,
    CardioUnitType? unitType,
    String? unit,
  }) => CardioExerciseDetails(
    defaultMode: defaultMode ?? this.defaultMode,
    unitType: unitType ?? this.unitType,
    unit: unit ?? this.unit,
  );

  @override
  List<Object?> get props => [defaultMode, unitType, unit];
}
