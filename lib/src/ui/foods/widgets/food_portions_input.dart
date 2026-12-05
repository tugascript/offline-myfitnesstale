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
import '../../../data/repositories/foods/inputs/food_portion_input.dart';
import '../../core/sizes/data_display_sizes.dart';
import '../../core/widgets/layout/app_text_form_field.dart';
import '../../core/widgets/layout/responsive_fields.dart';

class FoodPortionsInput extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final List<FoodPortionDto> initialPortions;
  final String defaultServingGrams;
  final bool isLoading;
  final ValueChanged<List<FoodPortionInput>> onChanged;

  const FoodPortionsInput({
    super.key,
    required this.sizes,
    this.initialPortions = const [],
    required this.defaultServingGrams,
    this.isLoading = false,
    required this.onChanged,
  });

  @override
  State<FoodPortionsInput> createState() => _FoodPortionsInputState();
}

class _FoodPortionRow {
  final TextEditingController nameController;
  final TextEditingController gramsController;

  _FoodPortionRow({String name = '', String grams = ''})
    : nameController = TextEditingController(text: name),
      gramsController = TextEditingController(text: grams);

  void dispose() {
    nameController.dispose();
    gramsController.dispose();
  }
}

class _FoodPortionsInputState extends State<FoodPortionsInput> {
  final List<_FoodPortionRow> _portionRows = [];

  @override
  void initState() {
    super.initState();
    for (final portion in widget.initialPortions) {
      _portionRows.add(
        _FoodPortionRow(
          name: portion.portionName,
          grams: portion.gramWeight.toString(),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final row in _portionRows) {
      row.dispose();
    }
    super.dispose();
  }

  List<FoodPortionInput> _buildPortions() {
    final portions = <FoodPortionInput>[];
    for (final row in _portionRows) {
      final name = row.nameController.text.trim();
      final grams = int.tryParse(row.gramsController.text.trim());
      if (name.isNotEmpty && grams != null && grams > 0) {
        portions.add(FoodPortionInput(portionName: name, gramWeight: grams));
      }
    }
    return portions;
  }

  void _emitChanged() {
    widget.onChanged(_buildPortions());
  }

  void _addPortion() {
    setState(() {
      _portionRows.add(
        _FoodPortionRow(
          name: 'Serving',
          grams: widget.defaultServingGrams.isNotEmpty
              ? widget.defaultServingGrams
              : '100',
        ),
      );
    });
    _emitChanged();
  }

  void _removePortion(int index) {
    setState(() {
      final removed = _portionRows.removeAt(index);
      removed.dispose();
    });
    _emitChanged();
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = widget.sizes.subtitleFontSize;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: widget.sizes.halfSpacing,
          runSpacing: widget.sizes.halfSpacing,
          children: [
            Text(
              'Portions',
              style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600),
            ),
            TextButton.icon(
              key: const ValueKey('food-form-add-portion-btn'),
              icon: Icon(Icons.add, size: widget.sizes.buttonIconSize),
              label: Text('Add Portion', style: TextStyle(fontSize: fontSize)),
              onPressed: widget.isLoading ? null : _addPortion,
            ),
          ],
        ),
        if (_portionRows.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: widget.sizes.padding),
            child: Text(
              'No additional portions defined. Default serving size will be used.',
              style: TextStyle(fontSize: fontSize * 0.9, color: Colors.grey),
            ),
          ),
        ..._portionRows.asMap().entries.map((entry) {
          final idx = entry.key;
          final row = entry.value;
          return Padding(
            key: ObjectKey(row),
            padding: EdgeInsets.only(bottom: widget.sizes.halfPadding),
            child: ResponsiveFields(
              sizes: widget.sizes,
              trailing: InkWell(
                key: ValueKey('food-form-remove-portion-$idx'),
                customBorder: const CircleBorder(),
                onTap: widget.isLoading ? null : () => _removePortion(idx),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.sizes.thirdPadding,
                  ),
                  child: Icon(
                    Icons.close,
                    color: Colors.red,
                    size: widget.sizes.btnMediumIconSize,
                  ),
                ),
              ),
              children: [
                AppTextFormField(
                  filled: true,
                  maxLines: 1,
                  fontSize: fontSize,
                  padding: widget.sizes.padding,
                  isLoading: widget.isLoading,
                  controller: row.nameController,
                  labelText: 'Portion Name',
                  hintText: 'e.g. 1 slice, 1 cup',
                  onChanged: (_) => _emitChanged(),
                  onSaved: (_) => _emitChanged(),
                ),
                AppTextFormField(
                  filled: true,
                  maxLines: 1,
                  fontSize: fontSize,
                  padding: widget.sizes.padding,
                  isLoading: widget.isLoading,
                  controller: row.gramsController,
                  keyboardType: TextInputType.number,
                  labelText: 'Grams',
                  onChanged: (_) => _emitChanged(),
                  onSaved: (_) => _emitChanged(),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
