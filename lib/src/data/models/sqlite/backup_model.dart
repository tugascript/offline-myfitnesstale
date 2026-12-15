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
import 'backup_config_model.dart';
import 'backup_passkeys_model.dart';
import 'model.dart';

const String _table = 'backups';

enum BackupColumns with Columns {
  id("id"),
  provider("provider"),
  status("status"),
  startedAt("started_at"),
  finishedAt("finished_at"),
  path("path"),
  encrypted("encrypted"),
  schemaVersion("schema_version"),
  sizeBytes("size_bytes"),
  remoteFileId("remote_file_id"),
  errorMessage("error_message"),
  backupConfigId("backup_config_id"),
  backupPasskeyId("backup_passkey_id"),
  createdAt("created_at"),
  updatedAt("updated_at");

  @override
  final String value;

  const BackupColumns(this.value);
}

final class Backup extends Equatable implements Model {
  @override
  final int? id;
  final BackupProvider provider;
  final BackupRunStatus status;
  final int startedAt;
  final int? finishedAt;
  final String path;
  final bool encrypted;
  final int schemaVersion;
  final int? sizeBytes;
  final String? remoteFileId;
  final String? errorMessage;
  final int? backupConfigId;
  final int? backupPasskeyId;
  @override
  final int createdAt;
  @override
  final int updatedAt;

  const Backup({
    this.id,
    required this.provider,
    this.status = BackupRunStatus.inProgress,
    required this.startedAt,
    this.finishedAt,
    required this.path,
    required this.encrypted,
    required this.schemaVersion,
    this.sizeBytes,
    this.remoteFileId,
    this.errorMessage,
    this.backupConfigId,
    this.backupPasskeyId,
    required this.createdAt,
    required this.updatedAt,
  });

  static const String table = _table;
  static final String tableCreate =
      '''
    CREATE TABLE IF NOT EXISTS $_table (
      ${BackupColumns.id.value} INTEGER PRIMARY KEY AUTOINCREMENT,
      ${BackupColumns.provider.value} TEXT NOT NULL,
      ${BackupColumns.status.value} TEXT NOT NULL DEFAULT 'in_progress',
      ${BackupColumns.startedAt.value} INTEGER NOT NULL,
      ${BackupColumns.finishedAt.value} INTEGER,
      ${BackupColumns.path.value} TEXT NOT NULL,
      ${BackupColumns.encrypted.value} INTEGER NOT NULL DEFAULT 0,
      ${BackupColumns.schemaVersion.value} INTEGER NOT NULL,
      ${BackupColumns.sizeBytes.value} INTEGER,
      ${BackupColumns.remoteFileId.value} TEXT,
      ${BackupColumns.errorMessage.value} TEXT,
      ${BackupColumns.backupConfigId.value} INTEGER,
      ${BackupColumns.backupPasskeyId.value} INTEGER,
      ${BackupColumns.createdAt.value} INTEGER NOT NULL,
      ${BackupColumns.updatedAt.value} INTEGER NOT NULL,
      FOREIGN KEY (${BackupColumns.backupConfigId.value}) REFERENCES ${BackupConfig.table} (${BackupConfigColumns.id.value})
        ON DELETE SET NULL,
      FOREIGN KEY (${BackupColumns.backupPasskeyId.value}) REFERENCES ${BackupPasskeys.table} (${BackupPasskeysColumns.id.value})
        ON DELETE SET NULL
    );

    CREATE INDEX IF NOT EXISTS idx_backups_provider ON $_table (${BackupColumns.provider.value});
    CREATE INDEX IF NOT EXISTS idx_backups_status_finished_at ON $_table (${BackupColumns.status.value}, ${BackupColumns.finishedAt.value} DESC);
    CREATE INDEX IF NOT EXISTS idx_backups_started_at ON $_table (${BackupColumns.startedAt.value});
    CREATE INDEX IF NOT EXISTS idx_backups_backup_config_id ON $_table (${BackupColumns.backupConfigId.value});
    CREATE INDEX IF NOT EXISTS idx_backups_backup_passkey_id ON $_table (${BackupColumns.backupPasskeyId.value});
    ''';

  @override
  Map<String, Object?> toMap() {
    return {
      BackupColumns.id.value: id,
      BackupColumns.provider.value: provider.value,
      BackupColumns.status.value: status.value,
      BackupColumns.startedAt.value: startedAt,
      BackupColumns.finishedAt.value: finishedAt,
      BackupColumns.path.value: path,
      BackupColumns.encrypted.value: encrypted ? 1 : 0,
      BackupColumns.schemaVersion.value: schemaVersion,
      BackupColumns.sizeBytes.value: sizeBytes,
      BackupColumns.remoteFileId.value: remoteFileId,
      BackupColumns.errorMessage.value: errorMessage,
      BackupColumns.backupConfigId.value: backupConfigId,
      BackupColumns.backupPasskeyId.value: backupPasskeyId,
      BackupColumns.createdAt.value: createdAt,
      BackupColumns.updatedAt.value: updatedAt,
    };
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      BackupColumns.id.value: id,
      BackupColumns.provider.value: provider.value,
      BackupColumns.status.value: status.value,
      BackupColumns.startedAt.value: startedAt,
      BackupColumns.finishedAt.value: finishedAt,
      BackupColumns.path.value: path,
      BackupColumns.encrypted.value: encrypted,
      BackupColumns.schemaVersion.value: schemaVersion,
      BackupColumns.sizeBytes.value: sizeBytes,
      BackupColumns.remoteFileId.value: remoteFileId,
      BackupColumns.errorMessage.value: errorMessage,
      BackupColumns.backupConfigId.value: backupConfigId,
      BackupColumns.backupPasskeyId.value: backupPasskeyId,
      BackupColumns.createdAt.value: createdAt,
      BackupColumns.updatedAt.value: updatedAt,
    };
  }

  factory Backup.fromMap(Map<String, Object?> map) {
    final rawStatus = map[BackupColumns.status.value] as String?;
    return Backup(
      id: map[BackupColumns.id.value] as int?,
      provider: BackupProvider.fromValue(
        map[BackupColumns.provider.value]! as String,
      ),
      status: rawStatus != null
          ? BackupRunStatus.fromValue(rawStatus)
          : BackupRunStatus.inProgress,
      startedAt: map[BackupColumns.startedAt.value]! as int,
      finishedAt: map[BackupColumns.finishedAt.value] as int?,
      path: map[BackupColumns.path.value]! as String,
      encrypted: map[BackupColumns.encrypted.value]! as int == 1,
      schemaVersion: map[BackupColumns.schemaVersion.value]! as int,
      sizeBytes: map[BackupColumns.sizeBytes.value] as int?,
      remoteFileId: map[BackupColumns.remoteFileId.value] as String?,
      errorMessage: map[BackupColumns.errorMessage.value] as String?,
      backupConfigId: map[BackupColumns.backupConfigId.value] as int?,
      backupPasskeyId: map[BackupColumns.backupPasskeyId.value] as int?,
      createdAt: map[BackupColumns.createdAt.value]! as int,
      updatedAt: map[BackupColumns.updatedAt.value]! as int,
    );
  }

  factory Backup.fromJson(Map<String, dynamic> json) {
    final rawEncrypted = json[BackupColumns.encrypted.value];
    final rawStatus = json[BackupColumns.status.value] as String?;
    return Backup(
      id: json[BackupColumns.id.value] as int?,
      provider: BackupProvider.fromValue(
        json[BackupColumns.provider.value] as String,
      ),
      status: rawStatus != null
          ? BackupRunStatus.fromValue(rawStatus)
          : BackupRunStatus.inProgress,
      startedAt: json[BackupColumns.startedAt.value] as int,
      finishedAt: json[BackupColumns.finishedAt.value] as int?,
      path: json[BackupColumns.path.value] as String,
      encrypted: rawEncrypted is bool ? rawEncrypted : rawEncrypted as int == 1,
      schemaVersion: json[BackupColumns.schemaVersion.value] as int,
      sizeBytes: json[BackupColumns.sizeBytes.value] as int?,
      remoteFileId: json[BackupColumns.remoteFileId.value] as String?,
      errorMessage: json[BackupColumns.errorMessage.value] as String?,
      backupConfigId: json[BackupColumns.backupConfigId.value] as int?,
      backupPasskeyId: json[BackupColumns.backupPasskeyId.value] as int?,
      createdAt: json[BackupColumns.createdAt.value] as int,
      updatedAt: json[BackupColumns.updatedAt.value] as int,
    );
  }

  factory Backup.create({
    required BackupProvider provider,
    required String path,
    required bool encrypted,
    required int schemaVersion,
    BackupRunStatus status = BackupRunStatus.inProgress,
    int? startedAt,
    int? sizeBytes,
    String? remoteFileId,
    String? errorMessage,
    int? backupConfigId,
    int? backupPasskeyId,
  }) {
    final int now = DateUtilities.getNowUtcUnix();
    return Backup(
      provider: provider,
      status: status,
      startedAt: startedAt ?? now,
      path: path,
      encrypted: encrypted,
      schemaVersion: schemaVersion,
      sizeBytes: sizeBytes,
      remoteFileId: remoteFileId,
      errorMessage: errorMessage,
      backupConfigId: backupConfigId,
      backupPasskeyId: backupPasskeyId,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Backup copyWith({
    int? id,
    BackupProvider? provider,
    BackupRunStatus? status,
    int? startedAt,
    Nullable<int?>? finishedAt,
    String? path,
    bool? encrypted,
    int? schemaVersion,
    Nullable<int?>? sizeBytes,
    Nullable<String?>? remoteFileId,
    Nullable<String?>? errorMessage,
    Nullable<int?>? backupConfigId,
    Nullable<int?>? backupPasskeyId,
    int? createdAt,
    int? updatedAt,
  }) {
    return Backup(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt != null ? finishedAt.value : this.finishedAt,
      path: path ?? this.path,
      encrypted: encrypted ?? this.encrypted,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      sizeBytes: sizeBytes != null ? sizeBytes.value : this.sizeBytes,
      remoteFileId: remoteFileId != null
          ? remoteFileId.value
          : this.remoteFileId,
      errorMessage: errorMessage != null
          ? errorMessage.value
          : this.errorMessage,
      backupConfigId: backupConfigId != null
          ? backupConfigId.value
          : this.backupConfigId,
      backupPasskeyId: backupPasskeyId != null
          ? backupPasskeyId.value
          : this.backupPasskeyId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    provider,
    status,
    startedAt,
    finishedAt,
    path,
    encrypted,
    schemaVersion,
    sizeBytes,
    remoteFileId,
    errorMessage,
    backupConfigId,
    backupPasskeyId,
    createdAt,
    updatedAt,
  ];
}
