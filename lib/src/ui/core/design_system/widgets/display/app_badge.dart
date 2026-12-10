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

/// Sharp-cornered tinted & bordered status/category badge.
///
/// Unifies `BaseBadge`, `SetTypeBadge`, `CardioSetTypeBadge`, `GoalPhaseBadge`,
/// `ProgressStatusBadge`, and custom feature badges.
class AppBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color? textColor;
  final IconData? icon;
  final bool isCompact;
  final FontWeight? fontWeight;

  const AppBadge({
    super.key,
    required this.label,
    required this.color,
    this.textColor,
    this.icon,
    this.isCompact = false,
    this.fontWeight,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final padding = isCompact
        ? EdgeInsets.symmetric(
            horizontal: sizes.quarterPadding,
            vertical: sizes.eighthPadding,
          )
        : EdgeInsets.symmetric(
            horizontal: sizes.halfPadding,
            vertical: sizes.quarterPadding,
          );
    final resolvedFontSize = isCompact ? sizes.smallFontSize : sizes.fontSize;
    final resolvedWeight =
        fontWeight ?? (isCompact ? FontWeight.w400 : FontWeight.w600);
    final resolvedTextColor = textColor ?? colors.textPrimary;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        border: Border.all(color: color, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: isCompact ? sizes.iconXs : sizes.bodyIconSize,
              color: resolvedTextColor,
            ),
            SizedBox(width: sizes.quarterSpacing),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: resolvedTextColor,
                fontSize: resolvedFontSize,
                fontWeight: resolvedWeight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
