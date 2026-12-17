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

import 'package:flutter_test/flutter_test.dart';

import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_model.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

void main() {
  group('BackupConfig & Backup models', () {
    test('BackupConfig round-trips map/json and clears nullable fields', () {
      final config = BackupConfig(
        id: 1,
        provider: BackupProvider.googleDrive,
        schedule: BackupSchedule.weekly,
        backupsOn: true,
        encrypted: true,
        wifiOnly: false,
        destinationUri: 'folder-123',
        destinationLabel: 'My Fitness Tale Backups',
        lastError: 'Auth expired',
        lastErrorCode: BackupErrorCode.authRequired,
        lastErrorAt: 1765000000,
        createdAt: 1764000000,
        updatedAt: 1765000000,
      );

      final fromMap = BackupConfig.fromMap(config.toMap());
      expect(fromMap, equals(config));

      final fromJson = BackupConfig.fromJson(config.toJson());
      expect(fromJson, equals(config));

      final cleared = config.copyWith(
        destinationUri: const Nullable(null),
        destinationLabel: const Nullable(null),
        lastError: const Nullable(null),
        lastErrorCode: const Nullable(null),
        lastErrorAt: const Nullable(null),
      );
      expect(cleared.destinationUri, isNull);
      expect(cleared.destinationLabel, isNull);
      expect(cleared.lastError, isNull);
      expect(cleared.lastErrorCode, isNull);
      expect(cleared.lastErrorAt, isNull);
    });

    test('Backup round-trips map/json and clears nullable fields', () {
      const backup = Backup(
        id: 4,
        provider: BackupProvider.iCloud,
        status: BackupRunStatus.completed,
        startedAt: 1765000000,
        finishedAt: 1765000010,
        path: 'my_fitness_tale_backup_20261216_010000.emftbackup',
        encrypted: true,
        schemaVersion: 1,
        sizeBytes: 2048,
        remoteFileId: 'remote-4',
        errorMessage: null,
        backupConfigId: 1,
        createdAt: 1765000000,
        updatedAt: 1765000010,
      );

      expect(Backup.fromMap(backup.toMap()), equals(backup));
      expect(Backup.fromJson(backup.toJson()), equals(backup));

      final failed = backup.copyWith(
        status: BackupRunStatus.failed,
        remoteFileId: const Nullable(null),
        errorMessage: const Nullable('Network error'),
      );
      expect(failed.status, BackupRunStatus.failed);
      expect(failed.remoteFileId, isNull);
      expect(failed.errorMessage, 'Network error');
    });
  });
}
