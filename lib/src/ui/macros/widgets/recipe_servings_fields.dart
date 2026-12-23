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

import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../core/design_system/design_system.dart';
import '../utils/macro_entry_helpers.dart';
import 'macro_preview_callout.dart';

/// Shared servings input and scoped live macro preview for recipe logging and
/// editing bottom sheets.
class RecipeServingsFields extends StatelessWidget {
  final RecipeDto recipe;
  final TextEditingController servingsController;
  final bool isLoading;
  final Key? servingsInputKey;
  final Key? previewKey;
  final MacroPreviewData? Function(String servingsText)? previewOverride;

  const RecipeServingsFields({
    super.key,
    required this.recipe,
    required this.servingsController,
    this.isLoading = false,
    this.servingsInputKey,
    this.previewKey,
    this.previewOverride,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: sizes.halfSpacing,
          runSpacing: sizes.quarterSpacing,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppBadge(
              label:
                  '${recipe.servingsYield} serving'
                  '${recipe.servingsYield == 1 ? '' : 's'} yield',
              color: colors.primary,
              isCompact: true,
            ),
            Text(
              'Per serving: ${recipe.servingCalories} kcal',
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.spacing),
        AppTextFormField(
          key: servingsInputKey,
          filled: true,
          isLoading: isLoading,
          controller: servingsController,
          keyboardType: TextInputType.number,
          labelText: 'Number of Servings',
          validator: validatePositiveWholeNumber,
        ),
        SizedBox(height: sizes.spacing),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: servingsController,
          builder: (_, value, _) => MacroPreviewCallout(
            key: previewKey,
            emptyMessage: 'Enter a valid serving count to preview nutrition.',
            preview:
                previewOverride?.call(value.text) ??
                calculateRecipeMacroPreview(
                  recipe: recipe,
                  servingsText: value.text,
                ),
          ),
        ),
      ],
    );
  }
}
