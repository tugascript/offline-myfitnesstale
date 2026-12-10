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
}

/// Reusable time-series `fl_chart` line chart unifying `ExerciseRecordsChart`
/// and `WeightRecordsChart`.
class AppLineChart<T> extends StatelessWidget {
  static const double _fallbackXAxisPaddingMs = 43200000; // 12 hours
  static const double _fallbackXAxisIntervalMs = 86400000; // 1 day
  static const double _fallbackYAxisInterval = 1.0;
  static const double _fallbackYBuffer = 1.0;
  static final DateFormat _defaultDateFormat = DateFormat.MMMd();

  final List<AppLineChartPoint<T>> points;
  final Widget yAxisLabel;
  final Widget? xAxisLabel;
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
    this.emptyMessage = 'No data available',
    this.onPointTap,
    this.aspectRatio = 1.7,
    this.yFractionDigits = 1,
    this.xDateFormatter,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    if (points.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(sizes.padding),
          child: Text(
            emptyMessage,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final sorted = List<AppLineChartPoint<T>>.from(points)
      ..sort((a, b) => a.date.compareTo(b.date));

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
    final yBuffer = yRange * 0.1;
    final adjustedMinY = minY - (yBuffer == 0 ? _fallbackYBuffer : yBuffer);
    final adjustedMaxY = maxY + (yBuffer == 0 ? _fallbackYBuffer : yBuffer);

    final hasSingleXValue = minX == maxX;
    final chartMinX = hasSingleXValue ? minX - _fallbackXAxisPaddingMs : minX;
    final chartMaxX = hasSingleXValue ? maxX + _fallbackXAxisPaddingMs : maxX;

    final xRange = chartMaxX - chartMinX;
    final xInterval = _safePositiveInterval(
      xRange / 4,
      fallback: _fallbackXAxisIntervalMs,
    );
    final yInterval = _safePositiveInterval(
      yRange / 4,
      fallback: _fallbackYAxisInterval,
    );

    final isLightTheme = theme.colorScheme.brightness == Brightness.light;
    final horizontalGuideColor = theme.colorScheme.onSurface.withValues(
      alpha: isLightTheme ? 0.28 : 0.36,
    );
    final axisBorderColor = theme.colorScheme.onSurface.withValues(
      alpha: isLightTheme ? 0.45 : 0.60,
    );
    final dotRadius = sizes.quarterPadding;

    return SizedBox(
      width: double.infinity,
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: RepaintBoundary(
          child: LineChart(
            LineChartData(
              minX: chartMinX,
              maxX: chartMaxX,
              minY: adjustedMinY,
              maxY: adjustedMaxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: yInterval,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: horizontalGuideColor, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  axisNameWidget:
                      xAxisLabel ??
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.calendar_today, size: sizes.iconSm),
                          Text(
                            ' Date',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              fontSize: sizes.fontSize,
                            ),
                          ),
                        ],
                      ),
                  axisNameSize: sizes.padding * 1.75,
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: sizes.padding * 2,
                    interval: xInterval,
                    getTitlesWidget: (value, meta) {
                      if (value == chartMaxX || value == chartMinX) {
                        return const SizedBox.shrink();
                      }
                      final date = DateTime.fromMillisecondsSinceEpoch(
                        value.toInt(),
                      );
                      final formatted =
                          xDateFormatter?.call(date) ??
                          _defaultDateFormat.format(date);
                      return Padding(
                        padding: EdgeInsets.only(top: sizes.halfPadding),
                        child: Text(
                          formatted,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: sizes.smallFontSize,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: AxisTitles(
                  axisNameWidget: yAxisLabel,
                  axisNameSize: sizes.padding * 1.75,
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: sizes.padding * 2.5,
                    interval: yInterval,
                    getTitlesWidget: (value, meta) {
                      if (value == adjustedMinY || value == adjustedMaxY) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        value.toStringAsFixed(yFractionDigits),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: sizes.smallFontSize,
                        ),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border(
                  left: BorderSide(color: axisBorderColor, width: 1),
                  bottom: BorderSide(color: axisBorderColor, width: 1),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: theme.colorScheme.primary,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) {
                      return FlDotCirclePainter(
                        radius: dotRadius,
                        color: theme.colorScheme.primary,
                        strokeWidth: 2,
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
                enabled: onPointTap != null,
                handleBuiltInTouches: false,
                touchCallback: (event, touchResponse) {
                  if (onPointTap == null || event is! FlTapUpEvent) {
                    return;
                  }
                  final touchedSpots = touchResponse?.lineBarSpots;
                  if (touchedSpots == null || touchedSpots.isEmpty) {
                    return;
                  }
                  final spotIndex = touchedSpots.first.spotIndex;
                  if (spotIndex < 0 || spotIndex >= sorted.length) {
                    return;
                  }
                  onPointTap!(sorted[spotIndex]);
                },
              ),
            ),
          ),
        ),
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
