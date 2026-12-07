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

import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/backup_config_model.dart';
import 'package:myfitnesstale/src/data/services/secure_storage/secure_storage_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';

const String _testSecretKey = 'integration_test_secret_token';

// Keep the default Android preference files so platform backup exclusions apply,
// but isolate test values from application keys on both platforms.
SecureStorageService _createSecureStorage() => SecureStorageService(
  storage: const FlutterSecureStorage(
    aOptions: AndroidOptions(
      preferencesKeyPrefix: 'integration_test_',
      resetOnError: false,
    ),
    iOptions: IOSOptions(accountName: 'myfitnesstale.integration_test'),
  ),
);

int _fixtureIdFrom(String fixture) {
  var hash = 2166136261;
  for (final byte in utf8.encode(fixture)) {
    hash ^= byte;
    hash = (hash * 16777619) & 0x7FFFFFFF;
  }
  return hash == 0 ? 1 : hash;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const phase = String.fromEnvironment(
    'BACKUP_STORAGE_PHASE',
    defaultValue: 'all',
  );
  const fixture = String.fromEnvironment(
    'BACKUP_STORAGE_FIXTURE',
    defaultValue: 'native storage test fixture',
  );

  testWidgets('native backup storage exclusion journey ($phase)', (
    tester,
  ) async {
    expect(phase, isIn(['all', 'seed', 'verify', 'restore', 'cleanup']));
    if (phase == 'restore') {
      expect(Platform.isAndroid, isTrue, reason: 'Android restore only');
      expect(
        const bool.hasEnvironment('BACKUP_STORAGE_FIXTURE'),
        isTrue,
        reason: 'Use the same per-run fixture ID as the seed phase',
      );
    }
    final helper = DatabaseHelper();
    await helper.useIntegrationTestDatabaseForTesting();
    addTearDown(() async {
      if (phase == 'all' || phase == 'cleanup') {
        await _createSecureStorage().delete(_testSecretKey);
        await helper.deleteIntegrationTestDatabaseForTesting();
      }
      await helper.useProductionDatabaseForTesting();
    });

    if (phase == 'cleanup') return;

    var secureStorage = _createSecureStorage();
    final expectedValue = base64Encode(utf8.encode(fixture));
    final fixtureId = _fixtureIdFrom(fixture);
    if (phase == 'all' || phase == 'seed') {
      await helper.deleteIntegrationTestDatabaseForTesting();
      await secureStorage.delete(_testSecretKey);
      expect(await secureStorage.read(_testSecretKey), isNull);
      await secureStorage.write(key: _testSecretKey, value: expectedValue);
      final db = await helper.db;
      await db.insert(
        BackupConfig.table,
        BackupConfig.create(
          provider: BackupProvider.localFile,
          schedule: BackupSchedule.weekly,
          backupsOn: true,
          encrypted: true,
        ).copyWith(id: fixtureId).toMap(),
      );
      if (phase == 'seed') return;
    }

    await helper.resetForTesting();
    final db = await helper.db;
    final rows = await db.query(BackupConfig.table);
    expect(rows, hasLength(1), reason: 'Ordinary SQLite data must survive');
    final config = BackupConfig.fromMap(rows.single);
    expect(config.id, fixtureId, reason: 'Check this run’s SQLite fixture');
    expect(config.provider, BackupProvider.localFile);
    expect(config.schedule, BackupSchedule.weekly);
    expect(config.encrypted, isTrue);

    secureStorage = _createSecureStorage();
    if (phase == 'restore') {
      // Check before the plugin can initialize or modify its preference files.
      final appData = File(db.path).parent.parent.path;
      for (final name in [
        'FlutterSecureStorage',
        'FlutterSecureKeyStorage',
        'FlutterSecureStorageConfiguration',
        'FlutterSecureStorageConfiguration:FlutterSecureStorage',
      ]) {
        expect(
          await File('$appData/shared_prefs/$name.xml').exists(),
          isFalse,
          reason: '$name preferences must be excluded from Android restore',
        );
      }
      expect(await secureStorage.read(_testSecretKey), isNull);
      final replacement = base64Encode(utf8.encode('$fixture after restore'));
      await secureStorage.write(key: _testSecretKey, value: replacement);
      final cached = await _createSecureStorage().read(_testSecretKey);
      expect(cached, replacement);
      await secureStorage.delete(_testSecretKey);
      expect(await secureStorage.read(_testSecretKey), isNull);
      return;
    }
    final cached = await secureStorage.read(_testSecretKey);
    expect(cached, expectedValue);
    if (phase == 'all') {
      await secureStorage.delete(_testSecretKey);
      expect(await secureStorage.read(_testSecretKey), isNull);
    }
  });
}
