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

const int _setsMin = 1;
const int _setsMax = 50;

class SetsInput extends StatelessWidget {
  final int initialMinSets;
  final int? initialMaxSets;
  final ValueChanged<String>? minSetsOnChanged;
  final ValueChanged<String>? maxSetsOnChanged;
  final void Function(int minSets, int maxSets)? onSetsChanged;

  const SetsInput({
    super.key,
    this.minSetsOnChanged,
    this.maxSetsOnChanged,
    this.onSetsChanged,
    required this.initialMinSets,
    this.initialMaxSets,
  });

  @override
  Widget build(BuildContext context) {
    final min = initialMinSets.clamp(_setsMin, _setsMax);
    final max = (initialMaxSets ?? min).clamp(_setsMin, _setsMax);
    final displayMax = max >= min ? max : min;
    final displayValue = min == displayMax ? '$min' : '$min - $displayMax';
    final enabled =
        onSetsChanged != null ||
        (minSetsOnChanged != null && maxSetsOnChanged != null);

    return AppWheelPickerField(
      labelText: 'Sets',
      displayValue: displayValue,
      sheetTitle: 'Sets',
      prefixIcon: Icons.repeat,
      filled: true,
      enabled: enabled,
      columnsBuilder: () => [
        AppWheelColumn(
          minValue: _setsMin,
          maxValue: _setsMax,
          initialValue: min,
          header: 'Min',
        ),
        AppWheelColumn(
          minValue: _setsMin,
          maxValue: _setsMax,
          initialValue: displayMax,
          header: 'Max',
        ),
      ],
      onSelected: enabled
          ? (values) {
              final minVal = values[0];
              final maxVal = values[1];
              final clampedMax = maxVal >= minVal ? maxVal : minVal;
              if (onSetsChanged != null) {
                onSetsChanged!(minVal, clampedMax);
              } else {
                minSetsOnChanged!(minVal.toString());
                maxSetsOnChanged!(clampedMax.toString());
              }
            }
          : null,
    );
  }
}
