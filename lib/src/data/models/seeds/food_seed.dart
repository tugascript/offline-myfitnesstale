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

import '../../utils/enums.dart';
import '../../utils/json_data.dart';
import 'seed_json_helpers.dart';

final class FoodPortionSeedData extends Equatable {
  final String portionName;
  final int gramWeight;

  const FoodPortionSeedData({
    required this.portionName,
    required this.gramWeight,
  });

  factory FoodPortionSeedData.fromJson(Map<String, dynamic> json) {
    return FoodPortionSeedData(
      portionName: json['portion_name'] as String,
      gramWeight: json['gram_weight'] as int,
    );
  }

  @override
  List<Object?> get props => [portionName, gramWeight];
}

final class FoodSeedData extends Equatable {
  final String name;
  final FoodCategory category;
  final String? brand;
  final String? barcode;
  final int servingSizeBaseGrams;
  final int caloriesBase;
  final int proteinBase;
  final int carbsBase;
  final int fatBase;
  final int? fiberBase;
  final int? sodiumBase;
  final Micronutrients? micros;
  final List<FoodPortionSeedData> portions;

  const FoodSeedData({
    required this.name,
    required this.category,
    this.brand,
    this.barcode,
    required this.servingSizeBaseGrams,
    required this.caloriesBase,
    required this.proteinBase,
    required this.carbsBase,
    required this.fatBase,
    this.fiberBase,
    this.sodiumBase,
    this.micros,
    this.portions = const [],
  });

  factory FoodSeedData.fromJson(Map<String, dynamic> json) {
    final rawMicros = json['micros'] as Map<String, dynamic>?;
    return FoodSeedData(
      name: json['name'] as String,
      category: parseStrictEnum(
        FoodCategory.values,
        json['category'],
        'category',
        (v) => v.value,
      ),
      brand: json['brand'] as String?,
      barcode: json['barcode'] as String?,
      servingSizeBaseGrams: json['serving_size_base_grams'] as int,
      caloriesBase: json['calories_base'] as int,
      proteinBase: json['protein_base'] as int,
      carbsBase: json['carbs_base'] as int,
      fatBase: json['fat_base'] as int,
      fiberBase: json['fiber_base'] as int?,
      sodiumBase: json['sodium_base'] as int?,
      micros: rawMicros != null ? parseStrictMicronutrients(rawMicros) : null,
      portions: json['portions'] == null
          ? const []
          : List.unmodifiable(
              (json['portions'] as List<dynamic>).map(
                (p) => FoodPortionSeedData.fromJson(p as Map<String, dynamic>),
              ),
            ),
    );
  }

  @override
  List<Object?> get props => [
    name,
    category,
    brand,
    barcode,
    servingSizeBaseGrams,
    caloriesBase,
    proteinBase,
    carbsBase,
    fatBase,
    fiberBase,
    sodiumBase,
    micros,
    portions,
  ];
}

final class FoodSeedBundle extends Equatable {
  final int version;
  final List<FoodSeedData> items;

  const FoodSeedBundle({required this.version, required this.items});

  factory FoodSeedBundle.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>;
    return FoodSeedBundle(
      version: parsePositiveVersion(json),
      items: List.unmodifiable(
        rawItems.map(
          (item) => FoodSeedData.fromJson(item as Map<String, dynamic>),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [version, items];
}
