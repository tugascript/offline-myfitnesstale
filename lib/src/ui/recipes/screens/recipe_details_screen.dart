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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/recipe_cubit.dart';
import '../view_models/states/recipe_state.dart';
import '../widgets/edit_recipe_modal.dart';
import '../widgets/recipe_details_widget.dart';

class RecipeDetailsScreen extends StatefulWidget {
  static const name = 'recipe_details';

  final int recipeId;

  const RecipeDetailsScreen({super.key, required this.recipeId});

  @override
  State<RecipeDetailsScreen> createState() => _RecipeDetailsScreenState();
}

class _RecipeDetailsScreenState extends State<RecipeDetailsScreen> {
  @override
  void initState() {
    super.initState();
    context.read<RecipeCubit>().getRecipe(widget.recipeId);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<RecipeCubit, RecipeState>(
      listenWhen: (previous, current) =>
          previous.error != current.error && current.error != null,
      listener: (context, state) {
        if (!state.isLoading && state.error != null) {
          AppSnackBar.showError(context, state.error!.description);
        }
      },
      builder: (context, state) {
        if (state.isLoading && state.selectedRecipe == null) {
          return AppScaffold(
            title: 'Recipe Details',
            body: AppSkeleton.detailPlaceholder(),
          );
        }

        final recipe = state.selectedRecipe;
        if (recipe == null) {
          return AppEntityErrorScreen(
            entityName: 'Recipe',
            title: 'Recipe Not Found',
            errorDescription: state.error?.description ?? 'Recipe not found',
          );
        }

        final isUserAuthored = recipe.createdBy == CreatedBy.user;

        return AppScaffold(
          title: recipe.name,
          isEntity: true,
          body: Padding(
            padding: EdgeInsets.all(sizes.viewPadding),
            child: ListView(
              children: [
                RecipeDetailsWidget(
                  recipe: recipe,
                  onToggleFavorite: () =>
                      context.read<RecipeCubit>().toggleFavorite(recipe.id),
                ),
                // Screen check: Machine-authored vs User-authored
                if (!isUserAuthored)
                  const AppCallout(
                    icon: Icons.lock_outline,
                    tone: AppCalloutTone.info,
                    message: 'This is a system-provided recipe. It cannot be edited or deleted.',
                  )
                else
                  AppMutationButtons(
                    isLoading: state.isLoading,
                    onEdit: () {
                      showAppModal<void>(
                        context: context,
                        builder: (context) => EditRecipeModal(recipe: recipe),
                      );
                    },
                    onDelete: () {
                      showAppConfirmationDialog(
                        context: context,
                        title: 'Delete ${recipe.name}',
                        icon: Icons.delete,
                        isDestructive: true,
                        content: 'Are you sure you want to delete this recipe? This action cannot be undone.',
                        onConfirm: () {
                          context.read<RecipeCubit>().deleteRecipe(recipe.id);
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go(Routes.recipes.name);
                          }
                        },
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
