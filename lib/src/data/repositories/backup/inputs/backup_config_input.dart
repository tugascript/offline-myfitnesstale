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

final class BackupConfigInput extends Equatable {
  final BackupProvider provider;
  final BackupSchedule schedule;
  final bool backupsOn;
  final bool encrypted;
  final bool wifiOnly;
  final String? destinationUri;
  final String? destinationLabel;
  final String? passkey;

  const BackupConfigInput({
    required this.provider,
    required this.schedule,
    required this.backupsOn,
    required this.encrypted,
    this.wifiOnly = true,
    this.destinationUri,
    this.destinationLabel,
    this.passkey,
  });

  @override
  List<Object?> get props => [
    provider,
    schedule,
    backupsOn,
    encrypted,
    wifiOnly,
    destinationUri,
    destinationLabel,
    passkey,
  ];
}
