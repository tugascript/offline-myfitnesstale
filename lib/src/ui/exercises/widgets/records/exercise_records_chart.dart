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
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../data/utils/strength_trend_calculator.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import './editors/exercise_record_point_details_modal.dart';

/// Memoized strength progression chart supporting Est. 1RM, Weight, and Volume
/// metrics with daily-best gap-adjusted EWMA trendlines (respecting
/// [ExerciseWeightProgress.negative] for assisted exercises).
class ExerciseRecordsChart extends StatefulWidget {
  final Units units;
  final List<ExerciseRecordDto> records;
  final ExerciseDto exercise;
  final bool isLoading;

  const ExerciseRecordsChart({
    super.key,
    required this.units,
    required this.records,
    required this.exercise,
    required this.isLoading,
  });

  @override
  State<ExerciseRecordsChart> createState() => _ExerciseRecordsChartState();
}

class _ExerciseRecordsChartState extends State<ExerciseRecordsChart> {
  StrengthChartMetric _metric = StrengthChartMetric.estimatedMax;
  late List<AppLineChartPoint<ExerciseRecordDto>> _points;
  late StrengthTrendResult _trend;
  late List<({DateTime date, double value})>? _overlayPoints;
  late String _unitLabel;
  late String _peakDisplay;
  late String _trendDisplay;
  late String _rateDisplay;
  late String _avgVolumeDisplay;

  ExerciseWeightProgress get _weightProgress {
    final details = widget.exercise.details;
    if (details is StrengthExerciseDetails) {
      return details.weightProgress;
    }
    return ExerciseWeightProgress.positive;
  }

  double _toDisplayWeight(double grams, bool isMetric) {
    final rounded = grams.round();
    return isMetric
        ? Converters.gramsToKg(rounded)
        : Converters.gramsToLbs(rounded);
  }

  @override
  void initState() {
    super.initState();
    _recomputeSeries();
  }

  @override
  void didUpdateWidget(covariant ExerciseRecordsChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!identical(oldWidget.records, widget.records) &&
            !listEquals(oldWidget.records, widget.records)) ||
        oldWidget.units != widget.units ||
        oldWidget.exercise.id != widget.exercise.id ||
        oldWidget.exercise.details != widget.exercise.details) {
      _recomputeSeries();
    }
  }

  void _recomputeSeries() {
    final isMetric = widget.units == Units.metric;
    _unitLabel = isMetric ? 'kg' : 'lbs';

    _points = widget.records
        .map(
          (r) => AppLineChartPoint<ExerciseRecordDto>(
            date: r.recordDate,
            value: _toDisplayWeight(
              StrengthTrendCalculator.valueForRecord(r, _metric),
              isMetric,
            ),
            payload: r,
          ),
        )
        .toList(growable: false);

    _trend = StrengthTrendCalculator.calculate(
      widget.records,
      metric: _metric,
      weightProgress: _weightProgress,
    );

    _overlayPoints = _trend.hasTrendLine
        ? _trend.trendPoints
              .map(
                (p) =>
                    (date: p.date, value: _toDisplayWeight(p.value, isMetric)),
              )
              .toList(growable: false)
        : null;

    if (_trend.peakValue != null) {
      final peak = _toDisplayWeight(_trend.peakValue!, isMetric);
      _peakDisplay = _metric == StrengthChartMetric.volume
          ? '${peak.toStringAsFixed(0)} $_unitLabel'
          : '${peak.toStringAsFixed(1)} $_unitLabel';
    } else {
      _peakDisplay = '-';
    }

    if (_trend.currentTrendGrams != null) {
      _trendDisplay =
          '${_toDisplayWeight(_trend.currentTrendGrams!, isMetric).toStringAsFixed(1)} $_unitLabel';
    } else {
      _trendDisplay = '-';
    }

    _rateDisplay = formatWeeklyRate(
      _trend.weeklyRateGrams != null
          ? _toDisplayWeight(_trend.weeklyRateGrams!, isMetric)
          : null,
      _unitLabel,
    );

    if (_trend.averageValue != null) {
      _avgVolumeDisplay =
          '${_toDisplayWeight(_trend.averageValue!, isMetric).toStringAsFixed(0)} $_unitLabel';
    } else {
      _avgVolumeDisplay = '-';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isVolume = _metric == StrengthChartMetric.volume;
    final isNegative = _trend.isNegativeProgress;

    final yLabelText = switch (_metric) {
      StrengthChartMetric.estimatedMax => 'Est. 1RM ($_unitLabel)',
      StrengthChartMetric.weight => 'Weight ($_unitLabel)',
      StrengthChartMetric.volume => 'Volume ($_unitLabel)',
    };
    final yIcon = switch (_metric) {
      StrengthChartMetric.estimatedMax => Icons.fitness_center,
      StrengthChartMetric.weight => Icons.scale,
      StrengthChartMetric.volume => Icons.bar_chart,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSegmentedButton<StrengthChartMetric>(
          key: const ValueKey('strength-chart-metric-toggle'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: StrengthChartMetric.estimatedMax,
              label: Text(
                'Est. 1RM',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.smallFontSize),
              ),
            ),
            ButtonSegment(
              value: StrengthChartMetric.weight,
              label: Text(
                'Weight',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.smallFontSize),
              ),
            ),
            ButtonSegment(
              value: StrengthChartMetric.volume,
              label: Text(
                'Volume',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.smallFontSize),
              ),
            ),
          ],
          selected: {_metric},
          onSelectionChanged: (selection) {
            if (selection.isNotEmpty) {
              setState(() {
                _metric = selection.first;
                _recomputeSeries();
              });
            }
          },
        ),
        SizedBox(height: sizes.spacing),
        if (widget.records.isNotEmpty) ...[
          if (!isVolume && _trend.hasTrendLine)
            EwmaTrendSummary(
              leadingMetrics: [
                AppMetricTile(
                  key: const ValueKey('strength-peak-metric'),
                  label: isNegative ? 'Lowest Assist' : 'Peak',
                  value: _peakDisplay,
                  icon: isNegative ? Icons.arrow_downward : Icons.emoji_events,
                  iconColor: colors.primaryEmphasis,
                ),
              ],
              trendMetricKey: const ValueKey('strength-trend-metric'),
              trendValue: _trendDisplay,
              weeklyRateMetricKey: const ValueKey(
                'strength-weekly-rate-metric',
              ),
              weeklyRateValue: _rateDisplay,
              primaryLegendLabel: 'Logged',
            )
          else
            Wrap(
              spacing: sizes.spacing,
              runSpacing: sizes.halfSpacing,
              children: [
                AppMetricTile(
                  key: const ValueKey('strength-peak-metric'),
                  label: isVolume
                      ? 'Peak Set'
                      : (isNegative ? 'Lowest Assist' : 'Peak'),
                  value: _peakDisplay,
                  icon: isNegative ? Icons.arrow_downward : Icons.emoji_events,
                  iconColor: colors.primaryEmphasis,
                ),
                if (isVolume)
                  AppMetricTile(
                    key: const ValueKey('strength-avg-volume-metric'),
                    label: 'Avg Set',
                    value: _avgVolumeDisplay,
                    icon: Icons.bar_chart,
                    iconColor: colors.textMuted,
                  ),
              ],
            ),
          SizedBox(height: sizes.halfSpacing),
        ],
        AppLineChart<ExerciseRecordDto>(
          points: _points,
          overlayPoints: _overlayPoints,
          overlayColor: colors.accentPurple,
          overlaySemanticsLabel: 'EWMA trendline',
          defaultXAxisTitle: 'Date',
          yFractionDigits: isVolume ? 0 : 1,
          emptyMessage: widget.records.isEmpty
              ? 'No data available'
              : 'No exercise logs',
          yAxisLabel: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                yIcon,
                size: sizes.iconSm,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              SizedBox(width: sizes.quarterSpacing),
              Text(
                yLabelText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: sizes.fontSize,
                ),
              ),
            ],
          ),
          onPointTap: (point) {
            ExerciseRecordPointDetailsModal.show(
              context: context,
              units: widget.units,
              record: point.payload,
              exercise: widget.exercise,
              isLoading: widget.isLoading,
            );
          },
        ),
      ],
    );
  }
}
