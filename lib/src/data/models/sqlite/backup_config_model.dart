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

const String _table = 'backup_configs';

enum BackupConfigColumns with Columns {
  id("id"),
  provider("provider"),
  schedule("schedule"),
  backupsOn("backups_on"),
  encrypted("encrypted"),
  wifiOnly("wifi_only"),
  destinationUri("destination_uri"),
  destinationLabel("destination_label"),
  lastError("last_error"),
  lastErrorCode("last_error_code"),
  lastErrorAt("last_error_at"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const BackupConfigColumns(this.value);
}

final class BackupConfig extends Equatable implements Model {
  @override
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
  final int? lastErrorAt;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const BackupConfig({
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
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
    CREATE TABLE IF NOT EXISTS $_table (
      ${BackupConfigColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
      ${BackupConfigColumns.provider.value} TEXT NOT NULL,
      ${BackupConfigColumns.schedule.value} TEXT NOT NULL,
      ${BackupConfigColumns.backupsOn.value} INTEGER NOT NULL DEFAULT 0,
      ${BackupConfigColumns.encrypted.value} INTEGER NOT NULL DEFAULT 0,
      ${BackupConfigColumns.wifiOnly.value} INTEGER NOT NULL DEFAULT 1,
      ${BackupConfigColumns.destinationUri.value} TEXT,
      ${BackupConfigColumns.destinationLabel.value} TEXT,
      ${BackupConfigColumns.lastError.value} TEXT,
      ${BackupConfigColumns.lastErrorCode.value} TEXT,
      ${BackupConfigColumns.lastErrorAt.value} INTEGER,
      ${BackupConfigColumns.createdAt.value} INTEGER NOT NULL,
      ${BackupConfigColumns.updatedAt.value} INTEGER NOT NULL
    );
    ''';

  @override
  Map<String, Object?> toMap() {
    return {
      BackupConfigColumns.id.value: id,
      BackupConfigColumns.provider.value: provider.value,
      BackupConfigColumns.schedule.value: schedule.value,
      BackupConfigColumns.backupsOn.value: backupsOn ? 1 : 0,
      BackupConfigColumns.encrypted.value: encrypted ? 1 : 0,
      BackupConfigColumns.wifiOnly.value: wifiOnly ? 1 : 0,
      BackupConfigColumns.destinationUri.value: destinationUri,
      BackupConfigColumns.destinationLabel.value: destinationLabel,
      BackupConfigColumns.lastError.value: lastError,
      BackupConfigColumns.lastErrorCode.value: lastErrorCode?.value,
      BackupConfigColumns.lastErrorAt.value: lastErrorAt,
      BackupConfigColumns.createdAt.value: createdAt,
      BackupConfigColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      BackupConfigColumns.id.value: id,
      BackupConfigColumns.provider.value: provider.value,
      BackupConfigColumns.schedule.value: schedule.value,
      BackupConfigColumns.backupsOn.value: backupsOn,
      BackupConfigColumns.encrypted.value: encrypted,
      BackupConfigColumns.wifiOnly.value: wifiOnly,
      BackupConfigColumns.destinationUri.value: destinationUri,
      BackupConfigColumns.destinationLabel.value: destinationLabel,
      BackupConfigColumns.lastError.value: lastError,
      BackupConfigColumns.lastErrorCode.value: lastErrorCode?.value,
      BackupConfigColumns.lastErrorAt.value: lastErrorAt,
      BackupConfigColumns.createdAt.value: createdAt,
      BackupConfigColumns.updatedAt.value: updatedAt,
    };
  }

  factory BackupConfig.fromMap(Map<String, Object?> map) {
    final rawWifiOnly = map[BackupConfigColumns.wifiOnly.value];
    return BackupConfig(
      id: map[BackupConfigColumns.id.value] as int?,
      provider: BackupProvider.fromValue(
        map[BackupConfigColumns.provider.value]! as String,
      ),
      schedule: BackupSchedule.fromValue(
        map[BackupConfigColumns.schedule.value]! as String,
      ),
      backupsOn: map[BackupConfigColumns.backupsOn.value]! as int == 1,
      encrypted: map[BackupConfigColumns.encrypted.value]! as int == 1,
      wifiOnly: rawWifiOnly == null ? true : rawWifiOnly as int == 1,
      destinationUri: map[BackupConfigColumns.destinationUri.value] as String?,
      destinationLabel:
          map[BackupConfigColumns.destinationLabel.value] as String?,
      lastError: map[BackupConfigColumns.lastError.value] as String?,
      lastErrorCode: BackupErrorCode.tryFromValue(
        map[BackupConfigColumns.lastErrorCode.value] as String?,
      ),
      lastErrorAt: map[BackupConfigColumns.lastErrorAt.value] as int?,
      createdAt: map[BackupConfigColumns.createdAt.value]! as int,
      updatedAt: map[BackupConfigColumns.updatedAt.value]! as int,
    );
  }

  factory BackupConfig.fromJson(Map<String, dynamic> json) {
    final rawBackupsOn = json[BackupConfigColumns.backupsOn.value];
    final rawEncrypted = json[BackupConfigColumns.encrypted.value];
    final rawWifiOnly = json[BackupConfigColumns.wifiOnly.value];
    return BackupConfig(
      id: json[BackupConfigColumns.id.value] as int?,
      provider: BackupProvider.fromValue(
        json[BackupConfigColumns.provider.value] as String,
      ),
      schedule: BackupSchedule.fromValue(
        json[BackupConfigColumns.schedule.value] as String,
      ),
      backupsOn: rawBackupsOn is bool ? rawBackupsOn : rawBackupsOn as int == 1,
      encrypted: rawEncrypted is bool ? rawEncrypted : rawEncrypted as int == 1,
      wifiOnly: rawWifiOnly == null
          ? true
          : (rawWifiOnly is bool ? rawWifiOnly : rawWifiOnly as int == 1),
      destinationUri: json[BackupConfigColumns.destinationUri.value] as String?,
      destinationLabel:
          json[BackupConfigColumns.destinationLabel.value] as String?,
      lastError: json[BackupConfigColumns.lastError.value] as String?,
      lastErrorCode: BackupErrorCode.tryFromValue(
        json[BackupConfigColumns.lastErrorCode.value] as String?,
      ),
      lastErrorAt: json[BackupConfigColumns.lastErrorAt.value] as int?,
      createdAt: json[BackupConfigColumns.createdAt.value] as int,
      updatedAt: json[BackupConfigColumns.updatedAt.value] as int,
    );
  }

  factory BackupConfig.create({
    required BackupProvider provider,
    required BackupSchedule schedule,
    required bool encrypted,
    required bool backupsOn,
    bool wifiOnly = true,
    String? destinationUri,
    String? destinationLabel,
    String? lastError,
    BackupErrorCode? lastErrorCode,
    int? lastErrorAt,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return BackupConfig(
      provider: provider,
      schedule: schedule,
      encrypted: encrypted,
      backupsOn: backupsOn,
      wifiOnly: wifiOnly,
      destinationUri: destinationUri,
      destinationLabel: destinationLabel,
      lastError: lastError,
      lastErrorCode: lastErrorCode,
      lastErrorAt: lastErrorAt,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  BackupConfig copyWith({
    int? id,
    BackupProvider? provider,
    BackupSchedule? schedule,
    bool? encrypted,
    bool? backupsOn,
    bool? wifiOnly,
    Nullable<String?>? destinationUri,
    Nullable<String?>? destinationLabel,
    Nullable<String?>? lastError,
    Nullable<BackupErrorCode?>? lastErrorCode,
    Nullable<int?>? lastErrorAt,
    int? createdAt,
    int? updatedAt,
  }) {
    return BackupConfig(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      schedule: schedule ?? this.schedule,
      encrypted: encrypted ?? this.encrypted,
      backupsOn: backupsOn ?? this.backupsOn,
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
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    provider,
    schedule,
    encrypted,
    backupsOn,
    wifiOnly,
    destinationUri,
    destinationLabel,
    lastError,
    lastErrorCode,
    lastErrorAt,
    createdAt,
    updatedAt,
  ];
}
