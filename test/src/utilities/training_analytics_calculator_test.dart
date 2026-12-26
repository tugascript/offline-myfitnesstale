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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/training_analytics_calculator.dart';

void main() {
  test('returns empty analytics when there are no sessions in window', () {
    final result = TrainingAnalyticsCalculator.calculate(
      weeks: 4,
      now: DateTime(2026, 12, 23),
      sessions: const [],
      strengthSets: const [],
      cardioSets: const [],
    );
    expect(result.isEmpty, isTrue);
    expect(result.weeks, 4);
  });

  test(
    'aggregates tonnage, sessions, cardio duration, and primary/secondary sets',
    () {
      final now = DateTime(2026, 12, 23);
      final result = TrainingAnalyticsCalculator.calculate(
        weeks: 4,
        now: now,
        sessions: [
          AnalyticsWorkoutSession(
            id: 1,
            completedAt: DateTime(2026, 12, 22),
            isCardio: false,
          ),
          AnalyticsWorkoutSession(
            id: 2,
            completedAt: DateTime(2026, 12, 21),
            isCardio: true,
          ),
        ],
        strengthSets: const [
          AnalyticsStrengthSetEntry(
            workoutRecordId: 1,
            weightGrams: 100000,
            reps: 5,
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(
              primary: {Muscle.chest},
              secondary: {Muscle.chest, Muscle.triceps},
            ),
          ),
          AnalyticsStrengthSetEntry(
            workoutRecordId: 1,
            weightGrams: 100000,
            reps: 5,
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(
              primary: {Muscle.chest},
              secondary: {Muscle.triceps},
            ),
          ),
        ],
        cardioSets: const [
          AnalyticsCardioSetEntry(workoutRecordId: 2, durationSecs: 1800),
        ],
      );

      expect(result.totalSessions, 2);
      expect(result.strengthSessions, 1);
      expect(result.cardioSessions, 1);
      expect(result.totalStrengthSets, 2);
      expect(result.totalTonnageGrams, 1000000);
      expect(result.totalCardioDurationSecs, 1800);
      expect(result.weeklyBuckets.length, 4);
      // Duplicate chest in secondary must not inflate chest beyond 2.0 / 4.
      expect(result.muscleWeeklySets[Muscle.chest], 0.5);

      final weekIndices = TrainingAnalyticsCalculator.resolveSessionWeekIndices(
        weeks: 4,
        now: now,
        sessions: [
          AnalyticsWorkoutSession(
            id: 1,
            completedAt: DateTime(2026, 12, 22),
            isCardio: false,
          ),
          AnalyticsWorkoutSession(
            id: 2,
            completedAt: DateTime(2026, 12, 21),
            isCardio: true,
          ),
        ],
      );
      final aggregated = TrainingAnalyticsCalculator.calculateAggregated(
        weeks: 4,
        now: now,
        sessions: [
          AnalyticsWorkoutSession(
            id: 1,
            completedAt: DateTime(2026, 12, 22),
            isCardio: false,
          ),
          AnalyticsWorkoutSession(
            id: 2,
            completedAt: DateTime(2026, 12, 21),
            isCardio: true,
          ),
        ],
        weekIndexBySession: weekIndices,
        strengthSessionsData: const [
          AggregatedStrengthSessionEntry(
            workoutRecordId: 1,
            setCount: 2,
            tonnageGrams: 1000000,
          ),
        ],
        strengthExercisesData: const [
          AggregatedStrengthExerciseEntry(
            setCount: 2,
            muscleGroup: MuscleGroup.push,
            muscles: TargetMuscles(
              primary: {Muscle.chest},
              secondary: {Muscle.chest, Muscle.triceps},
            ),
          ),
        ],
        cardioSets: const [
          AnalyticsCardioSetEntry(workoutRecordId: 2, durationSecs: 1800),
        ],
      );
      expect(aggregated, result);
      expect(result.muscleWeeklySets[Muscle.triceps], 0.25);
      expect(result.heatmapMuscles.primary, contains(Muscle.chest));
      expect(result.heatmapMuscles.primary, contains(Muscle.triceps));
    },
  );

  test('excludes session from the Sunday immediately before windowStart (no -6 ~/ 7 leak)', () {
    final now = DateTime(2026, 12, 23); // Wednesday
    final windowStart = TrainingAnalyticsCalculator.windowStartFor(now, 4);
    final dayBeforeWindow = DateTime(
      windowStart.year,
      windowStart.month,
      windowStart.day - 1,
      23,
      30,
    );
    final result = TrainingAnalyticsCalculator.calculate(
      weeks: 4,
      now: now,
      sessions: [
        AnalyticsWorkoutSession(
          id: 1,
          completedAt: dayBeforeWindow,
          isCardio: false,
        ),
        AnalyticsWorkoutSession(
          id: 2,
          completedAt: windowStart,
          isCardio: false,
        ),
      ],
      strengthSets: const [
        AnalyticsStrengthSetEntry(
          workoutRecordId: 2,
          weightGrams: 50000,
          reps: 10,
          muscleGroup: null,
          muscles: null,
        ),
      ],
      cardioSets: const [],
    );
    expect(result.totalSessions, 1);
    expect(result.weeklyBuckets.first.sessions, 1);
    // Missing muscle metadata still counts toward sets & tonnage.
    expect(result.totalStrengthSets, 1);
    expect(result.totalTonnageGrams, 500000);
    expect(result.muscleGroupVolumes, isEmpty);
  });

  test('ignores strength sets with zero or negative reps', () {
    final now = DateTime(2026, 12, 20, 12, 0);
    final result = TrainingAnalyticsCalculator.calculate(
      weeks: 4,
      now: now,
      sessions: [
        AnalyticsWorkoutSession(id: 1, completedAt: now, isCardio: false),
      ],
      strengthSets: const [
        AnalyticsStrengthSetEntry(
          workoutRecordId: 1,
          weightGrams: 50000,
          reps: 0,
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        ),
        AnalyticsStrengthSetEntry(
          workoutRecordId: 1,
          weightGrams: 50000,
          reps: 8,
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        ),
      ],
      cardioSets: const [],
    );
    expect(result.totalStrengthSets, 1);
    expect(result.totalTonnageGrams, 400000);
    expect(result.muscleGroupVolumes.single.totalSets, 1.0);
  });
}
