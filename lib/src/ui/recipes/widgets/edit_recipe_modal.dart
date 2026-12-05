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
import '../../core/sizes/data_display_sizes.dart';
import '../../core/widgets/layout/app_modal.dart';
import '../view_models/recipe_cubit.dart';
import '../view_models/states/recipe_state.dart';
import './recipe_form_widget.dart';

class EditRecipeModal extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final RecipeDto recipe;

  const EditRecipeModal({super.key, required this.sizes, required this.recipe});

  @override
  Widget build(BuildContext context) {
    return AppModal(
      sizes: sizes,
      title: 'Edit Recipe',
      child: BlocBuilder<RecipeCubit, RecipeState>(
        builder: (context, state) {
          final currentRecipe = state.selectedRecipe?.id == recipe.id
              ? state.selectedRecipe!
              : recipe;

          return RecipeFormWidget(
            sizes: sizes,
            initialRecipe: currentRecipe,
            isLoading: state.isLoading,
            onSubmit: (input) async {
              final success = await context.read<RecipeCubit>().updateRecipe(
                currentRecipe.id,
                input,
              );
              if (success && context.mounted) {
                Navigator.of(context).pop();
              }
            },
          );
        },
      ),
    );
  }
}
