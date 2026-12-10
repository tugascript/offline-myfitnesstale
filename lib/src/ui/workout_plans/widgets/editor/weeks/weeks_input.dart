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

import '../../../../core/design_system/design_system.dart';

const _addWeeks = 11;

class WeeksInput extends StatelessWidget {
  final int currentWeek;
  final int? initialEndWeek;
  final ValueChanged<String>? startWeekOnChanged;
  final ValueChanged<String>? endWeekOnChanged;

  const WeeksInput({
    super.key,
    this.startWeekOnChanged,
    this.endWeekOnChanged,
    required this.currentWeek,
    this.initialEndWeek,
  });

  static String _displayText(int min, int displayMax) {
    return min == displayMax ? '$min' : '$min - $displayMax';
  }

  @override
  Widget build(BuildContext context) {
    final min = currentWeek;
    final max = (initialEndWeek ?? min).clamp(min, min + _addWeeks);
    final displayMax = max >= min ? max : min;
    final canEdit = startWeekOnChanged != null && endWeekOnChanged != null;

    return AppWheelPickerField(
      key: ValueKey(currentWeek),
      labelText: 'Weeks',
      displayValue: _displayText(min, displayMax),
      sheetTitle: 'Weeks',
      prefixIcon: Icons.calendar_month,
      filled: true,
      enabled: canEdit,
      columnsBuilder: () => [
        AppWheelColumn(
          minValue: min,
          maxValue: min,
          initialValue: min,
          header: 'Start',
        ),
        AppWheelColumn(
          minValue: min,
          maxValue: min + _addWeeks,
          initialValue: displayMax,
          header: 'End',
        ),
      ],
      onSelected: canEdit
          ? (values) {
              final minVal = values[0];
              final maxVal = values[1] >= minVal ? values[1] : minVal;
              startWeekOnChanged!(minVal.toString());
              endWeekOnChanged!(maxVal.toString());
            }
          : null,
    );
  }
}
