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

import '../../../utils/enums.dart';
import '../../core/inputs/input.dart';

final class OnboardingInput extends Equatable implements Input {
  final Units units;
  final ThemeType theme;
  final String name;
  final int height;
  final Gender gender;
  final DateTime birthday;
  final Set<SeedPack> seedPacks;
  final bool notificationsOn;

  const OnboardingInput({
    required this.units,
    required this.theme,
    required this.name,
    required this.height,
    required this.gender,
    required this.birthday,
    this.seedPacks = SeedPack.all,
    required this.notificationsOn,
  });

  @override
  List<Object?> get props => [
    units,
    theme,
    name,
    height,
    gender,
    birthday,
    seedPacks,
    notificationsOn,
  ];
}
