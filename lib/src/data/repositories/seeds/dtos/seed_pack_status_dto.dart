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

import '../../../../utils/nullable.dart';
import '../../../utils/enums.dart';
import '../../core/dtos/dto.dart';

final class SeedPackStatusDto extends Equatable implements Dto {
  final SeedPack pack;
  final int latestVersion;
  final int? installedVersion;
  final SeedSource? source;
  final int? installedAt;

  const SeedPackStatusDto({
    required this.pack,
    required this.latestVersion,
    this.installedVersion,
    this.source,
    this.installedAt,
  });

  bool get isInstalled => installedVersion != null;

  bool get hasUpdate =>
      installedVersion != null && installedVersion! < latestVersion;

  bool get isUpToDate =>
      installedVersion != null && installedVersion! >= latestVersion;

  @override
  SeedPackStatusDto copyWith({
    SeedPack? pack,
    int? latestVersion,
    Nullable<int>? installedVersion,
    Nullable<SeedSource>? source,
    Nullable<int>? installedAt,
  }) {
    return SeedPackStatusDto(
      pack: pack ?? this.pack,
      latestVersion: latestVersion ?? this.latestVersion,
      installedVersion: installedVersion != null
          ? installedVersion.value
          : this.installedVersion,
      source: source != null ? source.value : this.source,
      installedAt: installedAt != null ? installedAt.value : this.installedAt,
    );
  }

  @override
  List<Object?> get props => [
    pack,
    latestVersion,
    installedVersion,
    source,
    installedAt,
  ];
}
