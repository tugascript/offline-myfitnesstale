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

import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';

class RecipeListItemWidget extends StatelessWidget {
  final RecipeDto recipe;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const RecipeListItemWidget({
    super.key,
    required this.recipe,
    required this.onTap,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        title: Text(
          recipe.name,
          style: TextStyle(
            fontSize: sizes.fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          'Serving: ${recipe.servingCalories} kcal • P: ${recipe.servingProtein}g C: ${recipe.servingCarbs}g F: ${recipe.servingFat}g'
          '\nServings: ${recipe.servingsYield}',
          style: TextStyle(
            fontSize: sizes.smallFontSize,
            color: colors.textSubtle,
          ),
        ),
        trailing: Wrap(
          alignment: WrapAlignment.start,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: sizes.halfSpacing,
          runSpacing: sizes.halfSpacing,
          children: [
            FavoriteIconButton(
              isFavorite: recipe.isFavorite,
              onFavoriteToggle: onToggleFavorite,
            ),
            Icon(Icons.chevron_right, size: sizes.iconMd),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
