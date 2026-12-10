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

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';

class CardioRpeInput extends StatefulWidget {
  final int initialRpe;
  final bool isLoading;
  final ValueChanged<int> onChanged;

  const CardioRpeInput({
    super.key,
    required this.initialRpe,
    required this.onChanged,
    this.isLoading = false,
  });

  @override
  State<CardioRpeInput> createState() => _CardioRpeInputState();
}

class _CardioRpeInputState extends State<CardioRpeInput> {
  static final int _minRpe = WorkoutSetExerciseDifficultyType.rpe.minValue;
  static final int _maxRpe = WorkoutSetExerciseDifficultyType.rpe.maxValue;

  late int _value;

  @override
  void initState() {
    super.initState();
    _value = widget.initialRpe.clamp(_minRpe, _maxRpe);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onChanged(_value);
    });
  }

  @override
  void didUpdateWidget(covariant CardioRpeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialRpe != widget.initialRpe) {
      _value = widget.initialRpe.clamp(_minRpe, _maxRpe);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onChanged(_value);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppWheelPickerField(
      labelText: 'RPE (1-10)',
      displayValue: '$_value',
      sheetTitle: 'Effort (RPE)',
      prefixIcon: Icons.bolt,
      isLoading: widget.isLoading,
      filled: true,
      columnsBuilder: () => [
        AppWheelColumn(
          minValue: _minRpe,
          maxValue: _maxRpe,
          initialValue: _value.clamp(_minRpe, _maxRpe),
        ),
      ],
      onSelected: (values) {
        final val = values.first;
        setState(() => _value = val);
        widget.onChanged(val);
      },
    );
  }
}
