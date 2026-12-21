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

const String _table = 'equipment';

enum EquipmentColumns with Columns {
  id("id"),
  name("name"),
  picture("picture"),
  rarity("rarity"),
  isFavorite("is_favorite"),
  createdBy("created_by"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const EquipmentColumns(this.value);
}

final class Equipment extends Equatable implements Model {
  @override
  final int? id;
  final String name;
  final PictureData? picture;
  final EquipmentRarity rarity;
  final bool isFavorite;
  final CreatedBy createdBy;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const Equipment({
    this.id,
    required this.name,
    this.picture,
    required this.rarity,
    required this.isFavorite,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${EquipmentColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${EquipmentColumns.name.value} TEXT NOT NULL,
    ${EquipmentColumns.picture.value} TEXT,
    ${EquipmentColumns.rarity.value} TEXT NOT NULL DEFAULT '${EquipmentRarity.common.value}',
    ${EquipmentColumns.isFavorite.value} INTEGER NOT NULL,
    ${EquipmentColumns.createdBy.value} TEXT NOT NULL,
    ${EquipmentColumns.createdAt.value} INTEGER NOT NULL,
    ${EquipmentColumns.updatedAt.value} INTEGER NOT NULL
  );
  
  CREATE INDEX IF NOT EXISTS idx_equipments_name_nocase ON $_table (${EquipmentColumns.name.value} COLLATE NOCASE);
  CREATE UNIQUE INDEX IF NOT EXISTS idx_equipment_name_id ON $_table (${EquipmentColumns.name.value});
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      EquipmentColumns.id.value: id,
      EquipmentColumns.name.value: name,
      EquipmentColumns.picture.value: picture?.toJson(),
      EquipmentColumns.isFavorite.value: isFavorite ? 1 : 0,
      EquipmentColumns.rarity.value: rarity.value,
      EquipmentColumns.createdBy.value: createdBy.value,
      EquipmentColumns.createdAt.value: createdAt,
      EquipmentColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      EquipmentColumns.id.value: id,
      EquipmentColumns.name.value: name,
      EquipmentColumns.picture.value: picture?.toMap(),
      EquipmentColumns.isFavorite.value: isFavorite,
      EquipmentColumns.rarity.value: rarity.value,
      EquipmentColumns.createdBy.value: createdBy.value,
      EquipmentColumns.createdAt.value: createdAt,
      EquipmentColumns.updatedAt.value: updatedAt,
    };
  }

  factory Equipment.fromMap(Map<String, Object?> map) {
    return Equipment(
      id: map[EquipmentColumns.id.value] as int?,
      name: map[EquipmentColumns.name.value] as String,
      picture: map[EquipmentColumns.picture.value] != null
          ? PictureData.fromJson(map[EquipmentColumns.picture.value] as String)
          : null,
      isFavorite: map[EquipmentColumns.isFavorite.value] as int == 1,
      rarity: EquipmentRarity.fromValue(
        map[EquipmentColumns.rarity.value] as String,
      ),
      createdBy: CreatedBy.fromValue(
        map[EquipmentColumns.createdBy.value] as String,
      ),
      createdAt: map[EquipmentColumns.createdAt.value] as int,
      updatedAt: map[EquipmentColumns.updatedAt.value] as int,
    );
  }

  factory Equipment.fromJson(Map<String, dynamic> json) {
    final rawPicture = json[EquipmentColumns.picture.value];
    final rawIsFavorite = json[EquipmentColumns.isFavorite.value];
    return Equipment(
      id: json[EquipmentColumns.id.value] as int?,
      name: json[EquipmentColumns.name.value] as String,
      picture: rawPicture == null
          ? null
          : rawPicture is Map<String, dynamic>
          ? PictureData.fromMap(rawPicture)
          : PictureData.fromJson(rawPicture as String),
      isFavorite: rawIsFavorite is bool
          ? rawIsFavorite
          : rawIsFavorite as int == 1,
      rarity: EquipmentRarity.fromValue(
        json[EquipmentColumns.rarity.value] as String,
      ),
      createdBy: CreatedBy.fromValue(
        json[EquipmentColumns.createdBy.value] as String,
      ),
      createdAt: json[EquipmentColumns.createdAt.value] as int,
      updatedAt: json[EquipmentColumns.updatedAt.value] as int,
    );
  }

  factory Equipment.create({
    required String name,
    PictureData? picture,
    bool isFavorite = false,
    CreatedBy createdBy = CreatedBy.user,
    EquipmentRarity rarity = EquipmentRarity.common,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return Equipment(
      name: name,
      picture: picture,
      isFavorite: isFavorite,
      rarity: rarity,
      createdBy: createdBy,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Equipment copyWith({
    Nullable<int>? id,
    String? name,
    Nullable<PictureData>? picture,
    bool? isFavorite,
    CreatedBy? createdBy,
    EquipmentRarity? rarity,
    int? createdAt,
    int? updatedAt,
  }) {
    return Equipment(
      id: id != null ? id.value : this.id,
      name: name ?? this.name,
      picture: picture != null ? picture.value : this.picture,
      isFavorite: isFavorite ?? this.isFavorite,
      createdBy: createdBy ?? this.createdBy,
      rarity: rarity ?? this.rarity,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() {
    return 'Equipment{id: $id, name: $name, picture: $picture, isFavorite: $isFavorite, createdBy: $createdBy, rarity: $rarity, createdAt: $createdAt, updatedAt: $updatedAt}';
  }

  @override
  List<Object?> get props => [
    id,
    name,
    picture,
    isFavorite,
    createdBy,
    rarity,
    createdAt,
    updatedAt,
  ];
}
