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

  const RecipeListItemWidget({
    super.key,
    required this.recipe,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard.listItem(
      onTap: onTap,
      children: [
        Row(
          children: [
            const EntityVisualThumbnail(
              assetPath: 'assets/svgs/nutrition/recipe_plate.svg',
            ),
            SizedBox(width: sizes.spacing),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    recipe.name,
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: sizes.halfSpacing),
                  Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textSubtle,
                      ),
                      children: [
                        TextSpan(
                          text: 'Serving: ${recipe.servingCalories} kcal • ',
                        ),
                        ...MacroColors.summarySpans(
                          colors,
                          protein: recipe.servingProtein,
                          carbs: recipe.servingCarbs,
                          fat: recipe.servingFat,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.halfSpacing),
        MacroRatioStrip(
          protein: recipe.servingProtein,
          carbs: recipe.servingCarbs,
          fat: recipe.servingFat,
          showLegend: false,
          animate: false,
        ),
        SizedBox(height: sizes.spacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Wrap(
                spacing: sizes.halfSpacing,
                runSpacing: sizes.halfSpacing,
                children: [
                  AppBadge(
                    label:
                        '${recipe.servingsYield} serving${recipe.servingsYield == 1 ? '' : 's'}',
                    color: colors.primary,
                    isCompact: true,
                  ),
                ],
              ),
            ),
            SizedBox(width: sizes.spacing),
            Icon(
              Icons.arrow_forward_ios,
              size: sizes.iconSm,
              color: colors.textSubtle,
            ),
          ],
        ),
      ],
    );
  }
}
