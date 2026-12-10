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

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';

class FoodListItemWidget extends StatelessWidget {
  final FoodDto food;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  const FoodListItemWidget({
    super.key,
    required this.food,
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
          food.name,
          style: TextStyle(
            fontSize: sizes.fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${food.caloriesBase} kcal • P: ${food.proteinBase}g C: ${food.carbsBase}g F: ${food.fatBase}g'
          '${food.brand != null ? ' • ${food.brand}' : ''}',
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
              isFavorite: food.isFavorite,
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
