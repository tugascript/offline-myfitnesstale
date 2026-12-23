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

import '../repositories/exercises/dtos/exercise_record_dto.dart';
import 'enums.dart';
import 'ewma_trend_calculator.dart';

enum StrengthChartMetric { estimatedMax, weight, volume }

final class StrengthTrendResult extends Equatable {
  final List<EwmaTrendPoint> trendPoints;
  final double? currentTrendGrams;
  final double? weeklyRateGrams;
  final double? peakValue;
  final double? averageValue;
  final bool isNegativeProgress;

  const StrengthTrendResult({
    required this.trendPoints,
    required this.currentTrendGrams,
    required this.weeklyRateGrams,
    required this.peakValue,
    required this.averageValue,
    required this.isNegativeProgress,
  });

  static const StrengthTrendResult empty = StrengthTrendResult(
    trendPoints: [],
    currentTrendGrams: null,
    weeklyRateGrams: null,
    peakValue: null,
    averageValue: null,
    isNegativeProgress: false,
  );

  bool get hasTrendLine => trendPoints.length >= 2;
  bool get hasWeeklyRate => weeklyRateGrams != null;

  @override
  List<Object?> get props => [
    trendPoints,
    currentTrendGrams,
    weeklyRateGrams,
    peakValue,
    averageValue,
    isNegativeProgress,
  ];
}

/// Computes summary stats and daily-best gap-adjusted EWMA trends for strength
/// exercise records across Est. 1RM, Weight, and Volume metrics.
abstract final class StrengthTrendCalculator {
  static double valueForRecord(
    ExerciseRecordDto record,
    StrengthChartMetric metric,
  ) => switch (metric) {
    StrengthChartMetric.estimatedMax => record.maxStrength.toDouble(),
    StrengthChartMetric.weight => record.weight.toDouble(),
    StrengthChartMetric.volume => (record.weight * record.reps).toDouble(),
  };

  static StrengthTrendResult calculate(
    List<ExerciseRecordDto> records, {
    required StrengthChartMetric metric,
    required ExerciseWeightProgress weightProgress,
    double alpha = EwmaTrendCalculator.defaultAlpha,
  }) {
    final isNegative =
        metric != StrengthChartMetric.volume &&
        weightProgress == ExerciseWeightProgress.negative;

    if (records.isEmpty) {
      return StrengthTrendResult(
        trendPoints: const [],
        currentTrendGrams: null,
        weeklyRateGrams: null,
        peakValue: null,
        averageValue: null,
        isNegativeProgress: isNegative,
      );
    }

    double? peak;
    double sum = 0;
    var count = 0;
    final collectSamples = metric != StrengthChartMetric.volume;
    final samples = collectSamples ? <({DateTime date, double value})>[] : null;

    for (final record in records) {
      final value = valueForRecord(record, metric);
      if (!value.isFinite) continue;
      sum += value;
      count++;
      if (peak == null) {
        peak = value;
      } else if (isNegative ? value < peak : value > peak) {
        peak = value;
      }
      samples?.add((date: record.recordDate, value: value));
    }

    if (count == 0) {
      return StrengthTrendResult(
        trendPoints: const [],
        currentTrendGrams: null,
        weeklyRateGrams: null,
        peakValue: null,
        averageValue: null,
        isNegativeProgress: isNegative,
      );
    }

    if (!collectSamples) {
      return StrengthTrendResult(
        trendPoints: const [],
        currentTrendGrams: null,
        weeklyRateGrams: null,
        peakValue: peak,
        averageValue: sum / count,
        isNegativeProgress: false,
      );
    }

    final ewma = EwmaTrendCalculator.calculate(
      samples!,
      alpha: alpha,
      aggregation: isNegative ? DailyAggregation.min : DailyAggregation.max,
    );

    return StrengthTrendResult(
      trendPoints: ewma.trendPoints,
      currentTrendGrams: ewma.currentTrend,
      weeklyRateGrams: ewma.weeklyRate,
      peakValue: peak,
      averageValue: sum / count,
      isNegativeProgress: isNegative,
    );
  }
}
