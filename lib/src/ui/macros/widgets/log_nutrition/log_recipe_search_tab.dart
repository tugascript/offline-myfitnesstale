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

import '../../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../../routing/routes.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../recipes/screens/recipe_edit_screen.dart';
import '../../../recipes/view_models/recipe_cubit.dart';
import '../../../recipes/view_models/states/recipe_state.dart';
import 'log_nutrition_search_list.dart';

/// Isolated live-search recipe picker tab for [LogNutritionScreen].
class LogRecipeSearchTab extends StatefulWidget {
  final ValueChanged<RecipeDto> onRecipeSelected;
  final bool enabled;
  final SliverOverlapAbsorberHandle? overlapHandle;
  final Key? scrollStorageKey;

  const LogRecipeSearchTab({
    super.key,
    required this.onRecipeSelected,
    this.enabled = true,
    this.overlapHandle,
    this.scrollStorageKey,
  });

  @override
  State<LogRecipeSearchTab> createState() => _LogRecipeSearchTabState();
}

class _LogRecipeSearchTabState extends State<LogRecipeSearchTab> {
  bool _isFavorite = false;
  int _filterVersion = 0;

  Future<void> _openCreateRecipe(BuildContext context) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push(Routes.recipeCreate.name);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const RecipeEditScreen.create(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return BlocListener<RecipeCubit, RecipeState>(
      listenWhen: (previous, current) =>
          previous.selectedRecipe != current.selectedRecipe &&
          current.selectedRecipe != null,
      listener: (_, _) => setState(() => _filterVersion++),
      child: LogNutritionSearchList<RecipeDto>(
        searchHint: 'Search recipes...',
        searchInputKey: const ValueKey('log-recipe-search-input'),
        entityName: 'recipes',
        errorTitle: 'Could not load recipes',
        emptyMessage: 'No recipes found',
        filteredEmptyMessage: 'No matching recipes found',
        createButtonLabel: 'Create Recipe',
        createButtonKey: const ValueKey('log-recipe-create-btn'),
        hasActiveFilters: _isFavorite,
        filterReloadVersion: _filterVersion,
        overlapHandle: widget.overlapHandle,
        scrollStorageKey: widget.scrollStorageKey,
        onCreateNew: _openCreateRecipe,
        fetchPage: (search, limit, offset) async {
          final result = await context.read<RecipeCubit>().searchRecipesPage(
            search: search,
            isFavorite: _isFavorite,
            limit: limit,
            offset: offset,
          );
          return (
            items: result.page?.data,
            total: result.page?.total ?? 0,
            error: result.error,
          );
        },
        headerBuilder: (context, searchField) => Row(
          children: [
            Expanded(child: searchField),
            SizedBox(width: sizes.halfSpacing),
            FavoriteCheckbox(
              key: const ValueKey('log-recipe-filter-favorites'),
              value: _isFavorite,
              tooltip: _isFavorite
                  ? 'Show all recipes'
                  : 'Filter favorite recipes',
              onChanged: (value) => setState(() {
                _isFavorite = value;
                _filterVersion++;
              }),
            ),
          ],
        ),
        itemBuilder: (context, recipe) => AppCard.listItem(
          key: ValueKey('log-recipe-item-${recipe.id}'),
          onTap: widget.enabled ? () => widget.onRecipeSelected(recipe) : null,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    recipe.name,
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
                if (recipe.isFavorite) ...[
                  SizedBox(width: sizes.halfSpacing),
                  Icon(
                    Icons.favorite,
                    size: sizes.iconSm,
                    color: colors.danger,
                  ),
                ],
              ],
            ),
            SizedBox(height: sizes.quarterSpacing),
            Text(
              'Serving: ${recipe.servingCalories} kcal • '
              'P: ${recipe.servingProtein}g C: ${recipe.servingCarbs}g '
              'F: ${recipe.servingFat}g',
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
            Wrap(
              spacing: sizes.halfSpacing,
              runSpacing: sizes.quarterSpacing,
              children: [
                AppBadge(
                  label:
                      '${recipe.servingsYield} serving'
                      '${recipe.servingsYield == 1 ? '' : 's'}',
                  color: colors.primary,
                  isCompact: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
