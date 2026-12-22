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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../tokens/build_context_tokens.dart';
import '../buttons/app_icon_button.dart';
import 'input_decoration_helpers.dart';

class AppTextFormField extends StatefulWidget {
  final TextEditingController? controller;
  final String? labelText;
  final String? initialValue;
  final String? hintText;
  final String? helperText;
  final String? suffixText;
  final bool isLoading;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;
  final bool filled;
  final void Function(String)? onChanged;
  final void Function(String?)? onSaved;
  final void Function(String)? onFieldSubmitted;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool readOnly;
  final VoidCallback? onTap;
  final bool enabled;
  final BoxConstraints? prefixIconConstraints;
  final BoxConstraints? suffixIconConstraints;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final bool showObscureToggle;
  final Key? obscureToggleKey;
  final String showObscureTooltip;
  final String hideObscureTooltip;
  final double? obscureToggleIconSize;
  final VoidCallback? onClear;
  final bool showClearButton;
  final AutovalidateMode? autovalidateMode;
  final FocusNode? focusNode;
  final bool autofocus;

  const AppTextFormField({
    super.key,
    this.controller,
    this.labelText,
    this.initialValue,
    this.hintText,
    this.helperText,
    this.suffixText,
    this.isLoading = false,
    this.textInputAction,
    this.prefixIcon,
    this.suffixIcon,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.filled = false,
    this.onChanged,
    this.onSaved,
    this.onFieldSubmitted,
    this.validator,
    this.keyboardType,
    this.readOnly = false,
    this.onTap,
    this.enabled = true,
    this.prefixIconConstraints,
    this.suffixIconConstraints,
    this.inputFormatters,
    this.obscureText = false,
    this.showObscureToggle = false,
    this.obscureToggleKey,
    this.showObscureTooltip = 'Show password',
    this.hideObscureTooltip = 'Hide password',
    this.obscureToggleIconSize,
    this.onClear,
    this.showClearButton = false,
    this.autovalidateMode,
    this.focusNode,
    this.autofocus = false,
  });

  @override
  State<AppTextFormField> createState() => _AppTextFormFieldState();
}

class _AppTextFormFieldState extends State<AppTextFormField> {
  late bool _obscured;

  @override
  void initState() {
    super.initState();
    _obscured = widget.obscureText;
  }

  @override
  void didUpdateWidget(covariant AppTextFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.obscureText != widget.obscureText &&
        !widget.showObscureToggle) {
      _obscured = widget.obscureText;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final isEnabled = widget.enabled && !widget.isLoading;

    Widget? resolvedSuffix = widget.suffixIcon;
    if (resolvedSuffix == null && widget.showObscureToggle) {
      resolvedSuffix = AppIconButton(
        key: widget.obscureToggleKey,
        icon: _obscured ? Icons.visibility : Icons.visibility_off,
        tooltip: _obscured
            ? widget.showObscureTooltip
            : widget.hideObscureTooltip,
        size: AppIconButtonSize.small,
        iconSize: widget.obscureToggleIconSize,
        onPressed: isEnabled
            ? () => setState(() => _obscured = !_obscured)
            : null,
      );
    } else if (resolvedSuffix == null &&
        widget.showClearButton &&
        widget.onClear != null) {
      resolvedSuffix = AppIconButton(
        icon: Icons.clear,
        tooltip: 'Clear',
        size: AppIconButtonSize.small,
        onPressed: isEnabled ? widget.onClear : null,
      );
    }

    final disabledTextStyle = TextStyle(color: colors.disabled);
    final disabledLabelStyle = WidgetStateTextStyle.resolveWith(
      (states) => TextStyle(
        color: states.contains(WidgetState.error)
            ? colors.danger
            : colors.disabled,
      ),
    );
    final resolvedPrefixIcon = widget.prefixIcon == null || isEnabled
        ? widget.prefixIcon
        : DefaultTextStyle.merge(
            style: disabledTextStyle,
            child: IconTheme.merge(
              data: IconThemeData(color: colors.disabled),
              child: widget.prefixIcon!,
            ),
          );
    final resolvedSuffixIcon = resolvedSuffix == null || isEnabled
        ? resolvedSuffix
        : DefaultTextStyle.merge(
            style: disabledTextStyle,
            child: IconTheme.merge(
              data: IconThemeData(color: colors.disabled),
              child: resolvedSuffix,
            ),
          );

    return TextFormField(
      initialValue: widget.initialValue,
      controller: widget.controller,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      readOnly: widget.readOnly,
      onTap: widget.onTap,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      inputFormatters: widget.inputFormatters,
      obscureText: _obscured,
      enabled: isEnabled,
      autovalidateMode: widget.autovalidateMode,
      style: TextStyle(
        fontSize: sizes.fontSize,
        color: isEnabled ? null : colors.disabled,
      ),
      maxLines: _obscured ? 1 : widget.maxLines,
      minLines: _obscured ? 1 : widget.minLines,
      maxLength: widget.maxLength,
      onChanged: widget.onChanged,
      onSaved: widget.onSaved,
      onFieldSubmitted: widget.onFieldSubmitted,
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.labelText,
        labelStyle: isEnabled ? null : disabledLabelStyle,
        floatingLabelStyle: isEnabled ? null : disabledLabelStyle,
        hintText: widget.hintText,
        hintStyle: isEnabled ? null : disabledTextStyle,
        helperText: widget.helperText,
        helperStyle: isEnabled ? null : disabledTextStyle,
        suffixText: widget.suffixText,
        suffixStyle: isEnabled ? null : disabledTextStyle,
        alignLabelWithHint: true,
        prefixIconConstraints:
            widget.prefixIconConstraints ?? appInputIconConstraints(sizes),
        prefixIcon: resolvedPrefixIcon,
        suffixIconConstraints:
            widget.suffixIconConstraints ??
            (widget.showObscureToggle || widget.showClearButton
                ? null
                : appInputIconConstraints(sizes)),
        suffixIcon: resolvedSuffixIcon,
        border: appSharpInputBorder(theme.colorScheme.secondary),
        enabledBorder: appSharpInputBorder(theme.colorScheme.secondary),
        focusedBorder: appSharpInputBorder(
          theme.colorScheme.secondary,
          width: 2,
        ),
        disabledBorder: appSharpInputBorder(colors.disabled),
        isDense: true,
        filled: widget.filled,
        fillColor: theme.scaffoldBackgroundColor,
        contentPadding: EdgeInsets.symmetric(
          horizontal: sizes.halfPadding,
          vertical: sizes.padding * 0.65,
        ),
      ),
    );
  }
}
