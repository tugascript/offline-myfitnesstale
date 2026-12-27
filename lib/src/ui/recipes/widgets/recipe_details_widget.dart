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

class RecipeDetailsWidget extends StatelessWidget {
  final RecipeDto recipe;
  final VoidCallback? onToggleFavorite;

  const RecipeDetailsWidget({
    super.key,
    required this.recipe,
    this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: sizes.spacing,
          runSpacing: sizes.spacing,
          children: [
            Text(
              'Servings: ${recipe.servingsYield}',
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            FavoriteIconButton(
              isFavorite: recipe.isFavorite,
              onFavoriteToggle: onToggleFavorite,
            ),
          ],
        ),
        if (recipe.description != null && recipe.description!.isNotEmpty) ...[
          SizedBox(height: sizes.halfSpacing),
          Text(
            recipe.description!,
            style: TextStyle(
              fontSize: sizes.fontSize,
              color: colors.textSubtle,
            ),
          ),
        ],
        SizedBox(height: sizes.spacing),
        // Nutrition Card (Per Serving)
        AppCard(
          fullWidth: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nutrition Per Serving',
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: sizes.spacing),
              Wrap(
                alignment: WrapAlignment.spaceAround,
                spacing: sizes.spacing,
                runSpacing: sizes.spacing,
                children: [
                  AppMetricTile(
                    label: 'Calories',
                    value: '${recipe.servingCalories} kcal',
                    layout: AppMetricLayout.stacked,
                    emphasizeValue: true,
                    valueColor: colors.primary,
                  ),
                  AppMetricTile(
                    label: 'Protein',
                    value: '${recipe.servingProtein}g',
                    layout: AppMetricLayout.stacked,
                    emphasizeValue: true,
                    valueColor: MacroColors.protein(colors),
                  ),
                  AppMetricTile(
                    label: 'Carbs',
                    value: '${recipe.servingCarbs}g',
                    layout: AppMetricLayout.stacked,
                    emphasizeValue: true,
                    valueColor: MacroColors.carbs(colors),
                  ),
                  AppMetricTile(
                    label: 'Fat',
                    value: '${recipe.servingFat}g',
                    layout: AppMetricLayout.stacked,
                    emphasizeValue: true,
                    valueColor: MacroColors.fat(colors),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: sizes.spacing),
        // Ingredients List
        Text(
          'Ingredients (${recipe.items.length})',
          style: TextStyle(
            fontSize: sizes.subtitleFontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: sizes.halfSpacing),
        if (recipe.items.isEmpty)
          Text(
            'No ingredients listed.',
            style: TextStyle(
              fontSize: sizes.fontSize,
              color: colors.textSubtle,
            ),
          )
        else
          ...recipe.items.map((item) {
            final portionLabel = item.portionName != null
                ? '${item.amount} × ${item.portionName}'
                : '${item.amount}g';
            return Padding(
              padding: EdgeInsets.only(bottom: sizes.halfPadding),
              child: AppCard.listItem(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.restaurant,
                        color: colors.primary,
                        size: sizes.iconMd,
                      ),
                      SizedBox(width: sizes.spacing),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.foodName ?? 'Food #${item.foodId}',
                              style: TextStyle(
                                fontSize: sizes.fontSize,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(height: sizes.quarterSpacing),
                            Text(
                              portionLabel,
                              style: TextStyle(
                                fontSize: sizes.smallFontSize,
                                color: colors.textSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        SizedBox(height: sizes.betweenSpacing),
      ],
    );
  }
}
