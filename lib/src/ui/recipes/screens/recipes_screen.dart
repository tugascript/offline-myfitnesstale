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

import '../../../data/repositories/core/editor_draft_repository.dart';
import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/recipe_cubit.dart';
import '../view_models/states/recipe_state.dart';
import '../widgets/recipe_list_item_widget.dart';
import 'recipe_edit_screen.dart';

class RecipesScreen extends StatefulWidget {
  static const name = 'recipes';

  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  int _draftListKey = 0;

  @override
  void initState() {
    super.initState();
    _loadRecipes(reset: true);
  }

  void _loadRecipes({bool reset = false}) {
    final cubit = context.read<RecipeCubit>();
    final currentCount = reset ? 0 : cubit.state.recipes.length;
    cubit.getRecipes(
      search: cubit.state.recipePagination.search,
      isFavorite: cubit.state.recipePagination.isFavorite,
      offset: currentCount,
      limit: 30,
    );
  }

  Future<void> _openCreateRecipe({String? draftScope}) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final location = draftScope == null
          ? Routes.recipeCreate.name
          : Uri(
              path: Routes.recipeCreate.name,
              queryParameters: {'draftScope': draftScope},
            ).toString();
      await router.push(location);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RecipeEditScreen.create(draftScope: draftScope),
        ),
      );
    }
    if (mounted) {
      setState(() => _draftListKey++);
    }
  }

  Future<void> _openDraft(UnpublishedDraftEntry entry) async {
    await _openCreateRecipe(draftScope: entry.scope);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Recipes',
      body: Padding(
        padding: EdgeInsets.all(sizes.viewPadding),
        child: BlocConsumer<RecipeCubit, RecipeState>(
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
            return Column(
              children: [
                UnpublishedEditors(
                  key: ValueKey(_draftListKey),
                  kinds: const ['recipe'],
                  onSelect: _openDraft,
                ),
                SearchFavoriteForm(
                  nameLabel: 'recipes',
                  isLoading: state.isLoading,
                  initialName: state.recipePagination.search ?? '',
                  initialIsFavorite: state.recipePagination.isFavorite,
                  onSubmit: ({required String name, required bool isFavorite}) {
                    context.read<RecipeCubit>().getRecipes(
                      search: name.trim().isEmpty ? null : name.trim(),
                      isFavorite: isFavorite,
                      limit: 30,
                      offset: 0,
                    );
                  },
                ),
                SizedBox(height: sizes.spacing),
                Expanded(
                  child: AppPaginatedList<RecipeDto>(
                    items: state.recipes,
                    isLoading: state.isLoading,
                    isLoadingMore: state.isLoading && state.recipes.isNotEmpty,
                    hasMore:
                        state.recipePagination.total > state.recipes.length,
                    onLoadMore: _loadRecipes,
                    padding: EdgeInsets.zero,
                    separatorSpacing: sizes.halfSpacing,
                    emptyState: AppEmptyState.list(
                      message: 'No recipes found.',
                    ),
                    itemBuilder: (context, recipe, index) {
                      return RecipeListItemWidget(
                        key: ValueKey('recipe-item-${recipe.id}'),
                        recipe: recipe,
                        onTap: () {
                          context.push(
                            Routes.recipeDetails.name.replaceFirst(
                              ':id',
                              recipe.id.toString(),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: AppFab(
        key: const ValueKey('recipes-add-fab'),
        tooltip: 'Add recipe',
        onPressed: _openCreateRecipe,
      ),
    );
  }
}
