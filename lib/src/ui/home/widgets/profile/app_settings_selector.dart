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

class AppSettingsSelector<T> extends StatelessWidget {
  final T value;
  final List<T> values;
  final String label;
  final ValueChanged<T?>? onChanged;
  final IconData Function(T) getIcon;
  final Color? iconColor;
  final String Function(T) getText;
  final bool isLoading;

  const AppSettingsSelector({
    super.key,
    required this.value,
    required this.values,
    required this.label,
    required this.onChanged,
    required this.getIcon,
    this.iconColor,
    required this.getText,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.max,
      children: [
        SizedBox(
          width: sizes.subtitleFontSize * 9.5,
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.w600,
              color: colors.textMuted,
            ),
          ),
        ),
        Expanded(
          child: AppDropdown<T>(
            key: ValueKey(value),
            value: value,
            items: values,
            showEmptyValue: false,
            filled: true,
            isLoading: isLoading,
            prefixIcon: Icon(
              getIcon(value),
              size: sizes.bodyIconSize,
              color: iconColor,
            ),
            labelBuilder: getText,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
