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
import 'seed_json_helpers.dart';

final class EquipmentSeedData extends Equatable {
  final String name;
  final EquipmentRarity rarity;

  const EquipmentSeedData({required this.name, required this.rarity});

  factory EquipmentSeedData.fromJson(Map<String, dynamic> json) {
    return EquipmentSeedData(
      name: json['name'] as String,
      rarity: parseStrictEnum(
        EquipmentRarity.values,
        json['rarity'],
        'rarity',
        (v) => v.value,
      ),
    );
  }

  @override
  List<Object?> get props => [name, rarity];
}

final class EquipmentSeedBundle extends Equatable {
  final int version;
  final List<EquipmentSeedData> items;

  const EquipmentSeedBundle({required this.version, required this.items});

  factory EquipmentSeedBundle.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>;
    return EquipmentSeedBundle(
      version: parsePositiveVersion(json),
      items: List.unmodifiable(
        rawItems.map(
          (item) => EquipmentSeedData.fromJson(item as Map<String, dynamic>),
        ),
      ),
    );
  }

  @override
  List<Object?> get props => [version, items];
}
