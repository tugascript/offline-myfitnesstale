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

import '../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../core/design_system/design_system.dart';
import './nutrition_log_entry.dart';

class NutritionHourRow extends StatelessWidget {
  final int hour;
  final List<MealLogDto> meals;
  final bool isCurrentHour;
  final VoidCallback? onAdd;
  final void Function(MealLogDto meal, MealLogItemDto item)? onEdit;
  final ValueChanged<MealLogItemDto> onDelete;

  const NutritionHourRow({
    super.key,
    required this.hour,
    required this.meals,
    required this.isCurrentHour,
    this.onAdd,
    this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final label = '${hour.toString().padLeft(2, '0')}:00';
    final accentColor = isCurrentHour ? colors.primary : colors.borderSubtle;
    final calories = meals.fold(0, (sum, meal) => sum + meal.totalCalories);
    return Container(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: accentColor, width: sizes.quarterSpacing),
        ),
      ),
      padding: EdgeInsets.only(left: sizes.padding, bottom: sizes.spacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: sizes.spacing,
                  runSpacing: sizes.halfSpacing,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AppBadge(
                      label: label,
                      color: isCurrentHour ? colors.primary : colors.border,
                      textColor: isCurrentHour
                          ? colors.primaryEmphasis
                          : colors.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                    if (meals.isNotEmpty)
                      Text(
                        '$calories kcal',
                        style: TextStyle(fontSize: sizes.smallFontSize),
                      ),
                  ],
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: accentColor),
                ),
                child: AppIconButton(
                  key: ValueKey('nutrition-add-$hour'),
                  tooltip: 'Log food at $label',
                  icon: Icons.add,
                  color: isCurrentHour ? colors.primary : colors.textMuted,
                  onPressed: onAdd,
                ),
              ),
            ],
          ),
          for (final meal in meals)
            for (final item in meal.items)
              NutritionLogEntry(
                key: ValueKey('nutrition-item-${item.id}'),
                item: item,
                logTime: meal.logTime,
                onEdit: onEdit == null ? null : () => onEdit!(meal, item),
                onDelete: () => onDelete(item),
              ),
        ],
      ),
    );
  }
}
