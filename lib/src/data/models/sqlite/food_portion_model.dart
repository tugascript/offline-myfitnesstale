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
import 'food_model.dart';
import 'model.dart';

const String _table = 'food_portions';

enum FoodPortionColumns with Columns {
  id("id"),
  foodId("food_id"),
  portionName("portion_name"),
  gramWeight("gram_weight"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const FoodPortionColumns(this.value);
}

final class FoodPortion extends Equatable implements Model {
  @override
  final int? id;
  final int foodId;
  final String portionName;
  final int gramWeight;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const FoodPortion({
    this.id,
    required this.foodId,
    required this.portionName,
    required this.gramWeight,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;

  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${FoodPortionColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${FoodPortionColumns.foodId.value} INTEGER NOT NULL,
    ${FoodPortionColumns.portionName.value} TEXT NOT NULL,
    ${FoodPortionColumns.gramWeight.value} INTEGER NOT NULL,
    ${FoodPortionColumns.createdAt.value} INTEGER NOT NULL,
    ${FoodPortionColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${FoodPortionColumns.foodId.value}) REFERENCES ${Food.table} (${FoodColumns.id.value})
      ON DELETE CASCADE
  );

  CREATE INDEX IF NOT EXISTS idx_food_portions_food_id ON $_table (${FoodPortionColumns.foodId.value});
  CREATE INDEX IF NOT EXISTS idx_food_portions_food_id_portion_name ON $_table (${FoodPortionColumns.foodId.value}, ${FoodPortionColumns.portionName.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      FoodPortionColumns.id.value: id,
      FoodPortionColumns.foodId.value: foodId,
      FoodPortionColumns.portionName.value: portionName,
      FoodPortionColumns.gramWeight.value: gramWeight,
      FoodPortionColumns.createdAt.value: createdAt,
      FoodPortionColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory FoodPortion.fromMap(Map<String, Object?> map) {
    return FoodPortion(
      id: map[FoodPortionColumns.id.value] as int?,
      foodId: map[FoodPortionColumns.foodId.value] as int,
      portionName: map[FoodPortionColumns.portionName.value] as String,
      gramWeight: map[FoodPortionColumns.gramWeight.value] as int,
      createdAt: map[FoodPortionColumns.createdAt.value] as int,
      updatedAt: map[FoodPortionColumns.updatedAt.value] as int,
    );
  }

  factory FoodPortion.fromJson(Map<String, dynamic> json) =>
      FoodPortion.fromMap(json);

  factory FoodPortion.create({
    required int foodId,
    required String portionName,
    required int gramWeight,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return FoodPortion(
      foodId: foodId,
      portionName: portionName,
      gramWeight: gramWeight,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  FoodPortion copyWith({
    Nullable<int>? id,
    int? foodId,
    String? portionName,
    int? gramWeight,
    int? createdAt,
    int? updatedAt,
  }) {
    return FoodPortion(
      id: id != null ? id.value : this.id,
      foodId: foodId ?? this.foodId,
      portionName: portionName ?? this.portionName,
      gramWeight: gramWeight ?? this.gramWeight,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    foodId,
    portionName,
    gramWeight,
    createdAt,
    updatedAt,
  ];
}
