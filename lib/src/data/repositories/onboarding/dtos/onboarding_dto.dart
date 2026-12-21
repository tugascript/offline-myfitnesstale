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

import '../../core/dtos/dto.dart';
import '../../profile/dtos/profile_dto.dart';
import '../../profile/dtos/reminders_config_dto.dart';
import '../../profile/dtos/system_dto.dart';
import '../../seeds/dtos/seed_pack_status_dto.dart';

final class OnboardingDto extends Equatable implements Dto {
  final ProfileDto profile;
  final SystemDto system;
  final RemindersConfigDto remindersConfig;
  final List<SeedPackStatusDto> seedPackStatuses;

  const OnboardingDto({
    required this.profile,
    required this.system,
    required this.remindersConfig,
    this.seedPackStatuses = const [],
  });

  @override
  OnboardingDto copyWith({
    ProfileDto? profile,
    SystemDto? system,
    RemindersConfigDto? remindersConfig,
    List<SeedPackStatusDto>? seedPackStatuses,
  }) {
    return OnboardingDto(
      profile: profile ?? this.profile,
      system: system ?? this.system,
      remindersConfig: remindersConfig ?? this.remindersConfig,
      seedPackStatuses: seedPackStatuses ?? this.seedPackStatuses,
    );
  }

  @override
  List<Object?> get props => [
    profile,
    system,
    remindersConfig,
    seedPackStatuses,
  ];
}
