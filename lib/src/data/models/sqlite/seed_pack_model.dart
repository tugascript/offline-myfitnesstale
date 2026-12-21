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
import 'model.dart';

const String _table = 'seed_packs';

enum SeedPackColumns with Columns {
  id("id"),
  packKey("pack_key"),
  version("version"),
  source("source"),
  installedAt("installed_at"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const SeedPackColumns(this.value);
}

final class SeedPackRecord extends Equatable implements Model {
  @override
  final int? id;
  final SeedPack packKey;
  final int version;
  final SeedSource source;
  final int installedAt;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const SeedPackRecord({
    this.id,
    required this.packKey,
    required this.version,
    this.source = SeedSource.localJson,
    required this.installedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;

  static final String tableCreate =
      """
  CREATE TABLE IF NOT EXISTS $_table (
    ${SeedPackColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${SeedPackColumns.packKey.value} TEXT NOT NULL UNIQUE,
    ${SeedPackColumns.version.value} INTEGER NOT NULL CHECK (${SeedPackColumns.version.value} >= 1),
    ${SeedPackColumns.source.value} TEXT NOT NULL DEFAULT '${SeedSource.localJson.value}' CHECK (${SeedPackColumns.source.value} IN ('${SeedSource.localJson.value}')),
    ${SeedPackColumns.installedAt.value} INTEGER NOT NULL,
    ${SeedPackColumns.createdAt.value} INTEGER NOT NULL,
    ${SeedPackColumns.updatedAt.value} INTEGER NOT NULL
  );
  """;

  @override
  Map<String, Object?> toMap() {
    return {
      SeedPackColumns.id.value: id,
      SeedPackColumns.packKey.value: packKey.value,
      SeedPackColumns.version.value: version,
      SeedPackColumns.source.value: source.value,
      SeedPackColumns.installedAt.value: installedAt,
      SeedPackColumns.createdAt.value: createdAt,
      SeedPackColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory SeedPackRecord.fromMap(Map<String, Object?> map) {
    final version = map[SeedPackColumns.version.value]! as int;
    if (version < 1) {
      throw ArgumentError.value(
        version,
        'version',
        'Seed pack version must be >= 1',
      );
    }
    final hasSourceKey = map.containsKey(SeedPackColumns.source.value);
    final rawSource = map[SeedPackColumns.source.value];
    if (hasSourceKey && rawSource is! String) {
      throw ArgumentError.value(
        rawSource,
        'source',
        'Seed pack source must be a non-null string',
      );
    }
    return SeedPackRecord(
      id: map[SeedPackColumns.id.value] as int?,
      packKey: SeedPack.fromValue(
        map[SeedPackColumns.packKey.value]! as String,
      ),
      version: version,
      source: hasSourceKey
          ? SeedSource.fromValue(rawSource as String)
          : SeedSource.localJson,
      installedAt: map[SeedPackColumns.installedAt.value]! as int,
      createdAt: map[SeedPackColumns.createdAt.value]! as int,
      updatedAt: map[SeedPackColumns.updatedAt.value]! as int,
    );
  }

  factory SeedPackRecord.fromJson(Map<String, dynamic> json) =>
      SeedPackRecord.fromMap(json);

  factory SeedPackRecord.create({
    required SeedPack packKey,
    required int version,
    SeedSource source = SeedSource.localJson,
    int? installedAt,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return SeedPackRecord(
      packKey: packKey,
      version: version,
      source: source,
      installedAt: installedAt ?? now,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  SeedPackRecord copyWith({
    Nullable<int>? id,
    SeedPack? packKey,
    int? version,
    SeedSource? source,
    int? installedAt,
    int? createdAt,
    int? updatedAt,
  }) {
    return SeedPackRecord(
      id: id != null ? id.value : this.id,
      packKey: packKey ?? this.packKey,
      version: version ?? this.version,
      source: source ?? this.source,
      installedAt: installedAt ?? this.installedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    packKey,
    version,
    source,
    installedAt,
    createdAt,
    updatedAt,
  ];
}
