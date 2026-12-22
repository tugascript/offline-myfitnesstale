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

import 'dart:convert';

import 'package:equatable/equatable.dart';

import '../../../data/repositories/recipes/dtos/recipe_dto.dart';

final class RecipeItemDraftSnapshot extends Equatable {
  final int? foodId;
  final int? portionId;
  final String amount;

  const RecipeItemDraftSnapshot({
    required this.foodId,
    required this.portionId,
    required this.amount,
  });

  Map<String, dynamic> toJson() => {
    'foodId': foodId,
    'portionId': portionId,
    'amount': amount,
  };

  static RecipeItemDraftSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final foodId = raw['foodId'];
    final portionId = raw['portionId'];
    final amount = raw['amount'];
    return RecipeItemDraftSnapshot(
      foodId: foodId is int ? foodId : null,
      portionId: portionId is int ? portionId : null,
      amount: amount is String ? amount : '100',
    );
  }

  @override
  List<Object?> get props => [foodId, portionId, amount];
}

final class RecipeDraftSnapshot extends Equatable {
  final String name;
  final String description;
  final String servingsYield;
  final List<RecipeItemDraftSnapshot> items;

  const RecipeDraftSnapshot({
    required this.name,
    required this.description,
    required this.servingsYield,
    required this.items,
  });

  factory RecipeDraftSnapshot.empty() => const RecipeDraftSnapshot(
    name: '',
    description: '',
    servingsYield: '1',
    items: [],
  );

  factory RecipeDraftSnapshot.fromRecipe(RecipeDto recipe) =>
      RecipeDraftSnapshot(
        name: recipe.name,
        description: recipe.description ?? '',
        servingsYield: recipe.servingsYield.toString(),
        items: [
          for (final item in recipe.items)
            RecipeItemDraftSnapshot(
              foodId: item.foodId,
              portionId: item.portionId,
              amount: item.amount.toString(),
            ),
        ],
      );

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'servingsYield': servingsYield,
    'items': [for (final item in items) item.toJson()],
  };

  String baseFingerprint() => jsonEncode(toJson());

  String encodeDraftEnvelope({required String base}) {
    return jsonEncode({
      'v': 1,
      'base': base,
      'items': {
        'details': {'name': name.trim(), 'ingredientCount': items.length},
        'form': toJson(),
      },
    });
  }

  static RecipeDraftSnapshot? fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final parsedItems = <RecipeItemDraftSnapshot>[
      if (rawItems is List)
        for (final item in rawItems) ?RecipeItemDraftSnapshot.fromJson(item),
    ];
    return RecipeDraftSnapshot(
      name: json['name'] is String ? json['name'] as String : '',
      description: json['description'] is String
          ? json['description'] as String
          : '',
      servingsYield: json['servingsYield'] is String
          ? json['servingsYield'] as String
          : '1',
      items: parsedItems,
    );
  }

  @override
  List<Object?> get props => [name, description, servingsYield, items];
}
