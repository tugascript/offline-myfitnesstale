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

import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/core/dtos/paginated_dto.dart';
import '../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../data/repositories/recipes/inputs/recipe_input.dart';
import '../../../data/repositories/recipes/recipe_repository.dart';
import '../../../data/utils/enums.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/favorite_request_serializer.dart';
import '../../core/view_models/states/common_state.dart';
import './states/recipe_state.dart';

class RecipeCubit extends Cubit<RecipeState> with FavoriteRequestSerializer {
  final RecipeRepository _recipeService;
  final Logger _logger = Logger('RecipeCubit');

  RecipeCubit({required RecipeRepository recipeRepository})
    : _recipeService = recipeRepository,
      super(RecipeState.initial());

  /// Refreshes recipes after a starter pack install or update while preserving
  /// active search, favorite, and page-size state.
  Future<void> refreshAfterSeedInstall() async {
    if (isClosed) return;
    final query = state.pendingRecipesQuery ?? state.recipePagination;
    await getRecipes(
      search: query.search,
      isFavorite: query.isFavorite,
      limit: query.limit,
      offset: 0,
    );
  }

  /// Queries a single page of recipes without mutating [state], keeping callers
  /// such as nutrition logging isolated from the Recipes tab's filter/list
  /// state.
  Future<({PaginatedDto<RecipeDto>? page, ErrorState? error})>
  searchRecipesPage({
    String? search,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) async {
    final trimmed = search?.trim();
    final result = await _recipeService.getRecipes(
      search: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      isFavorite: isFavorite,
      limit: limit,
      offset: offset,
    );
    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to search recipes page', error);
      return (
        page: null,
        error: ErrorState(
          type: error.type.name,
          description: error.description,
        ),
      );
    }
    return (page: result.value, error: null);
  }

  Future<void> getRecipes({
    String? search,
    bool isFavorite = false,
    int limit = 20,
    int offset = 0,
  }) => _loadRecipes(
    RecipePagination(
      search: search,
      isFavorite: isFavorite,
      limit: limit,
      offset: offset,
    ),
  );

  Future<void> _loadRecipes(
    RecipePagination query, {
    RecipeState? afterWrite,
    bool silent = false,
  }) async {
    final refresh = afterWrite != null;
    _logger.info('Getting recipes');
    final requestId = state.recipesRequestId + 1;
    final limit = refresh ? query.offset + query.limit : query.limit;
    final offset = refresh ? 0 : query.offset;
    final loadKind = (!refresh && offset > 0)
        ? ListLoadKind.append
        : ListLoadKind.replace;
    emit(
      (afterWrite ?? state).copyWith(
        recipesRequestId: requestId,
        pendingRecipesQuery: Nullable(query),
        pendingRecipesLoadKind: Nullable(loadKind),
        activeRecipesQuery: Nullable(query),
        error: silent ? null : const Nullable(null),
      ),
    );

    final result = await _recipeService.getRecipes(
      search: query.search,
      isFavorite: query.isFavorite,
      limit: limit,
      offset: offset,
    );
    if (isClosed || requestId != state.recipesRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to get recipes', error);
      if (silent) {
        emit(
          state.copyWith(
            pendingRecipesQuery: const Nullable(null),
            pendingRecipesLoadKind: const Nullable(null),
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          pendingRecipesQuery: const Nullable(null),
          pendingRecipesLoadKind: const Nullable(null),
          recipes: refresh ? const [] : null,
          recipePagination: refresh
              ? state.recipePagination.copyWith(total: 0, offset: 0)
              : null,
        ),
      );
      return;
    }

    final page = result.value;
    emit(
      state.copyWith(
        recipes: offset > 0 ? [...state.recipes, ...page.data] : page.data,
        recipePagination: query.copyWith(
          offset: page.offset,
          total: page.total,
        ),
        pendingRecipesQuery: const Nullable(null),
        pendingRecipesLoadKind: const Nullable(null),
        error: silent ? null : const Nullable(null),
      ),
    );
  }

  Future<void> _refreshRecipes(RecipeState afterWrite, {bool silent = false}) {
    // A write can shift page boundaries. Reload the prefix for the latest query.
    final query =
        state.pendingRecipesQuery ??
        state.recipePagination.copyWith(
          offset: max(0, state.recipes.length - state.recipePagination.limit),
        );
    return _loadRecipes(query, afterWrite: afterWrite, silent: silent);
  }

  /// Fetches a single recipe header by [id] using a single SQLite query without
  /// mutating [state], keeping callers such as [EditMealLogItemSheet] isolated
  /// from the Recipes tab.
  Future<({RecipeDto? item, bool notFound})> getRecipeSummary(int id) async {
    final result = await _recipeService.getRecipeSummary(id);
    if (result.isErr()) {
      _logger.warning('Failed to get recipe summary by id $id', result.error);
      return (
        item: null,
        notFound: result.error.type == SingleErrorTypes.notFound,
      );
    }
    return (item: result.value, notFound: false);
  }

  Future<void> getRecipe(int id) async {
    _logger.info('Getting recipe $id');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _recipeService.getRecipe(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to get recipe $id', error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        selectedRecipe: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<bool> createRecipe(
    RecipeInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
  ]) async {
    _logger.info('Creating recipe ${input.name}');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _recipeService.createRecipe(
      input,
      createdBy,
      draftScope,
    );

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to create recipe', error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    final created = result.value;
    if (isClosed) return true;
    await _refreshRecipes(
      state.copyWith(
        selectedRecipe: Nullable(created),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<bool> updateRecipe(
    int id,
    RecipeInput input, {
    String? draftScope,
  }) async {
    _logger.info('Updating recipe $id');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _recipeService.updateRecipe(
      id,
      input,
      draftScope: draftScope,
    );

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to update recipe $id', error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    final updated = result.value;
    if (isClosed) return true;
    await _refreshRecipes(
      state.copyWith(
        selectedRecipe: Nullable(updated),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<bool> toggleFavorite(int id) {
    return serializeFavorite(() async {
      if (isClosed) return false;
      _logger.info('Toggling favorite for recipe $id');
      if (state.error != null) {
        emit(state.copyWith(error: const Nullable(null)));
      }
      final result = await _recipeService.toggleFavorite(id);
      if (result.isErr()) {
        if (isClosed) return false;
        final error = result.error;
        _logger.warning('Failed to toggle favorite', error);
        emit(
          state.copyWith(
            error: Nullable(
              ErrorState(type: error.type.name, description: error.description),
            ),
          ),
        );
        return false;
      }

      final updated = result.value;
      if (isClosed) return true;
      await _refreshRecipes(
        state.copyWith(
          selectedRecipe: state.selectedRecipe?.id == id
              ? Nullable(updated)
              : null,
          error: const Nullable(null),
        ),
      );
      return true;
    });
  }

  Future<DuplicateEntityOutcome<RecipeDto>> duplicateRecipe(
    int id, {
    String? name,
  }) async {
    _logger.info('Duplicating recipe $id');
    final result = await _recipeService.duplicateRecipe(id, name: name);
    if (result.isErr()) {
      _logger.warning('Failed to duplicate recipe $id', result.error);
      return (value: null, errorMessage: result.error.description);
    }

    final duplicated = result.value;
    if (!isClosed) {
      await _refreshRecipes(state, silent: true);
    }
    return (value: duplicated, errorMessage: null);
  }

  Future<bool> deleteRecipe(int id) async {
    _logger.info('Deleting recipe $id');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _recipeService.deleteRecipe(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to delete recipe $id', error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    if (isClosed) return true;
    await _refreshRecipes(
      state.copyWith(
        selectedRecipe: state.selectedRecipe?.id == id
            ? const Nullable(null)
            : null,
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }
}
