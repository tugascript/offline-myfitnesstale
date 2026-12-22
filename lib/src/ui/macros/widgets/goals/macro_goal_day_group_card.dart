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

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';

class DayGroupFormState {
  final TextEditingController caloriesController;
  final TextEditingController proteinController;
  final TextEditingController carbsController;
  final TextEditingController fatController;
  final TextEditingController waterController;
  final Set<DayOfWeek> selectedDays;
  final String? preservedName;
  final int? preservedFiber;
  final int? preservedSodium;
  final WeightGoalPhase? preservedPhase;
  bool calculateCaloriesFromMacros;
  final VoidCallback onChanged;
  bool _initializing = true;

  DayGroupFormState({
    required String calories,
    required String protein,
    required String carbs,
    required String fat,
    required String water,
    required Iterable<DayOfWeek> days,
    this.preservedName,
    this.preservedFiber,
    this.preservedSodium,
    this.preservedPhase,
    this.calculateCaloriesFromMacros = true,
    required this.onChanged,
  }) : caloriesController = TextEditingController(text: calories),
       proteinController = TextEditingController(text: protein),
       carbsController = TextEditingController(text: carbs),
       fatController = TextEditingController(text: fat),
       waterController = TextEditingController(text: water),
       selectedDays = Set<DayOfWeek>.from(days) {
    for (final c in [proteinController, carbsController, fatController]) {
      c.addListener(_onMacroEdited);
    }
    caloriesController.addListener(_notifyChanged);
    waterController.addListener(_notifyChanged);
    _recalculate();
    _initializing = false;
  }

  void _notifyChanged() {
    if (!_initializing) {
      onChanged();
    }
  }

  void _onMacroEdited() {
    _recalculate();
    _notifyChanged();
  }

  void _recalculate() {
    if (!calculateCaloriesFromMacros) return;
    final protein = int.tryParse(proteinController.text);
    final carbs = int.tryParse(carbsController.text);
    final fat = int.tryParse(fatController.text);
    if (protein == null ||
        carbs == null ||
        fat == null ||
        protein < 0 ||
        carbs < 0 ||
        fat < 0) {
      caloriesController.clear();
    } else {
      caloriesController.text = Converters.macrosToCalories(
        protein: protein,
        carbs: carbs,
        fats: fat,
      ).toString();
    }
  }

  void setCalculateCalories(bool value) {
    calculateCaloriesFromMacros = value;
    _recalculate();
    _notifyChanged();
  }

  void dispose() {
    caloriesController.dispose();
    proteinController.dispose();
    carbsController.dispose();
    fatController.dispose();
    waterController.dispose();
  }
}

class MacroGoalDayGroupCard extends StatelessWidget {
  final int index;
  final DayGroupFormState group;
  final bool canRemove;
  final Map<DayOfWeek, String> dayLabels;
  final VoidCallback onRemove;
  final void Function(DayOfWeek day, bool selected) onToggleDay;
  final ValueChanged<bool> onToggleCalculateCalories;
  final FormFieldValidator<String> validateMacro;
  final FormFieldValidator<String> validateOptionalMacro;

  const MacroGoalDayGroupCard({
    super.key,
    required this.index,
    required this.group,
    required this.canRemove,
    required this.dayLabels,
    required this.onRemove,
    required this.onToggleDay,
    required this.onToggleCalculateCalories,
    required this.validateMacro,
    required this.validateOptionalMacro,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      key: ValueKey('macro-goal-day-group-$index'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.halfSpacing,
            children: [
              Text(
                'Day Group ${index + 1}',
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (canRemove)
                AppDeleteIconButton(
                  key: ValueKey('macro-goal-remove-group-$index'),
                  tooltip: 'Remove Day Group',
                  onDelete: onRemove,
                ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              for (final day in DayOfWeek.values)
                AppChip(
                  key: ValueKey('macro-goal-group-$index-day-${day.value}'),
                  label: dayLabels[day]!,
                  isCompact: true,
                  selected: group.selectedDays.contains(day),
                  onSelected: (selected) => onToggleDay(day, selected),
                ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            filled: true,
            isLoading: false,
            key: ValueKey('macro-goal-group-$index-calories-input'),
            controller: group.caloriesController,
            enabled: !group.calculateCaloriesFromMacros,
            suffixIcon: group.calculateCaloriesFromMacros
                ? Icon(
                    Icons.calculate_outlined,
                    size: sizes.iconSm,
                    color: colors.disabled,
                  )
                : null,
            keyboardType: TextInputType.number,
            labelText: 'Daily Calories (kcal) *',
            validator: validateMacro,
          ),
          SizedBox(height: sizes.halfSpacing),
          AppCheckboxTile(
            key: ValueKey(
              'macro-goal-group-$index-calculate-calories-checkbox',
            ),
            value: group.calculateCaloriesFromMacros,
            title: 'Calculate calories from macros',
            onChanged: (value) => onToggleCalculateCalories(value ?? false),
          ),
          SizedBox(height: sizes.halfSpacing),
          AppResponsiveFields(
            children: [
              AppTextFormField(
                filled: true,
                isLoading: false,
                key: ValueKey('macro-goal-group-$index-protein-input'),
                controller: group.proteinController,
                keyboardType: TextInputType.number,
                labelText: 'Protein (g) *',
                validator: validateMacro,
              ),
              AppTextFormField(
                filled: true,
                isLoading: false,
                key: ValueKey('macro-goal-group-$index-carbs-input'),
                controller: group.carbsController,
                keyboardType: TextInputType.number,
                labelText: 'Carbs (g) *',
                validator: validateMacro,
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppResponsiveFields(
            children: [
              AppTextFormField(
                filled: true,
                isLoading: false,
                key: ValueKey('macro-goal-group-$index-fat-input'),
                controller: group.fatController,
                keyboardType: TextInputType.number,
                labelText: 'Fat (g) *',
                validator: validateMacro,
              ),
              AppTextFormField(
                filled: true,
                isLoading: false,
                key: ValueKey('macro-goal-group-$index-water-input'),
                controller: group.waterController,
                keyboardType: TextInputType.number,
                labelText: 'Water (ml)',
                validator: validateOptionalMacro,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
