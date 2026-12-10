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

class FavoriteIconButton extends StatelessWidget {
  final bool isFavorite;
  final VoidCallback? onFavoriteToggle;
  final bool isLoading;
  final AppIconButtonSize size;

  const FavoriteIconButton({
    super.key,
    required this.isFavorite,
    required this.onFavoriteToggle,
    this.isLoading = false,
    this.size = AppIconButtonSize.medium,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return AppIconButton(
      icon: isFavorite ? Icons.favorite : Icons.favorite_border,
      color: isFavorite ? colors.danger : colors.textMuted,
      tooltip: isFavorite ? 'Remove from favorites' : 'Add to favorites',
      isLoading: isLoading,
      onPressed: onFavoriteToggle,
      size: size,
    );
  }
}
