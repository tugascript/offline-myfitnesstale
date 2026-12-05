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

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../data/utils/exercise_record_details.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/utils/converters.dart';
import './editors/exercise_record_point_details_modal.dart';

class ExerciseRecordsChart extends StatefulWidget {
  static const double _fallbackXAxisPaddingMs = 43200000; // 12 hours
  static const double _fallbackXAxisIntervalMs = 86400000; // 1 day
  static const double _fallbackYAxisInterval = 1.0;
  static const double _fallbackYBuffer = 1.0;

  final Units units;
  final List<ExerciseRecordDto> records;
  final ThemeData theme;
  final DataDisplaySizesList sizes;
  final ExerciseDto exercise;
  final bool isLoading;

  const ExerciseRecordsChart({
    super.key,
    required this.units,
    required this.records,
    required this.theme,
    required this.sizes,
    required this.exercise,
    required this.isLoading,
  });

  @override
  State<ExerciseRecordsChart> createState() => _ExerciseRecordsChartState();
}

class _ExerciseRecordsChartState extends State<ExerciseRecordsChart> {
  late CardioBaseMode _cardioMetric;

  @override
  void initState() {
    super.initState();
    _cardioMetric = _defaultCardioMetric(widget.exercise);
  }

  @override
  void didUpdateWidget(covariant ExerciseRecordsChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id) {
      _cardioMetric = _defaultCardioMetric(widget.exercise);
    }
  }

  CardioBaseMode _defaultCardioMetric(ExerciseDto exercise) {
    return exercise.getDetails<CardioExerciseDetails>()?.defaultMode ??
        CardioBaseMode.units;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.records.isEmpty) {
      return Center(
        child: Text(
          "No data available",
          style: widget.theme.textTheme.bodyMedium?.copyWith(
            color: widget.theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final cardioExerciseDetails = widget.exercise
        .getDetails<CardioExerciseDetails>();
    final isCardio = cardioExerciseDetails != null;
    final oneYearAgo = DateTime.now().subtract(const Duration(days: 365));
    final typedRecords =
        widget.records
            .where(
              (r) =>
                  r.recordDate.isAfter(oneYearAgo) &&
                  (isCardio
                      ? r.details is CardioExerciseRecordDetails
                      : r.details is StrengthExerciseRecordDetails),
            )
            .toList()
          ..sort((a, b) => a.recordDate.compareTo(b.recordDate));

    if (typedRecords.isEmpty) {
      return Center(
        child: Text(
          "No exercise logs",
          style: widget.theme.textTheme.bodyMedium?.copyWith(
            color: widget.theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final chartRecords = isCardio
        ? typedRecords.where((r) {
            final details = r.details as CardioExerciseRecordDetails;
            return _cardioMetric == CardioBaseMode.time
                ? details.durationSecs > 0
                : details.quantity > 0;
          }).toList()
        : typedRecords;

    if (isCardio && chartRecords.isEmpty) {
      return _buildCardioLayout(
        Center(
          child: Text(
            _cardioMetric == CardioBaseMode.time
                ? 'No duration records'
                : 'No quantity records',
            style: widget.theme.textTheme.bodyMedium?.copyWith(
              color: widget.theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final isMetric = widget.units == Units.metric;
    final spots = chartRecords.map((r) {
      final double x = r.recordDate.millisecondsSinceEpoch.toDouble();
      final double y = switch (r.details) {
        final StrengthExerciseRecordDetails strengthDetails =>
          isMetric
              ? Converters.gramsToKg(strengthDetails.maxStrength)
              : Converters.gramsToLbs(strengthDetails.maxStrength),
        final CardioExerciseRecordDetails cardioDetails =>
          _cardioMetric == CardioBaseMode.time
              ? cardioDetails.durationSecs / 60.0
              : cardioDetails.quantity.toDouble(),
      };
      return FlSpot(x, y);
    }).toList();

    final minX = spots.first.x;
    final maxX = spots.last.x;
    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);

    final yRange = maxY - minY;
    final yBuffer = yRange * 0.1;
    final adjustedMinY =
        minY - (yBuffer == 0 ? ExerciseRecordsChart._fallbackYBuffer : yBuffer);
    final adjustedMaxY =
        maxY + (yBuffer == 0 ? ExerciseRecordsChart._fallbackYBuffer : yBuffer);

    final hasSingleXValue = minX == maxX;
    final chartMinX = hasSingleXValue
        ? minX - ExerciseRecordsChart._fallbackXAxisPaddingMs
        : minX;
    final chartMaxX = hasSingleXValue
        ? maxX + ExerciseRecordsChart._fallbackXAxisPaddingMs
        : maxX;

    final xRange = chartMaxX - chartMinX;
    final xInterval = _safePositiveInterval(
      xRange / 4,
      fallback: ExerciseRecordsChart._fallbackXAxisIntervalMs,
    );
    final yInterval = _safePositiveInterval(
      yRange / 4,
      fallback: ExerciseRecordsChart._fallbackYAxisInterval,
    );
    final isLightTheme =
        widget.theme.colorScheme.brightness == Brightness.light;
    final horizontalGuideColor = widget.theme.colorScheme.onSurface.withValues(
      alpha: isLightTheme ? 0.28 : 0.36,
    );
    final axisBorderColor = widget.theme.colorScheme.onSurface.withValues(
      alpha: isLightTheme ? 0.45 : 0.60,
    );
    final resolvedCardioUnit =
        (cardioExerciseDetails?.unit.trim().isNotEmpty ?? false)
        ? cardioExerciseDetails!.unit.trim()
        : 'units';

    final leftAxisTitleWidget = isCardio
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _cardioMetric == CardioBaseMode.time
                    ? Icons.timer_outlined
                    : Icons.flag_outlined,
                size: widget.sizes.fontSize * 1.2,
              ),
              Text(
                _cardioMetric == CardioBaseMode.time
                    ? ' Duration (min)'
                    : ' $resolvedCardioUnit',
                style: widget.theme.textTheme.bodySmall?.copyWith(
                  color: widget.theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: widget.sizes.fontSize,
                ),
              ),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '💪',
                style: TextStyle(fontSize: widget.sizes.fontSize * 1.2),
              ),
              Text(
                ' Est. Max (${isMetric ? 'kg' : 'lbs'})',
                style: widget.theme.textTheme.bodySmall?.copyWith(
                  color: widget.theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  fontSize: widget.sizes.fontSize,
                ),
              ),
            ],
          );

    final lineChart = LineChart(
      LineChartData(
        minX: chartMinX,
        maxX: chartMaxX,
        minY: adjustedMinY,
        maxY: adjustedMaxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: yInterval,
          getDrawingHorizontalLine: (value) {
            return FlLine(color: horizontalGuideColor, strokeWidth: 1);
          },
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            axisNameWidget: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_today, size: widget.sizes.fontSize * 1.2),
                  Text(
                    ' Date',
                    style: widget.theme.textTheme.bodySmall?.copyWith(
                      color: widget.theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontSize: widget.sizes.fontSize,
                    ),
                  ),
                ],
              ),
            ),
            axisNameSize: 28,
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: xInterval,
              getTitlesWidget: (value, meta) {
                if (value == chartMaxX || value == chartMinX) {
                  return const SizedBox.shrink();
                }
                final date = DateTime.fromMillisecondsSinceEpoch(value.toInt());
                final formatted = DateFormat.MMMd().format(date);
                return Padding(
                  padding: const EdgeInsets.only(top: 8.0),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatted,
                      style: widget.theme.textTheme.bodySmall?.copyWith(
                        color: widget.theme.colorScheme.onSurfaceVariant,
                        fontSize: widget.sizes.smallFontSize,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            axisNameWidget: FittedBox(
              fit: BoxFit.scaleDown,
              child: leftAxisTitleWidget,
            ),
            axisNameSize: 28,
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: yInterval,
              getTitlesWidget: (value, meta) {
                if (value == adjustedMinY || value == adjustedMaxY) {
                  return const SizedBox.shrink();
                }
                final label = isCardio && _cardioMetric == CardioBaseMode.units
                    ? value.toStringAsFixed(
                        value.truncateToDouble() == value ? 0 : 1,
                      )
                    : value.toStringAsFixed(1);
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    label,
                    style: widget.theme.textTheme.bodySmall?.copyWith(
                      color: widget.theme.colorScheme.onSurfaceVariant,
                      fontSize: widget.sizes.smallFontSize,
                    ),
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
            color: widget.theme.colorScheme.primary,
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, percent, barData, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: widget.theme.colorScheme.primary,
                  strokeWidth: 2,
                  strokeColor: widget.theme.colorScheme.surface,
                );
              },
            ),
            belowBarData: BarAreaData(
              show: true,
              color: widget.theme.colorScheme.primary.withValues(alpha: 0.1),
            ),
          ),
        ],
        lineTouchData: LineTouchData(
          enabled: true,
          handleBuiltInTouches: false,
          touchCallback: (event, touchResponse) {
            if (event is! FlTapUpEvent) {
              return;
            }
            final touchedSpots = touchResponse?.lineBarSpots;
            if (touchedSpots == null || touchedSpots.isEmpty) {
              return;
            }

            final spotIndex = touchedSpots.first.spotIndex;
            if (spotIndex < 0 || spotIndex >= chartRecords.length) {
              return;
            }

            final record = chartRecords[spotIndex];
            ExerciseRecordPointDetailsModal.show(
              context: context,
              theme: widget.theme,
              sizes: widget.sizes,
              units: widget.units,
              record: record,
              exercise: widget.exercise,
              isLoading: widget.isLoading,
            );
          },
        ),
      ),
    );

    if (!isCardio) {
      return SizedBox(
        width: double.infinity,
        child: AspectRatio(aspectRatio: 1.7, child: lineChart),
      );
    }

    return _buildCardioLayout(lineChart);
  }

  Widget _buildCardioLayout(Widget chartContent) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final metricToggle = SizedBox(
          width: double.infinity,
          child: SegmentedButton<CardioBaseMode>(
            key: const ValueKey('cardio-chart-metric-toggle'),
            showSelectedIcon: false,
            style: const ButtonStyle(
              shape: WidgetStatePropertyAll(BeveledRectangleBorder()),
              visualDensity: VisualDensity.compact,
            ),
            segments: [
              ButtonSegment<CardioBaseMode>(
                value: CardioBaseMode.units,
                icon: Icon(
                  Icons.flag_outlined,
                  size: widget.sizes.iconSmallSize,
                ),
                label: Text(
                  'Quantity',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: widget.sizes.smallFontSize),
                ),
              ),
              ButtonSegment<CardioBaseMode>(
                value: CardioBaseMode.time,
                icon: Icon(
                  Icons.timer_outlined,
                  size: widget.sizes.iconSmallSize,
                ),
                label: Text(
                  'Duration',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: widget.sizes.smallFontSize),
                ),
              ),
            ],
            selected: {_cardioMetric},
            onSelectionChanged: (selection) {
              if (selection.isEmpty) return;
              final next = selection.first;
              if (next != _cardioMetric) {
                setState(() {
                  _cardioMetric = next;
                });
              }
            },
          ),
        );

        if (constraints.hasBoundedHeight) {
          return Column(
            children: [
              metricToggle,
              SizedBox(height: widget.sizes.halfSpacing),
              Expanded(child: chartContent),
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            metricToggle,
            SizedBox(height: widget.sizes.halfSpacing),
            AspectRatio(aspectRatio: 1.7, child: chartContent),
          ],
        );
      },
    );
  }

  double _safePositiveInterval(double value, {required double fallback}) {
    if (!value.isFinite || value <= 0) {
      return fallback;
    }
    return value;
  }
}
