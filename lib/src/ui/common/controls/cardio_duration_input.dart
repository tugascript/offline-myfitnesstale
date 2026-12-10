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

import '../../core/design_system/design_system.dart';
import '../../core/utils/converters.dart';

const int _maxHours = 23;
const int _maxMinutes = 59;
const int _maxSeconds = 59;

/// Duration picker field backed by [AppWheelPickerField].
class CardioDurationInput extends StatelessWidget {
  final int seconds;
  final String labelText;
  final String sheetTitle;
  final bool allowHours;
  final int minSeconds;
  final bool enabled;
  final IconData icon;
  final String? Function(String?)? validator;
  final ValueChanged<int>? onChanged;

  const CardioDurationInput({
    super.key,
    required this.seconds,
    required this.labelText,
    required this.sheetTitle,
    this.allowHours = false,
    this.minSeconds = 0,
    this.enabled = true,
    this.icon = Icons.timer,
    this.validator,
    this.onChanged,
  });

  int get _maxTotalSeconds => allowHours
      ? (_maxHours * 3600) + (_maxMinutes * 60) + _maxSeconds
      : (_maxMinutes * 60) + _maxSeconds;

  @override
  Widget build(BuildContext context) {
    final displaySeconds = seconds < 0 ? 0 : seconds;
    final clamped = displaySeconds.clamp(minSeconds, _maxTotalSeconds);

    return AppWheelPickerField(
      labelText: labelText,
      displayValue: Converters.formatDuration(displaySeconds),
      sheetTitle: sheetTitle,
      prefixIcon: icon,
      enabled: enabled,
      filled: true,
      fieldValidator: validator,
      columnsBuilder: () {
        final hours = allowHours ? (clamped ~/ 3600).clamp(0, _maxHours) : 0;
        final minutes = ((clamped % 3600) ~/ 60).clamp(0, _maxMinutes);
        final secs = (clamped % 60).clamp(0, _maxSeconds);
        return [
          if (allowHours)
            AppWheelColumn(
              minValue: 0,
              maxValue: _maxHours,
              initialValue: hours,
              header: 'Hours',
            ),
          AppWheelColumn(
            minValue: 0,
            maxValue: _maxMinutes,
            initialValue: minutes,
            header: 'Min',
          ),
          AppWheelColumn(
            minValue: 0,
            maxValue: _maxSeconds,
            initialValue: secs,
            header: 'Sec',
          ),
        ];
      },
      onSelected: onChanged == null
          ? null
          : (values) {
              final total = allowHours
                  ? (values[0] * 3600) + (values[1] * 60) + values[2]
                  : (values[0] * 60) + values[1];
              onChanged!(total < minSeconds ? minSeconds : total);
            },
    );
  }
}
