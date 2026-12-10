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

const int _restSecsMin = 0;
const int _restSecsMax = 600;

class RestInput extends StatelessWidget {
  final int initialRest;
  final int? initialMaxRest;
  final TextEditingController? restController;
  final ValueChanged<String>? restOnChanged;
  final TextEditingController? maxRestController;
  final ValueChanged<String>? maxRestOnChanged;

  const RestInput({
    super.key,
    required this.initialRest,
    this.initialMaxRest,
    this.restController,
    this.restOnChanged,
    this.maxRestController,
    this.maxRestOnChanged,
  });

  @override
  Widget build(BuildContext context) {
    final rest = initialRest.clamp(_restSecsMin, _restSecsMax);
    final maxRest = (initialMaxRest ?? rest).clamp(_restSecsMin, _restSecsMax);
    final displayMaxRest = maxRest >= rest ? maxRest : rest;
    final displayValue = rest == displayMaxRest
        ? '$rest'
        : '$rest – $displayMaxRest';
    final enabled = restOnChanged != null && maxRestOnChanged != null;

    return AppWheelPickerField(
      labelText: 'Rest',
      displayValue: displayValue,
      sheetTitle: 'Rest (sec)',
      prefixIcon: Icons.timer,
      filled: true,
      enabled: enabled,
      columnsBuilder: () => [
        AppWheelColumn(
          minValue: _restSecsMin,
          maxValue: _restSecsMax,
          initialValue: rest,
          header: 'Min',
        ),
        AppWheelColumn(
          minValue: _restSecsMin,
          maxValue: _restSecsMax,
          initialValue: displayMaxRest,
          header: 'Max',
        ),
      ],
      onSelected: enabled
          ? (values) {
              final restVal = values[0];
              final maxRestVal = values[1];
              final clampedMaxRest = maxRestVal >= restVal
                  ? maxRestVal
                  : restVal;
              restOnChanged!(restVal.toString());
              maxRestOnChanged!(clampedMaxRest.toString());
            }
          : null,
    );
  }
}
