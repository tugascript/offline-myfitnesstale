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

import 'package:flutter/foundation.dart';

import '../../../../../data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import '../../../../../data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import '../../../../../data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import '../../../../../data/utils/enums.dart';

class WorkoutPlanWorkoutEditorData {
  final String internalId;
  final int? id;
  int? workoutId;
  String? workoutName;
  bool isCardio;
  bool isOptional;
  WorkoutTimeOfDay? timeOfDay;

  WorkoutPlanWorkoutEditorData({
    String? internalId,
    this.id,
    this.workoutId,
    this.workoutName,
    this.isCardio = false,
    this.isOptional = false,
    this.timeOfDay,
  }) : internalId = internalId ?? UniqueKey().toString();

  factory WorkoutPlanWorkoutEditorData.fromDto(WorkoutPlanWorkoutDto dto) {
    return WorkoutPlanWorkoutEditorData(
      id: dto.id,
      workoutId: dto.workoutId,
      workoutName: dto.workout?.name,
      isCardio: dto.workout?.isCardio ?? false,
      isOptional: dto.isOptional,
      timeOfDay: dto.timeOfDay,
    );
  }

  WorkoutPlanWorkoutEditorData copy() {
    return WorkoutPlanWorkoutEditorData(
      internalId: internalId,
      id: id,
      workoutId: workoutId,
      workoutName: workoutName,
      isCardio: isCardio,
      isOptional: isOptional,
      timeOfDay: timeOfDay,
    );
  }
}

class WorkoutPlanDayEditorData {
  final String internalId;
  final int? id;
  int day;
  bool isRestDay;
  bool isOptional;
  final bool initiallyExpanded;
  List<WorkoutPlanWorkoutEditorData> workouts;

  WorkoutPlanDayEditorData({
    String? internalId,
    this.id,
    required this.day,
    required this.isRestDay,
    this.isOptional = false,
    required this.workouts,
    this.initiallyExpanded = false,
  }) : internalId = internalId ?? UniqueKey().toString();

  factory WorkoutPlanDayEditorData.fromDto(WorkoutPlanDayDto dto) {
    return WorkoutPlanDayEditorData(
      id: dto.id,
      day: dto.day,
      isRestDay: dto.isRestDay,
      isOptional: dto.isOptional,
      workouts: (dto.planWorkouts ?? [])
          .map(WorkoutPlanWorkoutEditorData.fromDto)
          .toList(),
    );
  }

  WorkoutPlanDayEditorData copy() {
    return WorkoutPlanDayEditorData(
      internalId: internalId,
      id: id,
      day: day,
      isRestDay: isRestDay,
      isOptional: isOptional,
      initiallyExpanded: initiallyExpanded,
      workouts: workouts.map((w) => w.copy()).toList(),
    );
  }
}

class WorkoutPlanWeekEditorData {
  final String internalId;
  final int? id;
  final bool initiallyExpanded;
  int startWeek;
  int endWeek;
  WorkoutPhase? phase;
  List<WorkoutPlanDayEditorData> days;

  WorkoutPlanWeekEditorData({
    String? internalId,
    this.id,
    required this.startWeek,
    required this.endWeek,
    this.phase,
    required this.days,
    this.initiallyExpanded = false,
  }) : internalId = internalId ?? UniqueKey().toString();

  factory WorkoutPlanWeekEditorData.fromDto(WorkoutPlanWeekDto dto) {
    return WorkoutPlanWeekEditorData(
      id: dto.id,
      startWeek: dto.startWeek,
      endWeek: dto.endWeek,
      phase: dto.phase,
      days: dto.days.map(WorkoutPlanDayEditorData.fromDto).toList(),
    );
  }

  WorkoutPlanWeekEditorData copy() {
    return WorkoutPlanWeekEditorData(
      internalId: internalId,
      id: id,
      startWeek: startWeek,
      endWeek: endWeek,
      phase: phase,
      initiallyExpanded: initiallyExpanded,
      days: days.map((d) => d.copy()).toList(),
    );
  }
}
