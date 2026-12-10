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

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/weight/dtos/weight_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import './editor/weight_record_point_details_modal.dart';

class WeightRecordsChart extends StatelessWidget {
  final Units units;
  final List<WeightRecordDto> records;

  const WeightRecordsChart({
    super.key,
    required this.units,
    required this.records,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final isMetric = units == Units.metric;

    final oneYearAgo = DateTime.now().subtract(const Duration(days: 365));
    final chartRecords = records
        .where((r) => r.recordDate.isAfter(oneYearAgo))
        .toList();

    final points = chartRecords
        .map(
          (r) => AppLineChartPoint<WeightRecordDto>(
            date: r.recordDate,
            value: isMetric
                ? Converters.gramsToKg(r.weight)
                : Converters.gramsToLbs(r.weight),
            payload: r,
          ),
        )
        .toList();

    return AppLineChart<WeightRecordDto>(
      points: points,
      emptyMessage: records.isEmpty ? 'No data available' : 'No weight logs',
      yAxisLabel: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.monitor_weight, size: sizes.iconSm),
          Text(
            ' Weight (${isMetric ? 'kg' : 'lbs'})',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
              fontSize: sizes.fontSize,
            ),
          ),
        ],
      ),
      onPointTap: (point) {
        WeightRecordPointDetailsModal.show(
          context: context,
          units: units,
          record: point.payload,
        );
      },
    );
  }
}
