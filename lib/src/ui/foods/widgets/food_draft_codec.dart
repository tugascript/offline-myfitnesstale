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

import '../../../data/repositories/foods/dtos/food_dto.dart';
import '../../../data/utils/enums.dart';
import '../../common/editors/editor_draft_metadata_helpers.dart';
import '../utils/micronutrient_fields.dart';

final class FoodPortionDraftSnapshot extends Equatable {
  final String name;
  final String grams;

  const FoodPortionDraftSnapshot({required this.name, required this.grams});

  Map<String, dynamic> toJson() => {'name': name, 'grams': grams};

  static FoodPortionDraftSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final grams = raw['grams'];
    return FoodPortionDraftSnapshot(
      name: name is String ? name : '',
      grams: grams is String ? grams : '',
    );
  }

  @override
  List<Object?> get props => [name, grams];
}

final class FoodDraftSnapshot extends Equatable {
  final String name;
  final String brand;
  final FoodCategory category;
  final String servingSizeBaseGrams;
  final String caloriesBase;
  final String proteinBase;
  final String carbsBase;
  final String fatBase;
  final String fiberBase;
  final String sodiumBase;
  final Map<String, String> micros;
  final List<FoodPortionDraftSnapshot> portions;
  final bool isFavorite;

  const FoodDraftSnapshot({
    required this.name,
    required this.brand,
    required this.category,
    required this.servingSizeBaseGrams,
    required this.caloriesBase,
    required this.proteinBase,
    required this.carbsBase,
    required this.fatBase,
    required this.fiberBase,
    required this.sodiumBase,
    required this.micros,
    required this.portions,
    required this.isFavorite,
  });

  factory FoodDraftSnapshot.empty() => FoodDraftSnapshot(
    name: '',
    brand: '',
    category: FoodCategory.other,
    servingSizeBaseGrams: '100',
    caloriesBase: '0',
    proteinBase: '0',
    carbsBase: '0',
    fatBase: '0',
    fiberBase: '',
    sodiumBase: '',
    micros: {for (final spec in micronutrientFieldSpecs) spec.key: ''},
    portions: const [],
    isFavorite: false,
  );

  factory FoodDraftSnapshot.fromFood(FoodDto food) {
    final micros = food.micros;
    return FoodDraftSnapshot(
      name: food.name,
      brand: food.brand ?? '',
      category: food.category,
      servingSizeBaseGrams: food.servingSizeBaseGrams.toString(),
      caloriesBase: food.caloriesBase.toString(),
      proteinBase: food.proteinBase.toString(),
      carbsBase: food.carbsBase.toString(),
      fatBase: food.fatBase.toString(),
      fiberBase: food.fiberBase?.toString() ?? '',
      sodiumBase: food.sodiumBase?.toString() ?? '',
      micros: {
        for (final spec in micronutrientFieldSpecs)
          spec.key:
              (micros != null ? spec.getValue(micros) : null)?.toString() ?? '',
      },
      portions: [
        for (final portion in food.portions)
          FoodPortionDraftSnapshot(
            name: portion.portionName,
            grams: portion.gramWeight.toString(),
          ),
      ],
      isFavorite: food.isFavorite,
    );
  }

  Map<String, dynamic> toJson() {
    final sortedMicroKeys = micros.keys.toList()..sort();
    return {
      'name': name,
      'brand': brand,
      'category': category.name,
      'servingSizeBaseGrams': servingSizeBaseGrams,
      'caloriesBase': caloriesBase,
      'proteinBase': proteinBase,
      'carbsBase': carbsBase,
      'fatBase': fatBase,
      'fiberBase': fiberBase,
      'sodiumBase': sodiumBase,
      'micros': {for (final k in sortedMicroKeys) k: micros[k] ?? ''},
      'portions': [for (final p in portions) p.toJson()],
      'isFavorite': isFavorite,
    };
  }

  String baseFingerprint() => jsonEncode(toJson());

  String encodeDraftEnvelope({required String base}) {
    return jsonEncode({
      'v': 1,
      'base': base,
      'items': {
        'details': {'name': name.trim(), 'foodCategory': category.name},
        'form': toJson(),
      },
    });
  }

  static FoodDraftSnapshot? fromJson(Map<String, dynamic> json) {
    final category =
        enumByName(FoodCategory.values, json['category']) ?? FoodCategory.other;
    final rawMicros = json['micros'];
    final parsedMicros = <String, String>{
      for (final spec in micronutrientFieldSpecs)
        spec.key: rawMicros is Map && rawMicros[spec.key] is String
            ? rawMicros[spec.key] as String
            : '',
    };
    final rawPortions = json['portions'];
    final parsedPortions = <FoodPortionDraftSnapshot>[
      if (rawPortions is List)
        for (final item in rawPortions)
          ?FoodPortionDraftSnapshot.fromJson(item),
    ];

    return FoodDraftSnapshot(
      name: json['name'] is String ? json['name'] as String : '',
      brand: json['brand'] is String ? json['brand'] as String : '',
      category: category,
      servingSizeBaseGrams: json['servingSizeBaseGrams'] is String
          ? json['servingSizeBaseGrams'] as String
          : '100',
      caloriesBase: json['caloriesBase'] is String
          ? json['caloriesBase'] as String
          : '0',
      proteinBase: json['proteinBase'] is String
          ? json['proteinBase'] as String
          : '0',
      carbsBase: json['carbsBase'] is String
          ? json['carbsBase'] as String
          : '0',
      fatBase: json['fatBase'] is String ? json['fatBase'] as String : '0',
      fiberBase: json['fiberBase'] is String ? json['fiberBase'] as String : '',
      sodiumBase: json['sodiumBase'] is String
          ? json['sodiumBase'] as String
          : '',
      micros: parsedMicros,
      portions: parsedPortions,
      isFavorite: json['isFavorite'] is bool
          ? json['isFavorite'] as bool
          : false,
    );
  }

  @override
  List<Object?> get props => [
    name,
    brand,
    category,
    servingSizeBaseGrams,
    caloriesBase,
    proteinBase,
    carbsBase,
    fatBase,
    fiberBase,
    sodiumBase,
    micros,
    portions,
    isFavorite,
  ];
}
