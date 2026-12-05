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
import 'max_strength_calculator.dart';

sealed class ExerciseRecordDetails extends Equatable {
  const ExerciseRecordDetails();

  ExerciseType get type => switch (this) {
    StrengthExerciseRecordDetails() => ExerciseType.strength,
    CardioExerciseRecordDetails() => ExerciseType.cardio,
  };
}

@immutable
final class StrengthExerciseRecordDetails extends ExerciseRecordDetails {
  final int weight;
  final int reps;
  final int maxStrength;

  const StrengthExerciseRecordDetails({
    required this.weight,
    required this.reps,
    required this.maxStrength,
  });

  factory StrengthExerciseRecordDetails.create({
    required int weight,
    required int reps,
  }) => StrengthExerciseRecordDetails(
    weight: weight,
    reps: reps,
    maxStrength: MaxStrengthCalculator.calculateMaxStrength(reps, weight),
  );

  StrengthExerciseRecordDetails copyWith({int? weight, int? reps}) {
    final int nextWeight = weight ?? this.weight;
    final int nextReps = reps ?? this.reps;
    return StrengthExerciseRecordDetails(
      weight: nextWeight,
      reps: nextReps,
      maxStrength: MaxStrengthCalculator.calculateMaxStrength(
        nextReps,
        nextWeight,
      ),
    );
  }

  @override
  List<Object?> get props => [weight, reps, maxStrength];
}

@immutable
final class CardioExerciseRecordDetails extends ExerciseRecordDetails {
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;

  const CardioExerciseRecordDetails({
    required this.mode,
    required this.quantity,
    required this.durationSecs,
  });

  CardioExerciseRecordDetails copyWith({
    CardioBaseMode? mode,
    int? quantity,
    int? durationSecs,
  }) => CardioExerciseRecordDetails(
    mode: mode ?? this.mode,
    quantity: quantity ?? this.quantity,
    durationSecs: durationSecs ?? this.durationSecs,
  );

  @override
  List<Object?> get props => [mode, quantity, durationSecs];
}
