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

import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../utils/macro_colors.dart';
import 'entity_visual_thumbnail.dart';

/// Leading blueprint SVG thumbnail mapped exhaustively from [FoodCategory].
class FoodCategoryThumbnail extends StatelessWidget {
  final FoodCategory category;

  const FoodCategoryThumbnail({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (assetPath, accentColor) = switch (category) {
      FoodCategory.meatAndPoultry ||
      FoodCategory.fishAndSeafood ||
      FoodCategory.legumes => (
        'assets/svgs/nutrition/protein.svg',
        MacroColors.protein(colors),
      ),
      FoodCategory.grainsAndCereals => (
        'assets/svgs/nutrition/carbs.svg',
        MacroColors.carbs(colors),
      ),
      FoodCategory.fatsAndOils || FoodCategory.nutsAndSeeds => (
        'assets/svgs/nutrition/fat.svg',
        MacroColors.fat(colors),
      ),
      FoodCategory.vegetables => (
        'assets/svgs/nutrition/vegetable.svg',
        colors.success,
      ),
      FoodCategory.fruits => (
        'assets/svgs/nutrition/fruit.svg',
        colors.primaryEmphasis,
      ),
      FoodCategory.dairyAndEggs => (
        'assets/svgs/nutrition/dairy.svg',
        colors.info,
      ),
      FoodCategory.beverages => (
        'assets/svgs/nutrition/beverage.svg',
        colors.water,
      ),
      FoodCategory.snacksAndSweets => (
        'assets/svgs/nutrition/snack.svg',
        colors.accentAmber,
      ),
      FoodCategory.supplements => (
        'assets/svgs/nutrition/supplement.svg',
        colors.accentPurple,
      ),
      FoodCategory.preparedMeals => (
        'assets/svgs/nutrition/recipe_plate.svg',
        colors.primaryEmphasis,
      ),
      FoodCategory.other => (
        'assets/svgs/nutrition/food_generic.svg',
        colors.primaryEmphasis,
      ),
    };

    return EntityVisualThumbnail.asset(
      assetPath: assetPath,
      accentColor: accentColor,
    );
  }
}
