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

import '../../../../data/repositories/exercises/dtos/cardio_exercise_record_dto.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';

class CardioMetricsWrap extends StatelessWidget {
  final CardioExerciseRecordDto record;
  final String unit;

  const CardioMetricsWrap({
    super.key,
    required this.record,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final resolvedUnit = unit.trim().isNotEmpty ? unit.trim() : 'units';
    final rate = record.ratePerMinute;

    return Wrap(
      spacing: sizes.spacing,
      runSpacing: sizes.halfSpacing,
      children: [
        if (record.quantity > 0)
          Text(
            '${record.quantity} $resolvedUnit',
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (record.durationSecs > 0)
          Text(
            Formatters.formatDuration(record.durationSecs),
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        if (rate != null)
          Text(
            '${rate.toStringAsFixed(1)} $resolvedUnit/min',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textMuted,
            ),
          ),
        if (record.rpe != null)
          Text(
            'RPE ${record.rpe}/10',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textMuted,
            ),
          ),
      ],
    );
  }
}
