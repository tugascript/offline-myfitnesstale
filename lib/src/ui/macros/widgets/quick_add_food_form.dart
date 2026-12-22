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

import '../../../data/repositories/macros/inputs/quick_food_log_input.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/converters.dart';

class QuickAddFoodForm extends StatefulWidget {
  final Future<bool> Function(QuickFoodLogInput) onSubmit;
  final ValueChanged<bool>? onDirtyChanged;

  const QuickAddFoodForm({
    super.key,
    required this.onSubmit,
    this.onDirtyChanged,
  });

  @override
  State<QuickAddFoodForm> createState() => _QuickAddFoodFormState();
}

class _QuickAddFoodFormState extends State<QuickAddFoodForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _calories = TextEditingController(text: '0');
  final _protein = TextEditingController(text: '0');
  final _carbs = TextEditingController(text: '0');
  final _fat = TextEditingController(text: '0');
  bool _calculateCalories = true;
  bool _saving = false;
  bool _isDirty = false;
  String? _error;

  void _notifyDirtyIfChanged() {
    final isDirty =
        _name.text.trim().isNotEmpty ||
        _protein.text != '0' ||
        _carbs.text != '0' ||
        _fat.text != '0' ||
        !_calculateCalories ||
        _calories.text != '0';
    if (isDirty != _isDirty) {
      _isDirty = isDirty;
      widget.onDirtyChanged?.call(isDirty);
    }
  }

  @override
  void initState() {
    super.initState();
    for (final controller in [_protein, _carbs, _fat]) {
      controller.addListener(_updateCalories);
    }
    for (final controller in [_name, _calories, _protein, _carbs, _fat]) {
      controller.addListener(_notifyDirtyIfChanged);
    }
  }

  void _updateCalories() {
    if (!_calculateCalories) return;
    final protein = int.tryParse(_protein.text);
    final carbs = int.tryParse(_carbs.text);
    final fat = int.tryParse(_fat.text);
    _calories.text =
        protein == null ||
            carbs == null ||
            fat == null ||
            protein < 0 ||
            carbs < 0 ||
            fat < 0
        ? ''
        : Converters.macrosToCalories(
            protein: protein,
            carbs: carbs,
            fats: fat,
          ).toString();
  }

  @override
  void dispose() {
    for (final controller in [_name, _calories, _protein, _carbs, _fat]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final input = QuickFoodLogInput(
      name: _name.text.trim(),
      calories: int.parse(_calories.text.trim()),
      protein: int.parse(_protein.text.trim()),
      carbs: int.parse(_carbs.text.trim()),
      fat: int.parse(_fat.text.trim()),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    final success = await widget.onSubmit(input);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (!success) _error = 'Could not save this entry. Please try again.';
    });
  }

  Widget _number(
    String name,
    String label,
    TextEditingController controller, {
    bool enabled = true,
    Widget? suffixIcon,
  }) => AppTextFormField(
    key: ValueKey('quick-add-$name-input'),
    filled: true,
    isLoading: _saving,
    controller: controller,
    enabled: enabled,
    suffixIcon: suffixIcon,
    keyboardType: TextInputType.number,
    labelText: label,
    validator: (value) {
      final number = int.tryParse((value ?? '').trim());
      return number == null || number < 0
          ? 'Enter a non-negative whole number'
          : null;
    },
  );

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Log totals for this entry. No food is added to your library.',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          ),
          SizedBox(height: sizes.spacing),
          AppTextFormField(
            key: const ValueKey('quick-add-name-input'),
            filled: true,
            isLoading: _saving,
            controller: _name,
            labelText: 'Name *',
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Required' : null,
          ),
          SizedBox(height: sizes.spacing),
          AppResponsiveFields(
            children: [
              _number('protein', 'Protein (g) *', _protein),
              _number('carbs', 'Carbs (g) *', _carbs),
              _number('fat', 'Fat (g) *', _fat),
            ],
          ),
          SizedBox(height: sizes.spacing),
          _number(
            'calories',
            'Calories (kcal) *',
            _calories,
            enabled: !_calculateCalories,
            suffixIcon: _calculateCalories
                ? Icon(
                    Icons.calculate_outlined,
                    size: sizes.iconSm,
                    color: colors.disabled,
                  )
                : null,
          ),
          AppCheckboxTile(
            key: const ValueKey('quick-add-calculate-calories'),
            title: 'Calculate calories from macros',
            value: _calculateCalories,
            enabled: !_saving,
            onChanged: (value) {
              setState(() {
                _calculateCalories = value ?? false;
                _updateCalories();
              });
              _notifyDirtyIfChanged();
            },
          ),
          if (_error != null) ...[
            SizedBox(height: sizes.halfSpacing),
            AppCallout(
              tone: AppCalloutTone.danger,
              icon: Icons.error_outline,
              message: _error!,
            ),
          ],
          SizedBox(height: sizes.inputSpacing),
          AppElevatedButton(
            key: const ValueKey('quick-add-confirm-btn'),
            isLoading: _saving,
            onPressed: _submit,
            label: _saving ? 'Saving…' : 'Log Entry',
            icon: Icons.add,
          ),
        ],
      ),
    );
  }
}
