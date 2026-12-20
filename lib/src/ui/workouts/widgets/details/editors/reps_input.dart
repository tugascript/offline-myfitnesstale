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

const int _repsMin = 1;
const int _repsMax = 99;

class RepsInput extends StatelessWidget {
  final int initialMinReps;
  final int? initialMaxReps;
  final ValueChanged<String>? minRepsOnChanged;
  final ValueChanged<String>? maxRepsOnChanged;
  final bool toMaxReps;
  final ValueChanged<bool?>? onToMaxRepsChanged;
  final void Function(int minReps, int? maxReps, bool toMaxReps)? onRepsChanged;

  const RepsInput({
    super.key,
    required this.initialMinReps,
    this.initialMaxReps,
    this.minRepsOnChanged,
    this.maxRepsOnChanged,
    required this.toMaxReps,
    this.onToMaxRepsChanged,
    this.onRepsChanged,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final min = initialMinReps.clamp(_repsMin, _repsMax);
    final max = (initialMaxReps ?? min).clamp(_repsMin, _repsMax);
    final displayMax = max >= min ? max : min;
    final displayValue = toMaxReps
        ? '$min - MAX'
        : (min == displayMax ? '$min' : '$min - $displayMax');

    return AppTextFormField(
      key: ValueKey('Reps:$displayValue'),
      initialValue: displayValue,
      readOnly: true,
      onTap: minRepsOnChanged == null && onRepsChanged == null
          ? null
          : () {
              showAppBottomSheet<void>(
                context: context,
                builder: (_) => _RepsWheelSheetContent(
                  initialMin: min,
                  initialMax: toMaxReps ? null : displayMax,
                  toMaxReps: toMaxReps,
                  onMinChanged: minRepsOnChanged,
                  onMaxChanged: maxRepsOnChanged,
                  onToMaxRepsChanged: onToMaxRepsChanged,
                  onRepsChanged: onRepsChanged,
                ),
              );
            },
      labelText: 'Reps',
      hintText: 'Min - Max',
      filled: true,
      prefixIcon: Icon(Icons.repeat_one, size: sizes.iconSm),
      suffixIcon: Icon(Icons.unfold_more, size: sizes.iconSm),
    );
  }
}

class _RepsWheelSheetContent extends StatefulWidget {
  final int initialMin;
  final int? initialMax;
  final bool toMaxReps;
  final ValueChanged<String>? onMinChanged;
  final ValueChanged<String>? onMaxChanged;
  final ValueChanged<bool?>? onToMaxRepsChanged;
  final void Function(int minReps, int? maxReps, bool toMaxReps)? onRepsChanged;

  const _RepsWheelSheetContent({
    required this.initialMin,
    this.initialMax,
    required this.toMaxReps,
    this.onMinChanged,
    this.onMaxChanged,
    this.onToMaxRepsChanged,
    this.onRepsChanged,
  });

  @override
  State<_RepsWheelSheetContent> createState() => _RepsWheelSheetContentState();
}

class _RepsWheelSheetContentState extends State<_RepsWheelSheetContent> {
  late FixedExtentScrollController _minController;
  FixedExtentScrollController? _maxController;
  late bool _toMaxReps;

  @override
  void initState() {
    super.initState();
    _toMaxReps = widget.toMaxReps;
    final min = widget.initialMin.clamp(_repsMin, _repsMax);
    _minController = FixedExtentScrollController(initialItem: min - _repsMin);
    if (!_toMaxReps) {
      final max = (widget.initialMax ?? min).clamp(_repsMin, _repsMax);
      _maxController = FixedExtentScrollController(initialItem: max - _repsMin);
    } else {
      _maxController = null;
    }
  }

  @override
  void didUpdateWidget(covariant _RepsWheelSheetContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.toMaxReps != widget.toMaxReps &&
        widget.toMaxReps != _toMaxReps) {
      _toMaxReps = widget.toMaxReps;
      if (_toMaxReps) {
        final stale = _maxController;
        _maxController = null;
        if (stale != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => stale.dispose());
        }
      } else {
        _createMaxController();
      }
    }
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController?.dispose();
    super.dispose();
  }

  void _createMaxController() {
    final minIndex = _minController.hasClients
        ? _minController.selectedItem
        : _minController.initialItem;
    final minVal = _repsMin + minIndex;
    final maxVal = (widget.initialMax ?? minVal).clamp(_repsMin, _repsMax);
    final clampedMax = maxVal >= minVal ? maxVal : minVal;
    final initialItem = (clampedMax - _repsMin).clamp(0, _repsMax - _repsMin);
    _maxController = FixedExtentScrollController(initialItem: initialItem);
  }

  void _onToMaxRepsChanged(bool value) {
    if (value == _toMaxReps) return;
    setState(() {
      _toMaxReps = value;
      if (_toMaxReps) {
        final stale = _maxController;
        _maxController = null;
        if (stale != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => stale.dispose());
        }
      } else {
        _createMaxController();
      }
    });
  }

  void _onConfirm() {
    final minIndex = _minController.selectedItem;
    final minVal = _repsMin + minIndex;
    int? clampedMax;
    if (!_toMaxReps && _maxController != null) {
      final maxIndex = _maxController!.selectedItem;
      final maxVal = _repsMin + maxIndex;
      clampedMax = maxVal >= minVal ? maxVal : minVal;
    }
    if (widget.onRepsChanged != null) {
      widget.onRepsChanged!(minVal, clampedMax, _toMaxReps);
    } else {
      widget.onMinChanged?.call(minVal.toString());
      widget.onToMaxRepsChanged?.call(_toMaxReps);
      if (clampedMax != null) {
        widget.onMaxChanged?.call(clampedMax.toString());
      }
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppBottomSheet(
      title: 'Reps',
      showCloseButton: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: sizes.buttonSize * 3,
            child: Row(
              children: [
                Expanded(
                  child: AppNumberWheel(
                    minValue: _repsMin,
                    maxValue: _repsMax,
                    scrollController: _minController,
                  ),
                ),
                if (!_toMaxReps && _maxController != null) ...[
                  Text('-', style: TextStyle(fontSize: sizes.fontSize)),
                  Expanded(
                    child: AppNumberWheel(
                      key: ObjectKey(_maxController!),
                      minValue: _repsMin,
                      maxValue: _repsMax,
                      scrollController: _maxController!,
                    ),
                  ),
                ],
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text('to MAX', style: TextStyle(fontSize: sizes.fontSize)),
                    AppSwitch(
                      value: _toMaxReps,
                      onChanged: _onToMaxRepsChanged,
                      thumbSize: sizes.subtitleFontSize * 1.15,
                      semanticLabel: 'to MAX',
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              AppTextButton(
                label: 'Cancel',
                isDense: true,
                color: colors.textMuted,
                onPressed: () => Navigator.of(context).pop(),
              ),
              AppTextButton(
                label: 'Confirm',
                isDense: true,
                fontWeight: FontWeight.bold,
                onPressed: _onConfirm,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
