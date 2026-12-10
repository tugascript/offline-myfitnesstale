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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../tokens/build_context_tokens.dart';
import '../buttons/app_text_button.dart';
import '../feedback/app_bottom_sheet.dart';
import 'app_number_wheel.dart';

@immutable
final class AppWheelColumn {
  final int minValue;
  final int maxValue;
  final int initialValue;
  final String? header;
  final String Function(int value)? labelBuilder;

  const AppWheelColumn({
    required this.minValue,
    required this.maxValue,
    required this.initialValue,
    this.header,
    this.labelBuilder,
  }) : assert(maxValue >= minValue, 'maxValue must be >= minValue');
}

/// Shows a sharp-cornered bottom sheet containing one or more [AppNumberWheel]
/// columns with standard Cancel / Confirm actions.
Future<List<int>?> showAppWheelPicker({
  required BuildContext context,
  required String title,
  required List<AppWheelColumn> columns,
  String cancelLabel = 'Cancel',
  String confirmLabel = 'Confirm',
  String? Function(List<int> values)? validator,
  Widget? headerExtra,
}) {
  return showAppBottomSheet<List<int>>(
    context: context,
    builder: (_) => AppWheelPickerSheet(
      title: title,
      columns: columns,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      validator: validator,
      headerExtra: headerExtra,
    ),
  );
}

class AppWheelPickerSheet extends StatefulWidget {
  final String title;
  final List<AppWheelColumn> columns;
  final String cancelLabel;
  final String confirmLabel;
  final String? Function(List<int> values)? validator;
  final Widget? headerExtra;

  const AppWheelPickerSheet({
    super.key,
    required this.title,
    required this.columns,
    this.cancelLabel = 'Cancel',
    this.confirmLabel = 'Confirm',
    this.validator,
    this.headerExtra,
  });

  @override
  State<AppWheelPickerSheet> createState() => _AppWheelPickerSheetState();
}

class _AppWheelPickerSheetState extends State<AppWheelPickerSheet> {
  late List<int> _values;
  late List<FixedExtentScrollController> _controllers;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _initColumns();
  }

  void _initColumns() {
    _values = widget.columns
        .map((c) => c.initialValue.clamp(c.minValue, c.maxValue))
        .toList();
    _controllers = List.generate(
      widget.columns.length,
      (i) => FixedExtentScrollController(
        initialItem: _values[i] - widget.columns[i].minValue,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant AppWheelPickerSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_columnsChanged(oldWidget.columns, widget.columns)) {
      for (final controller in _controllers) {
        controller.dispose();
      }
      _initColumns();
      _errorText = null;
    }
  }

  bool _columnsChanged(List<AppWheelColumn> prev, List<AppWheelColumn> next) {
    if (prev.length != next.length) return true;
    for (var i = 0; i < prev.length; i++) {
      if (prev[i].minValue != next[i].minValue ||
          prev[i].maxValue != next[i].maxValue ||
          prev[i].initialValue != next[i].initialValue) {
        return true;
      }
    }
    return false;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _confirm() {
    final validationError = widget.validator?.call(List.unmodifiable(_values));
    if (validationError != null) {
      setState(() => _errorText = validationError);
      return;
    }
    Navigator.of(context).pop(List<int>.from(_values));
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final textScaler = MediaQuery.textScalerOf(context);
    final wheelItemExtent = math.max(
      sizes.fontSize * 2.5,
      textScaler.scale(sizes.subtitleFontSize) * 1.4,
    );

    return AppBottomSheet(
      title: widget.title,
      showCloseButton: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.headerExtra != null) ...[
            widget.headerExtra!,
            SizedBox(height: sizes.halfSpacing),
          ],
          if (_errorText != null) ...[
            Text(
              _errorText!,
              style: TextStyle(
                color: colors.danger,
                fontSize: sizes.smallFontSize,
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          if (widget.columns.any((c) => c.header != null)) ...[
            Row(
              children: [
                for (final col in widget.columns)
                  Expanded(
                    child: Text(
                      col.header ?? '',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        fontWeight: FontWeight.w600,
                        color: colors.textSubtle,
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: sizes.quarterSpacing),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: wheelItemExtent * 5),
              child: Row(
                children: [
                  for (var i = 0; i < widget.columns.length; i++)
                    Expanded(
                      child: AppNumberWheel(
                        key: ObjectKey(_controllers[i]),
                        minValue: widget.columns[i].minValue,
                        maxValue: widget.columns[i].maxValue,
                        itemExtent: wheelItemExtent,
                        labelBuilder: widget.columns[i].labelBuilder,
                        scrollController: _controllers[i],
                        onSelectedItemChanged: (index) {
                          _values[i] = widget.columns[i].minValue + index;
                          if (_errorText != null) {
                            setState(() => _errorText = null);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              AppTextButton(
                label: widget.cancelLabel,
                isDense: true,
                color: colors.textMuted,
                onPressed: () => Navigator.of(context).pop(),
              ),
              AppTextButton(
                label: widget.confirmLabel,
                isDense: true,
                fontWeight: FontWeight.bold,
                onPressed: _confirm,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
