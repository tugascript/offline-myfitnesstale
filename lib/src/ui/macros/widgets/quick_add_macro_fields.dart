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
import '../utils/macro_entry_helpers.dart';

/// Shared macro/calorie input fields with optional auto-calculation checkbox,
/// used by [QuickAddFoodForm] and [EditMealLogItemSheet].
class QuickAddMacroFields extends StatelessWidget {
  final TextEditingController proteinController;
  final TextEditingController carbsController;
  final TextEditingController fatController;
  final TextEditingController caloriesController;
  final bool calculateCalories;
  final ValueChanged<bool> onCalculateCaloriesChanged;
  final bool isLoading;
  final String keyPrefix;

  const QuickAddMacroFields({
    super.key,
    required this.proteinController,
    required this.carbsController,
    required this.fatController,
    required this.caloriesController,
    required this.calculateCalories,
    required this.onCalculateCaloriesChanged,
    this.isLoading = false,
    required this.keyPrefix,
  });

  Widget _numberField(
    String name,
    String label,
    TextEditingController controller, {
    bool enabled = true,
    Widget? suffixIcon,
  }) => AppTextFormField(
    key: ValueKey('$keyPrefix-$name-input'),
    filled: true,
    isLoading: isLoading,
    controller: controller,
    enabled: enabled,
    suffixIcon: suffixIcon,
    keyboardType: TextInputType.number,
    labelText: label,
    validator: validateNonNegativeWholeNumber,
  );

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppResponsiveFields(
          children: [
            _numberField('protein', 'Protein (g) *', proteinController),
            _numberField('carbs', 'Carbs (g) *', carbsController),
            _numberField('fat', 'Fat (g) *', fatController),
          ],
        ),
        SizedBox(height: sizes.spacing),
        _numberField(
          'calories',
          'Calories (kcal) *',
          caloriesController,
          enabled: !calculateCalories,
          suffixIcon: calculateCalories
              ? Icon(
                  Icons.calculate_outlined,
                  size: sizes.iconSm,
                  color: colors.disabled,
                )
              : null,
        ),
        AppCheckboxTile(
          key: ValueKey('$keyPrefix-calculate-calories'),
          title: 'Calculate calories from macros',
          value: calculateCalories,
          enabled: !isLoading,
          onChanged: (value) => onCalculateCaloriesChanged(value ?? false),
        ),
      ],
    );
  }
}
