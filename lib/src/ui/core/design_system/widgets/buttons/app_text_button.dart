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

class AppTextButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isSecondary;
  final bool isDestructive;
  final bool isDense;
  final bool uppercase;
  final Color? color;
  final FontWeight? fontWeight;

  const AppTextButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.isLoading = false,
    this.isDense = false,
    this.isSecondary = false,
    this.isDestructive = false,
    this.uppercase = true,
    this.color,
    this.fontWeight,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    final baseColor =
        color ??
        (isDestructive
            ? colors.danger
            : isSecondary
            ? (theme.brightness == Brightness.dark
                  ? colors.secondary
                  : colors.warning)
            : colors.primaryEmphasis);
    final isDisabled = isLoading || onPressed == null;
    final resolvedColor = isDisabled ? colors.disabled : baseColor;

    final style = TextButton.styleFrom(
      padding: EdgeInsets.symmetric(
        vertical: sizes.halfPadding,
        horizontal: isDense ? sizes.quarterPadding : sizes.halfPadding,
      ),
      foregroundColor: resolvedColor,
      disabledForegroundColor: colors.disabled,
      shape: const BeveledRectangleBorder(),
      visualDensity: isDense ? VisualDensity.compact : VisualDensity.standard,
    );

    final textWidget = Text(
      uppercase ? label.toUpperCase() : label,
      style: TextStyle(
        fontSize: isDense ? sizes.fontSize : sizes.subtitleFontSize,
        fontWeight: fontWeight ?? FontWeight.w500,
        color: resolvedColor,
      ),
      softWrap: true,
      overflow: TextOverflow.ellipsis,
    );

    if (icon != null) {
      return TextButton.icon(
        onPressed: isLoading ? null : onPressed,
        icon: Icon(icon, size: sizes.iconSm, color: resolvedColor),
        label: textWidget,
        style: style,
      );
    }

    return TextButton(
      onPressed: isLoading ? null : onPressed,
      style: style,
      child: textWidget,
    );
  }
}
