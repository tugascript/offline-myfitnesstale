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
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/ewma_trend_calculator.dart';
import 'package:myfitnesstale/src/data/utils/strength_trend_calculator.dart';

ExerciseRecordDto _record({
  required int id,
  required DateTime date,
  required int weight,
  required int reps,
  required int maxStrength,
}) => ExerciseRecordDto(
  id: id,
  exerciseId: 1,
  weight: weight,
  reps: reps,
  maxStrength: maxStrength,
  recordDate: date,
);

void main() {
  group('EwmaTrendCalculator', () {
    test('rejects non-finite or out-of-range alpha', () {
      expect(
        () => EwmaTrendCalculator.calculate(const [], alpha: 0),
        throwsArgumentError,
      );
      expect(
        () => EwmaTrendCalculator.calculate(const [], alpha: 1.5),
        throwsArgumentError,
      );
      expect(
        () => EwmaTrendCalculator.calculate(const [], alpha: double.nan),
        throwsArgumentError,
      );
    });

    test('applies gap-adjusted smoothing across multi-day gaps', () {
      final result = EwmaTrendCalculator.calculate([
        (date: DateTime(2026, 5, 1, 9), value: 100),
        (date: DateTime(2026, 5, 11, 9), value: 120),
      ], alpha: 0.1);

      expect(result.trendPoints, hasLength(2));
      expect(result.trendPoints.first.value, 100);
      // 1 - 0.9^10 ≈ 0.6513215599 -> 100 + 20 * 0.6513215599 ≈ 113.0264
      expect(result.trendPoints.last.value, closeTo(113.0264, 0.01));
      expect(result.hasWeeklyRate, isTrue);
      expect(result.weeklyRate, closeTo((113.0264 - 100) * (7.0 / 10.0), 0.01));
    });
  });

  group('StrengthTrendCalculator', () {
    test('uses daily max on positive progression (ignores warm-up set)', () {
      final result = StrengthTrendCalculator.calculate(
        [
          _record(
            id: 1,
            date: DateTime(2026, 6, 1, 8),
            weight: 60000,
            reps: 5,
            maxStrength: 70000,
          ),
          _record(
            id: 2,
            date: DateTime(2026, 6, 1, 9),
            weight: 100000,
            reps: 5,
            maxStrength: 116667,
          ),
          _record(
            id: 3,
            date: DateTime(2026, 6, 8, 9),
            weight: 105000,
            reps: 5,
            maxStrength: 122500,
          ),
        ],
        metric: StrengthChartMetric.estimatedMax,
        weightProgress: ExerciseWeightProgress.positive,
      );

      expect(result.isNegativeProgress, isFalse);
      expect(result.peakValue, 122500);
      expect(result.trendPoints, hasLength(2));
      expect(result.trendPoints.first.value, 116667);
      expect(result.hasTrendLine, isTrue);
      expect(result.hasWeeklyRate, isTrue);
      expect(result.weeklyRateGrams, greaterThan(0));
    });

    test('uses daily min on negative/assisted progression', () {
      final result = StrengthTrendCalculator.calculate(
        [
          _record(
            id: 1,
            date: DateTime(2026, 6, 1, 8),
            weight: 30000,
            reps: 8,
            maxStrength: 38000,
          ),
          _record(
            id: 2,
            date: DateTime(2026, 6, 1, 9),
            weight: 20000,
            reps: 8,
            maxStrength: 25333,
          ),
          _record(
            id: 3,
            date: DateTime(2026, 6, 10, 9),
            weight: 15000,
            reps: 8,
            maxStrength: 19000,
          ),
        ],
        metric: StrengthChartMetric.weight,
        weightProgress: ExerciseWeightProgress.negative,
      );

      expect(result.isNegativeProgress, isTrue);
      expect(result.peakValue, 15000);
      expect(result.trendPoints, hasLength(2));
      expect(result.trendPoints.first.value, 20000);
      expect(result.weeklyRateGrams, lessThan(0));
    });

    test('omits weekly rate when span is under 7 calendar days', () {
      final result = StrengthTrendCalculator.calculate(
        [
          _record(
            id: 1,
            date: DateTime(2026, 6, 1, 9),
            weight: 80000,
            reps: 5,
            maxStrength: 93333,
          ),
          _record(
            id: 2,
            date: DateTime(2026, 6, 6, 9),
            weight: 82500,
            reps: 5,
            maxStrength: 96250,
          ),
        ],
        metric: StrengthChartMetric.estimatedMax,
        weightProgress: ExerciseWeightProgress.positive,
      );

      expect(result.hasTrendLine, isTrue);
      expect(result.hasWeeklyRate, isFalse);
    });

    test('computes peak and average without trendline for volume metric', () {
      final result = StrengthTrendCalculator.calculate(
        [
          _record(
            id: 1,
            date: DateTime(2026, 6, 1, 9),
            weight: 80000,
            reps: 10,
            maxStrength: 106667,
          ),
          _record(
            id: 2,
            date: DateTime(2026, 6, 8, 9),
            weight: 100000,
            reps: 5,
            maxStrength: 116667,
          ),
        ],
        metric: StrengthChartMetric.volume,
        weightProgress: ExerciseWeightProgress.positive,
      );

      expect(result.hasTrendLine, isFalse);
      expect(result.peakValue, 800000);
      expect(result.averageValue, 650000);
    });

    test('exposes weeklyReference matching EwmaTrendCalculator weeklyRate', () {
      final result = EwmaTrendCalculator.calculate([
        (date: DateTime(2026, 6, 1, 9), value: 70000),
        (date: DateTime(2026, 6, 2, 9), value: 70200),
        (date: DateTime(2026, 6, 9, 9), value: 71000),
      ]);

      expect(result.weeklyReference, isNotNull);
      final ref = result.weeklyReference!;
      expect(ref.spanDays, greaterThanOrEqualTo(7));
      final recomputed =
          (result.trendPoints.last.value -
              result.trendPoints[ref.index].value) *
          (7.0 / ref.spanDays);
      expect(result.weeklyRate, closeTo(recomputed, 1e-9));
    });
  });
}
