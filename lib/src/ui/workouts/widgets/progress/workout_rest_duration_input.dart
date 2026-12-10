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

import '../../../core/design_system/design_system.dart';

const int _maxMinutes = 60;

String formatRestDurationMmSs(int totalSecs) {
  final m = totalSecs ~/ 60;
  final s = totalSecs % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// Read-only field that opens an mm:ss wheel picker; reports total seconds on confirm.
class WorkoutRestDurationInput extends StatefulWidget {
  final int initialTotalSecs;
  final ValueChanged<int> onChanged;

  const WorkoutRestDurationInput({
    super.key,
    required this.initialTotalSecs,
    required this.onChanged,
  });

  @override
  State<WorkoutRestDurationInput> createState() =>
      _WorkoutRestDurationInputState();
}

class _WorkoutRestDurationInputState extends State<WorkoutRestDurationInput> {
  late int _totalSecs;

  @override
  void initState() {
    super.initState();
    _totalSecs = _clampTotal(widget.initialTotalSecs);
  }

  @override
  void didUpdateWidget(covariant WorkoutRestDurationInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTotalSecs != widget.initialTotalSecs) {
      _totalSecs = _clampTotal(widget.initialTotalSecs);
    }
  }

  int _clampTotal(int secs) {
    const maxSecs = _maxMinutes * 60 + 59;
    return secs.clamp(0, maxSecs);
  }

  @override
  Widget build(BuildContext context) {
    final mins = (_totalSecs ~/ 60).clamp(0, _maxMinutes);
    final secs = mins == _maxMinutes ? 0 : (_totalSecs % 60);

    return AppWheelPickerField(
      labelText: 'Rest',
      displayValue: formatRestDurationMmSs(_totalSecs),
      sheetTitle: 'Rest',
      prefixIcon: Icons.timer,
      filled: true,
      columnsBuilder: () => [
        AppWheelColumn(
          minValue: 0,
          maxValue: _maxMinutes,
          initialValue: mins,
          header: 'Min',
        ),
        AppWheelColumn(
          minValue: 0,
          maxValue: 59,
          initialValue: secs,
          header: 'Sec',
          labelBuilder: (value) => value.toString().padLeft(2, '0'),
        ),
      ],
      onSelected: (values) {
        final m = values[0].clamp(0, _maxMinutes);
        final s = m == _maxMinutes ? 0 : values[1].clamp(0, 59);
        final total = m * 60 + s;
        setState(() => _totalSecs = total);
        widget.onChanged(total);
      },
    );
  }
}
