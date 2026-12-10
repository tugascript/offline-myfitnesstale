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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../data/repositories/recipes/inputs/recipe_input.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/recipe_cubit.dart';
import '../view_models/states/recipe_state.dart';
import './recipe_form_widget.dart';

class EditRecipeModal extends StatefulWidget {
  final RecipeDto recipe;

  const EditRecipeModal({super.key, required this.recipe});

  @override
  State<EditRecipeModal> createState() => _EditRecipeModalState();
}

class _EditRecipeModalState extends State<EditRecipeModal> {
  bool _isSubmitting = false;
  String? _submitError;

  Future<void> _submit(int recipeId, RecipeInput input) async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });
    final cubit = context.read<RecipeCubit>();
    try {
      final success = await cubit.updateRecipe(recipeId, input);
      if (!mounted) return;
      if (success) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _submitError =
              cubit.state.error?.description ?? 'Failed to update recipe';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return PopScope(
      canPop: !_isSubmitting,
      child: AppModal(
        title: 'Edit Recipe',
        icon: Icons.menu_book,
        canClose: !_isSubmitting,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_submitError != null) ...[
              Text(
                _submitError!,
                key: const ValueKey('edit-recipe-submit-error'),
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: sizes.spacing),
            ],
            BlocBuilder<RecipeCubit, RecipeState>(
              builder: (context, state) {
                final currentRecipe =
                    state.selectedRecipe?.id == widget.recipe.id
                    ? state.selectedRecipe!
                    : widget.recipe;

                return RecipeFormWidget(
                  initialRecipe: currentRecipe,
                  isLoading: _isSubmitting || state.isLoading,
                  onSubmit: (input) => _submit(currentRecipe.id, input),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
