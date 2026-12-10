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

class AppElevatedButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isDense;
  final bool isSecondary;
  final bool isDestructive;
  final bool fullWidth;
  final bool uppercase;
  final Color? backgroundColor;

  const AppElevatedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.isDense = false,
    this.isSecondary = false,
    this.isDestructive = false,
    this.fullWidth = false,
    this.uppercase = true,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    final baseColor =
        backgroundColor ??
        (isDestructive
            ? colors.danger
            : isSecondary
            ? theme.colorScheme.secondary
            : theme.primaryColor);
    final isDisabled = isLoading || onPressed == null;
    final resolvedBg = isDisabled ? colors.disabled : baseColor;
    final resolvedFg = isDestructive
        ? colors.onDanger
        : theme.scaffoldBackgroundColor;

    final style = ElevatedButton.styleFrom(
      padding: EdgeInsets.symmetric(
        vertical: isDense ? sizes.halfPadding : sizes.padding,
        horizontal: sizes.padding,
      ),
      visualDensity: isDense ? VisualDensity.compact : VisualDensity.standard,
      backgroundColor: resolvedBg,
      disabledBackgroundColor: colors.disabled,
      foregroundColor: resolvedFg,
      disabledForegroundColor: resolvedFg,
      shape: const BeveledRectangleBorder(),
    );

    final textWidget = Text(
      uppercase ? label.toUpperCase() : label,
      style: TextStyle(
        fontSize: isDense ? sizes.fontSize : sizes.subtitleFontSize,
        fontWeight: FontWeight.w600,
      ),
      softWrap: true,
      overflow: TextOverflow.ellipsis,
    );

    final button = icon != null
        ? ElevatedButton.icon(
            onPressed: isLoading ? null : onPressed,
            icon: Icon(icon, size: sizes.iconSm),
            label: textWidget,
            style: style,
          )
        : ElevatedButton(
            onPressed: isLoading ? null : onPressed,
            style: style,
            child: textWidget,
          );

    if (fullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}
