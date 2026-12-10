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

import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';

/// Difficulty type + value wheel, matching active-set logging behavior.
class WorkoutSetExerciseDifficultyInput extends StatefulWidget {
  final WorkoutSetExerciseDifficultyType initialDifficultyType;
  final int initialDifficultyValue;
  final void Function(WorkoutSetExerciseDifficultyType type, int value)
  onChanged;

  const WorkoutSetExerciseDifficultyInput({
    super.key,
    required this.initialDifficultyType,
    required this.initialDifficultyValue,
    required this.onChanged,
  });

  @override
  State<WorkoutSetExerciseDifficultyInput> createState() =>
      _WorkoutSetExerciseDifficultyInputState();
}

class _WorkoutSetExerciseDifficultyInputState
    extends State<WorkoutSetExerciseDifficultyInput> {
  late WorkoutSetExerciseDifficultyType _type;
  late int _value;

  @override
  void initState() {
    super.initState();
    _type = widget.initialDifficultyType;
    _value = widget.initialDifficultyValue;
    // Defer so parents can safely call setState / update ancestors (not during build).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onChanged(_type, _value);
    });
  }

  @override
  void didUpdateWidget(covariant WorkoutSetExerciseDifficultyInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDifficultyType != widget.initialDifficultyType ||
        oldWidget.initialDifficultyValue != widget.initialDifficultyValue) {
      _type = widget.initialDifficultyType;
      _value = widget.initialDifficultyValue;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onChanged(_type, _value);
      });
    }
  }

  String _formatValue(int v) {
    if (_type == WorkoutSetExerciseDifficultyType.rmp) return '$v%';
    return '$v';
  }

  (int, int) get _range => (_type.minValue, _type.maxValue);

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final (minVal, maxVal) = _range;

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: AppWheelPickerField(
            labelText: 'Difficulty',
            displayValue: _formatValue(_value),
            sheetTitle: 'Difficulty (${_type.value})',
            prefixIcon: Icons.bolt,
            filled: true,
            columnsBuilder: () => [
              AppWheelColumn(
                minValue: minVal,
                maxValue: maxVal,
                initialValue: _value.clamp(minVal, maxVal),
              ),
            ],
            onSelected: (values) {
              final val = values.first;
              setState(() => _value = val);
              widget.onChanged(_type, val);
            },
          ),
        ),
        SizedBox(width: sizes.inputSpacing),
        Expanded(
          flex: 3,
          child: AppDropdown<WorkoutSetExerciseDifficultyType>(
            isLoading: false,
            value: _type,
            emptyLabel: 'None',
            showEmptyValue: false,
            items: WorkoutSetExerciseDifficultyType.values,
            labelBuilder: (t) => t.value,
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _type = v;
                _value = _value.clamp(v.minValue, v.maxValue);
              });
              widget.onChanged(_type, _value);
            },
            onSaved: (v) {
              if (v == null) return;
              setState(() {
                _type = v;
                _value = _value.clamp(v.minValue, v.maxValue);
              });
              widget.onChanged(_type, _value);
            },
            filled: true,
          ),
        ),
      ],
    );
  }
}
