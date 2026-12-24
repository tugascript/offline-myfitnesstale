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

/// Reusable time-series `fl_chart` line chart with automatic LTTB visual
/// downsampling for dense series, dense dot hiding, and multi-year X-axis
/// labels when dates span calendar years.
class AppLineChart<T> extends StatefulWidget {
  static const int defaultMaxDisplayPoints = 180;
  static const int denseDotThreshold = 60;
  static const double _fallbackXAxisPaddingMs = 43200000; // 12 hours
  static const double _fallbackXAxisIntervalMs = 86400000; // 1 day
  static const double _fallbackYAxisInterval = 1.0;
  static const double _fallbackYBuffer = 1.0;
  static const double _gridStrokeWidth = 1.0;
  static const double _axisBorderWidth = 1.0;
  static const double _dotStrokeWidth = 2.0;
  static const double _lineBarWidth = 3.0;
  static const double _overlayBarWidth = 2.5;
  static final DateFormat _defaultDateFormat = DateFormat.MMMd();
  static final DateFormat _multiYearDateFormat = DateFormat("MMM ''yy");

  final List<AppLineChartPoint<T>> points;
  final int maxDisplayPoints;
  final Widget yAxisLabel;
  final Widget? xAxisLabel;
  final String? defaultXAxisTitle;
  final String emptyMessage;
  final ValueChanged<AppLineChartPoint<T>>? onPointTap;
  final double aspectRatio;
  final int yFractionDigits;
  final double? minY;
  final String Function(DateTime date)? xDateFormatter;
  final String Function(double value)? formatYTick;
  final List<({DateTime date, double value})>? overlayPoints;
  final Color? overlayColor;
  final List<int>? overlayDashArray;
  final String? semanticsLabel;
  final String? overlaySemanticsLabel;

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
    this.minY,
    this.xDateFormatter,
    this.formatYTick,
    this.overlayPoints,
    this.overlayColor,
    this.overlayDashArray,
    this.semanticsLabel,
    this.overlaySemanticsLabel,
    this.maxDisplayPoints = defaultMaxDisplayPoints,
  }) : assert(
         xAxisLabel != null || defaultXAxisTitle != null,
         'Provide either xAxisLabel or defaultXAxisTitle.',
       ),
       assert(
         maxDisplayPoints >= 4,
         'maxDisplayPoints must be at least 4 to preserve endpoints and both extrema.',
       );

  @override
  State<AppLineChart<T>> createState() => _AppLineChartState<T>();
}

class _AppLineChartState<T> extends State<AppLineChart<T>> {
  late List<AppLineChartPoint<T>> _sorted;
  late List<AppLineChartPoint<T>> _plotted;
  late _ChartBounds _bounds;
  bool _spansMultipleYears = false;

  @override
  void initState() {
    super.initState();
    _recomputeData();
  }

  @override
  void didUpdateWidget(covariant AppLineChart<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((!identical(oldWidget.points, widget.points) &&
            !listEquals(oldWidget.points, widget.points)) ||
        (!identical(oldWidget.overlayPoints, widget.overlayPoints) &&
            !listEquals(oldWidget.overlayPoints, widget.overlayPoints)) ||
        oldWidget.minY != widget.minY ||
        oldWidget.maxDisplayPoints != widget.maxDisplayPoints) {
      _recomputeData();
    }
  }

  void _recomputeData() {
    if (widget.points.isEmpty) {
      _sorted = const [];
      _plotted = const [];
      _spansMultipleYears = false;
      _bounds = const (
        spots: [],
        overlaySpots: [],
        minX: 0,
        maxX: 0,
        minY: 0,
        maxY: 0,
        xInterval: AppLineChart._fallbackXAxisIntervalMs,
        yInterval: AppLineChart._fallbackYAxisInterval,
        singleXValue: null,
      );
      return;
    }
    _sorted = _filterFiniteAndSort<AppLineChartPoint<T>>(
      widget.points,
      dateOf: (p) => p.date,
      valueOf: (p) => p.value,
    );
    if (_sorted.isEmpty) {
      _plotted = const [];
      _spansMultipleYears = false;
      _bounds = _computeBounds(const []);
      return;
    }
    _spansMultipleYears = _sorted.first.date.year != _sorted.last.date.year;
    _plotted = _downsampleIfNeeded<AppLineChartPoint<T>>(
      _sorted,
      widget.maxDisplayPoints,
      xOf: (p) => p.date.millisecondsSinceEpoch.toDouble(),
      yOf: (p) => p.value,
    );
    _bounds = _computeBounds(_plotted);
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

    final hasOverlay = _bounds.overlaySpots.length >= 2;
    final defaultLabel =
        'Line chart with ${_sorted.length} data ${_sorted.length == 1 ? 'point' : 'points'}'
        '${hasOverlay && widget.overlaySemanticsLabel != null ? ' and ${widget.overlaySemanticsLabel}' : ''}';

    return Semantics(
      container: true,
      excludeSemantics: true,
      label: widget.semanticsLabel ?? defaultLabel,
      child: SizedBox(
        width: double.infinity,
        child: AspectRatio(
          aspectRatio: widget.aspectRatio,
          child: RepaintBoundary(
            child: LineChart(
              LineChartData(
                clipData: const FlClipData.all(),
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
                    preventCurveOverShooting: true,
                    color: theme.colorScheme.primary,
                    barWidth: AppLineChart._lineBarWidth,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show:
                          _bounds.spots.length <=
                          AppLineChart.denseDotThreshold,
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
                  if (hasOverlay)
                    LineChartBarData(
                      spots: _bounds.overlaySpots,
                      isCurved: true,
                      preventCurveOverShooting: true,
                      color: widget.overlayColor ?? colors.accentPurple,
                      barWidth: AppLineChart._overlayBarWidth,
                      dashArray: widget.overlayDashArray ?? const [6, 4],
                      isStrokeCapRound: true,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(show: false),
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
                    final primarySpot = touchedSpots.firstWhere(
                      (spot) => spot.barIndex == 0,
                      orElse: () => touchedSpots.first,
                    );
                    if (primarySpot.barIndex != 0) {
                      return;
                    }
                    final spotIndex = primarySpot.spotIndex;
                    if (spotIndex < 0 || spotIndex >= _plotted.length) {
                      return;
                    }
                    widget.onPointTap!(_plotted[spotIndex]);
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  _ChartBounds _computeBounds(List<AppLineChartPoint<T>> sorted) {
    final spots = <FlSpot>[];
    final finitePrimary = sorted.where((p) => p.value.isFinite).toList();
    if (finitePrimary.isEmpty) {
      return (
        spots: const <FlSpot>[],
        overlaySpots: const <FlSpot>[],
        minX: 0,
        maxX: AppLineChart._fallbackXAxisPaddingMs,
        minY: 0,
        maxY: AppLineChart._fallbackYBuffer,
        xInterval: AppLineChart._fallbackXAxisIntervalMs,
        yInterval: AppLineChart._fallbackYAxisInterval,
        singleXValue: null,
      );
    }

    var minY = finitePrimary.first.value;
    var maxY = finitePrimary.first.value;
    var minX = finitePrimary.first.date.millisecondsSinceEpoch.toDouble();
    var maxX = minX;

    void expandBounds(double x, double y) {
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }

    for (final p in finitePrimary) {
      final x = p.date.millisecondsSinceEpoch.toDouble();
      spots.add(FlSpot(x, p.value));
      expandBounds(x, p.value);
    }

    final overlay = widget.overlayPoints;
    final overlaySpots = <FlSpot>[];
    if (overlay != null && overlay.length >= 2) {
      final sortedOverlay =
          _filterFiniteAndSort<({DateTime date, double value})>(
            overlay,
            dateOf: (p) => p.date,
            valueOf: (p) => p.value,
          );
      if (sortedOverlay.length >= 2) {
        final plottedOverlay =
            _downsampleIfNeeded<({DateTime date, double value})>(
              sortedOverlay,
              widget.maxDisplayPoints,
              xOf: (p) => p.date.millisecondsSinceEpoch.toDouble(),
              yOf: (p) => p.value,
            );
        for (final p in plottedOverlay) {
          final x = p.date.millisecondsSinceEpoch.toDouble();
          overlaySpots.add(FlSpot(x, p.value));
          expandBounds(x, p.value);
        }
      }
    }

    final yRange = maxY - minY;
    final yBuffer = yRange == 0 ? AppLineChart._fallbackYBuffer : yRange * 0.1;
    final resolvedMinY = widget.minY != null && widget.minY!.isFinite
        ? (minY - yBuffer < widget.minY! ? widget.minY! : minY - yBuffer)
        : minY - yBuffer;
    final candidateMaxY = maxY + yBuffer;
    final resolvedMaxY = candidateMaxY <= resolvedMinY
        ? resolvedMinY + AppLineChart._fallbackYBuffer
        : candidateMaxY;
    final hasSingleXValue = minX == maxX;
    final chartMinX = hasSingleXValue
        ? minX - AppLineChart._fallbackXAxisPaddingMs
        : minX;
    final chartMaxX = hasSingleXValue
        ? maxX + AppLineChart._fallbackXAxisPaddingMs
        : maxX;

    return (
      spots: spots,
      overlaySpots: overlaySpots,
      minX: chartMinX,
      maxX: chartMaxX,
      minY: resolvedMinY,
      maxY: resolvedMaxY,
      xInterval: _safePositiveInterval(
        (chartMaxX - chartMinX) / 4,
        fallback: AppLineChart._fallbackXAxisIntervalMs,
      ),
      yInterval: _safePositiveInterval(
        (resolvedMaxY - resolvedMinY) / 4,
        fallback: AppLineChart._fallbackYAxisInterval,
      ),
      singleXValue: hasSingleXValue ? minX : null,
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
          final singleX = bounds.singleXValue;
          if (singleX != null) {
            final halfStep = bounds.xInterval / 2;
            if (value < singleX - halfStep || value >= singleX + halfStep) {
              return const SizedBox.shrink();
            }
          }
          final date = DateTime.fromMillisecondsSinceEpoch(
            (singleX ?? value).toInt(),
          );
          final formatted =
              widget.xDateFormatter?.call(date) ??
              (_spansMultipleYears
                      ? AppLineChart._multiYearDateFormat
                      : AppLineChart._defaultDateFormat)
                  .format(date);
          return Padding(
            padding: EdgeInsets.only(top: sizes.halfPadding),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatted,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.textSubtle,
                  fontSize: sizes.smallFontSize,
                ),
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
          final label =
              widget.formatYTick?.call(value) ??
              value.toStringAsFixed(widget.yFractionDigits);
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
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

  double _safePositiveInterval(double value, {required double fallback}) {
    if (!value.isFinite || value <= 0) {
      return fallback;
    }
    return value;
  }
}

/// Filters out non-finite values and sorts ascending by date only when the
/// input is not already finite and non-decreasing.
List<P> _filterFiniteAndSort<P>(
  List<P> data, {
  required DateTime Function(P point) dateOf,
  required double Function(P point) valueOf,
}) {
  var allFinite = true;
  var isSorted = true;
  DateTime? prevDate;
  for (final p in data) {
    if (!valueOf(p).isFinite) {
      allFinite = false;
      break;
    }
    final date = dateOf(p);
    if (prevDate != null && date.isBefore(prevDate)) {
      isSorted = false;
    }
    prevDate = date;
  }
  if (allFinite && isSorted) {
    return List<P>.of(data, growable: false);
  }
  return data.where((p) => valueOf(p).isFinite).toList()
    ..sort((a, b) => dateOf(a).compareTo(dateOf(b)));
}

List<P> _downsampleIfNeeded<P>(
  List<P> sorted,
  int maxPoints, {
  required double Function(P point) xOf,
  required double Function(P point) yOf,
}) => maxPoints > 2 && sorted.length > maxPoints
    ? _downsampleLttb<P>(sorted, maxPoints, xOf: xOf, yOf: yOf)
    : sorted;

/// Largest-Triangle-Three-Buckets (LTTB) downsampling preserving endpoints
/// and visual peaks/valleys for smooth rendering of dense time series.
List<P> _downsampleLttb<P>(
  List<P> data,
  int threshold, {
  required double Function(P point) xOf,
  required double Function(P point) yOf,
}) {
  final n = data.length;
  if (threshold >= n || threshold <= 2) {
    return data;
  }

  // Precompute numeric coordinates once to avoid repeated closure/epoch calls
  // inside the LTTB inner loops, and track global extrema indices.
  final xs = Float64List(n);
  final ys = Float64List(n);
  var minIndex = 0;
  var maxIndex = 0;
  for (var i = 0; i < n; i++) {
    final point = data[i];
    xs[i] = xOf(point);
    final y = yOf(point);
    ys[i] = y;
    if (y < ys[minIndex]) minIndex = i;
    if (y > ys[maxIndex]) maxIndex = i;
  }

  final sampledIndices = <int>[0];
  final bucketSize = (n - 2) / (threshold - 2);
  var a = 0;

  for (var i = 0; i < threshold - 2; i++) {
    final avgRangeStart = ((i + 1) * bucketSize).floor() + 1;
    var avgRangeEnd = ((i + 2) * bucketSize).floor() + 1;
    if (avgRangeEnd > n) avgRangeEnd = n;
    final avgRangeLength = avgRangeEnd - avgRangeStart;

    var avgX = 0.0;
    var avgY = 0.0;
    if (avgRangeLength > 0) {
      for (var j = avgRangeStart; j < avgRangeEnd; j++) {
        avgX += xs[j];
        avgY += ys[j];
      }
      avgX /= avgRangeLength;
      avgY /= avgRangeLength;
    }

    final rangeOffs = (i * bucketSize).floor() + 1;
    var rangeTo = ((i + 1) * bucketSize).floor() + 1;
    if (rangeTo > n - 1) rangeTo = n - 1;

    final pointAX = xs[a];
    final pointAY = ys[a];

    var maxArea = -1.0;
    var maxYDiff = -1.0;
    var nextA = rangeOffs;
    for (var j = rangeOffs; j < rangeTo; j++) {
      final area =
          ((pointAX - avgX) * (ys[j] - pointAY) -
                  (pointAX - xs[j]) * (avgY - pointAY))
              .abs() *
          0.5;
      // When points share the same timestamp (zero-area triangles), prefer the
      // largest vertical excursion from the previous anchor to retain extrema.
      final yDiff = (ys[j] - pointAY).abs();
      if (area > maxArea || (area == maxArea && yDiff > maxYDiff)) {
        maxArea = area;
        maxYDiff = yDiff;
        nextA = j;
      }
    }

    sampledIndices.add(nextA);
    a = nextA;
  }

  sampledIndices.add(n - 1);

  // Guarantee both global extrema are retained (even when competing peaks and
  // valleys share the same timestamp inside a single LTTB bucket) without
  // exceeding `threshold`.
  void ensureIncluded(int target, int pinnedOther) {
    if (sampledIndices.contains(target)) return;
    var replacePos = -1;
    var minDist = n;
    for (var k = 1; k < sampledIndices.length - 1; k++) {
      final idx = sampledIndices[k];
      if (idx == pinnedOther) continue;
      final dist = (idx - target).abs();
      if (dist < minDist) {
        minDist = dist;
        replacePos = k;
      }
    }
    if (replacePos != -1) {
      sampledIndices[replacePos] = target;
      sampledIndices.sort();
    }
  }

  ensureIncluded(minIndex, maxIndex);
  ensureIncluded(maxIndex, minIndex);

  return [for (final idx in sampledIndices) data[idx]];
}

typedef _ChartBounds = ({
  List<FlSpot> spots,
  List<FlSpot> overlaySpots,
  double minX,
  double maxX,
  double minY,
  double maxY,
  double xInterval,
  double yInterval,
  double? singleXValue,
});
