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

import '../repositories/weight/dtos/weight_record_dto.dart';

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
  static const double defaultAlpha = 0.1;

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

    // Group and average records on the same local calendar day using UTC
    // midnight keys so calendar-day differences are immune to DST transitions.
    final dailyTotals =
        <DateTime, ({int sumGrams, int count, DateTime latestDate})>{};
    for (final record in records) {
      final local = record.recordDate.toLocal();
      final day = DateTime.utc(local.year, local.month, local.day);
      final existing = dailyTotals[day];
      if (existing == null) {
        dailyTotals[day] = (
          sumGrams: record.weight,
          count: 1,
          latestDate: record.recordDate,
        );
      } else {
        dailyTotals[day] = (
          sumGrams: existing.sumGrams + record.weight,
          count: existing.count + 1,
          latestDate: record.recordDate.isAfter(existing.latestDate)
              ? record.recordDate
              : existing.latestDate,
        );
      }
    }

    final sortedDays = dailyTotals.keys.toList()..sort();
    final trendPoints = <WeightTrendPoint>[];
    final trendDayKeys = <DateTime>[];

    double? trend;
    DateTime? prevDay;

    for (final day in sortedDays) {
      final entry = dailyTotals[day]!;
      final observed = entry.sumGrams / entry.count;

      if (trend == null || prevDay == null) {
        trend = observed;
      } else {
        final deltaDays = math.max(1, day.difference(prevDay).inDays);
        final effectiveAlpha = 1.0 - math.pow(1.0 - alpha, deltaDays);
        trend = trend + effectiveAlpha * (observed - trend);
      }

      // Emit the bucket's latest actual timestamp so overlay X coordinates
      // align horizontally with the primary scale points.
      trendPoints.add(
        WeightTrendPoint(date: entry.latestDate, trendGrams: trend.round()),
      );
      trendDayKeys.add(day);
      prevDay = day;
    }

    if (trendPoints.length < 2) {
      return WeightTrendResult(
        trendPoints: List<WeightTrendPoint>.unmodifiable(trendPoints),
        currentTrendGrams: null,
        weeklyRateGrams: null,
      );
    }

    final latest = trendPoints.last;
    final latestDayKey = trendDayKeys.last;
    double? weeklyRateGrams;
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
