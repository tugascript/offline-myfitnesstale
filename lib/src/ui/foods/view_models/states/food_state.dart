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

import '../../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

final class FoodPagination extends Equatable {
  final String name;
  final FoodCategory? category;
  final bool isFavorite;
  final int total;
  final int limit;
  final int offset;

  const FoodPagination({
    this.name = '',
    this.category,
    this.isFavorite = false,
    this.total = 0,
    this.limit = 20,
    this.offset = 0,
  });

  factory FoodPagination.initial() => const FoodPagination();

  FoodPagination copyWith({
    String? name,
    Nullable<FoodCategory>? category,
    bool? isFavorite,
    int? total,
    int? limit,
    int? offset,
  }) {
    return FoodPagination(
      name: name ?? this.name,
      category: category != null ? category.value : this.category,
      isFavorite: isFavorite ?? this.isFavorite,
      total: total ?? this.total,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  bool matchesFilters(FoodPagination other) =>
      name.trim() == other.name.trim() &&
      category == other.category &&
      isFavorite == other.isFavorite;

  @override
  List<Object?> get props => [name, category, isFavorite, total, limit, offset];
}

final class FoodState extends Equatable {
  final int foodsRequestId;
  final List<FoodDto> foods;
  final FoodDto? selectedFood;
  final FoodPagination foodPagination;
  final FoodPagination? activeFoodsQuery;
  final FoodPagination? pendingFoodsQuery;
  final ListLoadKind? pendingFoodsLoadKind;
  final bool _isLoading;

  bool get isLoading => _isLoading || pendingFoodsQuery != null;
  bool get isLoadingFoodsInitial => pendingFoodsQuery != null && foods.isEmpty;
  bool get isRefreshingFoods =>
      pendingFoodsQuery != null &&
      pendingFoodsLoadKind == ListLoadKind.replace &&
      foods.isNotEmpty;
  bool get isLoadingMoreFoods =>
      pendingFoodsQuery != null && pendingFoodsLoadKind == ListLoadKind.append;
  FoodPagination get effectiveFoodsQuery =>
      activeFoodsQuery ?? pendingFoodsQuery ?? foodPagination;
  bool get isFoodsStale =>
      pendingFoodsQuery == null &&
      foods.isNotEmpty &&
      !foodPagination.matchesFilters(effectiveFoodsQuery);
  final ErrorState? error;

  const FoodState({
    this.foodsRequestId = 0,
    this.pendingFoodsQuery,
    this.pendingFoodsLoadKind,
    this.activeFoodsQuery,
    this.foods = const [],
    this.selectedFood,
    this.foodPagination = const FoodPagination(),
    this._isLoading = false,
    this.error,
  });

  factory FoodState.initial() => const FoodState();

  FoodState copyWith({
    int? foodsRequestId,
    List<FoodDto>? foods,
    Nullable<FoodDto>? selectedFood,
    FoodPagination? foodPagination,
    Nullable<FoodPagination>? activeFoodsQuery,
    bool? isLoading,
    Nullable<FoodPagination>? pendingFoodsQuery,
    Nullable<ListLoadKind>? pendingFoodsLoadKind,
    Nullable<ErrorState>? error,
  }) => FoodState(
    foodsRequestId: foodsRequestId ?? this.foodsRequestId,
    foods: foods ?? this.foods,
    selectedFood: selectedFood != null ? selectedFood.value : this.selectedFood,
    foodPagination: foodPagination ?? this.foodPagination,
    activeFoodsQuery: activeFoodsQuery != null
        ? activeFoodsQuery.value
        : this.activeFoodsQuery,
    isLoading: isLoading ?? _isLoading,
    pendingFoodsQuery: pendingFoodsQuery != null
        ? pendingFoodsQuery.value
        : this.pendingFoodsQuery,
    pendingFoodsLoadKind: pendingFoodsLoadKind != null
        ? pendingFoodsLoadKind.value
        : this.pendingFoodsLoadKind,
    error: error != null ? error.value : this.error,
  );

  @override
  List<Object?> get props => [
    foodsRequestId,
    foods,
    selectedFood,
    foodPagination,
    activeFoodsQuery,
    _isLoading,
    pendingFoodsQuery,
    pendingFoodsLoadKind,
    error,
  ];
}
