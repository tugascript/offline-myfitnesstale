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

import '../../../utils/enums.dart';
import '../../../utils/json_data.dart';

final class WeeklyTrainingVolumeDto extends Equatable {
  final DateTime weekStart;
  final int sessions;
  final int strengthSets;
  final int tonnageGrams;
  final int cardioDurationSecs;

  const WeeklyTrainingVolumeDto({
    required this.weekStart,
    required this.sessions,
    required this.strengthSets,
    required this.tonnageGrams,
    required this.cardioDurationSecs,
  });

  @override
  List<Object?> get props => [
    weekStart,
    sessions,
    strengthSets,
    tonnageGrams,
    cardioDurationSecs,
  ];
}

final class MuscleGroupVolumeDto extends Equatable {
  final MuscleGroup muscleGroup;
  final double totalSets;
  final double avgWeeklySets;

  const MuscleGroupVolumeDto({
    required this.muscleGroup,
    required this.totalSets,
    required this.avgWeeklySets,
  });

  @override
  List<Object?> get props => [muscleGroup, totalSets, avgWeeklySets];
}

final class TrainingAnalyticsDto extends Equatable {
  final int weeks;
  final int totalSessions;
  final int strengthSessions;
  final int cardioSessions;
  final double avgSessionsPerWeek;
  final int totalStrengthSets;
  final int totalTonnageGrams;
  final int totalCardioDurationSecs;
  final List<WeeklyTrainingVolumeDto> weeklyBuckets;
  final List<MuscleGroupVolumeDto> muscleGroupVolumes;
  final Map<Muscle, double> muscleWeeklySets;
  final TargetMuscles heatmapMuscles;

  const TrainingAnalyticsDto({
    required this.weeks,
    required this.totalSessions,
    required this.strengthSessions,
    required this.cardioSessions,
    required this.avgSessionsPerWeek,
    required this.totalStrengthSets,
    required this.totalTonnageGrams,
    required this.totalCardioDurationSecs,
    required this.weeklyBuckets,
    required this.muscleGroupVolumes,
    required this.muscleWeeklySets,
    required this.heatmapMuscles,
  });

  bool get isEmpty => totalSessions == 0;

  factory TrainingAnalyticsDto.empty({int weeks = 4}) {
    return TrainingAnalyticsDto(
      weeks: weeks,
      totalSessions: 0,
      strengthSessions: 0,
      cardioSessions: 0,
      avgSessionsPerWeek: 0,
      totalStrengthSets: 0,
      totalTonnageGrams: 0,
      totalCardioDurationSecs: 0,
      weeklyBuckets: const [],
      muscleGroupVolumes: const [],
      muscleWeeklySets: const {},
      heatmapMuscles: const TargetMuscles(primary: {}, secondary: {}),
    );
  }

  @override
  List<Object?> get props => [
    weeks,
    totalSessions,
    strengthSessions,
    cardioSessions,
    avgSessionsPerWeek,
    totalStrengthSets,
    totalTonnageGrams,
    totalCardioDurationSecs,
    weeklyBuckets,
    muscleGroupVolumes,
    muscleWeeklySets,
    heatmapMuscles,
  ];
}
