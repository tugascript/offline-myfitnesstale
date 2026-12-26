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

import '../repositories/workouts/dtos/training_analytics_dto.dart';
import 'enums.dart';
import 'json_data.dart';

final class AnalyticsWorkoutSession {
  final int id;
  final DateTime completedAt;
  final bool isCardio;

  const AnalyticsWorkoutSession({
    required this.id,
    required this.completedAt,
    required this.isCardio,
  });
}

final class AnalyticsStrengthSetEntry {
  final int workoutRecordId;
  final int weightGrams;
  final int reps;
  final MuscleGroup? muscleGroup;
  final TargetMuscles? muscles;

  const AnalyticsStrengthSetEntry({
    required this.workoutRecordId,
    required this.weightGrams,
    required this.reps,
    required this.muscleGroup,
    required this.muscles,
  });
}

final class AnalyticsCardioSetEntry {
  final int workoutRecordId;
  final int durationSecs;

  const AnalyticsCardioSetEntry({
    required this.workoutRecordId,
    required this.durationSecs,
  });
}

final class AggregatedStrengthSessionEntry {
  final int workoutRecordId;
  final int setCount;
  final int tonnageGrams;

  const AggregatedStrengthSessionEntry({
    required this.workoutRecordId,
    required this.setCount,
    required this.tonnageGrams,
  });
}

final class AggregatedStrengthExerciseEntry {
  final int setCount;
  final MuscleGroup? muscleGroup;
  final TargetMuscles? muscles;

  const AggregatedStrengthExerciseEntry({
    required this.setCount,
    required this.muscleGroup,
    required this.muscles,
  });
}

/// Pure aggregator computing weekly volume, tonnage, cardio duration, and
/// muscle-group hard sets (primary = 1.0, secondary = 0.5).
abstract final class TrainingAnalyticsCalculator {
  /// Returns local calendar-day midnight for the Monday of [date]'s week.
  static DateTime startOfWeek(DateTime date) {
    final local = date.toLocal();
    return DateTime(local.year, local.month, local.day - (local.weekday - 1));
  }

  /// Returns local calendar-day midnight for the first week in a [weeks]-week
  /// window ending with the week containing [now].
  static DateTime windowStartFor(DateTime now, int weeks) {
    final safeWeeks = weeks <= 0 ? 4 : weeks;
    final currentWeekStart = startOfWeek(now);
    return DateTime(
      currentWeekStart.year,
      currentWeekStart.month,
      currentWeekStart.day - (safeWeeks - 1) * 7,
    );
  }

  static int _calendarDayDiff(DateTime a, DateTime b) {
    final utcA = DateTime.utc(a.year, a.month, a.day);
    final utcB = DateTime.utc(b.year, b.month, b.day);
    return utcA.difference(utcB).inDays;
  }

  /// Returns the session ID → week bucket index map for all [sessions]
  /// falling inside the [weeks]-week window ending with [now].
  static Map<int, int> resolveSessionWeekIndices({
    required int weeks,
    required DateTime now,
    required List<AnalyticsWorkoutSession> sessions,
  }) {
    final safeWeeks = weeks <= 0 ? 4 : weeks;
    final windowStart = windowStartFor(now, safeWeeks);
    final weekIndexBySession = <int, int>{};
    for (final session in sessions) {
      final ws = startOfWeek(session.completedAt);
      final diffDays = _calendarDayDiff(ws, windowStart);
      if (diffDays < 0) continue;
      final weekOffset = diffDays ~/ 7;
      if (weekOffset >= safeWeeks) continue;
      weekIndexBySession[session.id] = weekOffset;
    }
    return weekIndexBySession;
  }

  /// Computes analytics from SQL-pre-aggregated session/exercise totals.
  static TrainingAnalyticsDto calculateAggregated({
    required int weeks,
    required DateTime now,
    required List<AnalyticsWorkoutSession> sessions,
    required Map<int, int> weekIndexBySession,
    required List<AggregatedStrengthSessionEntry> strengthSessionsData,
    required List<AggregatedStrengthExerciseEntry> strengthExercisesData,
    required List<AnalyticsCardioSetEntry> cardioSets,
  }) {
    final safeWeeks = weeks <= 0 ? 4 : weeks;
    final windowStart = windowStartFor(now, safeWeeks);

    final bucketSessions = List<int>.filled(safeWeeks, 0);
    final bucketStrengthSets = List<int>.filled(safeWeeks, 0);
    final bucketTonnageGrams = List<int>.filled(safeWeeks, 0);
    final bucketCardioSecs = List<int>.filled(safeWeeks, 0);

    var strengthSessions = 0;
    var cardioSessions = 0;

    for (final session in sessions) {
      final weekOffset = weekIndexBySession[session.id];
      if (weekOffset == null) continue;
      bucketSessions[weekOffset]++;
      if (session.isCardio) {
        cardioSessions++;
      } else {
        strengthSessions++;
      }
    }

    final totalSessions = strengthSessions + cardioSessions;
    if (totalSessions == 0) {
      return TrainingAnalyticsDto.empty(weeks: safeWeeks);
    }

    var totalStrengthSets = 0;
    var totalTonnageGrams = 0;
    for (final entry in strengthSessionsData) {
      if (entry.setCount <= 0) continue;
      final weekOffset = weekIndexBySession[entry.workoutRecordId];
      if (weekOffset == null) continue;
      totalStrengthSets += entry.setCount;
      bucketStrengthSets[weekOffset] += entry.setCount;
      totalTonnageGrams += entry.tonnageGrams;
      bucketTonnageGrams[weekOffset] += entry.tonnageGrams;
    }

    final muscleGroupSets = <MuscleGroup, double>{};
    final muscleSets = <Muscle, double>{};
    for (final entry in strengthExercisesData) {
      if (entry.setCount <= 0) continue;
      final weight = entry.setCount.toDouble();
      final group = entry.muscleGroup;
      if (group != null) {
        muscleGroupSets[group] = (muscleGroupSets[group] ?? 0) + weight;
      }
      final muscles = entry.muscles;
      if (muscles != null) {
        for (final muscle in muscles.primary) {
          muscleSets[muscle] = (muscleSets[muscle] ?? 0) + weight;
        }
        for (final muscle in muscles.secondary) {
          if (muscles.primary.contains(muscle)) continue;
          muscleSets[muscle] = (muscleSets[muscle] ?? 0) + (weight * 0.5);
        }
      }
    }

    var totalCardioDurationSecs = 0;
    for (final entry in cardioSets) {
      final weekOffset = weekIndexBySession[entry.workoutRecordId];
      if (weekOffset == null) continue;
      if (entry.durationSecs > 0) {
        totalCardioDurationSecs += entry.durationSecs;
        bucketCardioSecs[weekOffset] += entry.durationSecs;
      }
    }

    return _buildDto(
      safeWeeks: safeWeeks,
      windowStart: windowStart,
      totalSessions: totalSessions,
      strengthSessions: strengthSessions,
      cardioSessions: cardioSessions,
      totalStrengthSets: totalStrengthSets,
      totalTonnageGrams: totalTonnageGrams,
      totalCardioDurationSecs: totalCardioDurationSecs,
      bucketSessions: bucketSessions,
      bucketStrengthSets: bucketStrengthSets,
      bucketTonnageGrams: bucketTonnageGrams,
      bucketCardioSecs: bucketCardioSecs,
      muscleGroupSets: muscleGroupSets,
      muscleSets: muscleSets,
    );
  }

  static TrainingAnalyticsDto _buildDto({
    required int safeWeeks,
    required DateTime windowStart,
    required int totalSessions,
    required int strengthSessions,
    required int cardioSessions,
    required int totalStrengthSets,
    required int totalTonnageGrams,
    required int totalCardioDurationSecs,
    required List<int> bucketSessions,
    required List<int> bucketStrengthSets,
    required List<int> bucketTonnageGrams,
    required List<int> bucketCardioSecs,
    required Map<MuscleGroup, double> muscleGroupSets,
    required Map<Muscle, double> muscleSets,
  }) {
    final weeklyBuckets = List<WeeklyTrainingVolumeDto>.unmodifiable([
      for (var i = 0; i < safeWeeks; i++)
        WeeklyTrainingVolumeDto(
          weekStart: DateTime(
            windowStart.year,
            windowStart.month,
            windowStart.day + i * 7,
          ),
          sessions: bucketSessions[i],
          strengthSets: bucketStrengthSets[i],
          tonnageGrams: bucketTonnageGrams[i],
          cardioDurationSecs: bucketCardioSecs[i],
        ),
    ]);

    final muscleGroupVolumes = List<MuscleGroupVolumeDto>.unmodifiable(
      muscleGroupSets.entries
          .map(
            (e) => MuscleGroupVolumeDto(
              muscleGroup: e.key,
              totalSets: e.value,
              avgWeeklySets: e.value / safeWeeks,
            ),
          )
          .toList()
        ..sort((a, b) => b.avgWeeklySets.compareTo(a.avgWeeklySets)),
    );

    final muscleWeeklySets = Map<Muscle, double>.unmodifiable({
      for (final e in muscleSets.entries) e.key: e.value / safeWeeks,
    });

    // Map weekly sets onto the two-tier MusclesDiagram heatmap:
    // muscles at or above 50% of the peak weekly volume are highlighted
    // primary (dark orange); all other trained muscles are secondary (light).
    final maxMuscleWeekly = muscleWeeklySets.values.fold<double>(
      0,
      (prev, v) => v > prev ? v : prev,
    );
    final highThreshold = maxMuscleWeekly * 0.5;
    final primaryHeatmap = <Muscle>{};
    final secondaryHeatmap = <Muscle>{};
    for (final entry in muscleWeeklySets.entries) {
      if (entry.value <= 0) continue;
      if (entry.value >= highThreshold && maxMuscleWeekly > 0) {
        primaryHeatmap.add(entry.key);
      } else {
        secondaryHeatmap.add(entry.key);
      }
    }

    return TrainingAnalyticsDto(
      weeks: safeWeeks,
      totalSessions: totalSessions,
      strengthSessions: strengthSessions,
      cardioSessions: cardioSessions,
      avgSessionsPerWeek: totalSessions / safeWeeks,
      totalStrengthSets: totalStrengthSets,
      totalTonnageGrams: totalTonnageGrams,
      totalCardioDurationSecs: totalCardioDurationSecs,
      weeklyBuckets: weeklyBuckets,
      muscleGroupVolumes: muscleGroupVolumes,
      muscleWeeklySets: muscleWeeklySets,
      heatmapMuscles: TargetMuscles(
        primary: primaryHeatmap,
        secondary: secondaryHeatmap,
      ),
    );
  }

  static TrainingAnalyticsDto calculate({
    required int weeks,
    required DateTime now,
    required List<AnalyticsWorkoutSession> sessions,
    required List<AnalyticsStrengthSetEntry> strengthSets,
    required List<AnalyticsCardioSetEntry> cardioSets,
  }) {
    final safeWeeks = weeks <= 0 ? 4 : weeks;
    final windowStart = windowStartFor(now, safeWeeks);

    final weekIndexBySession = <int, int>{};

    final bucketSessions = List<int>.filled(safeWeeks, 0);
    final bucketStrengthSets = List<int>.filled(safeWeeks, 0);
    final bucketTonnageGrams = List<int>.filled(safeWeeks, 0);
    final bucketCardioSecs = List<int>.filled(safeWeeks, 0);

    var strengthSessions = 0;
    var cardioSessions = 0;

    for (final session in sessions) {
      final ws = startOfWeek(session.completedAt);
      final diffDays = _calendarDayDiff(ws, windowStart);
      if (diffDays < 0) continue;
      final weekOffset = diffDays ~/ 7;
      if (weekOffset >= safeWeeks) continue;

      weekIndexBySession[session.id] = weekOffset;
      bucketSessions[weekOffset]++;
      if (session.isCardio) {
        cardioSessions++;
      } else {
        strengthSessions++;
      }
    }

    final totalSessions = strengthSessions + cardioSessions;
    if (totalSessions == 0) {
      return TrainingAnalyticsDto.empty(weeks: safeWeeks);
    }

    var totalStrengthSets = 0;
    var totalTonnageGrams = 0;
    final muscleGroupSets = <MuscleGroup, double>{};
    final muscleSets = <Muscle, double>{};

    for (final entry in strengthSets) {
      if (entry.reps <= 0) continue;
      final weekOffset = weekIndexBySession[entry.workoutRecordId];
      if (weekOffset == null) continue;

      totalStrengthSets++;
      bucketStrengthSets[weekOffset]++;
      final tonnage = (entry.weightGrams > 0 && entry.reps > 0)
          ? entry.weightGrams * entry.reps
          : 0;
      totalTonnageGrams += tonnage;
      bucketTonnageGrams[weekOffset] += tonnage;

      final group = entry.muscleGroup;
      if (group != null) {
        muscleGroupSets[group] = (muscleGroupSets[group] ?? 0) + 1.0;
      }

      final muscles = entry.muscles;
      if (muscles != null) {
        for (final muscle in muscles.primary) {
          muscleSets[muscle] = (muscleSets[muscle] ?? 0) + 1.0;
        }
        for (final muscle in muscles.secondary) {
          if (muscles.primary.contains(muscle)) continue;
          muscleSets[muscle] = (muscleSets[muscle] ?? 0) + 0.5;
        }
      }
    }

    var totalCardioDurationSecs = 0;
    for (final entry in cardioSets) {
      final weekOffset = weekIndexBySession[entry.workoutRecordId];
      if (weekOffset == null) continue;
      if (entry.durationSecs > 0) {
        totalCardioDurationSecs += entry.durationSecs;
        bucketCardioSecs[weekOffset] += entry.durationSecs;
      }
    }

    return _buildDto(
      safeWeeks: safeWeeks,
      windowStart: windowStart,
      totalSessions: totalSessions,
      strengthSessions: strengthSessions,
      cardioSessions: cardioSessions,
      totalStrengthSets: totalStrengthSets,
      totalTonnageGrams: totalTonnageGrams,
      totalCardioDurationSecs: totalCardioDurationSecs,
      bucketSessions: bucketSessions,
      bucketStrengthSets: bucketStrengthSets,
      bucketTonnageGrams: bucketTonnageGrams,
      bucketCardioSecs: bucketCardioSecs,
      muscleGroupSets: muscleGroupSets,
      muscleSets: muscleSets,
    );
  }
}
