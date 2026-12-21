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

import '../../../utils/nullable.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/json_data.dart';
import 'model.dart';

const String _table = 'recipes';

enum RecipeColumns with Columns {
  id("id"),
  name("name"),
  description("description"),
  servingsYield("servings_yield"),
  servingCalories("serving_calories"),
  servingProtein("serving_protein"),
  servingCarbs("serving_carbs"),
  servingFat("serving_fat"),
  servingMicros("serving_micros"),
  isFavorite("is_favorite"),
  createdBy("created_by"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const RecipeColumns(this.value);
}

final class Recipe extends Equatable implements Model {
  @override
  final int? id;
  final String name;
  final String? description;
  final int servingsYield;
  final int servingCalories;
  final int servingProtein;
  final int servingCarbs;
  final int servingFat;
  final Micronutrients? servingMicros;
  final bool isFavorite;
  final CreatedBy createdBy;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const Recipe({
    this.id,
    required this.name,
    this.description,
    required this.servingsYield,
    required this.servingCalories,
    required this.servingProtein,
    required this.servingCarbs,
    required this.servingFat,
    this.servingMicros,
    this.isFavorite = false,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;

  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${RecipeColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${RecipeColumns.name.value} TEXT NOT NULL,
    ${RecipeColumns.description.value} TEXT,
    ${RecipeColumns.servingsYield.value} INTEGER NOT NULL,
    ${RecipeColumns.servingCalories.value} INTEGER NOT NULL,
    ${RecipeColumns.servingProtein.value} INTEGER NOT NULL,
    ${RecipeColumns.servingCarbs.value} INTEGER NOT NULL,
    ${RecipeColumns.servingFat.value} INTEGER NOT NULL,
    ${RecipeColumns.servingMicros.value} TEXT,
    ${RecipeColumns.isFavorite.value} INTEGER NOT NULL DEFAULT 0,
    ${RecipeColumns.createdBy.value} TEXT NOT NULL,
    ${RecipeColumns.createdAt.value} INTEGER NOT NULL,
    ${RecipeColumns.updatedAt.value} INTEGER NOT NULL
  );

  CREATE INDEX IF NOT EXISTS idx_recipes_name ON $_table (${RecipeColumns.name.value});
  CREATE INDEX IF NOT EXISTS idx_recipes_name_nocase ON $_table (${RecipeColumns.name.value} COLLATE NOCASE);
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      RecipeColumns.id.value: id,
      RecipeColumns.name.value: name,
      RecipeColumns.description.value: description,
      RecipeColumns.servingsYield.value: servingsYield,
      RecipeColumns.servingCalories.value: servingCalories,
      RecipeColumns.servingProtein.value: servingProtein,
      RecipeColumns.servingCarbs.value: servingCarbs,
      RecipeColumns.servingFat.value: servingFat,
      RecipeColumns.servingMicros.value: servingMicros?.toJson(),
      RecipeColumns.isFavorite.value: isFavorite ? 1 : 0,
      RecipeColumns.createdBy.value: createdBy.value,
      RecipeColumns.createdAt.value: createdAt,
      RecipeColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      RecipeColumns.id.value: id,
      RecipeColumns.name.value: name,
      RecipeColumns.description.value: description,
      RecipeColumns.servingsYield.value: servingsYield,
      RecipeColumns.servingCalories.value: servingCalories,
      RecipeColumns.servingProtein.value: servingProtein,
      RecipeColumns.servingCarbs.value: servingCarbs,
      RecipeColumns.servingFat.value: servingFat,
      RecipeColumns.servingMicros.value: servingMicros?.toMap(),
      RecipeColumns.isFavorite.value: isFavorite,
      RecipeColumns.createdBy.value: createdBy.value,
      RecipeColumns.createdAt.value: createdAt,
      RecipeColumns.updatedAt.value: updatedAt,
    };
  }

  factory Recipe.fromMap(Map<String, Object?> map) {
    return Recipe(
      id: map[RecipeColumns.id.value] as int?,
      name: map[RecipeColumns.name.value] as String,
      description: map[RecipeColumns.description.value] as String?,
      servingsYield: map[RecipeColumns.servingsYield.value] as int,
      servingCalories: map[RecipeColumns.servingCalories.value] as int,
      servingProtein: map[RecipeColumns.servingProtein.value] as int,
      servingCarbs: map[RecipeColumns.servingCarbs.value] as int,
      servingFat: map[RecipeColumns.servingFat.value] as int,
      servingMicros: map[RecipeColumns.servingMicros.value] != null
          ? Micronutrients.fromJson(
              map[RecipeColumns.servingMicros.value] as String,
            )
          : null,
      isFavorite: (map[RecipeColumns.isFavorite.value] as int? ?? 0) == 1,
      createdBy: CreatedBy.fromValue(
        map[RecipeColumns.createdBy.value] as String,
      ),
      createdAt: map[RecipeColumns.createdAt.value] as int,
      updatedAt: map[RecipeColumns.updatedAt.value] as int,
    );
  }

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final rawMicros = json[RecipeColumns.servingMicros.value];
    final rawIsFavorite = json[RecipeColumns.isFavorite.value];
    return Recipe(
      id: json[RecipeColumns.id.value] as int?,
      name: json[RecipeColumns.name.value] as String,
      description: json[RecipeColumns.description.value] as String?,
      servingsYield: json[RecipeColumns.servingsYield.value] as int,
      servingCalories: json[RecipeColumns.servingCalories.value] as int,
      servingProtein: json[RecipeColumns.servingProtein.value] as int,
      servingCarbs: json[RecipeColumns.servingCarbs.value] as int,
      servingFat: json[RecipeColumns.servingFat.value] as int,
      servingMicros: rawMicros == null
          ? null
          : rawMicros is Map<String, dynamic>
          ? Micronutrients.fromMap(rawMicros)
          : Micronutrients.fromJson(rawMicros as String),
      isFavorite: rawIsFavorite == null
          ? false
          : rawIsFavorite is bool
          ? rawIsFavorite
          : rawIsFavorite as int == 1,
      createdBy: CreatedBy.fromValue(
        json[RecipeColumns.createdBy.value] as String,
      ),
      createdAt: json[RecipeColumns.createdAt.value] as int,
      updatedAt: json[RecipeColumns.updatedAt.value] as int,
    );
  }

  factory Recipe.create({
    required String name,
    String? description,
    required int servingsYield,
    required int servingCalories,
    required int servingProtein,
    required int servingCarbs,
    required int servingFat,
    Micronutrients? servingMicros,
    bool isFavorite = false,
    CreatedBy createdBy = CreatedBy.user,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return Recipe(
      name: name,
      description: description,
      servingsYield: servingsYield,
      servingCalories: servingCalories,
      servingProtein: servingProtein,
      servingCarbs: servingCarbs,
      servingFat: servingFat,
      servingMicros: servingMicros,
      isFavorite: isFavorite,
      createdBy: createdBy,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Recipe copyWith({
    Nullable<int>? id,
    String? name,
    Nullable<String>? description,
    int? servingsYield,
    int? servingCalories,
    int? servingProtein,
    int? servingCarbs,
    int? servingFat,
    Nullable<Micronutrients>? servingMicros,
    bool? isFavorite,
    CreatedBy? createdBy,
    int? createdAt,
    int? updatedAt,
  }) {
    return Recipe(
      id: id != null ? id.value : this.id,
      name: name ?? this.name,
      description: description != null ? description.value : this.description,
      servingsYield: servingsYield ?? this.servingsYield,
      servingCalories: servingCalories ?? this.servingCalories,
      servingProtein: servingProtein ?? this.servingProtein,
      servingCarbs: servingCarbs ?? this.servingCarbs,
      servingFat: servingFat ?? this.servingFat,
      servingMicros: servingMicros != null
          ? servingMicros.value
          : this.servingMicros,
      isFavorite: isFavorite ?? this.isFavorite,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    servingsYield,
    servingCalories,
    servingProtein,
    servingCarbs,
    servingFat,
    servingMicros,
    isFavorite,
    createdBy,
    createdAt,
    updatedAt,
  ];
}
