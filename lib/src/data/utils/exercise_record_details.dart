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

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import 'enums.dart';
import 'json_data.dart';
import 'max_strength_calculator.dart';

const int kMinCardioRecordDurationSecs = 1;
const int kMaxCardioRecordDurationSecs = 5 * 3600;

sealed class ExerciseRecordDetails extends Equatable implements JsonData {
  const ExerciseRecordDetails();

  ExerciseType get type => switch (this) {
    StrengthExerciseRecordDetails() => ExerciseType.strength,
    CardioExerciseRecordDetails() => ExerciseType.cardio,
  };

  factory ExerciseRecordDetails.fromJson(ExerciseType type, String json) =>
      switch (type) {
        ExerciseType.strength => StrengthExerciseRecordDetails.fromJson(json),
        ExerciseType.cardio => CardioExerciseRecordDetails.fromJson(json),
      };

  factory ExerciseRecordDetails.fromMap(
    ExerciseType type,
    Map<String, Object?> map,
  ) => switch (type) {
    ExerciseType.strength => StrengthExerciseRecordDetails.fromMap(map),
    ExerciseType.cardio => CardioExerciseRecordDetails.fromMap(map),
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

  @override
  Map<String, Object?> toMap() => {
    'weight': weight,
    'reps': reps,
    'maxStrength': maxStrength,
  };

  @override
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
  String toJson() => jsonEncode(toMap());

  factory StrengthExerciseRecordDetails.fromMap(Map<String, Object?> map) =>
      StrengthExerciseRecordDetails(
        weight: map['weight'] as int,
        reps: map['reps'] as int,
        maxStrength: map['maxStrength'] as int,
      );

  factory StrengthExerciseRecordDetails.fromJson(String json) =>
      StrengthExerciseRecordDetails.fromMap(
        Map<String, Object?>.from(jsonDecode(json) as Map),
      );

  @override
  List<Object?> get props => [weight, reps, maxStrength];
}

@immutable
final class CardioExerciseRecordDetails extends ExerciseRecordDetails {
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;
  final int rpe;

  const CardioExerciseRecordDetails({
    required this.mode,
    required this.quantity,
    required this.durationSecs,
    required this.rpe,
  });

  @override
  Map<String, Object?> toMap() => {
    'mode': mode.value,
    'quantity': quantity,
    'durationSecs': durationSecs,
    'rpe': rpe,
  };

  @override
  CardioExerciseRecordDetails copyWith({
    CardioBaseMode? mode,
    int? quantity,
    int? durationSecs,
    int? rpe,
  }) => CardioExerciseRecordDetails(
    mode: mode ?? this.mode,
    quantity: quantity ?? this.quantity,
    durationSecs: durationSecs ?? this.durationSecs,
    rpe: rpe ?? this.rpe,
  );

  @override
  String toJson() => jsonEncode(toMap());

  factory CardioExerciseRecordDetails.fromMap(Map<String, Object?> map) =>
      CardioExerciseRecordDetails(
        mode: CardioBaseMode.fromValue(map['mode'] as String),
        quantity: map['quantity'] as int,
        durationSecs: map['durationSecs'] as int,
        rpe: map['rpe'] as int,
      );

  factory CardioExerciseRecordDetails.fromJson(String json) =>
      CardioExerciseRecordDetails.fromMap(
        Map<String, Object?>.from(jsonDecode(json) as Map),
      );

  @override
  List<Object?> get props => [mode, quantity, durationSecs, rpe];
}
