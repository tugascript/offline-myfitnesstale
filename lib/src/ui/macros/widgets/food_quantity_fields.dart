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
import '../../core/design_system/design_system.dart';
import '../utils/macro_entry_helpers.dart';
import 'macro_preview_callout.dart';

/// Shared portion/amount fields and scoped live macro preview for food logging
/// and editing bottom sheets.
class FoodQuantityFields extends StatefulWidget {
  final FoodDto food;
  final TextEditingController amountController;
  final int? selectedPortionId;
  final ValueChanged<int?> onPortionChanged;
  final bool isLoading;
  final Key? portionDropdownKey;
  final Key? amountInputKey;
  final Key? previewKey;
  final MacroPreviewData? Function(String amountText, int? portionId)?
  previewOverride;

  const FoodQuantityFields({
    super.key,
    required this.food,
    required this.amountController,
    required this.selectedPortionId,
    required this.onPortionChanged,
    this.isLoading = false,
    this.portionDropdownKey,
    this.amountInputKey,
    this.previewKey,
    this.previewOverride,
  });

  @override
  State<FoodQuantityFields> createState() => _FoodQuantityFieldsState();
}

class _FoodQuantityFieldsState extends State<FoodQuantityFields> {
  late Map<int, FoodPortionDto> _portionsById;
  late List<int> _portionIds;

  @override
  void initState() {
    super.initState();
    _cachePortions();
  }

  @override
  void didUpdateWidget(FoodQuantityFields oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.food.portions, widget.food.portions)) {
      _cachePortions();
    }
  }

  void _cachePortions() {
    _portionsById = {for (final p in widget.food.portions) p.id: p};
    _portionIds = widget.food.portions.map((p) => p.id).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final validPortionId =
        widget.selectedPortionId != null &&
            _portionsById.containsKey(widget.selectedPortionId)
        ? widget.selectedPortionId
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: sizes.halfSpacing,
          runSpacing: sizes.quarterSpacing,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppBadge(
              label: EnumDisplayNames.getFoodCategoryDisplayName(
                widget.food.category,
              ),
              color: colors.primary,
              isCompact: true,
            ),
            Text(
              'Per ${widget.food.servingSizeBaseGrams}g: '
              '${widget.food.caloriesBase} kcal',
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.spacing),
        if (_portionIds.isNotEmpty) ...[
          AppDropdown<int>(
            key: widget.portionDropdownKey,
            filled: true,
            value: validPortionId,
            emptyLabel: 'Grams',
            labelText: 'Portion',
            showEmptyValue: true,
            items: _portionIds,
            labelBuilder: (id) {
              final portion = _portionsById[id];
              if (portion == null) return '';
              return '${portion.portionName} (${portion.gramWeight}g)';
            },
            isLoading: widget.isLoading,
            onChanged: widget.onPortionChanged,
          ),
          SizedBox(height: sizes.spacing),
        ],
        AppTextFormField(
          key: widget.amountInputKey,
          filled: true,
          isLoading: widget.isLoading,
          controller: widget.amountController,
          keyboardType: TextInputType.number,
          labelText: validPortionId == null
              ? 'Amount (grams)'
              : 'Portion Count',
          validator: validatePositiveWholeNumber,
        ),
        SizedBox(height: sizes.spacing),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: widget.amountController,
          builder: (_, value, _) => MacroPreviewCallout(
            key: widget.previewKey,
            emptyMessage: 'Enter a valid amount to preview nutrition.',
            preview:
                widget.previewOverride?.call(value.text, validPortionId) ??
                calculateFoodMacroPreview(
                  food: widget.food,
                  amountText: value.text,
                  portionId: validPortionId,
                  portion: validPortionId != null
                      ? _portionsById[validPortionId]
                      : null,
                ),
          ),
        ),
      ],
    );
  }
}
