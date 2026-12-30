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

import '../../core/design_system/design_system.dart';

/// Filter toggle button for favorites. Replaces `HeartCheckbox`
/// (`favourite_checkbox.dart`).
class FavoriteCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? tooltip;
  final AppIconButtonSize size;
  final bool enabled;

  const FavoriteCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.tooltip,
    this.size = AppIconButtonSize.medium,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      icon: value ? Icons.favorite : Icons.favorite_border,
      color: context.appTheme.colorScheme.secondary,
      tooltip: tooltip ?? (value ? 'Show all items' : 'Filter by favorites'),
      onPressed: enabled ? () => onChanged(!value) : null,
      size: size,
    );
  }
}
