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
import '../../utils/json_data.dart';
import 'food_model.dart';
import 'food_portion_model.dart';
import 'meal_log_model.dart';
import 'model.dart';

const String _table = 'meal_log_items';

enum MealLogItemColumns with Columns {
  id("id"),
  mealLogId("meal_log_id"),
  foodId("food_id"),
  portionId("portion_id"),
  amount("amount"),
  loggedFoodName("logged_food_name"),
  loggedCalories("logged_calories"),
  loggedProtein("logged_protein"),
  loggedCarbs("logged_carbs"),
  loggedFat("logged_fat"),
  loggedMicros("logged_micros"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const MealLogItemColumns(this.value);
}

final class MealLogItem extends Equatable implements Model {
  @override
  final int? id;
  final int mealLogId;
  final int? foodId;
  final int? portionId;
  final int amount;
  final String loggedFoodName;
  final int loggedCalories;
  final int loggedProtein;
  final int loggedCarbs;
  final int loggedFat;
  final Micronutrients? loggedMicros;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const MealLogItem({
    this.id,
    required this.mealLogId,
    this.foodId,
    this.portionId,
    required this.amount,
    required this.loggedFoodName,
    required this.loggedCalories,
    required this.loggedProtein,
    required this.loggedCarbs,
    required this.loggedFat,
    this.loggedMicros,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;

  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${MealLogItemColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${MealLogItemColumns.mealLogId.value} INTEGER NOT NULL,
    ${MealLogItemColumns.foodId.value} INTEGER,
    ${MealLogItemColumns.portionId.value} INTEGER,
    ${MealLogItemColumns.amount.value} INTEGER NOT NULL,
    ${MealLogItemColumns.loggedFoodName.value} TEXT NOT NULL,
    ${MealLogItemColumns.loggedCalories.value} INTEGER NOT NULL,
    ${MealLogItemColumns.loggedProtein.value} INTEGER NOT NULL,
    ${MealLogItemColumns.loggedCarbs.value} INTEGER NOT NULL,
    ${MealLogItemColumns.loggedFat.value} INTEGER NOT NULL,
    ${MealLogItemColumns.loggedMicros.value} TEXT,
    ${MealLogItemColumns.createdAt.value} INTEGER NOT NULL,
    ${MealLogItemColumns.updatedAt.value} INTEGER NOT NULL,
    FOREIGN KEY (${MealLogItemColumns.mealLogId.value}) REFERENCES ${MealLog.table} (${MealLogColumns.id.value})
      ON DELETE CASCADE,
    FOREIGN KEY (${MealLogItemColumns.foodId.value}) REFERENCES ${Food.table} (${FoodColumns.id.value})
      ON DELETE SET NULL,
    FOREIGN KEY (${MealLogItemColumns.portionId.value}) REFERENCES ${FoodPortion.table} (${FoodPortionColumns.id.value})
      ON DELETE SET NULL
  );

  CREATE INDEX IF NOT EXISTS idx_meal_log_items_meal_created_id ON $_table (${MealLogItemColumns.mealLogId.value}, ${MealLogItemColumns.createdAt.value}, ${MealLogItemColumns.id.value});
  CREATE INDEX IF NOT EXISTS idx_meal_log_items_food_id ON $_table (${MealLogItemColumns.foodId.value});
  CREATE INDEX IF NOT EXISTS idx_meal_log_items_portion_id ON $_table (${MealLogItemColumns.portionId.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      MealLogItemColumns.id.value: id,
      MealLogItemColumns.mealLogId.value: mealLogId,
      MealLogItemColumns.foodId.value: foodId,
      MealLogItemColumns.portionId.value: portionId,
      MealLogItemColumns.amount.value: amount,
      MealLogItemColumns.loggedFoodName.value: loggedFoodName,
      MealLogItemColumns.loggedCalories.value: loggedCalories,
      MealLogItemColumns.loggedProtein.value: loggedProtein,
      MealLogItemColumns.loggedCarbs.value: loggedCarbs,
      MealLogItemColumns.loggedFat.value: loggedFat,
      MealLogItemColumns.loggedMicros.value: loggedMicros?.toJson(),
      MealLogItemColumns.createdAt.value: createdAt,
      MealLogItemColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      MealLogItemColumns.id.value: id,
      MealLogItemColumns.mealLogId.value: mealLogId,
      MealLogItemColumns.foodId.value: foodId,
      MealLogItemColumns.portionId.value: portionId,
      MealLogItemColumns.amount.value: amount,
      MealLogItemColumns.loggedFoodName.value: loggedFoodName,
      MealLogItemColumns.loggedCalories.value: loggedCalories,
      MealLogItemColumns.loggedProtein.value: loggedProtein,
      MealLogItemColumns.loggedCarbs.value: loggedCarbs,
      MealLogItemColumns.loggedFat.value: loggedFat,
      MealLogItemColumns.loggedMicros.value: loggedMicros?.toMap(),
      MealLogItemColumns.createdAt.value: createdAt,
      MealLogItemColumns.updatedAt.value: updatedAt,
    };
  }

  factory MealLogItem.fromMap(Map<String, Object?> map) {
    return MealLogItem(
      id: map[MealLogItemColumns.id.value] as int?,
      mealLogId: map[MealLogItemColumns.mealLogId.value] as int,
      foodId: map[MealLogItemColumns.foodId.value] as int?,
      portionId: map[MealLogItemColumns.portionId.value] as int?,
      amount: map[MealLogItemColumns.amount.value] as int,
      loggedFoodName: map[MealLogItemColumns.loggedFoodName.value] as String,
      loggedCalories: map[MealLogItemColumns.loggedCalories.value] as int,
      loggedProtein: map[MealLogItemColumns.loggedProtein.value] as int,
      loggedCarbs: map[MealLogItemColumns.loggedCarbs.value] as int,
      loggedFat: map[MealLogItemColumns.loggedFat.value] as int,
      loggedMicros: map[MealLogItemColumns.loggedMicros.value] != null
          ? Micronutrients.fromJson(
              map[MealLogItemColumns.loggedMicros.value] as String,
            )
          : null,
      createdAt: map[MealLogItemColumns.createdAt.value] as int,
      updatedAt: map[MealLogItemColumns.updatedAt.value] as int,
    );
  }

  factory MealLogItem.fromJson(Map<String, dynamic> json) {
    final rawMicros = json[MealLogItemColumns.loggedMicros.value];
    return MealLogItem(
      id: json[MealLogItemColumns.id.value] as int?,
      mealLogId: json[MealLogItemColumns.mealLogId.value] as int,
      foodId: json[MealLogItemColumns.foodId.value] as int?,
      portionId: json[MealLogItemColumns.portionId.value] as int?,
      amount: json[MealLogItemColumns.amount.value] as int,
      loggedFoodName: json[MealLogItemColumns.loggedFoodName.value] as String,
      loggedCalories: json[MealLogItemColumns.loggedCalories.value] as int,
      loggedProtein: json[MealLogItemColumns.loggedProtein.value] as int,
      loggedCarbs: json[MealLogItemColumns.loggedCarbs.value] as int,
      loggedFat: json[MealLogItemColumns.loggedFat.value] as int,
      loggedMicros: rawMicros == null
          ? null
          : rawMicros is Map<String, Object?>
          ? Micronutrients.fromMap(rawMicros)
          : Micronutrients.fromJson(rawMicros as String),
      createdAt: json[MealLogItemColumns.createdAt.value] as int,
      updatedAt: json[MealLogItemColumns.updatedAt.value] as int,
    );
  }

  factory MealLogItem.create({
    required int mealLogId,
    int? foodId,
    int? portionId,
    required int amount,
    required String loggedFoodName,
    required int loggedCalories,
    required int loggedProtein,
    required int loggedCarbs,
    required int loggedFat,
    Micronutrients? loggedMicros,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return MealLogItem(
      mealLogId: mealLogId,
      foodId: foodId,
      portionId: portionId,
      amount: amount,
      loggedFoodName: loggedFoodName,
      loggedCalories: loggedCalories,
      loggedProtein: loggedProtein,
      loggedCarbs: loggedCarbs,
      loggedFat: loggedFat,
      loggedMicros: loggedMicros,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  MealLogItem copyWith({
    Nullable<int>? id,
    int? mealLogId,
    Nullable<int>? foodId,
    Nullable<int>? portionId,
    int? amount,
    String? loggedFoodName,
    int? loggedCalories,
    int? loggedProtein,
    int? loggedCarbs,
    int? loggedFat,
    Nullable<Micronutrients>? loggedMicros,
    int? createdAt,
    int? updatedAt,
  }) {
    return MealLogItem(
      id: id != null ? id.value : this.id,
      mealLogId: mealLogId ?? this.mealLogId,
      foodId: foodId != null ? foodId.value : this.foodId,
      portionId: portionId != null ? portionId.value : this.portionId,
      amount: amount ?? this.amount,
      loggedFoodName: loggedFoodName ?? this.loggedFoodName,
      loggedCalories: loggedCalories ?? this.loggedCalories,
      loggedProtein: loggedProtein ?? this.loggedProtein,
      loggedCarbs: loggedCarbs ?? this.loggedCarbs,
      loggedFat: loggedFat ?? this.loggedFat,
      loggedMicros: loggedMicros != null
          ? loggedMicros.value
          : this.loggedMicros,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    mealLogId,
    foodId,
    portionId,
    amount,
    loggedFoodName,
    loggedCalories,
    loggedProtein,
    loggedCarbs,
    loggedFat,
    loggedMicros,
    createdAt,
    updatedAt,
  ];
}
