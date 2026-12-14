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

import '../../tokens/build_context_tokens.dart';
import '../inputs/app_text_form_field.dart';
import 'app_wheel_picker_sheet.dart';

/// Read-only form field that opens [showAppWheelPicker] when tapped.
class AppWheelPickerField extends StatelessWidget {
  final String labelText;
  final String displayValue;
  final String sheetTitle;
  final List<AppWheelColumn> Function() columnsBuilder;
  final ValueChanged<List<int>>? onSelected;
  final String? Function(List<int> values)? sheetValidator;
  final String? Function(String?)? fieldValidator;
  final String? helperText;
  final IconData? prefixIcon;
  final bool enabled;
  final bool isLoading;
  final bool filled;

  const AppWheelPickerField({
    super.key,
    required this.labelText,
    required this.displayValue,
    required this.sheetTitle,
    required this.columnsBuilder,
    required this.onSelected,
    this.sheetValidator,
    this.fieldValidator,
    this.helperText,
    this.prefixIcon,
    this.enabled = true,
    this.isLoading = false,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppTextFormField(
      key: ValueKey('$labelText:$displayValue'),
      initialValue: displayValue,
      labelText: labelText,
      helperText: helperText,
      readOnly: true,
      enabled: enabled,
      isLoading: isLoading,
      filled: filled,
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, size: sizes.iconSm)
          : null,
      suffixIcon: Icon(Icons.unfold_more, size: sizes.iconSm),
      validator: fieldValidator,
      onTap: enabled && !isLoading && onSelected != null
          ? () async {
              final result = await showAppWheelPicker(
                context: context,
                title: sheetTitle,
                columns: columnsBuilder(),
                validator: sheetValidator,
              );
              if (!context.mounted) return;
              if (result != null) {
                onSelected!(result);
              }
            }
          : null,
    );
  }
}
