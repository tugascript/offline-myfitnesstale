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

import '../sizes/data_display_sizes.dart';

class BaseBadge extends StatelessWidget {
  final String label;
  final Color color;
  final DataDisplaySizesList sizes;
  final bool isCompact;
  final EdgeInsetsGeometry? padding;
  final double? fontSize;
  final FontWeight? fontWeight;
  final TextAlign textAlign;

  const BaseBadge({
    super.key,
    required this.label,
    required this.color,
    required this.sizes,
    this.isCompact = false,
    this.padding,
    this.fontSize,
    this.fontWeight,
    this.textAlign = TextAlign.center,
  });

  @override
  Widget build(BuildContext context) {
    final data = _BadgeData.fromSizes(sizes, isCompact);

    return Container(
      padding: padding ?? data.padding,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        label,
        textAlign: textAlign,
        style: TextStyle(
          color: color,
          fontSize: fontSize ?? data.fontSize,
          fontWeight: fontWeight ?? data.fontWeight,
        ),
      ),
    );
  }
}

final class _BadgeData {
  final EdgeInsets padding;
  final double fontSize;
  final FontWeight fontWeight;

  const _BadgeData({
    required this.padding,
    required this.fontSize,
    required this.fontWeight,
  });

  factory _BadgeData.fromSizes(DataDisplaySizesList sizes, bool isCompact) =>
      isCompact
      ? _BadgeData(
          padding: EdgeInsets.symmetric(
            horizontal: sizes.quarterPadding,
            vertical: sizes.eighthPadding,
          ),
          fontSize: sizes.smallFontSize,
          fontWeight: FontWeight.w400,
        )
      : _BadgeData(
          padding: EdgeInsets.symmetric(
            horizontal: sizes.halfPadding,
            vertical: sizes.quarterPadding,
          ),
          fontSize: sizes.fontSize,
          fontWeight: FontWeight.w600,
        );
}
