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

final class WorkoutPlanWorkoutSeedData extends Equatable {
  final String workoutName;
  final WorkoutTimeOfDay timeOfDay;
  final bool isOptional;

  const WorkoutPlanWorkoutSeedData({
    required this.workoutName,
    required this.timeOfDay,
    this.isOptional = false,
  });

  factory WorkoutPlanWorkoutSeedData.fromJson(Map<String, dynamic> json) {
    return WorkoutPlanWorkoutSeedData(
      workoutName: json['workout_name'] as String,
      timeOfDay: WorkoutTimeOfDay.fromValue(json['time_of_day'] as String),
      isOptional: (json['is_optional'] as bool?) ?? false,
    );
  }

  @override
  List<Object?> get props => [workoutName, timeOfDay, isOptional];
}

final class WorkoutPlanDaySeedData extends Equatable {
  final bool isRestDay;
  final bool isOptional;
  final List<WorkoutPlanWorkoutSeedData> workouts;

  const WorkoutPlanDaySeedData({
    this.isRestDay = false,
    this.isOptional = false,
    required this.workouts,
  });

  factory WorkoutPlanDaySeedData.fromJson(Map<String, dynamic> json) {
    return WorkoutPlanDaySeedData(
      isRestDay: (json['is_rest_day'] as bool?) ?? false,
      isOptional: (json['is_optional'] as bool?) ?? false,
      workouts: (json['workouts'] as List<dynamic>)
          .map(
            (w) =>
                WorkoutPlanWorkoutSeedData.fromJson(w as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [isRestDay, isOptional, workouts];
}

final class WorkoutPlanWeekSeedData extends Equatable {
  final int startWeek;
  final int endWeek;
  final WorkoutPhase phase;
  final WorkoutPlanWeekScheduleMode scheduleMode;
  final List<WorkoutPlanDaySeedData> days;

  const WorkoutPlanWeekSeedData({
    required this.startWeek,
    required this.endWeek,
    required this.phase,
    this.scheduleMode = WorkoutPlanWeekScheduleMode.automatic,
    required this.days,
  });

  factory WorkoutPlanWeekSeedData.fromJson(Map<String, dynamic> json) {
    return WorkoutPlanWeekSeedData(
      startWeek: json['start_week'] as int,
      endWeek: json['end_week'] as int,
      phase: WorkoutPhase.fromValue(json['phase'] as String),
      scheduleMode: WorkoutPlanWeekScheduleMode.fromValue(
        (json['schedule_mode'] as String?) ??
            WorkoutPlanWeekScheduleMode.automatic.value,
      ),
      days: (json['days'] as List<dynamic>)
          .map(
            (d) => WorkoutPlanDaySeedData.fromJson(d as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [startWeek, endWeek, phase, scheduleMode, days];
}

final class WorkoutPlanSeedData extends Equatable {
  final String name;
  final String description;
  final Difficulty difficulty;
  final WorkoutPlanScheduleType scheduleType;
  final List<WorkoutPlanWeekSeedData> weeks;

  const WorkoutPlanSeedData({
    required this.name,
    required this.description,
    required this.difficulty,
    this.scheduleType = WorkoutPlanScheduleType.fixed,
    required this.weeks,
  });

  factory WorkoutPlanSeedData.fromJson(Map<String, dynamic> json) {
    return WorkoutPlanSeedData(
      name: json['name'] as String,
      description: json['description'] as String,
      difficulty: Difficulty.fromValue(json['difficulty'] as int),
      scheduleType: WorkoutPlanScheduleType.fromValue(
        json['schedule_type'] as String?,
      ),
      weeks: (json['weeks'] as List<dynamic>)
          .map(
            (w) => WorkoutPlanWeekSeedData.fromJson(w as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [
    name,
    description,
    difficulty,
    scheduleType,
    weeks,
  ];
}

final class WorkoutPlanSeedBundle extends Equatable {
  final int version;
  final List<WorkoutPlanSeedData> items;

  const WorkoutPlanSeedBundle({required this.version, required this.items});

  factory WorkoutPlanSeedBundle.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>;
    return WorkoutPlanSeedBundle(
      version: json['version'] as int,
      items: rawItems
          .map(
            (item) =>
                WorkoutPlanSeedData.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [version, items];
}
