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

import '../../../../data/repositories/workouts/dtos/training_analytics_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';

enum _WeeklyVolumeMetric { tonnage, sets }

class TrainingWeeklyVolumeChart extends StatefulWidget {
  final List<WeeklyTrainingVolumeDto> buckets;
  final Units units;

  const TrainingWeeklyVolumeChart({
    super.key,
    required this.buckets,
    required this.units,
  });

  @override
  State<TrainingWeeklyVolumeChart> createState() =>
      _TrainingWeeklyVolumeChartState();
}

class _TrainingWeeklyVolumeChartState extends State<TrainingWeeklyVolumeChart> {
  _WeeklyVolumeMetric _metric = _WeeklyVolumeMetric.tonnage;
  List<AppLineChartPoint<WeeklyTrainingVolumeDto>> _points = const [];

  void _rebuildPoints() {
    final isMetric = widget.units == Units.metric;
    _points = widget.buckets
        .map(
          (b) => AppLineChartPoint<WeeklyTrainingVolumeDto>(
            date: b.weekStart,
            value: _metric == _WeeklyVolumeMetric.tonnage
                ? (isMetric
                      ? Converters.gramsToKg(b.tonnageGrams)
                      : Converters.gramsToLbs(b.tonnageGrams))
                : b.strengthSets.toDouble(),
            payload: b,
          ),
        )
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _rebuildPoints();
  }

  @override
  void didUpdateWidget(covariant TrainingWeeklyVolumeChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.units != widget.units ||
        (!identical(oldWidget.buckets, widget.buckets) &&
            !listEquals(oldWidget.buckets, widget.buckets))) {
      _rebuildPoints();
    }
  }

  String _formatYTick(double value) {
    if (_metric == _WeeklyVolumeMetric.tonnage && value >= 999.5) {
      return '${(value / 1000).toStringAsFixed(1)}k';
    }
    return value.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final theme = context.appTheme;
    final colors = context.appColors;
    final isMetric = widget.units == Units.metric;
    final points = _points;

    return AppSection(
      title: 'Weekly Volume',
      wrapInCard: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSegmentedButton<_WeeklyVolumeMetric>(
            key: const ValueKey('analytics-volume-metric-toggle'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: _WeeklyVolumeMetric.tonnage,
                label: Text(
                  'Tonnage',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: sizes.smallFontSize),
                ),
              ),
              ButtonSegment(
                value: _WeeklyVolumeMetric.sets,
                label: Text(
                  'Sets',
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
          AppLineChart<WeeklyTrainingVolumeDto>(
            points: points,
            defaultXAxisTitle: 'Week',
            minY: 0,
            yFractionDigits: 0,
            formatYTick: _formatYTick,
            emptyMessage: 'No weekly volume data yet',
            yAxisLabel: Text(
              _metric == _WeeklyVolumeMetric.tonnage
                  ? 'Tonnage (${isMetric ? 'kg' : 'lbs'})'
                  : 'Strength Sets',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textSubtle,
                fontWeight: FontWeight.w600,
                fontSize: sizes.fontSize,
              ),
            ),
            onPointTap: (point) {
              final b = point.payload;
              final unitSuffix = isMetric ? 'kg' : 'lbs';
              final tonnage = isMetric
                  ? Converters.gramsToKg(b.tonnageGrams)
                  : Converters.gramsToLbs(b.tonnageGrams);
              showAppModal<void>(
                context: context,
                builder: (_) => ChartPointDetailsModal(
                  title:
                      'Week of ${Formatters.formatDate(widget.units, b.weekStart)}',
                  details: [
                    Text('Sessions: ${b.sessions}'),
                    Text('Strength sets: ${b.strengthSets}'),
                    Text('Tonnage: ${tonnage.toStringAsFixed(0)} $unitSuffix'),
                    Text(
                      'Cardio: ${Formatters.formatDuration(b.cardioDurationSecs)}',
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
