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
import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../data/repositories/recipes/inputs/recipe_item_input.dart';
import '../../core/sizes/data_display_sizes.dart';
import '../../core/widgets/layout/app_dropdown.dart';
import '../../core/widgets/layout/app_text_form_field.dart';
import '../../core/widgets/layout/responsive_fields.dart';

class RecipeIngredientsInput extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final List<FoodDto> foods;
  final List<RecipeItemDto> initialItems;
  final bool isLoading;
  final String? errorText;
  final void Function(List<RecipeItemInput> items, bool hasRows) onChanged;

  const RecipeIngredientsInput({
    super.key,
    required this.sizes,
    required this.foods,
    this.initialItems = const [],
    this.isLoading = false,
    this.errorText,
    required this.onChanged,
  });

  @override
  State<RecipeIngredientsInput> createState() => _RecipeIngredientsInputState();
}

class _RecipeItemRow {
  int? foodId;
  int? portionId;
  final TextEditingController amountController;

  _RecipeItemRow({this.foodId, this.portionId, String amount = '100'})
    : amountController = TextEditingController(text: amount);

  void dispose() {
    amountController.dispose();
  }
}

class _RecipeIngredientsInputState extends State<RecipeIngredientsInput> {
  final List<_RecipeItemRow> _itemRows = [];

  @override
  void initState() {
    super.initState();
    for (final item in widget.initialItems) {
      _itemRows.add(
        _RecipeItemRow(
          foodId: item.foodId,
          portionId: item.portionId,
          amount: item.amount.toString(),
        ),
      );
    }
  }

  @override
  void didUpdateWidget(covariant RecipeIngredientsInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.foods != widget.foods) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _emitChanged();
        }
      });
    }
  }

  @override
  void dispose() {
    for (final row in _itemRows) {
      row.dispose();
    }
    super.dispose();
  }

  List<RecipeItemInput> _buildItems() {
    final foodById = {for (final f in widget.foods) f.id: f};
    final items = <RecipeItemInput>[];
    for (final row in _itemRows) {
      final currentFood = row.foodId == null ? null : foodById[row.foodId];
      final validFoodId = currentFood?.id;
      final validPortionId =
          row.portionId != null &&
              currentFood != null &&
              currentFood.portions.any((p) => p.id == row.portionId)
          ? row.portionId
          : null;
      final amount = int.tryParse(row.amountController.text.trim());
      if (validFoodId != null && amount != null && amount > 0) {
        items.add(
          RecipeItemInput(
            foodId: validFoodId,
            portionId: validPortionId,
            amount: amount,
          ),
        );
      }
    }
    return items;
  }

  void _emitChanged() {
    widget.onChanged(_buildItems(), _itemRows.isNotEmpty);
  }

  void _addItem() {
    setState(() {
      _itemRows.add(
        _RecipeItemRow(
          foodId: widget.foods.isNotEmpty ? widget.foods.first.id : null,
          amount: '100',
        ),
      );
    });
    _emitChanged();
  }

  void _removeItem(int index) {
    setState(() {
      final removed = _itemRows.removeAt(index);
      removed.dispose();
    });
    _emitChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fontSize = widget.sizes.subtitleFontSize;
    final foodById = {for (final f in widget.foods) f.id: f};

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
              'Ingredients',
              style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600),
            ),
            TextButton.icon(
              key: const ValueKey('recipe-form-add-item-btn'),
              icon: Icon(Icons.add, size: widget.sizes.buttonIconSize),
              label: Text(
                'Add Ingredient',
                style: TextStyle(fontSize: fontSize),
              ),
              onPressed: widget.isLoading ? null : _addItem,
            ),
          ],
        ),
        if (_itemRows.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: widget.sizes.padding),
            child: Text(
              'No ingredients added. Tap "Add Ingredient" to include foods in this recipe.',
              style: TextStyle(fontSize: fontSize * 0.9, color: Colors.grey),
            ),
          ),
        if (widget.errorText != null)
          Padding(
            key: const ValueKey('recipe-form-ingredients-error'),
            padding: EdgeInsets.only(bottom: widget.sizes.halfPadding),
            child: Text(
              widget.errorText!,
              style: TextStyle(
                fontSize: widget.sizes.fontSize,
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ..._itemRows.asMap().entries.map((entry) {
          final idx = entry.key;
          final row = entry.value;
          final currentFood = row.foodId == null ? null : foodById[row.foodId];
          final validFoodId = currentFood?.id;
          final hasPortions =
              currentFood != null && currentFood.portions.isNotEmpty;
          final portionById = {
            if (currentFood != null)
              for (final p in currentFood.portions) p.id: p,
          };
          final validPortionId =
              row.portionId != null && portionById.containsKey(row.portionId)
              ? row.portionId
              : null;

          return Padding(
            key: ObjectKey(row),
            padding: EdgeInsets.only(
              bottom: idx < _itemRows.length - 1
                  ? widget.sizes.spacing
                  : widget.sizes.halfPadding,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      KeyedSubtree(
                        key: ValueKey(validFoodId),
                        child: AppDropdown<int>(
                          key: ValueKey('recipe-form-item-food-$idx'),
                          filled: true,
                          isLoading: widget.isLoading,
                          value: validFoodId,
                          emptyLabel: 'Select food',
                          labelText: 'Food',
                          showEmptyValue: validFoodId == null,
                          items: widget.foods.map((f) => f.id).toList(),
                          fontSize: fontSize,
                          padding: widget.sizes.padding,
                          labelBuilder: (id) => foodById[id]?.name ?? '',
                          validator: (val) => val == null ? 'Required' : null,
                          onChanged: (val) {
                            final previousPortionId = row.portionId;
                            setState(() {
                              row.foodId = val;
                              row.portionId = null;
                              if (previousPortionId != null &&
                                  row.amountController.text.trim() == '1') {
                                row.amountController.text = '100';
                              }
                            });
                            _emitChanged();
                          },
                          onSaved: (val) {
                            if (val != null) {
                              row.foodId = val;
                            }
                            _emitChanged();
                          },
                        ),
                      ),
                      SizedBox(height: widget.sizes.inputSpacing),
                      ResponsiveFields(
                        sizes: widget.sizes,
                        children: [
                          KeyedSubtree(
                            key: ValueKey('${validFoodId}_$validPortionId'),
                            child: AppDropdown<int>(
                              key: ValueKey('recipe-form-item-portion-$idx'),
                              filled: true,
                              enabled: !widget.isLoading && hasPortions,
                              isLoading: widget.isLoading,
                              value: validPortionId,
                              emptyLabel: 'Grams',
                              labelText: 'Portion',
                              showEmptyValue: true,
                              items: hasPortions
                                  ? currentFood.portions
                                        .map((p) => p.id)
                                        .toList()
                                  : const [],
                              fontSize: fontSize,
                              padding: widget.sizes.padding,
                              labelBuilder: (id) {
                                final portion = portionById[id];
                                if (portion == null) return '';
                                return '${portion.portionName} (${portion.gramWeight}g)';
                              },
                              onChanged: (val) {
                                final previousPortionId = row.portionId;
                                setState(() {
                                  row.portionId = val;
                                  final trimmed = row.amountController.text
                                      .trim();
                                  if (previousPortionId == null &&
                                      val != null &&
                                      trimmed == '100') {
                                    row.amountController.text = '1';
                                  } else if (previousPortionId != null &&
                                      val == null &&
                                      trimmed == '1') {
                                    row.amountController.text = '100';
                                  }
                                });
                                _emitChanged();
                              },
                              onSaved: (val) {
                                row.portionId = val;
                                _emitChanged();
                              },
                            ),
                          ),
                          AppTextFormField(
                            key: ValueKey('recipe-form-item-amount-$idx'),
                            filled: true,
                            maxLines: 1,
                            fontSize: fontSize,
                            padding: widget.sizes.padding,
                            isLoading: widget.isLoading,
                            controller: row.amountController,
                            keyboardType: TextInputType.number,
                            labelText: validPortionId == null
                                ? 'Amount (g)'
                                : 'Portion Count',
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Required';
                              }
                              final n = int.tryParse(val.trim());
                              if (n == null || n <= 0) return 'Min 1';
                              return null;
                            },
                            onChanged: (_) => _emitChanged(),
                            onSaved: (_) => _emitChanged(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                InkWell(
                  key: ValueKey('recipe-form-remove-item-$idx'),
                  customBorder: const CircleBorder(),
                  onTap: widget.isLoading ? null : () => _removeItem(idx),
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
              ],
            ),
          );
        }),
      ],
    );
  }
}
