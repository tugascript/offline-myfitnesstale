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
import '../../core/design_system/design_system.dart';
import './food_draft_codec.dart';

class FoodPortionsInput extends StatefulWidget {
  final List<FoodPortionDto> initialPortions;
  final String defaultServingGrams;
  final bool isLoading;
  final ValueChanged<List<FoodPortionInput>> onChanged;
  final ValueChanged<List<FoodPortionDraftSnapshot>>? onDraftRowsChanged;

  const FoodPortionsInput({
    super.key,
    this.initialPortions = const [],
    required this.defaultServingGrams,
    this.isLoading = false,
    required this.onChanged,
    this.onDraftRowsChanged,
  });

  @override
  State<FoodPortionsInput> createState() => FoodPortionsInputState();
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

class FoodPortionsInputState extends State<FoodPortionsInput> {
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

  void applyPortions(List<FoodPortionDraftSnapshot> portions) {
    setState(() {
      for (final row in _portionRows) {
        row.dispose();
      }
      _portionRows.clear();
      for (final portion in portions) {
        _portionRows.add(
          _FoodPortionRow(name: portion.name, grams: portion.grams),
        );
      }
    });
    widget.onChanged(_buildPortions());
  }

  List<FoodPortionDraftSnapshot> buildDraftRows() => [
    for (final row in _portionRows)
      FoodPortionDraftSnapshot(
        name: row.nameController.text,
        grams: row.gramsController.text,
      ),
  ];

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
    widget.onDraftRowsChanged?.call(buildDraftRows());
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
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: sizes.halfSpacing,
          runSpacing: sizes.halfSpacing,
          children: [
            Text(
              'Portions',
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
            AppTextButton(
              key: const ValueKey('food-form-add-portion-btn'),
              icon: Icons.add,
              label: 'Add Portion',
              isDense: true,
              uppercase: false,
              isLoading: widget.isLoading,
              onPressed: _addPortion,
            ),
          ],
        ),
        if (_portionRows.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: sizes.padding),
            child: Text(
              'No additional portions defined. Default serving size will be used.',
              style: TextStyle(
                fontSize: sizes.fontSize,
                color: colors.textSubtle,
              ),
            ),
          ),
        ..._portionRows.asMap().entries.map((entry) {
          final idx = entry.key;
          final row = entry.value;
          return Padding(
            key: ObjectKey(row),
            padding: EdgeInsets.only(bottom: sizes.halfPadding),
            child: AppResponsiveFields(
              trailing: AppIconButton(
                key: ValueKey('food-form-remove-portion-$idx'),
                icon: Icons.close,
                tooltip: 'Remove portion',
                color: colors.danger,
                size: AppIconButtonSize.small,
                isLoading: widget.isLoading,
                onPressed: () => _removePortion(idx),
              ),
              children: [
                AppTextFormField(
                  filled: true,
                  maxLines: 1,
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
