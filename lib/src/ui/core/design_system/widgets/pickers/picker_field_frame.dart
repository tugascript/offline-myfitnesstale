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
import '../inputs/input_decoration_helpers.dart';

/// Lightweight read-only picker field frame built on [FormField], [InkWell],
/// and [InputDecorator] without mounting an [EditableText].
class PickerFieldFrame extends StatelessWidget {
  final String? labelText;
  final String displayValue;
  final TextEditingController? controller;
  final IconData prefixIcon;
  final String? Function(String?)? validator;
  final bool enabled;
  final bool isLoading;
  final bool filled;
  final VoidCallback? onTap;

  const PickerFieldFrame({
    super.key,
    this.labelText,
    required this.displayValue,
    this.controller,
    required this.prefixIcon,
    this.validator,
    this.enabled = true,
    this.isLoading = false,
    this.filled = false,
    this.onTap,
  });

  Widget _buildField(BuildContext context, String currentText) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final isEnabled = enabled && !isLoading;

    final disabledLabelStyle = isEnabled
        ? null
        : WidgetStateTextStyle.resolveWith(
            (states) => TextStyle(
              color: states.contains(WidgetState.error)
                  ? colors.danger
                  : colors.disabled,
            ),
          );

    return FormField<String>(
      initialValue: currentText,
      enabled: isEnabled,
      validator: validator == null ? null : (_) => validator!(currentText),
      builder: (field) {
        return InkWell(
          onTap: isEnabled ? onTap : null,
          borderRadius: BorderRadius.zero,
          child: InputDecorator(
            isEmpty: currentText.isEmpty,
            decoration: InputDecoration(
              labelText: labelText,
              errorText: field.errorText,
              enabled: isEnabled,
              labelStyle: disabledLabelStyle,
              floatingLabelStyle: disabledLabelStyle,
              prefixIconConstraints: appInputIconConstraints(sizes),
              prefixIcon: Icon(
                prefixIcon,
                size: sizes.iconSm,
                color: isEnabled ? null : colors.disabled,
              ),
              border: appSharpInputBorder(theme.colorScheme.secondary),
              enabledBorder: appSharpInputBorder(theme.colorScheme.secondary),
              focusedBorder: appSharpInputBorder(
                theme.colorScheme.secondary,
                width: 2,
              ),
              disabledBorder: appSharpInputBorder(colors.disabled),
              isDense: true,
              filled: filled,
              fillColor: theme.scaffoldBackgroundColor,
              contentPadding: EdgeInsets.symmetric(
                horizontal: sizes.halfPadding,
                vertical: sizes.padding * 0.65,
              ),
            ),
            child: Text(
              currentText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: sizes.fontSize,
                color: isEnabled ? null : colors.disabled,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeController = controller;
    if (activeController == null) {
      return _buildField(context, displayValue);
    }
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: activeController,
      builder: (context, value, _) => _buildField(context, value.text),
    );
  }
}
