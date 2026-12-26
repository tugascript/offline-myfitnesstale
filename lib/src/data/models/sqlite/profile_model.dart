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

import '../../utils/dates.dart';
import '../../utils/enums.dart';
import 'model.dart';

const String _table = 'profiles';

enum ProfileColumns with Columns {
  id("id"),
  name("name"),
  height("height"),
  gender("gender"),
  birthdate("birthdate"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const ProfileColumns(this.value);
}

final class Profile extends Equatable implements Model {
  @override
  final int? id;
  final String name;
  final int height;
  final Gender gender;
  final int birthdate;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const Profile({
    this.id,
    required this.name,
    required this.height,
    required this.gender,
    required this.birthdate,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
  CREATE TABLE IF NOT EXISTS $_table (
    ${ProfileColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
    ${ProfileColumns.name.value} TEXT NOT NULL,
    ${ProfileColumns.height.value} INTEGER NOT NULL,
    ${ProfileColumns.gender.value} TEXT NOT NULL,
    ${ProfileColumns.birthdate.value} INTEGER NOT NULL,
    ${ProfileColumns.createdAt.value} INTEGER NOT NULL,
    ${ProfileColumns.updatedAt.value} INTEGER NOT NULL
  );
  ''';

  @override
  Map<String, Object?> toMap() {
    return {
      ProfileColumns.id.value: id,
      ProfileColumns.name.value: name,
      ProfileColumns.height.value: height,
      ProfileColumns.gender.value: gender.value,
      ProfileColumns.birthdate.value: birthdate,
      ProfileColumns.createdAt.value: createdAt,
      ProfileColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() => toMap();

  factory Profile.fromMap(Map<String, Object?> map) {
    return Profile(
      id: map[ProfileColumns.id.value] as int?,
      name: map[ProfileColumns.name.value] as String,
      height: map[ProfileColumns.height.value] as int,
      gender: Gender.fromValue(map[ProfileColumns.gender.value]! as String),
      birthdate: map[ProfileColumns.birthdate.value] as int,
      createdAt: map[ProfileColumns.createdAt.value] as int,
      updatedAt: map[ProfileColumns.updatedAt.value] as int,
    );
  }

  factory Profile.fromJson(Map<String, dynamic> json) => Profile.fromMap(json);

  factory Profile.create({
    required String name,
    required int height,
    required Gender gender,
    required DateTime birthdate,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return Profile(
      name: name,
      height: height,
      gender: gender,
      birthdate: DateUtilities.getNumericDate(birthdate),
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Profile copyWith({
    int? id,
    String? name,
    int? height,
    Gender? gender,
    int? birthdate,
    int? createdAt,
    int? updatedAt,
  }) {
    return Profile(
      id: id ?? this.id,
      name: name ?? this.name,
      height: height ?? this.height,
      gender: gender ?? this.gender,
      birthdate: birthdate ?? this.birthdate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    height,
    birthdate,
    gender,
    createdAt,
    updatedAt,
  ];

  @override
  String toString() {
    return 'Profile{id: $id, name: $name, height: $height, birthdate: $birthdate, gender: $gender, createdAt: $createdAt, updatedAt: $updatedAt}';
  }
}
