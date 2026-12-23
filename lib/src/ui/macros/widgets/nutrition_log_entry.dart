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

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../core/design_system/design_system.dart';

class NutritionLogEntry extends StatelessWidget {
  static final DateFormat _timeFormat = DateFormat('HH:mm');

  final MealLogItemDto item;
  final DateTime logTime;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;

  const NutritionLogEntry({
    super.key,
    required this.item,
    required this.logTime,
    this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final quantity = item.foodId == null
        ? '${item.amount} serving${item.amount == 1 ? '' : 's'}'
        : item.portionName != null
        ? '${item.amount} × ${item.portionName}'
        : '${item.amount}g';
    return Padding(
      padding: EdgeInsets.only(top: sizes.halfSpacing),
      child: AppCallout(
        tone: AppCalloutTone.neutral,
        padding: EdgeInsets.all(sizes.halfPadding),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _timeFormat.format(logTime.toLocal()),
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      color: colors.textSubtle,
                    ),
                  ),
                  Text(
                    item.loggedFoodName,
                    style: TextStyle(
                      fontSize: sizes.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    '$quantity · ${item.loggedCalories} kcal',
                    style: TextStyle(fontSize: sizes.smallFontSize),
                  ),
                  Text(
                    'P ${item.loggedProtein}g · C ${item.loggedCarbs}g · F ${item.loggedFat}g',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      color: colors.textSubtle,
                    ),
                  ),
                ],
              ),
            ),
            if (onEdit != null)
              AppIconButton(
                key: ValueKey('edit-log-item-${item.id}'),
                size: AppIconButtonSize.small,
                icon: Icons.edit_outlined,
                tooltip: 'Edit ${item.loggedFoodName}',
                onPressed: onEdit,
              ),
            AppIconButton(
              size: AppIconButtonSize.small,
              color: colors.danger,
              icon: Icons.delete_outline,
              tooltip: 'Delete ${item.loggedFoodName}',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
