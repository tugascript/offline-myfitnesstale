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

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/models/sqlite/cardio_exercise_record_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/equipment_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/migration_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/system_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_binary_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_db_snapshot_reader.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_json_codec.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/backup/dtos/staged_import_dto.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../support/test_database.dart';

Future<void> _seedMinimalProfileAndSystem(Database db, String name) async {
  final profileId = await db.insert(
    Profile.table,
    Profile.create(
      name: name,
      birthdate: DateTime.utc(1995, 6, 15),
      height: 175,
      gender: Gender.male,
    ).toMap(),
  );
  await db.insert(
    System.table,
    System.create(
      profileId: profileId,
      units: Units.metric,
      theme: ThemeType.light,
      notificationsOn: false,
    ).copyWith(initialSetup: SetUpStatus.completed).toMap(),
  );
}

void main() {
  late TestDatabase testDb;
  late Directory tempDir;

  setUp(() async {
    testDb = TestDatabase();
    await testDb.initialize();
    tempDir = await Directory.systemTemp.createTemp('mft_db_import_test_');
  });

  tearDown(() async {
    await testDb.destroy();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('rejects non-SQLite file header', () async {
    final badFile = File(p.join(tempDir.path, 'fake.db'));
    await badFile.writeAsBytes(List<int>.filled(256, 0x42));

    expect(
      () => BackupDbSnapshotReader.readAndValidate(
        filePath: badFile.path,
        expectedMigrationVersion: 1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  test('rejects empty or truncated .db file', () async {
    final tinyFile = File(p.join(tempDir.path, 'tiny.db'));
    await tinyFile.writeAsBytes(const [1, 2, 3]);

    expect(
      () => BackupDbSnapshotReader.readAndValidate(
        filePath: tinyFile.path,
        expectedMigrationVersion: 1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  test('rejects WAL-mode SQLite header bytes before opening', () async {
    final db = await DatabaseHelper().db;
    await _seedMinimalProfileAndSystem(db, 'Wal User');
    final snapshotPath = p.join(tempDir.path, 'wal_snapshot.db');
    await DatabaseHelper().exportSnapshotTo(snapshotPath);

    final bytes = await File(snapshotPath).readAsBytes();
    bytes[18] = 2;
    bytes[19] = 2;
    await File(snapshotPath).writeAsBytes(bytes);

    expect(
      () => BackupDbSnapshotReader.readAndValidate(
        filePath: snapshotPath,
        expectedMigrationVersion: 1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  test(
    'reads and validates a real exported SQLite snapshot across all 44 tables',
    () async {
      final db = await DatabaseHelper().db;
      await _seedMinimalProfileAndSystem(db, 'Snapshot User');

      final snapshotPath = p.join(tempDir.path, 'snapshot.db');
      await DatabaseHelper().exportSnapshotTo(snapshotPath);

      final decoded = await BackupDbSnapshotReader.readAndValidate(
        filePath: snapshotPath,
        expectedMigrationVersion: 1,
      );
      expect(decoded.migrationVersion, 1);
      expect(decoded.tables.length, 44);
      expect(decoded.tableCounts.length, 44);
      expect(decoded.tableCounts[Profile.table], 1);
      expect(decoded.tableCounts[System.table], 1);
    },
  );

  test('rejects SQLite snapshot with incompatible user_version', () async {
    final snapshotPath = p.join(tempDir.path, 'bad_version.db');
    await DatabaseHelper().exportSnapshotTo(snapshotPath);

    final db = await openDatabase(snapshotPath, singleInstance: false);
    try {
      await db.execute('PRAGMA user_version = 99');
    } finally {
      await db.close();
    }

    expect(
      () => BackupDbSnapshotReader.readAndValidate(
        filePath: snapshotPath,
        expectedMigrationVersion: 1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  test(
    'rejects snapshot with missing required column in empty table',
    () async {
      final db = await DatabaseHelper().db;
      await _seedMinimalProfileAndSystem(db, 'Schema User');
      final snapshotPath = p.join(tempDir.path, 'missing_col.db');
      await DatabaseHelper().exportSnapshotTo(snapshotPath);

      final snap = await openDatabase(snapshotPath, singleInstance: false);
      try {
        await snap.execute('DROP TABLE ${CardioExerciseRecord.table}');
        await snap.execute(
          'CREATE TABLE ${CardioExerciseRecord.table} (id INTEGER PRIMARY KEY)',
        );
      } finally {
        await snap.close();
      }

      expect(
        () => BackupDbSnapshotReader.readAndValidate(
          filePath: snapshotPath,
          expectedMigrationVersion: 1,
        ),
        throwsA(isA<BackupImportValidationException>()),
      );
    },
  );

  test('rejects snapshot when latest migration version by version DESC != expected', () async {
    final db = await DatabaseHelper().db;
    await _seedMinimalProfileAndSystem(db, 'Mig User');
    final snapshotPath = p.join(tempDir.path, 'bad_mig_order.db');
    await DatabaseHelper().exportSnapshotTo(snapshotPath);

    final snap = await openDatabase(snapshotPath, singleInstance: false);
    try {
      await snap.delete(Migration.table);
      await snap.insert(Migration.table, {
        'id': 1,
        'version': 2,
        'name': 'future_v2',
        'direction': MigrationDirection.up.value,
        'status': MigrationStatus.applied.value,
        'created_at': 1735689600,
        'updated_at': 1735689600,
      });
      await snap.insert(Migration.table, {
        'id': 2,
        'version': 1,
        'name': 'baseline_v1',
        'direction': MigrationDirection.up.value,
        'status': MigrationStatus.applied.value,
        'created_at': 1735689600,
        'updated_at': 1735689600,
      });
    } finally {
      await snap.close();
    }

    expect(
      () => BackupDbSnapshotReader.readAndValidate(
        filePath: snapshotPath,
        expectedMigrationVersion: 1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  test(
    'rejects invalid boolean integer and out-of-range weight record',
    () async {
      final db = await DatabaseHelper().db;
      await _seedMinimalProfileAndSystem(db, 'Range User');
      final badBoolPath = p.join(tempDir.path, 'bad_bool.db');
      await DatabaseHelper().exportSnapshotTo(badBoolPath);
      var snap = await openDatabase(badBoolPath, singleInstance: false);
      try {
        await snap.rawUpdate(
          'UPDATE ${System.table} SET notifications_on = 42',
        );
      } finally {
        await snap.close();
      }
      expect(
        () => BackupDbSnapshotReader.readAndValidate(
          filePath: badBoolPath,
          expectedMigrationVersion: 1,
        ),
        throwsA(isA<BackupImportValidationException>()),
      );

      final badWeightPath = p.join(tempDir.path, 'bad_weight.db');
      await DatabaseHelper().exportSnapshotTo(badWeightPath);
      snap = await openDatabase(badWeightPath, singleInstance: false);
      try {
        await snap.insert(
          WeightRecord.table,
          const WeightRecord(
            weight: -75000,
            fatPercentage: 10500,
            recordDate: 1735689600,
            createdAt: 1735689600,
            updatedAt: 1735689600,
          ).toMap(),
        );
      } finally {
        await snap.close();
      }
      expect(
        () => BackupDbSnapshotReader.readAndValidate(
          filePath: badWeightPath,
          expectedMigrationVersion: 1,
        ),
        throwsA(isA<BackupImportValidationException>()),
      );

      final goodFatPath = p.join(tempDir.path, 'good_weight_fat.db');
      await DatabaseHelper().exportSnapshotTo(goodFatPath);
      snap = await openDatabase(goodFatPath, singleInstance: false);
      try {
        await snap.insert(
          WeightRecord.table,
          const WeightRecord(
            weight: 75000,
            fatPercentage: 2000, // 20.00% stored in hundredths of a percent
            recordDate: 1735689600,
            createdAt: 1735689600,
            updatedAt: 1735689600,
          ).toMap(),
        );
      } finally {
        await snap.close();
      }
      final validFatImport = await BackupDbSnapshotReader.readAndValidate(
        filePath: goodFatPath,
        expectedMigrationVersion: 1,
      );
      expect(validFatImport.tableCounts[WeightRecord.table], 1);
    },
  );

  test('rejects crafted JSON-injection text in picture column without altering name', () async {
    final db = await DatabaseHelper().db;
    await _seedMinimalProfileAndSystem(db, 'Inject User');
    final snapshotPath = p.join(tempDir.path, 'inject.db');
    await DatabaseHelper().exportSnapshotTo(snapshotPath);

    final snap = await openDatabase(snapshotPath, singleInstance: false);
    try {
      await snap.insert(Equipment.table, {
        'name': 'Real Equipment',
        'picture': 'null,"name":"Injected equipment name"',
        'is_favorite': 0,
        'created_by': CreatedBy.user.value,
        'created_at': 1735689600,
        'updated_at': 1735689600,
      });
    } finally {
      await snap.close();
    }

    expect(
      () => BackupDbSnapshotReader.readAndValidate(
        filePath: snapshotPath,
        expectedMigrationVersion: 1,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  test('inspectFileFormat respects explicit maxFileBytes override', () async {
    final db = await DatabaseHelper().db;
    await _seedMinimalProfileAndSystem(db, 'Size User');
    final snapshotPath = p.join(tempDir.path, 'sized.db');
    await DatabaseHelper().exportSnapshotTo(snapshotPath);

    expect(
      () => BackupBinaryCodec.inspectFileFormat(
        filePath: snapshotPath,
        originalFileName: 'sized.db',
        maxFileBytes: 1024,
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  test(
    'staged import cleanup never deletes files outside imports dir',
    () async {
      final sentinel = File(p.join(tempDir.path, 'do_not_delete.txt'));
      await sentinel.writeAsString('keep');
      final externalDb = File(p.join(tempDir.path, 'external.db'));
      await externalDb.writeAsBytes(List<int>.filled(256, 0x01));

      final repo = BackupRepository.create();
      await repo.cancelStagedImport(
        StagedImportDto(
          filePath: externalDb.path,
          originalFileName: 'external.db',
          format: BackupFileFormat.sqliteSnapshot,
        ),
      );

      expect(await sentinel.exists(), isTrue);
      expect(await externalDb.exists(), isTrue);
    },
  );

  test('rejects snapshot containing views or triggers', () async {
    final db = await DatabaseHelper().db;
    await _seedMinimalProfileAndSystem(db, 'Object User');

    for (final caseEntry in [
      (
        name: 'with_view.db',
        sql: 'CREATE VIEW evil_view AS SELECT * FROM ${Profile.table}',
      ),
      (
        name: 'with_trigger.db',
        sql:
            'CREATE TRIGGER evil_trigger AFTER INSERT ON ${Profile.table} '
            'BEGIN SELECT 1; END',
      ),
    ]) {
      final path = p.join(tempDir.path, caseEntry.name);
      await DatabaseHelper().exportSnapshotTo(path);
      final snap = await openDatabase(path, singleInstance: false);
      try {
        await snap.execute(caseEntry.sql);
      } finally {
        await snap.close();
      }
      await expectLater(
        () => BackupDbSnapshotReader.readAndValidate(
          filePath: path,
          expectedMigrationVersion: 1,
        ),
        throwsA(isA<BackupImportValidationException>()),
      );
    }
  });

  test('rejects REAL 0.0 / 1.0 values in strict boolean columns', () {
    expect(
      () => BackupJsonCodec.decodeRawSnapshot(
        migrationVersion: 1,
        expectedMigrationVersion: 1,
        tableRows: {
          for (final table in BackupJsonCodec.importTableNames)
            table: table == System.table
                ? [
                    {
                      'id': 1,
                      'units': 'metric',
                      'theme': 'dark',
                      'notifications_on': 1.0,
                      'created_at': 1735689600,
                      'updated_at': 1735689600,
                    },
                  ]
                : const [],
        },
      ),
      throwsA(isA<BackupImportValidationException>()),
    );
  });

  test('rejects snapshot with 500 orphaned foreign-key violations via fail-fast check', () async {
    final db = await DatabaseHelper().db;
    await _seedMinimalProfileAndSystem(db, 'FK User');
    final snapshotPath = p.join(tempDir.path, 'many_fk_violations.db');
    await DatabaseHelper().exportSnapshotTo(snapshotPath);

    final snap = await openDatabase(snapshotPath, singleInstance: false);
    try {
      await snap.execute('PRAGMA foreign_keys = OFF');
      final batch = snap.batch();
      for (var i = 0; i < 500; i++) {
        batch.insert(
          CardioExerciseRecord.table,
          CardioExerciseRecord(
            exerciseId: 999999 + i,
            mode: CardioBaseMode.units,
            quantity: 1000,
            durationSecs: 600,
            rpe: 5,
            recordDate: 1735689600,
            createdAt: 1735689600,
            updatedAt: 1735689600,
          ).toMap(),
        );
      }
      await batch.commit(noResult: true);
    } finally {
      await snap.close();
    }

    await expectLater(
      () => BackupDbSnapshotReader.readAndValidate(
        filePath: snapshotPath,
        expectedMigrationVersion: 1,
      ),
      throwsA(
        isA<BackupImportValidationException>().having(
          (e) => e.message,
          'message',
          contains('foreign-key violations'),
        ),
      ),
    );
  });
}
