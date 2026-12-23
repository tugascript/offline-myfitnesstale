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

import '../../../../data/repositories/exercises/dtos/cardio_exercise_record_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';

enum CardioChartMetric { quantity, duration, rate }

class CardioExerciseRecordsChart extends StatefulWidget {
  final ExerciseDto exercise;
  final List<CardioExerciseRecordDto> records;
  final Units units;
  final bool isLoading;
  final ValueChanged<CardioExerciseRecordDto>? onEdit;
  final ValueChanged<CardioExerciseRecordDto>? onDelete;

  const CardioExerciseRecordsChart({
    super.key,
    required this.exercise,
    required this.records,
    this.units = Units.metric,
    this.isLoading = false,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<CardioExerciseRecordsChart> createState() =>
      _CardioExerciseRecordsChartState();
}

class _CardioExerciseRecordsChartState
    extends State<CardioExerciseRecordsChart> {
  late CardioChartMetric _metric;
  List<AppLineChartPoint<CardioExerciseRecordDto>> _points = const [];

  CardioChartMetric _defaultMetricFor(ExerciseDto exercise) {
    final details = exercise.details as CardioExerciseDetails;
    return details.defaultMode == CardioBaseMode.units
        ? CardioChartMetric.quantity
        : CardioChartMetric.duration;
  }

  void _rebuildPoints() {
    final points = <AppLineChartPoint<CardioExerciseRecordDto>>[];
    for (final record in widget.records) {
      final double? value = switch (_metric) {
        CardioChartMetric.quantity =>
          record.quantity > 0 ? record.quantity.toDouble() : null,
        CardioChartMetric.duration =>
          record.durationSecs > 0 ? record.durationSecs / 60.0 : null,
        CardioChartMetric.rate => record.ratePerMinute,
      };
      if (value != null) {
        points.add(
          AppLineChartPoint<CardioExerciseRecordDto>(
            date: record.recordDate,
            value: value,
            payload: record,
          ),
        );
      }
    }
    _points = points;
  }

  @override
  void initState() {
    super.initState();
    _metric = _defaultMetricFor(widget.exercise);
    _rebuildPoints();
  }

  @override
  void didUpdateWidget(covariant CardioExerciseRecordsChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    var metricChanged = false;
    if (oldWidget.exercise.id != widget.exercise.id) {
      _metric = _defaultMetricFor(widget.exercise);
      metricChanged = true;
    }
    if (metricChanged ||
        (!identical(oldWidget.records, widget.records) &&
            !listEquals(oldWidget.records, widget.records))) {
      _rebuildPoints();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final theme = context.appTheme;
    final details = widget.exercise.details as CardioExerciseDetails;
    final unit = details.unit.trim().isEmpty ? 'units' : details.unit.trim();
    final points = _points;

    final yLabelText = switch (_metric) {
      CardioChartMetric.quantity => 'Quantity ($unit)',
      CardioChartMetric.duration => 'Duration (min)',
      CardioChartMetric.rate => 'Rate ($unit/min)',
    };

    final yIcon = switch (_metric) {
      CardioChartMetric.quantity => Icons.flag_outlined,
      CardioChartMetric.duration => Icons.timer_outlined,
      CardioChartMetric.rate => Icons.speed_outlined,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSegmentedButton<CardioChartMetric>(
          key: const ValueKey('cardio-chart-metric-toggle'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: CardioChartMetric.quantity,
              label: Text(
                'Qty',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.smallFontSize),
              ),
            ),
            ButtonSegment(
              value: CardioChartMetric.duration,
              label: Text(
                'Time',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sizes.smallFontSize),
              ),
            ),
            ButtonSegment(
              value: CardioChartMetric.rate,
              label: Text(
                'Rate',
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
                _rebuildPoints();
              });
            }
          },
        ),
        SizedBox(height: sizes.spacing),
        AppLineChart<CardioExerciseRecordDto>(
          points: points,
          defaultXAxisTitle: 'Date',
          yFractionDigits: _metric == CardioChartMetric.quantity ? 0 : 1,
          emptyMessage: widget.records.isEmpty
              ? 'No cardio records yet'
              : 'No data for this metric',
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
            final record = point.payload;
            final rate = record.ratePerMinute;
            showAppModal<void>(
              context: context,
              builder: (modalContext) => ChartPointDetailsModal(
                title: Formatters.formatDate(widget.units, record.recordDate),
                isLoading: widget.isLoading,
                details: [
                  if (record.quantity > 0)
                    Text('Quantity: ${record.quantity} $unit'),
                  if (record.durationSecs > 0)
                    Text(
                      'Duration: ${Formatters.formatDuration(record.durationSecs)}',
                    ),
                  if (rate != null)
                    Text('Rate: ${rate.toStringAsFixed(1)} $unit/min'),
                  if (record.rpe != null) Text('RPE: ${record.rpe} / 10'),
                ],
                onEdit: widget.onEdit != null
                    ? () {
                        Navigator.of(modalContext).pop();
                        widget.onEdit!(record);
                      }
                    : null,
                onDelete: widget.onDelete != null
                    ? () {
                        Navigator.of(modalContext).pop();
                        widget.onDelete!(record);
                      }
                    : null,
              ),
            );
          },
        ),
      ],
    );
  }
}
