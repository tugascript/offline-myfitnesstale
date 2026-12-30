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

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:myfitnesstale/src/data/models/sqlite/profile_model.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_migration.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/utils/log_formatting.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DatabaseHelper logging', () {
    final databaseHelper = DatabaseHelper();
    late Directory tempDirectory;
    late String originalDatabasesPath;
    late Level previousRootLevel;
    late List<LogRecord> records;
    late StreamSubscription<LogRecord> subscription;

    setUp(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      previousRootLevel = Logger.root.level;
      Logger.root.level = Level.ALL;
      records = <LogRecord>[];
      subscription = Logger('Database').onRecord.listen(records.add);

      await databaseHelper.useProductionDatabaseForTesting();
      originalDatabasesPath = await databaseFactory.getDatabasesPath();
      tempDirectory = await Directory.systemTemp.createTemp(
        'myfitnesstale_db_logging_test_',
      );
      await databaseFactory.setDatabasesPath(tempDirectory.path);
    });

    tearDown(() async {
      await subscription.cancel();
      Logger.root.level = previousRootLevel;
      await databaseHelper.useProductionDatabaseForTesting();
      await databaseFactory.setDatabasesPath(originalDatabasesPath);
      if (await tempDirectory.exists()) {
        await tempDirectory.delete(recursive: true);
      }
    });

    List<String> messages([Level? level]) => [
      for (final record in records)
        if (level == null || record.level == level) record.message,
    ];

    test('fresh open logs configure capabilities, create action, and schema timing', () async {
      await databaseHelper.initialize();

      final info = messages(Level.INFO);
      expect(info, contains('Opening database: name=app.db targetVersion=1'));
      expect(
        info.any(
          (m) =>
              m.startsWith('SQLite configured: version=') &&
              m.contains('journalMode=') &&
              m.contains('upsert=') &&
              m.contains('windowFunctions=') &&
              m.contains('insertReturning='),
        ),
        isTrue,
      );
      expect(
        info,
        contains(
          'Database open: currentVersion=0 targetVersion=1 action=create',
        ),
      );
      expect(
        info.any((m) => m.startsWith('Creating initial database schema: v1 (')),
        isTrue,
      );
      expect(
        info.any(
          (m) =>
              m.startsWith('Created initial database schema: v1 (') &&
              m.contains('tables) in ') &&
              m.endsWith('ms'),
        ),
        isTrue,
      );
      expect(
        info.any(
          (m) => m.startsWith('Opened database: name=app.db durationMs='),
        ),
        isTrue,
      );
    });

    test(
      'legacy v1 open logs baseline backfill and up_to_date action',
      () async {
        final legacyDb = await openDatabase(
          join(tempDirectory.path, 'app.db'),
          version: 1,
          onCreate: (db, _) async {
            for (final statement in Profile.tableCreate.split(';')) {
              if (statement.trim().isNotEmpty) {
                await db.execute(statement.trim());
              }
            }
          },
        );
        await legacyDb.close();

        await databaseHelper.initialize();

        final info = messages(Level.INFO);
        expect(
          info,
          contains('Backfilled baseline migration record: v1 (initial_schema)'),
        );
        expect(
          info,
          contains(
            'Database open: currentVersion=1 targetVersion=1 action=up_to_date',
          ),
        );
      },
    );

    test(
      'migrations up log upgrade plan, per-step up, and completion timing',
      () async {
        await databaseHelper.initialize();
        await databaseHelper.resetForTesting(resetMigrations: false);
        records.clear();

        final migrations = [
          DatabaseMigration(
            version: 2,
            name: 'add_log_notes',
            up: (txn) async {
              await txn.execute(
                'CREATE TABLE log_notes (id INTEGER PRIMARY KEY)',
              );
            },
            down: (txn) async {
              await txn.execute('DROP TABLE IF EXISTS log_notes');
            },
          ),
          DatabaseMigration(
            version: 3,
            name: 'add_log_tags',
            up: (txn) async {
              await txn.execute(
                'CREATE TABLE log_tags (id INTEGER PRIMARY KEY)',
              );
            },
            down: (txn) async {
              await txn.execute('DROP TABLE IF EXISTS log_tags');
            },
          ),
        ];

        databaseHelper.configureMigrationsForTesting(
          targetVersion: 3,
          migrations: migrations,
        );
        await databaseHelper.initialize();

        final info = messages(Level.INFO);
        expect(
          info,
          contains(
            'Database open: currentVersion=1 targetVersion=3 action=upgrade',
          ),
        );
        expect(
          info,
          contains('Starting database upgrade: v1 -> v3 (2 step(s))'),
        );
        expect(info, contains('Applying migration up: v2 (add_log_notes)'));
        expect(
          info.any(
            (m) => m.startsWith('Applied migration up: v2 (add_log_notes) in '),
          ),
          isTrue,
        );
        expect(info, contains('Applying migration up: v3 (add_log_tags)'));
        expect(
          info.any(
            (m) => m.startsWith('Applied migration up: v3 (add_log_tags) in '),
          ),
          isTrue,
        );
        expect(
          info.any(
            (m) => m.startsWith(
              'Completed database upgrade: v1 -> v3 (2 step(s)) in ',
            ),
          ),
          isTrue,
        );
      },
    );

    test('migrations down log rollback request, per-step down, invalid bounds, and completion timing', () async {
      final migrations = [
        DatabaseMigration(
          version: 2,
          name: 'add_log_notes',
          up: (txn) async {
            await txn.execute(
              'CREATE TABLE log_notes (id INTEGER PRIMARY KEY)',
            );
          },
          down: (txn) async {
            await txn.execute('DROP TABLE IF EXISTS log_notes');
          },
        ),
        DatabaseMigration(
          version: 3,
          name: 'add_log_tags',
          up: (txn) async {
            await txn.execute('CREATE TABLE log_tags (id INTEGER PRIMARY KEY)');
          },
          down: (txn) async {
            await txn.execute('DROP TABLE IF EXISTS log_tags');
          },
        ),
      ];

      databaseHelper.configureMigrationsForTesting(
        targetVersion: 3,
        migrations: migrations,
      );
      await databaseHelper.initialize();
      records.clear();

      await expectLater(
        databaseHelper.rollbackTo(0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        messages(Level.WARNING),
        contains('Invalid rollback target requested: v3 -> v0'),
      );

      records.clear();
      await databaseHelper.rollbackTo(1);

      final info = messages(Level.INFO);
      expect(info, contains('Database rollback requested: v3 -> v1'));
      expect(
        info,
        contains('Starting database downgrade: v3 -> v1 (2 step(s))'),
      );
      expect(
        info,
        contains('Applying migration down: v3 (add_log_tags) -> v2'),
      );
      expect(
        info.any(
          (m) => m.startsWith(
            'Rolled back migration down: v3 (add_log_tags) -> v2 in ',
          ),
        ),
        isTrue,
      );
      expect(
        info,
        contains('Applying migration down: v2 (add_log_notes) -> v1'),
      );
      expect(
        info.any(
          (m) => m.startsWith(
            'Rolled back migration down: v2 (add_log_notes) -> v1 in ',
          ),
        ),
        isTrue,
      );
      expect(
        info.any(
          (m) => m.startsWith(
            'Completed database downgrade: v3 -> v1 (2 step(s)) in ',
          ),
        ),
        isTrue,
      );
    });

    test('migration failures and missing registrations log SEVERE with error and stackTrace', () async {
      databaseHelper.configureMigrationsForTesting(
        targetVersion: 2,
        migrations: [
          DatabaseMigration(
            version: 2,
            name: 'broken_up',
            up: (txn) async {
              throw StateError('up boom');
            },
            down: (txn) async {},
          ),
        ],
      );
      await expectLater(
        databaseHelper.initialize(),
        throwsA(isA<StateError>()),
      );

      final upFailure = records.firstWhere(
        (r) =>
            r.level == Level.SEVERE &&
            r.message.startsWith('Migration v2 (broken_up, up) failed after '),
      );
      expect(upFailure.error, isA<StateError>());
      expect(upFailure.stackTrace, isNotNull);

      await databaseHelper.resetForTesting();
      records.clear();
      databaseHelper.configureMigrationsForTesting(
        targetVersion: 2,
        migrations: const [],
      );
      await expectLater(
        databaseHelper.initialize(),
        throwsA(isA<StateError>()),
      );
      expect(
        messages(Level.SEVERE),
        contains('Missing DatabaseMigration registration for version 2'),
      );
    });

    test('exportSnapshotTo and WAL checkpoint fallback log method and retry exhaustion without full path', () async {
      await databaseHelper.initialize();
      final db = await databaseHelper.db;
      await db.rawQuery('PRAGMA journal_mode = WAL');
      records.clear();

      final snapshotPath = join(tempDirectory.path, 'vacuum_snap.db');
      await databaseHelper.exportSnapshotTo(snapshotPath);

      final info = messages(Level.INFO);
      expect(
        info,
        contains('Exporting database snapshot: file=vacuum_snap.db'),
      );
      expect(
        info.any(
          (m) => m.startsWith(
            'Exported database snapshot: file=vacuum_snap.db method=vacuum_into durationMs=',
          ),
        ),
        isTrue,
      );
      expect(
        records
            .where((r) => r.level >= Level.INFO)
            .any((r) => formatLogRecord(r).contains(tempDirectory.path)),
        isFalse,
      );

      records.clear();
      final fallbackPath = join(tempDirectory.path, 'fallback_snap.db');
      await databaseHelper.exportSnapshotWithCheckpointFallbackForTesting(
        fallbackPath,
      );
      expect(
        messages(Level.INFO).any(
          (m) => m.startsWith(
            'WAL checkpoint snapshot copy succeeded (attempt=1/3 durationMs=',
          ),
        ),
        isTrue,
      );

      // Write a row so the WAL has frames, then hold a read transaction on a
      // second connection to force busy retries.
      await db.insert(
        Profile.table,
        Profile.create(
          name: 'WAL Busy Test',
          height: 175,
          gender: Gender.other,
          birthdate: DateTime.utc(1995, 1, 1),
        ).toMap(),
      );
      final reader = await openDatabase(
        db.path,
        readOnly: true,
        singleInstance: false,
      );
      addTearDown(reader.close);
      await reader.execute('BEGIN');
      await reader.query(Profile.table);
      addTearDown(() async {
        try {
          await reader.execute('ROLLBACK');
        } catch (_) {}
      });

      await db.rawQuery('PRAGMA busy_timeout = 0');
      records.clear();
      final busyPath = join(tempDirectory.path, 'busy_snap.db');
      await expectLater(
        () => databaseHelper.exportSnapshotWithCheckpointFallbackForTesting(
          busyPath,
        ),
        throwsStateError,
      );
      expect(
        messages(Level.WARNING).where(
          (m) =>
              m.startsWith('WAL checkpoint incomplete; retrying snapshot copy'),
        ),
        hasLength(2),
      );
      expect(
        messages(Level.SEVERE)
            .any((m) => m.startsWith('WAL checkpoint failed after 3 attempts')),
        isTrue,
      );
    });

    test('disableInsertReturning logs once and assertNotInActiveTransaction logs SEVERE', () async {
      await databaseHelper.initialize();
      records.clear();

      expect(databaseHelper.supportsInsertReturning, isTrue);
      databaseHelper.disableInsertReturning();
      databaseHelper.disableInsertReturning();
      expect(
        messages(Level.WARNING).where(
          (m) => m.contains('Disabling SQLite INSERT ... RETURNING support'),
        ),
        hasLength(1),
      );

      records.clear();
      await expectLater(
        databaseHelper.runWithActiveTransactionZone(() async {
          databaseHelper.assertNotInActiveTransaction();
        }),
        throwsA(isA<StateError>()),
      );
      expect(
        messages(Level.SEVERE),
        contains(
          'SQLite deadlock prevented: database operation attempted without trx '
          'inside an active transaction.',
        ),
      );
    });
  });
}
