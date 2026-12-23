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

import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Strategy for aggregating multiple samples recorded on the same local
/// calendar day before applying gap-adjusted EWMA smoothing.
enum DailyAggregation { average, max, min }

final class EwmaTrendPoint extends Equatable {
  final DateTime date;
  final double value;

  const EwmaTrendPoint({required this.date, required this.value});

  @override
  List<Object?> get props => [date, value];
}

final class EwmaTrendResult extends Equatable {
  final List<EwmaTrendPoint> trendPoints;
  final double? currentTrend;
  final double? weeklyRate;
  final ({int index, int spanDays})? weeklyReference;

  const EwmaTrendResult({
    required this.trendPoints,
    required this.currentTrend,
    required this.weeklyRate,
    this.weeklyReference,
  });

  static const EwmaTrendResult empty = EwmaTrendResult(
    trendPoints: [],
    currentTrend: null,
    weeklyRate: null,
    weeklyReference: null,
  );

  bool get hasTrendLine => trendPoints.length >= 2;
  bool get hasWeeklyRate => weeklyRate != null;

  @override
  List<Object?> get props => [
    trendPoints,
    currentTrend,
    weeklyRate,
    weeklyReference,
  ];
}

/// Computes a gap-adjusted Exponentially Weighted Moving Average (EWMA) trend
/// line (`effectiveAlpha = 1 - (1 - alpha)^deltaDays`) over local calendar days.
abstract final class EwmaTrendCalculator {
  static const double defaultAlpha = 0.1;

  static EwmaTrendResult calculate(
    List<({DateTime date, double value})> samples, {
    double alpha = defaultAlpha,
    DailyAggregation aggregation = DailyAggregation.average,
  }) {
    if (!alpha.isFinite || alpha <= 0 || alpha > 1) {
      throw ArgumentError.value(alpha, 'alpha', 'Must be finite and in (0, 1]');
    }
    if (samples.isEmpty) {
      return EwmaTrendResult.empty;
    }

    // Group samples by local calendar day using UTC midnight keys so
    // calendar-day differences are immune to DST transitions.
    final dailyBuckets =
        <
          DateTime,
          ({double sum, int count, double best, DateTime latestDate})
        >{};

    for (final sample in samples) {
      if (!sample.value.isFinite) continue;
      final local = sample.date.toLocal();
      final day = DateTime.utc(local.year, local.month, local.day);
      final existing = dailyBuckets[day];
      if (existing == null) {
        dailyBuckets[day] = (
          sum: sample.value,
          count: 1,
          best: sample.value,
          latestDate: sample.date,
        );
      } else {
        final nextBest = switch (aggregation) {
          DailyAggregation.average => existing.best,
          DailyAggregation.max =>
            sample.value > existing.best ? sample.value : existing.best,
          DailyAggregation.min =>
            sample.value < existing.best ? sample.value : existing.best,
        };
        dailyBuckets[day] = (
          sum: existing.sum + sample.value,
          count: existing.count + 1,
          best: nextBest,
          latestDate: sample.date.isAfter(existing.latestDate)
              ? sample.date
              : existing.latestDate,
        );
      }
    }

    if (dailyBuckets.isEmpty) {
      return EwmaTrendResult.empty;
    }

    final sortedDays = dailyBuckets.keys.toList()..sort();
    final trendPoints = <EwmaTrendPoint>[];
    final trendDayKeys = <DateTime>[];

    double? trend;
    DateTime? prevDay;

    for (final day in sortedDays) {
      final entry = dailyBuckets[day]!;
      final observed = switch (aggregation) {
        DailyAggregation.average => entry.sum / entry.count,
        DailyAggregation.max || DailyAggregation.min => entry.best,
      };

      if (trend == null || prevDay == null) {
        trend = observed;
      } else {
        final deltaDays = math.max(1, day.difference(prevDay).inDays);
        final effectiveAlpha = deltaDays == 1
            ? alpha
            : 1.0 - math.pow(1.0 - alpha, deltaDays);
        trend = trend + effectiveAlpha * (observed - trend);
      }

      // Emit the bucket's latest actual timestamp so overlay X coordinates
      // align horizontally with the primary plotted points.
      trendPoints.add(EwmaTrendPoint(date: entry.latestDate, value: trend));
      trendDayKeys.add(day);
      prevDay = day;
    }

    if (trendPoints.length < 2) {
      return EwmaTrendResult(
        trendPoints: List<EwmaTrendPoint>.unmodifiable(trendPoints),
        currentTrend: null,
        weeklyRate: null,
      );
    }

    final latest = trendPoints.last;
    final latestDayKey = trendDayKeys.last;
    double? weeklyRate;
    ({int index, int spanDays})? weeklyReference;
    final totalSpanDays = latestDayKey.difference(trendDayKeys.first).inDays;
    if (totalSpanDays >= 7) {
      // Compare against the most recent point at least 7 calendar days prior
      // (preferring the point closest to 7 days back for responsiveness).
      var refIndex = 0;
      for (var i = 0; i < trendDayKeys.length; i++) {
        final span = latestDayKey.difference(trendDayKeys[i]).inDays;
        if (span >= 7) {
          refIndex = i;
        } else {
          break;
        }
      }
      final refSpanDays = latestDayKey
          .difference(trendDayKeys[refIndex])
          .inDays;
      if (refSpanDays >= 7) {
        weeklyReference = (index: refIndex, spanDays: refSpanDays);
        weeklyRate =
            (latest.value - trendPoints[refIndex].value) * (7.0 / refSpanDays);
      }
    }

    return EwmaTrendResult(
      trendPoints: List<EwmaTrendPoint>.unmodifiable(trendPoints),
      currentTrend: latest.value,
      weeklyRate: weeklyRate,
      weeklyReference: weeklyReference,
    );
  }
}
