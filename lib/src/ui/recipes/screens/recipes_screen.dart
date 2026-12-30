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
  final ScrollController _scrollController = ScrollController();
  int _draftListKey = 0;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _loadInitial() {
    final cubit = context.read<RecipeCubit>();
    if (cubit.state.recipes.isEmpty &&
        cubit.state.pendingRecipesQuery == null) {
      final query = cubit.state.effectiveRecipesQuery;
      cubit.getRecipes(
        search: query.search,
        isFavorite: query.isFavorite,
        offset: 0,
        limit: 30,
      );
    }
  }

  void _loadMore() {
    final cubit = context.read<RecipeCubit>();
    if (cubit.state.pendingRecipesQuery == null &&
        !cubit.state.isRecipesStale &&
        cubit.state.recipePagination.total > cubit.state.recipes.length) {
      final pagination = cubit.state.recipePagination;
      cubit.getRecipes(
        search: pagination.search,
        isFavorite: pagination.isFavorite,
        offset: cubit.state.recipes.length,
        limit: 30,
      );
    }
  }

  void _retrySearch() {
    final cubit = context.read<RecipeCubit>();
    final query = cubit.state.effectiveRecipesQuery;
    cubit.getRecipes(
      search: (query.search ?? '').isEmpty ? null : query.search,
      isFavorite: query.isFavorite,
      limit: 30,
      offset: 0,
    );
    _scrollController.resetToTop();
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
          buildWhen: (previous, current) =>
              previous.recipes != current.recipes ||
              previous.recipePagination != current.recipePagination ||
              previous.activeRecipesQuery != current.activeRecipesQuery ||
              previous.pendingRecipesQuery != current.pendingRecipesQuery ||
              previous.pendingRecipesLoadKind !=
                  current.pendingRecipesLoadKind ||
              previous.isRecipesStale != current.isRecipesStale,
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
            final effectiveQuery = state.effectiveRecipesQuery;
            return Column(
              children: [
                UnpublishedEditors(
                  key: ValueKey(_draftListKey),
                  kinds: const ['recipe'],
                  onSelect: _openDraft,
                ),
                SearchFavoriteForm(
                  nameLabel: 'recipes',
                  isLoading: false,
                  initialName: effectiveQuery.search ?? '',
                  initialIsFavorite: effectiveQuery.isFavorite,
                  onSubmit: ({required String name, required bool isFavorite}) {
                    context.read<RecipeCubit>().getRecipes(
                      search: name.isEmpty ? null : name,
                      isFavorite: isFavorite,
                      limit: 30,
                      offset: 0,
                    );
                    _scrollController.resetToTop();
                  },
                ),
                SizedBox(height: sizes.spacing),
                Expanded(
                  child: LiveSearchResultsFrame(
                    key: const ValueKey('recipes-search-results-frame'),
                    isRefreshing: state.isRefreshingRecipes,
                    isStale: state.isRecipesStale,
                    hasItems: state.recipes.isNotEmpty,
                    onRetry: _retrySearch,
                    retryButtonKey: const ValueKey('recipes-search-retry'),
                    child: AppPaginatedList<RecipeDto>(
                      controller: _scrollController,
                      items: state.recipes,
                      isLoading: state.isLoadingRecipesInitial,
                      isRefreshing: state.isRefreshingRecipes,
                      isLoadingMore: state.isLoadingMoreRecipes,
                      hasMore:
                          !state.isRecipesStale &&
                          state.recipePagination.total > state.recipes.length,
                      onLoadMore: _loadMore,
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
