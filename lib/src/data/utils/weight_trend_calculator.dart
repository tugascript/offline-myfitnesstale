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

import '../repositories/weight/dtos/weight_record_dto.dart';
import 'ewma_trend_calculator.dart';

final class WeightTrendPoint extends Equatable {
  final DateTime date;
  final int trendGrams;

  const WeightTrendPoint({required this.date, required this.trendGrams});

  @override
  List<Object?> get props => [date, trendGrams];
}

final class WeightTrendResult extends Equatable {
  final List<WeightTrendPoint> trendPoints;
  final int? currentTrendGrams;
  final double? weeklyRateGrams;

  const WeightTrendResult({
    required this.trendPoints,
    required this.currentTrendGrams,
    required this.weeklyRateGrams,
  });

  static const WeightTrendResult empty = WeightTrendResult(
    trendPoints: [],
    currentTrendGrams: null,
    weeklyRateGrams: null,
  );

  bool get hasTrendLine => trendPoints.length >= 2;
  bool get hasWeeklyRate => weeklyRateGrams != null;

  @override
  List<Object?> get props => [trendPoints, currentTrendGrams, weeklyRateGrams];
}

/// Computes an Exponentially Weighted Moving Average (EWMA) weight trendline
/// using gap-adjusted smoothing (`effectiveAlpha = 1 - (1 - alpha)^deltaDays`).
abstract final class WeightTrendCalculator {
  static const double defaultAlpha = EwmaTrendCalculator.defaultAlpha;

  static WeightTrendResult calculate(
    List<WeightRecordDto> records, {
    double alpha = defaultAlpha,
  }) {
    if (!alpha.isFinite || alpha <= 0 || alpha > 1) {
      throw ArgumentError.value(alpha, 'alpha', 'Must be finite and in (0, 1]');
    }
    if (records.isEmpty) {
      return WeightTrendResult.empty;
    }

    final ewma = EwmaTrendCalculator.calculate(
      [
        for (final r in records)
          (date: r.recordDate, value: r.weight.toDouble()),
      ],
      alpha: alpha,
      aggregation: DailyAggregation.average,
    );

    final trendPoints = [
      for (final p in ewma.trendPoints)
        WeightTrendPoint(date: p.date, trendGrams: p.value.round()),
    ];

    if (trendPoints.length < 2) {
      return WeightTrendResult(
        trendPoints: List<WeightTrendPoint>.unmodifiable(trendPoints),
        currentTrendGrams: null,
        weeklyRateGrams: null,
      );
    }

    final latest = trendPoints.last;
    // Preserve exact integer-rounded weekly rate calculation by matching the
    // reference day offset computed by EwmaTrendCalculator.
    double? weeklyRateGrams;
    if (ewma.hasWeeklyRate) {
      final sortedDays = <DateTime>{
        for (final r in records)
          DateTime.utc(
            r.recordDate.toLocal().year,
            r.recordDate.toLocal().month,
            r.recordDate.toLocal().day,
          ),
      }.toList()..sort();
      final latestDayKey = sortedDays.last;
      var refIndex = 0;
      for (var i = 0; i < sortedDays.length; i++) {
        if (latestDayKey.difference(sortedDays[i]).inDays >= 7) {
          refIndex = i;
        } else {
          break;
        }
      }
      final refSpanDays = latestDayKey.difference(sortedDays[refIndex]).inDays;
      if (refSpanDays >= 7) {
        weeklyRateGrams =
            (latest.trendGrams - trendPoints[refIndex].trendGrams) *
            (7.0 / refSpanDays);
      }
    }

    return WeightTrendResult(
      trendPoints: List<WeightTrendPoint>.unmodifiable(trendPoints),
      currentTrendGrams: latest.trendGrams,
      weeklyRateGrams: weeklyRateGrams,
    );
  }
}
