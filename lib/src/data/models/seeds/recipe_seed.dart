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

import 'seed_json_helpers.dart';

final class RecipeItemSeedData extends Equatable {
  final String foodName;
  final String? portionName;
  final int amount;
  final int fallbackGrams;

  const RecipeItemSeedData({
    required this.foodName,
    this.portionName,
    required this.amount,
    required this.fallbackGrams,
  });

  factory RecipeItemSeedData.fromJson(Map<String, dynamic> json) {
    return RecipeItemSeedData(
      foodName: json['food_name'] as String,
      portionName: json['portion_name'] as String?,
      amount: json['amount'] as int,
      fallbackGrams: json['fallback_grams'] as int,
    );
  }

  @override
  List<Object?> get props => [foodName, portionName, amount, fallbackGrams];
}

final class RecipeSeedData extends Equatable {
  final String name;
  final String? description;
  final int servingsYield;
  final List<RecipeItemSeedData> items;

  const RecipeSeedData({
    required this.name,
    this.description,
    required this.servingsYield,
    required this.items,
  });

  factory RecipeSeedData.fromJson(Map<String, dynamic> json) {
    return RecipeSeedData(
      name: json['name'] as String,
      description: json['description'] as String?,
      servingsYield: json['servings_yield'] as int,
      items: List.unmodifiable(
        (json['items'] as List<dynamic>).map(
          (i) => RecipeItemSeedData.fromJson(i as Map<String, dynamic>),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [name, description, servingsYield, items];
}

final class RecipeSeedBundle extends Equatable {
  final int version;
  final List<RecipeSeedData> items;

  const RecipeSeedBundle({required this.version, required this.items});

  factory RecipeSeedBundle.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>;
    return RecipeSeedBundle(
      version: parsePositiveVersion(json),
      items: List.unmodifiable(
        rawItems.map(
          (item) => RecipeSeedData.fromJson(item as Map<String, dynamic>),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [version, items];
}
