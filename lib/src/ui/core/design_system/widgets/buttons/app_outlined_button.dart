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

class AppOutlinedButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Color? color;
  final bool isDense;
  final bool filled;
  final bool isDestructive;
  final bool fullWidth;
  final bool uppercase;
  final Widget? child;

  const AppOutlinedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.color,
    this.isDense = false,
    this.filled = false,
    this.isDestructive = false,
    this.fullWidth = false,
    this.uppercase = true,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    final baseColor =
        color ?? (isDestructive ? colors.danger : theme.colorScheme.primary);
    final isDisabled = isLoading || onPressed == null;
    final btnColor = isDisabled ? colors.disabled : baseColor;

    final style = OutlinedButton.styleFrom(
      padding: EdgeInsets.symmetric(
        vertical: isDense ? sizes.halfPadding : sizes.padding,
        horizontal: sizes.padding,
      ),
      visualDensity: isDense ? VisualDensity.compact : VisualDensity.standard,
      backgroundColor: filled ? theme.cardColor : theme.scaffoldBackgroundColor,
      foregroundColor: btnColor,
      disabledForegroundColor: colors.disabled,
      side: BorderSide(color: btnColor, width: 1),
      shape: const BeveledRectangleBorder(),
    );

    final labelWidget =
        child ??
        Text(
          uppercase ? label.toUpperCase() : label,
          style: TextStyle(
            fontSize: isDense ? sizes.fontSize : sizes.subtitleFontSize,
            fontWeight: FontWeight.w600,
          ),
          overflow: TextOverflow.ellipsis,
        );

    final button = icon != null
        ? OutlinedButton.icon(
            onPressed: isLoading ? null : onPressed,
            icon: Icon(icon, size: sizes.iconSm),
            label: labelWidget,
            style: style,
          )
        : OutlinedButton(
            onPressed: isLoading ? null : onPressed,
            style: style,
            child: labelWidget,
          );

    if (fullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}
