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

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../tokens/build_context_tokens.dart';

@immutable
final class AppLineChartPoint<T> {
  final DateTime date;
  final double value;
  final T payload;

  const AppLineChartPoint({
    required this.date,
    required this.value,
    required this.payload,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppLineChartPoint<T> &&
          other.date == date &&
          other.value == value &&
          other.payload == payload;

  @override
  int get hashCode => Object.hash(date, value, payload);
}

/// Reusable time-series `fl_chart` line chart unifying `ExerciseRecordsChart`
/// and `WeightRecordsChart`.
class AppLineChart<T> extends StatefulWidget {
  static const double _fallbackXAxisPaddingMs = 43200000; // 12 hours
  static const double _fallbackXAxisIntervalMs = 86400000; // 1 day
  static const double _fallbackYAxisInterval = 1.0;
  static const double _fallbackYBuffer = 1.0;
  static const double _gridStrokeWidth = 1.0;
  static const double _axisBorderWidth = 1.0;
  static const double _dotStrokeWidth = 2.0;
  static const double _lineBarWidth = 3.0;
  static final DateFormat _defaultDateFormat = DateFormat.MMMd();

  final List<AppLineChartPoint<T>> points;
  final Widget yAxisLabel;
  final Widget? xAxisLabel;
  final String? defaultXAxisTitle;
  final String emptyMessage;
  final ValueChanged<AppLineChartPoint<T>>? onPointTap;
  final double aspectRatio;
  final int yFractionDigits;
  final String Function(DateTime date)? xDateFormatter;

  const AppLineChart({
    super.key,
    required this.points,
    required this.yAxisLabel,
    this.xAxisLabel,
    this.defaultXAxisTitle,
    required this.emptyMessage,
    this.onPointTap,
    this.aspectRatio = 1.7,
    this.yFractionDigits = 1,
    this.xDateFormatter,
  }) : assert(
         xAxisLabel != null || defaultXAxisTitle != null,
         'Provide either xAxisLabel or defaultXAxisTitle.',
       );

  @override
  State<AppLineChart<T>> createState() => _AppLineChartState<T>();
}

class _AppLineChartState<T> extends State<AppLineChart<T>> {
  late List<AppLineChartPoint<T>> _sorted;
  late _ChartBounds _bounds;

  @override
  void initState() {
    super.initState();
    _recomputeData();
  }

  @override
  void didUpdateWidget(covariant AppLineChart<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.points, widget.points) &&
        !listEquals(oldWidget.points, widget.points)) {
      _recomputeData();
    }
  }

  void _recomputeData() {
    if (widget.points.isEmpty) {
      _sorted = const [];
      _bounds = const (
        spots: [],
        minX: 0,
        maxX: 0,
        minY: 0,
        maxY: 0,
        xInterval: AppLineChart._fallbackXAxisIntervalMs,
        yInterval: AppLineChart._fallbackYAxisInterval,
      );
      return;
    }
    _sorted = List<AppLineChartPoint<T>>.from(widget.points)
      ..sort((a, b) => a.date.compareTo(b.date));
    _bounds = _computeBounds(_sorted);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    if (_sorted.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(sizes.padding),
          child: Text(
            widget.emptyMessage,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.textSubtle,
            ),
          ),
        ),
      );
    }

    final horizontalGuideColor = colors.borderSubtle;
    final axisBorderColor = colors.border;
    final dotRadius = sizes.quarterPadding;

    return SizedBox(
      width: double.infinity,
      child: AspectRatio(
        aspectRatio: widget.aspectRatio,
        child: RepaintBoundary(
          child: LineChart(
            LineChartData(
              minX: _bounds.minX,
              maxX: _bounds.maxX,
              minY: _bounds.minY,
              maxY: _bounds.maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: _bounds.yInterval,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: horizontalGuideColor,
                  strokeWidth: AppLineChart._gridStrokeWidth,
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: _buildBottomTitles(context, _bounds),
                leftTitles: _buildLeftTitles(context, _bounds),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border(
                  left: BorderSide(
                    color: axisBorderColor,
                    width: AppLineChart._axisBorderWidth,
                  ),
                  bottom: BorderSide(
                    color: axisBorderColor,
                    width: AppLineChart._axisBorderWidth,
                  ),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: _bounds.spots,
                  isCurved: true,
                  color: theme.colorScheme.primary,
                  barWidth: AppLineChart._lineBarWidth,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) {
                      return FlDotCirclePainter(
                        radius: dotRadius,
                        color: theme.colorScheme.primary,
                        strokeWidth: AppLineChart._dotStrokeWidth,
                        strokeColor: theme.colorScheme.surface,
                      );
                    },
                  ),
                  belowBarData: BarAreaData(
                    show: true,
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  ),
                ),
              ],
              lineTouchData: LineTouchData(
                enabled: widget.onPointTap != null,
                handleBuiltInTouches: false,
                touchCallback: (event, touchResponse) {
                  if (widget.onPointTap == null || event is! FlTapUpEvent) {
                    return;
                  }
                  final touchedSpots = touchResponse?.lineBarSpots;
                  if (touchedSpots == null || touchedSpots.isEmpty) {
                    return;
                  }
                  final spotIndex = touchedSpots.first.spotIndex;
                  if (spotIndex < 0 || spotIndex >= _sorted.length) {
                    return;
                  }
                  widget.onPointTap!(_sorted[spotIndex]);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  _ChartBounds _computeBounds(List<AppLineChartPoint<T>> sorted) {
    final spots = <FlSpot>[];
    var minY = sorted.first.value;
    var maxY = sorted.first.value;
    for (final p in sorted) {
      spots.add(FlSpot(p.date.millisecondsSinceEpoch.toDouble(), p.value));
      if (p.value < minY) minY = p.value;
      if (p.value > maxY) maxY = p.value;
    }

    final minX = spots.first.x;
    final maxX = spots.last.x;
    final yRange = maxY - minY;
    final yBuffer = yRange == 0 ? AppLineChart._fallbackYBuffer : yRange * 0.1;
    final hasSingleXValue = minX == maxX;
    final chartMinX = hasSingleXValue
        ? minX - AppLineChart._fallbackXAxisPaddingMs
        : minX;
    final chartMaxX = hasSingleXValue
        ? maxX + AppLineChart._fallbackXAxisPaddingMs
        : maxX;

    return (
      spots: spots,
      minX: chartMinX,
      maxX: chartMaxX,
      minY: minY - yBuffer,
      maxY: maxY + yBuffer,
      xInterval: _safePositiveInterval(
        (chartMaxX - chartMinX) / 4,
        fallback: AppLineChart._fallbackXAxisIntervalMs,
      ),
      yInterval: _safePositiveInterval(
        yRange / 4,
        fallback: AppLineChart._fallbackYAxisInterval,
      ),
    );
  }

  AxisTitles _buildBottomTitles(BuildContext context, _ChartBounds bounds) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final textScaler = MediaQuery.textScalerOf(context);

    return AxisTitles(
      axisNameWidget: FittedBox(
        fit: BoxFit.scaleDown,
        child:
            widget.xAxisLabel ??
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_today, size: sizes.iconSm),
                SizedBox(width: sizes.quarterSpacing),
                Text(
                  widget.defaultXAxisTitle ?? '',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSubtle,
                    fontWeight: FontWeight.w600,
                    fontSize: sizes.fontSize,
                  ),
                ),
              ],
            ),
      ),
      axisNameSize: textScaler.scale(sizes.chartAxisNameSize),
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: textScaler.scale(sizes.chartBottomReservedSize),
        interval: bounds.xInterval,
        getTitlesWidget: (value, meta) {
          if (value == bounds.maxX || value == bounds.minX) {
            return const SizedBox.shrink();
          }
          final date = DateTime.fromMillisecondsSinceEpoch(value.toInt());
          final formatted =
              widget.xDateFormatter?.call(date) ??
              AppLineChart._defaultDateFormat.format(date);
          return Padding(
            padding: EdgeInsets.only(top: sizes.halfPadding),
            child: Text(
              formatted,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textSubtle,
                fontSize: sizes.smallFontSize,
              ),
            ),
          );
        },
      ),
    );
  }

  AxisTitles _buildLeftTitles(BuildContext context, _ChartBounds bounds) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final textScaler = MediaQuery.textScalerOf(context);

    return AxisTitles(
      axisNameWidget: FittedBox(
        fit: BoxFit.scaleDown,
        child: widget.yAxisLabel,
      ),
      axisNameSize: textScaler.scale(sizes.chartAxisNameSize),
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: textScaler.scale(sizes.chartLeftReservedSize),
        interval: bounds.yInterval,
        getTitlesWidget: (value, meta) {
          if (value == bounds.minY || value == bounds.maxY) {
            return const SizedBox.shrink();
          }
          return Text(
            value.toStringAsFixed(widget.yFractionDigits),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSubtle,
              fontSize: sizes.smallFontSize,
            ),
          );
        },
      ),
    );
  }

  double _safePositiveInterval(double value, {required double fallback}) {
    if (!value.isFinite || value <= 0) {
      return fallback;
    }
    return value;
  }
}

typedef _ChartBounds = ({
  List<FlSpot> spots,
  double minX,
  double maxX,
  double minY,
  double maxY,
  double xInterval,
  double yInterval,
});
