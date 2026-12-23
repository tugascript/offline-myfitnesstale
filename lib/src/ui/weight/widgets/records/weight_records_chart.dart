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

import '../../../../data/repositories/weight/dtos/weight_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/weight_trend_calculator.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import './editor/weight_record_point_details_modal.dart';

class WeightRecordsChart extends StatefulWidget {
  final Units units;
  final List<WeightRecordDto> records;

  const WeightRecordsChart({
    super.key,
    required this.units,
    required this.records,
  });

  @override
  State<WeightRecordsChart> createState() => _WeightRecordsChartState();
}

class _WeightRecordsChartState extends State<WeightRecordsChart> {
  late List<AppLineChartPoint<WeightRecordDto>> _points;
  late WeightTrendResult _trend;
  late List<({DateTime date, double value})>? _overlayPoints;
  late String _rateDisplay;
  late String _unitLabel;

  double _toDisplayWeight(int grams, bool isMetric) =>
      isMetric ? Converters.gramsToKg(grams) : Converters.gramsToLbs(grams);

  @override
  void initState() {
    super.initState();
    _recomputeSeries();
  }

  @override
  void didUpdateWidget(covariant WeightRecordsChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!identical(oldWidget.records, widget.records) &&
            !listEquals(oldWidget.records, widget.records)) ||
        oldWidget.units != widget.units) {
      _recomputeSeries();
    }
  }

  void _recomputeSeries() {
    final isMetric = widget.units == Units.metric;
    _unitLabel = isMetric ? 'kg' : 'lbs';

    _points = widget.records
        .map(
          (r) => AppLineChartPoint<WeightRecordDto>(
            date: r.recordDate,
            value: _toDisplayWeight(r.weight, isMetric),
            payload: r,
          ),
        )
        .toList(growable: false);

    _trend = WeightTrendCalculator.calculate(widget.records);
    _overlayPoints = _trend.hasTrendLine
        ? _trend.trendPoints
              .map(
                (p) => (
                  date: p.date,
                  value: _toDisplayWeight(p.trendGrams, isMetric),
                ),
              )
              .toList(growable: false)
        : null;

    if (_trend.weeklyRateGrams != null) {
      final rawConverted = _toDisplayWeight(
        _trend.weeklyRateGrams!.round(),
        isMetric,
      );
      final normalized = rawConverted.abs() < 0.005 ? 0.0 : rawConverted;
      final sign = normalized > 0 ? '+' : '';
      _rateDisplay = '$sign${normalized.toStringAsFixed(2)} $_unitLabel/wk';
    } else {
      _rateDisplay = 'Need 7+ days';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isMetric = widget.units == Units.metric;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_trend.hasTrendLine) ...[
          Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.halfSpacing,
            children: [
              AppMetricTile(
                key: const ValueKey('weight-trend-metric'),
                label: 'Trend',
                value:
                    '${_toDisplayWeight(_trend.currentTrendGrams!, isMetric).toStringAsFixed(1)} $_unitLabel',
                icon: Icons.show_chart,
                iconColor: colors.accentPurple,
              ),
              AppMetricTile(
                key: const ValueKey('weight-weekly-rate-metric'),
                label: 'Weekly Rate',
                value: _rateDisplay,
                icon: Icons.trending_flat,
                iconColor: colors.textMuted,
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.quarterSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _LegendItem(color: theme.colorScheme.primary, label: 'Scale'),
              _LegendItem(
                color: colors.accentPurple,
                label: 'Trend (EWMA)',
                isDashed: true,
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
        ],
        AppLineChart<WeightRecordDto>(
          points: _points,
          overlayPoints: _overlayPoints,
          overlayColor: colors.accentPurple,
          overlaySemanticsLabel: 'EWMA trendline',
          defaultXAxisTitle: 'Date',
          emptyMessage: widget.records.isEmpty
              ? 'No data available'
              : 'No weight records',
          yAxisLabel: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.monitor_weight, size: sizes.iconSm),
              SizedBox(width: sizes.quarterSpacing),
              Text(
                'Weight (${isMetric ? 'KG' : 'LBS'})',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.textSubtle,
                  fontWeight: FontWeight.w600,
                  fontSize: sizes.fontSize,
                ),
              ),
            ],
          ),
          onPointTap: (point) {
            WeightRecordPointDetailsModal.show(
              context: context,
              units: widget.units,
              record: point.payload,
            );
          },
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool isDashed;

  const _LegendItem({
    required this.color,
    required this.label,
    this.isDashed = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final strokeHeight = sizes.quarterSpacing * 0.75;
    final dashWidth = sizes.halfSpacing;
    final dashGap = sizes.quarterSpacing * 0.5;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDashed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: dashWidth, height: strokeHeight, color: color),
              SizedBox(width: dashGap),
              Container(width: dashWidth, height: strokeHeight, color: color),
            ],
          )
        else
          Container(
            width: dashWidth * 2 + dashGap,
            height: strokeHeight,
            color: color,
          ),
        SizedBox(width: sizes.quarterSpacing),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          ),
        ),
      ],
    );
  }
}
