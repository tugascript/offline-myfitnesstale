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
import '../../../models/sqlite/backup_config_model.dart';
import '../../../utils/dates.dart';
import '../../../utils/enums.dart';
import '../inputs/backup_config_input.dart';
import 'backup_record_dto.dart';

final class BackupConfigDto extends Equatable {
  final int? id;
  final BackupProvider provider;
  final BackupSchedule schedule;
  final bool backupsOn;
  final bool encrypted;
  final bool wifiOnly;
  final String? destinationUri;
  final String? destinationLabel;
  final String? lastError;
  final BackupErrorCode? lastErrorCode;
  final DateTime? lastErrorAt;
  final BackupRecordDto? lastCompletedBackup;
  final bool hasStoredPasskey;

  const BackupConfigDto({
    this.id,
    required this.provider,
    required this.schedule,
    required this.backupsOn,
    required this.encrypted,
    this.wifiOnly = true,
    this.destinationUri,
    this.destinationLabel,
    this.lastError,
    this.lastErrorCode,
    this.lastErrorAt,
    this.lastCompletedBackup,
    this.hasStoredPasskey = false,
  });

  factory BackupConfigDto.initial({required bool isIos}) {
    return BackupConfigDto(
      provider: BackupProvider.defaultForIos(isIos),
      schedule: BackupSchedule.daily,
      backupsOn: false,
      encrypted: false,
      wifiOnly: true,
    );
  }

  factory BackupConfigDto.fromModel(
    BackupConfig model, {
    BackupRecordDto? lastCompletedBackup,
    bool hasStoredPasskey = false,
  }) {
    return BackupConfigDto(
      id: model.id,
      provider: model.provider,
      schedule: model.schedule,
      backupsOn: model.backupsOn,
      encrypted: model.encrypted,
      wifiOnly: model.wifiOnly,
      destinationUri: model.destinationUri,
      destinationLabel: model.destinationLabel,
      lastError: model.lastError,
      lastErrorCode: model.lastErrorCode,
      lastErrorAt: model.lastErrorAt != null
          ? DateUtilities.fromUtcUnix(model.lastErrorAt!)
          : null,
      lastCompletedBackup: lastCompletedBackup,
      hasStoredPasskey: hasStoredPasskey,
    );
  }

  BackupConfigDto copyWith({
    Nullable<int?>? id,
    BackupProvider? provider,
    BackupSchedule? schedule,
    bool? backupsOn,
    bool? encrypted,
    bool? wifiOnly,
    Nullable<String?>? destinationUri,
    Nullable<String?>? destinationLabel,
    Nullable<String?>? lastError,
    Nullable<BackupErrorCode?>? lastErrorCode,
    Nullable<DateTime?>? lastErrorAt,
    Nullable<BackupRecordDto?>? lastCompletedBackup,
    bool? hasStoredPasskey,
  }) {
    return BackupConfigDto(
      id: id != null ? id.value : this.id,
      provider: provider ?? this.provider,
      schedule: schedule ?? this.schedule,
      backupsOn: backupsOn ?? this.backupsOn,
      encrypted: encrypted ?? this.encrypted,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      destinationUri: destinationUri != null
          ? destinationUri.value
          : this.destinationUri,
      destinationLabel: destinationLabel != null
          ? destinationLabel.value
          : this.destinationLabel,
      lastError: lastError != null ? lastError.value : this.lastError,
      lastErrorCode: lastErrorCode != null
          ? lastErrorCode.value
          : this.lastErrorCode,
      lastErrorAt: lastErrorAt != null ? lastErrorAt.value : this.lastErrorAt,
      lastCompletedBackup: lastCompletedBackup != null
          ? lastCompletedBackup.value
          : this.lastCompletedBackup,
      hasStoredPasskey: hasStoredPasskey ?? this.hasStoredPasskey,
    );
  }

  BackupConfigInput toInput({
    BackupProvider? provider,
    BackupSchedule? schedule,
    bool? backupsOn,
    bool? encrypted,
    bool? wifiOnly,
    String? destinationUri,
    String? destinationLabel,
    bool clearDestination = false,
    String? passkey,
  }) => BackupConfigInput(
    provider: provider ?? this.provider,
    schedule: schedule ?? this.schedule,
    backupsOn: backupsOn ?? this.backupsOn,
    encrypted: encrypted ?? this.encrypted,
    wifiOnly: wifiOnly ?? this.wifiOnly,
    destinationUri: clearDestination
        ? null
        : (destinationUri ?? this.destinationUri),
    destinationLabel: clearDestination
        ? null
        : (destinationLabel ?? this.destinationLabel),
    passkey: passkey,
  );

  @override
  List<Object?> get props => [
    id,
    provider,
    schedule,
    backupsOn,
    encrypted,
    wifiOnly,
    destinationUri,
    destinationLabel,
    lastError,
    lastErrorCode,
    lastErrorAt,
    lastCompletedBackup,
    hasStoredPasskey,
  ];
}
