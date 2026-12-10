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

enum AppMetricLayout { inline, stacked }

/// Unified key/value metric display.
///
/// Replaces `LabeledMetric`, `TotalString`, `TotalNumericString`,
/// `IconNumericString`, `FoodMacroColumn`, and `RecipeMacroItem`.
class AppMetricTile extends StatelessWidget {
  final String? label;
  final String value;
  final Widget? leading;
  final IconData? icon;
  final Color? iconColor;
  final Color? valueColor;
  final AppMetricLayout layout;
  final bool emphasizeValue;
  final bool compact;

  const AppMetricTile({
    super.key,
    this.label,
    required this.value,
    this.leading,
    this.icon,
    this.iconColor,
    this.valueColor,
    this.layout = AppMetricLayout.inline,
    this.emphasizeValue = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final bodySize = compact ? sizes.smallFontSize : sizes.fontSize;

    final resolvedLeading =
        leading ??
        (icon != null
            ? Icon(
                icon,
                size: compact ? sizes.iconXs : sizes.bodyIconSize,
                color: iconColor ?? colors.primary,
              )
            : null);

    if (layout == AppMetricLayout.stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (resolvedLeading != null) ...[
            resolvedLeading,
            SizedBox(height: sizes.quarterSpacing),
          ],
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: emphasizeValue ? sizes.subtitleFontSize : bodySize,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
          if (label != null) ...[
            SizedBox(height: sizes.quarterSpacing),
            Text(
              label!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            ),
          ],
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (resolvedLeading != null) ...[
          resolvedLeading,
          SizedBox(width: sizes.quarterSpacing),
        ],
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                if (label != null)
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(
                      fontSize: bodySize,
                      fontWeight: FontWeight.w600,
                      color: colors.textSubtle,
                    ),
                  ),
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: emphasizeValue
                        ? sizes.subtitleFontSize
                        : bodySize,
                    fontWeight: emphasizeValue
                        ? FontWeight.bold
                        : FontWeight.w500,
                    color: valueColor,
                  ),
                ),
              ],
            ),
            softWrap: true,
          ),
        ),
      ],
    );
  }
}
