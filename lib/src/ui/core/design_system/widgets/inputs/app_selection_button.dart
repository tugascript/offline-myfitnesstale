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

/// Outlined selector button used to open a picker modal for selecting an entity
/// (e.g. an exercise or workout). Unifies `ExerciseSelectionButton` and
/// `WorkoutSelectionButton`.
class AppSelectionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool enabled;
  final bool isSelected;
  final Color? color;

  const AppSelectionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.enabled = true,
    this.isSelected = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final isInteractive = enabled && onPressed != null;

    final resolvedColor = isInteractive
        ? (color ??
              (isSelected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.secondary))
        : colors.disabled;

    return SizedBox(
      width: double.infinity,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: sizes.minTapTarget),
        child: OutlinedButton.icon(
          onPressed: isInteractive ? onPressed : null,
          icon: Icon(icon, size: sizes.iconSm, color: resolvedColor),
          label: Text(
            label,
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: resolvedColor,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.symmetric(
              horizontal: sizes.padding,
              vertical: sizes.halfPadding,
            ),
            side: BorderSide(color: resolvedColor, width: 1),
            shape: const BeveledRectangleBorder(),
          ),
        ),
      ),
    );
  }
}
