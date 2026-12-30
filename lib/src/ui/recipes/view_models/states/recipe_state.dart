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

import 'package:equatable/equatable.dart';

import '../../../../data/repositories/recipes/dtos/recipe_dto.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

final class RecipePagination extends Equatable {
  final String? search;
  final bool isFavorite;
  final int total;
  final int limit;
  final int offset;

  const RecipePagination({
    this.search,
    this.isFavorite = false,
    this.total = 0,
    this.limit = 20,
    this.offset = 0,
  });

  factory RecipePagination.initial() => const RecipePagination();

  RecipePagination copyWith({
    Nullable<String>? search,
    bool? isFavorite,
    int? total,
    int? limit,
    int? offset,
  }) {
    return RecipePagination(
      search: search != null ? search.value : this.search,
      isFavorite: isFavorite ?? this.isFavorite,
      total: total ?? this.total,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  bool matchesFilters(RecipePagination other) =>
      (search ?? '').trim() == (other.search ?? '').trim() &&
      isFavorite == other.isFavorite;

  @override
  List<Object?> get props => [search, isFavorite, total, limit, offset];
}

final class RecipeState extends Equatable {
  final int recipesRequestId;
  final List<RecipeDto> recipes;
  final RecipeDto? selectedRecipe;
  final RecipePagination recipePagination;
  final RecipePagination? activeRecipesQuery;
  final RecipePagination? pendingRecipesQuery;
  final ListLoadKind? pendingRecipesLoadKind;
  final bool _isLoading;

  bool get isLoading => _isLoading || pendingRecipesQuery != null;
  bool get isLoadingRecipesInitial =>
      pendingRecipesQuery != null && recipes.isEmpty;
  bool get isRefreshingRecipes =>
      pendingRecipesQuery != null &&
      pendingRecipesLoadKind == ListLoadKind.replace &&
      recipes.isNotEmpty;
  bool get isLoadingMoreRecipes =>
      pendingRecipesQuery != null &&
      pendingRecipesLoadKind == ListLoadKind.append;
  RecipePagination get effectiveRecipesQuery =>
      activeRecipesQuery ?? pendingRecipesQuery ?? recipePagination;
  bool get isRecipesStale =>
      pendingRecipesQuery == null &&
      recipes.isNotEmpty &&
      !recipePagination.matchesFilters(effectiveRecipesQuery);
  final ErrorState? error;

  const RecipeState({
    this.recipesRequestId = 0,
    this.pendingRecipesQuery,
    this.pendingRecipesLoadKind,
    this.activeRecipesQuery,
    this.recipes = const [],
    this.selectedRecipe,
    this.recipePagination = const RecipePagination(),
    this._isLoading = false,
    this.error,
  });

  factory RecipeState.initial() => const RecipeState();

  RecipeState copyWith({
    int? recipesRequestId,
    List<RecipeDto>? recipes,
    Nullable<RecipeDto>? selectedRecipe,
    RecipePagination? recipePagination,
    Nullable<RecipePagination>? activeRecipesQuery,
    bool? isLoading,
    Nullable<RecipePagination>? pendingRecipesQuery,
    Nullable<ListLoadKind>? pendingRecipesLoadKind,
    Nullable<ErrorState>? error,
  }) => RecipeState(
    recipesRequestId: recipesRequestId ?? this.recipesRequestId,
    recipes: recipes ?? this.recipes,
    selectedRecipe: selectedRecipe != null
        ? selectedRecipe.value
        : this.selectedRecipe,
    recipePagination: recipePagination ?? this.recipePagination,
    activeRecipesQuery: activeRecipesQuery != null
        ? activeRecipesQuery.value
        : this.activeRecipesQuery,
    isLoading: isLoading ?? _isLoading,
    pendingRecipesQuery: pendingRecipesQuery != null
        ? pendingRecipesQuery.value
        : this.pendingRecipesQuery,
    pendingRecipesLoadKind: pendingRecipesLoadKind != null
        ? pendingRecipesLoadKind.value
        : this.pendingRecipesLoadKind,
    error: error != null ? error.value : this.error,
  );

  @override
  List<Object?> get props => [
    recipesRequestId,
    recipes,
    selectedRecipe,
    recipePagination,
    activeRecipesQuery,
    _isLoading,
    pendingRecipesQuery,
    pendingRecipesLoadKind,
    error,
  ];
}
