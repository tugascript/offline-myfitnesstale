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
import '../../../data/utils/display_names.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../utils/micronutrient_fields.dart';

class FoodDetailsWidget extends StatelessWidget {
  final FoodDto food;
  final VoidCallback onToggleFavorite;

  const FoodDetailsWidget({
    super.key,
    required this.food,
    required this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final micros = food.micros;
    final populatedMicros = micros == null
        ? const <(MicronutrientFieldSpec, int)>[]
        : [
            for (final spec in micronutrientFieldSpecs)
              if (spec.getValue(micros) case final value?) (spec, value),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header with category & favorite
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: sizes.spacing,
          runSpacing: sizes.spacing,
          children: [
            AppBadge(
              label: EnumDisplayNames.getFoodCategoryDisplayName(food.category),
              color: colors.primary,
            ),
            FavoriteIconButton(
              isFavorite: food.isFavorite,
              onFavoriteToggle: onToggleFavorite,
            ),
          ],
        ),
        if (food.brand != null) ...[
          Text(
            'Brand: ${food.brand}',
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              color: colors.textSubtle,
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
        ],
        Text(
          'Serving Size: ${food.servingSizeBaseGrams}g',
          style: TextStyle(fontSize: sizes.fontSize),
        ),
        SizedBox(height: sizes.spacing),
        // Macro summary card
        AppCard(
          fullWidth: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nutrition per Serving',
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
                    value: '${food.caloriesBase} kcal',
                    layout: AppMetricLayout.stacked,
                    emphasizeValue: true,
                    valueColor: colors.primary,
                  ),
                  AppMetricTile(
                    label: 'Protein',
                    value: '${food.proteinBase}g',
                    layout: AppMetricLayout.stacked,
                    emphasizeValue: true,
                    valueColor: MacroColors.protein(colors),
                  ),
                  AppMetricTile(
                    label: 'Carbs',
                    value: '${food.carbsBase}g',
                    layout: AppMetricLayout.stacked,
                    emphasizeValue: true,
                    valueColor: MacroColors.carbs(colors),
                  ),
                  AppMetricTile(
                    label: 'Fat',
                    value: '${food.fatBase}g',
                    layout: AppMetricLayout.stacked,
                    emphasizeValue: true,
                    valueColor: MacroColors.fat(colors),
                  ),
                ],
              ),
              if (food.fiberBase != null || food.sodiumBase != null) ...[
                AppDivider(height: sizes.doubleSpacing),
                Wrap(
                  spacing: sizes.spacing,
                  runSpacing: sizes.spacing,
                  children: [
                    if (food.fiberBase != null)
                      Text(
                        'Fiber: ${food.fiberBase}g',
                        style: TextStyle(fontSize: sizes.fontSize),
                      ),
                    if (food.sodiumBase != null)
                      Text(
                        'Sodium: ${food.sodiumBase}mg',
                        style: TextStyle(fontSize: sizes.fontSize),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: sizes.spacing),
        if (populatedMicros.isNotEmpty) ...[
          AppCard(
            padding: EdgeInsets.zero,
            child: AppExpandingSection(
              key: const ValueKey('food-details-micros-section'),
              icon: Icons.science_outlined,
              title: 'Micronutrients',
              subtitle:
                  '${populatedMicros.length} nutrient${populatedMicros.length == 1 ? '' : 's'}',
              dense: true,
              children: [
                for (var i = 0; i < populatedMicros.length; i++) ...[
                  if (i > 0) SizedBox(height: sizes.halfSpacing),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          populatedMicros[i].$1.label,
                          style: TextStyle(fontSize: sizes.fontSize),
                        ),
                      ),
                      SizedBox(width: sizes.halfSpacing),
                      Text(
                        '${populatedMicros[i].$2} ${populatedMicros[i].$1.unit}',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
        ],
        // Portions list
        Text(
          'Defined Portions',
          style: TextStyle(
            fontSize: sizes.subtitleFontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: sizes.halfSpacing),
        if (food.portions.isEmpty)
          Text(
            'No portions defined. Serving size: ${food.servingSizeBaseGrams}g.',
            style: TextStyle(
              fontSize: sizes.fontSize,
              color: colors.textSubtle,
            ),
          )
        else
          ...food.portions.map((p) {
            return Padding(
              padding: EdgeInsets.only(bottom: sizes.halfPadding),
              child: AppCard.listItem(
                children: [
                  Text(
                    p.portionName,
                    style: TextStyle(
                      fontSize: sizes.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: sizes.quarterSpacing),
                  Text(
                    '${p.gramWeight}g',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      color: colors.textSubtle,
                    ),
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
