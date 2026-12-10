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

const double _kDenseButtonHeight = 24.0;
const double _kDenseHeightCompensation = 0.7;

class AppDropdown<T> extends StatelessWidget {
  final bool filled;
  final T? value;
  final String emptyLabel;
  final String? labelText;
  final List<T> items;
  final void Function(T?)? onChanged;
  final void Function(T?)? onSaved;
  final String? Function(T?)? validator;
  final bool showEmptyValue;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final BoxConstraints? prefixIconConstraints;
  final BoxConstraints? suffixIconConstraints;
  final bool isLoading;
  final String Function(T) labelBuilder;
  final bool enabled;

  const AppDropdown({
    super.key,
    this.filled = false,
    required this.value,
    this.emptyLabel = '',
    this.labelText,
    required this.items,
    required this.onChanged,
    this.onSaved,
    required this.labelBuilder,
    this.isLoading = false,
    this.validator,
    this.prefixIcon,
    this.suffixIcon,
    this.prefixIconConstraints,
    this.suffixIconConstraints,
    this.showEmptyValue = true,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final isEnabled = enabled && !isLoading;

    final textStyle = TextStyle(
      fontSize: sizes.fontSize,
      height: 1.0,
      color: isEnabled ? theme.colorScheme.onSurface : colors.disabled,
    );

    final scaledFontSize = MediaQuery.textScalerOf(context)
        .scale(sizes.fontSize);
    final denseContentHeight = math.max(
      scaledFontSize,
      math.max(sizes.fontSize, _kDenseButtonHeight),
    );
    final baseVerticalPadding = sizes.padding * 0.9;
    final verticalPadding = math.max(
      0.0,
      baseVerticalPadding -
          _kDenseHeightCompensation * (denseContentHeight - scaledFontSize) / 2,
    );

    return DropdownButtonFormField<T?>(
      isExpanded: true,
      isDense: true,
      iconSize: sizes.fontSize,
      iconDisabledColor: colors.disabled,
      enabled: isEnabled,
      style: textStyle,
      decoration: InputDecoration(
        labelText: labelText,
        prefixIcon: prefixIcon,
        prefixIconConstraints:
            prefixIconConstraints ??
            BoxConstraints.tightFor(
              width: sizes.fontSize * 2,
              height: sizes.fontSize * 1.5,
            ),
        suffixIcon: suffixIcon,
        suffixIconConstraints:
            suffixIconConstraints ??
            BoxConstraints.tightFor(
              width: sizes.fontSize * 2,
              height: sizes.fontSize * 1.5,
            ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: theme.colorScheme.secondary, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: theme.colorScheme.secondary, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: theme.colorScheme.secondary, width: 2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: colors.disabled, width: 1),
        ),
        isDense: true,
        filled: filled,
        fillColor: theme.scaffoldBackgroundColor,
        contentPadding: EdgeInsets.symmetric(
          horizontal: sizes.halfPadding,
          vertical: verticalPadding,
        ),
      ),
      initialValue: value,
      items: [
        if (showEmptyValue)
          DropdownMenuItem<T?>(
            value: null,
            child: Text(
              emptyLabel,
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
          ),
        ...items.map(
          (i) => DropdownMenuItem<T?>(
            value: i,
            child: Text(
              labelBuilder(i),
              overflow: TextOverflow.ellipsis,
              style: textStyle,
            ),
          ),
        ),
      ],
      onChanged: isEnabled ? onChanged : null,
      onSaved: onSaved,
      validator: validator,
    );
  }
}
