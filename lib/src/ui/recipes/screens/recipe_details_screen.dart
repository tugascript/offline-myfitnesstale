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
import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/recipe_cubit.dart';
import '../view_models/states/recipe_state.dart';
import '../widgets/recipe_details_widget.dart';
import 'recipe_edit_screen.dart';

class RecipeDetailsScreen extends StatefulWidget {
  static const name = 'recipe_details';

  final int recipeId;

  const RecipeDetailsScreen({super.key, required this.recipeId});

  static String location(int recipeId) =>
      Routes.recipeDetails.name.replaceFirst(':id', recipeId.toString());

  @override
  State<RecipeDetailsScreen> createState() => _RecipeDetailsScreenState();
}

class _RecipeDetailsScreenState extends State<RecipeDetailsScreen> {
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    context.read<RecipeCubit>().getRecipe(widget.recipeId);
  }

  @override
  void didUpdateWidget(covariant RecipeDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recipeId != widget.recipeId) {
      context.read<RecipeCubit>().getRecipe(widget.recipeId);
    }
  }

  Future<void> _openEdit(RecipeDto recipe) => openEntityEditRoute(
    context,
    routeLocation: Routes.recipeEdit.name.replaceFirst(
      ':id',
      recipe.id.toString(),
    ),
    fallbackBuilder: () => RecipeEditScreen.edit(recipeId: recipe.id),
  );

  Future<void> _duplicateRecipe(RecipeDto recipe) {
    final cubit = context.read<RecipeCubit>();
    return duplicateEntityAndNavigate<RecipeDto>(
      context,
      title: 'Duplicate Recipe',
      originalName: recipe.name,
      onDuplicate: (name) => cubit.duplicateRecipe(recipe.id, name: name),
      nameOf: (r) => r.name,
      locationOf: (r) => RecipeDetailsScreen.location(r.id),
    );
  }

  Future<void> _deleteRecipe(RecipeDto recipe) async {
    if (_isDeleting) return;
    final cubit = context.read<RecipeCubit>();
    await confirmDeleteEntityAndPop(
      context,
      title: 'Delete ${recipe.name}',
      content: 'Are you sure you want to delete this recipe? This action cannot be undone.',
      fallbackRoute: Routes.recipes.name,
      successMessage: 'Recipe deleted successfully',
      onDelete: () async {
        setState(() => _isDeleting = true);
        var deleted = false;
        try {
          deleted = await cubit.deleteRecipe(recipe.id);
          return deleted;
        } finally {
          if (!deleted && mounted) {
            setState(() => _isDeleting = false);
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<RecipeCubit, RecipeState>(
      listenWhen: (previous, current) =>
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          previous.error != current.error &&
          current.error != null,
      listener: (context, state) {
        if (state.error != null) {
          AppSnackBar.showError(context, state.error!.description);
        }
      },
      builder: (context, state) {
        final isMatchingSelected = state.selectedRecipe?.id == widget.recipeId;
        if ((state.isLoading || _isDeleting) && !isMatchingSelected) {
          return AppScaffold(
            title: 'Recipe Details',
            homeEnabled: false,
            body: AppSkeleton.detailPlaceholder(),
          );
        }

        final recipe = isMatchingSelected ? state.selectedRecipe : null;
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
          homeEnabled: !(state.isLoading || _isDeleting),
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
                AppOutlinedButton(
                  key: const ValueKey('recipe-duplicate-button'),
                  label: 'Duplicate',
                  icon: Icons.copy,
                  fullWidth: true,
                  isLoading: state.isLoading || _isDeleting,
                  onPressed: () => _duplicateRecipe(recipe),
                ),
                SizedBox(height: sizes.spacing),
                if (!isUserAuthored)
                  const AppCallout(
                    icon: Icons.lock_outline,
                    tone: AppCalloutTone.info,
                    message: 'This is a system-provided recipe. It cannot be edited or deleted.',
                  )
                else
                  AppMutationButtons(
                    horizontalPadding: 0,
                    isLoading: state.isLoading || _isDeleting,
                    onEdit: () => _openEdit(recipe),
                    onDelete: () => _deleteRecipe(recipe),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
