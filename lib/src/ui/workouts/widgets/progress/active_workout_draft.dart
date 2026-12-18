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

import '../../../../data/utils/enums.dart';

String activeWorkoutDraftScope(int workoutRecordId) =>
    'active-workout:$workoutRecordId';

final class ActiveWorkoutDraft {
  final int setPosition;
  final int setNumber;
  final int exercisePosition;
  final bool isResting;
  final int? restStartedAtMs;
  final int? pendingRestSecs;
  final bool isRoundRest;

  final int? weightGrams;
  final int? reps;
  final WorkoutSetExerciseDifficultyType? difficultyType;
  final int? difficultyValue;

  final int? cardioAccumulatedMs;
  final int? cardioRunningSinceMs;
  final bool cardioPaused;
  final int? cardioQuantity;
  final int? cardioDurationSecs;
  final int? cardioRpe;

  const ActiveWorkoutDraft({
    required this.setPosition,
    required this.setNumber,
    required this.exercisePosition,
    this.isResting = false,
    this.restStartedAtMs,
    this.pendingRestSecs,
    this.isRoundRest = true,
    this.weightGrams,
    this.reps,
    this.difficultyType,
    this.difficultyValue,
    this.cardioAccumulatedMs,
    this.cardioRunningSinceMs,
    this.cardioPaused = false,
    this.cardioQuantity,
    this.cardioDurationSecs,
    this.cardioRpe,
  });

  bool matchesCursor({
    required int setPosition,
    required int setNumber,
    required int exercisePosition,
  }) =>
      this.setPosition == setPosition &&
      this.setNumber == setNumber &&
      this.exercisePosition == exercisePosition;

  Map<String, dynamic> toJson() => {
    'setPosition': setPosition,
    'setNumber': setNumber,
    'exercisePosition': exercisePosition,
    'isResting': isResting,
    'restStartedAtMs': restStartedAtMs,
    'pendingRestSecs': pendingRestSecs,
    'isRoundRest': isRoundRest,
    'weightGrams': weightGrams,
    'reps': reps,
    'difficultyType': difficultyType?.name,
    'difficultyValue': difficultyValue,
    'cardioAccumulatedMs': cardioAccumulatedMs,
    'cardioRunningSinceMs': cardioRunningSinceMs,
    'cardioPaused': cardioPaused,
    'cardioQuantity': cardioQuantity,
    'cardioDurationSecs': cardioDurationSecs,
    'cardioRpe': cardioRpe,
  };

  String encode() => jsonEncode(toJson());

  static ActiveWorkoutDraft? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final diffTypeRaw = decoded['difficultyType'];
      WorkoutSetExerciseDifficultyType? diffType;
      if (diffTypeRaw is String) {
        diffType = WorkoutSetExerciseDifficultyType.values
            .where((t) => t.name == diffTypeRaw)
            .firstOrNull;
      }
      return ActiveWorkoutDraft(
        setPosition: decoded['setPosition'] as int,
        setNumber: decoded['setNumber'] as int,
        exercisePosition: decoded['exercisePosition'] as int,
        isResting: decoded['isResting'] as bool? ?? false,
        restStartedAtMs: decoded['restStartedAtMs'] as int?,
        pendingRestSecs: decoded['pendingRestSecs'] as int?,
        isRoundRest: decoded['isRoundRest'] as bool? ?? true,
        weightGrams: decoded['weightGrams'] as int?,
        reps: decoded['reps'] as int?,
        difficultyType: diffType,
        difficultyValue: decoded['difficultyValue'] as int?,
        cardioAccumulatedMs: decoded['cardioAccumulatedMs'] as int?,
        cardioRunningSinceMs: decoded['cardioRunningSinceMs'] as int?,
        cardioPaused: decoded['cardioPaused'] as bool? ?? false,
        cardioQuantity: decoded['cardioQuantity'] as int?,
        cardioDurationSecs: decoded['cardioDurationSecs'] as int?,
        cardioRpe: decoded['cardioRpe'] as int?,
      );
    } catch (_) {
      return null;
    }
  }
}
