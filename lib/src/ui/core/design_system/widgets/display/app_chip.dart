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

/// Square-cornered chip supporting both static display tags (replaces raw
/// `Chip`) and selectable filter chips (replaces raw `FilterChip`).
class AppChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  final Color? backgroundColor;
  final bool? selected;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onDeleted;
  final bool isCompact;
  final bool showCheckmark;
  final bool expand;

  const AppChip({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.backgroundColor,
    this.selected,
    this.onSelected,
    this.onDeleted,
    this.isCompact = false,
    this.showCheckmark = true,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;
    final fontSize = isCompact ? sizes.smallFontSize : sizes.fontSize;
    final textStyle = TextStyle(fontSize: fontSize, color: color);

    final avatar = icon != null
        ? Icon(icon, size: sizes.iconSm, color: color ?? colors.primary)
        : null;
    final labelWidget = expand
        ? SizedBox(
            width: double.infinity,
            child: Text(
              label,
              style: textStyle,
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          )
        : Text(label, style: textStyle);

    if (onSelected != null || selected != null) {
      return FilterChip(
        label: labelWidget,
        avatar: avatar,
        selected: selected ?? false,
        showCheckmark: showCheckmark,
        onSelected: onSelected,
        backgroundColor: backgroundColor,
        selectedColor: (color ?? colors.primary).withValues(alpha: 0.2),
        side: BorderSide(color: color ?? colors.borderSubtle),
        shape: const BeveledRectangleBorder(),
        visualDensity: isCompact
            ? VisualDensity.compact
            : VisualDensity.standard,
      );
    }

    return Chip(
      label: labelWidget,
      avatar: avatar,
      onDeleted: onDeleted,
      backgroundColor: backgroundColor ?? colors.surfaceVariant,
      side: BorderSide(color: color ?? colors.borderSubtle),
      shape: const BeveledRectangleBorder(),
      materialTapTargetSize: onDeleted == null
          ? MaterialTapTargetSize.shrinkWrap
          : MaterialTapTargetSize.padded,
      visualDensity: isCompact ? VisualDensity.compact : VisualDensity.standard,
    );
  }
}
