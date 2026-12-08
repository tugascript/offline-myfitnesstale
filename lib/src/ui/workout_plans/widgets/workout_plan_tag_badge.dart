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

import '../../core/sizes/data_display_sizes.dart';

class WorkoutPlanTagBadge extends StatelessWidget {
  final String label;
  final DataDisplaySizesList sizes;
  final bool isCompact;
  final double? spacing;
  final double? fontSize;
  final FontWeight fontWeight;

  const WorkoutPlanTagBadge({
    super.key,
    required this.label,
    required this.sizes,
    this.isCompact = false,
    this.spacing,
    this.fontSize,
    this.fontWeight = FontWeight.w600,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = Theme.of(context).colorScheme.secondary;
    final effectiveSpacing = spacing ?? sizes.spacing;
    return Container(
      padding: isCompact
          ? EdgeInsets.symmetric(
              horizontal: sizes.padding / 3,
              vertical: sizes.padding / 6,
            )
          : EdgeInsets.symmetric(
              horizontal: effectiveSpacing,
              vertical: effectiveSpacing / 2,
            ),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.2),
        border: Border.all(color: badgeColor, width: 1),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize:
              fontSize ??
              (isCompact ? sizes.smallFontSize * 0.9 : sizes.smallFontSize),
          fontWeight: fontWeight,
          color: badgeColor,
        ),
      ),
    );
  }
}
