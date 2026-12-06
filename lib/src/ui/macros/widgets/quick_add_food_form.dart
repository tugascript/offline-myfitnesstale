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
import '../../core/sizes/data_display_sizes.dart';
import '../../core/utils/converters.dart';
import '../../core/widgets/layout/app_elevated_button.dart';
import '../../core/widgets/layout/app_text_form_field.dart';
import '../../core/widgets/layout/responsive_fields.dart';

class QuickAddFoodForm extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final Future<bool> Function(QuickFoodLogInput) onSubmit;

  const QuickAddFoodForm({
    super.key,
    required this.sizes,
    required this.onSubmit,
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
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final controller in [_protein, _carbs, _fat]) {
      controller.addListener(_updateCalories);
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
    bool readOnly = false,
  }) => AppTextFormField(
    key: ValueKey('quick-add-$name-input'),
    filled: true,
    fontSize: widget.sizes.fontSize,
    padding: widget.sizes.padding,
    isLoading: _saving,
    controller: controller,
    readOnly: readOnly,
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
    final theme = Theme.of(context);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Log totals for this entry. No food is added to your library.',
            style: TextStyle(
              fontSize: widget.sizes.smallFontSize,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: widget.sizes.spacing),
          AppTextFormField(
            key: const ValueKey('quick-add-name-input'),
            filled: true,
            fontSize: widget.sizes.fontSize,
            padding: widget.sizes.padding,
            isLoading: _saving,
            controller: _name,
            labelText: 'Name *',
            validator: (value) =>
                value == null || value.trim().isEmpty ? 'Required' : null,
          ),
          SizedBox(height: widget.sizes.spacing),
          ResponsiveFields(
            sizes: widget.sizes,
            children: [
              _number('protein', 'Protein (g) *', _protein),
              _number('carbs', 'Carbs (g) *', _carbs),
              _number('fat', 'Fat (g) *', _fat),
            ],
          ),
          SizedBox(height: widget.sizes.spacing),
          _number(
            'calories',
            'Calories (kcal) *',
            _calories,
            readOnly: _calculateCalories,
          ),
          CheckboxListTile(
            key: const ValueKey('quick-add-calculate-calories'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              'Calculate calories from macros',
              style: TextStyle(fontSize: widget.sizes.fontSize),
            ),
            value: _calculateCalories,
            onChanged: _saving
                ? null
                : (value) => setState(() {
                    _calculateCalories = value ?? false;
                    _updateCalories();
                  }),
          ),
          if (_error != null) ...[
            SizedBox(height: widget.sizes.halfSpacing),
            Text(
              _error!,
              style: TextStyle(
                fontSize: widget.sizes.smallFontSize,
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          SizedBox(height: widget.sizes.inputSpacing),
          AppElevatedButton(
            key: const ValueKey('quick-add-confirm-btn'),
            isLoading: _saving,
            sizes: widget.sizes,
            onPressed: _submit,
            label: _saving ? 'Saving…' : 'Log Entry',
            icon: Icons.add,
          ),
        ],
      ),
    );
  }
}
