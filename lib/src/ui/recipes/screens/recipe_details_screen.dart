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

  Future<void> _openEdit(RecipeDto recipe) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push(
        Routes.recipeEdit.name.replaceFirst(':id', recipe.id.toString()),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecipeEditScreen.edit(recipeId: recipe.id),
        ),
      );
    }
  }

  Future<void> _duplicateRecipe(RecipeDto recipe) async {
    final cubit = context.read<RecipeCubit>();
    final duplicated = await showDuplicateEntityModal<RecipeDto>(
      context: context,
      title: 'Duplicate Recipe',
      originalName: recipe.name,
      onDuplicate: (name) => cubit.duplicateRecipe(recipe.id, name: name),
    );
    if (duplicated == null || !mounted) return;
    AppSnackBar.showSuccess(context, 'Duplicated as "${duplicated.name}"');
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.pushReplacement(RecipeDetailsScreen.location(duplicated.id));
    }
  }

  void _deleteRecipe(RecipeDto recipe) {
    showAppConfirmationDialog(
      context: context,
      title: 'Delete ${recipe.name}',
      icon: Icons.delete,
      isDestructive: true,
      content: 'Are you sure you want to delete this recipe? This action cannot be undone.',
      onConfirm: () async {
        if (_isDeleting) return;
        setState(() => _isDeleting = true);
        final cubit = context.read<RecipeCubit>();
        final deleted = await cubit.deleteRecipe(recipe.id);
        if (!mounted) return;
        setState(() => _isDeleting = false);
        if (!deleted) return;
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          if (router.canPop()) {
            router.pop();
          } else {
            router.go(Routes.recipes.name);
          }
        } else {
          Navigator.of(context).pop();
        }
        AppSnackBar.showSuccess(context, 'Recipe deleted successfully');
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
        if (state.isLoading && !isMatchingSelected) {
          return AppScaffold(
            title: 'Recipe Details',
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
