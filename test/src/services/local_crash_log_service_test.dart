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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/services/diagnostics/local_crash_log_service.dart';
import 'package:myfitnesstale/src/data/services/storage/local_file_storage_service.dart';

void main() {
  late Directory tempDir;
  late LocalCrashLogService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mft_crash_logs_test_');
    service = LocalCrashLogService(directoryProvider: () async => tempDir);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'sanitize redacts paths, tokens, passwords, emails, and long quotes',
    () {
      final raw = [
        'Authorization: Bearer secret-jwt-123 password=hunter2 email=alice@example.com',
        'path=/Users/John Doe/Documents/secret.db',
        'Column "foo" failed because ${'x' * 70} table "bar"',
        'long="${'a' * 80}"',
      ].join('\n');
      final sanitized = LocalCrashLogService.sanitize(raw);
      expect(sanitized, isNot(contains('secret-jwt-123')));
      expect(sanitized, isNot(contains('hunter2')));
      expect(sanitized, isNot(contains('alice@example.com')));
      expect(sanitized, isNot(contains('/Users/John')));
      expect(sanitized, contains('"<redacted>"'));
    },
  );

  test(
    'concurrent recordError burst creates unique files and rotates to 10',
    () async {
      await Future.wait([
        for (var i = 0; i < 20; i++)
          service.recordError(
            StateError('Burst error $i at /data/user/0/app/app.db'),
            StackTrace.current,
            source: 'test',
          ),
      ]);

      final logs = await service.listCrashLogs();
      expect(logs.length, LocalCrashLogService.maxLogFiles);
      final cleared = await service.clearCrashLogs();
      expect(cleared, isTrue);
      expect(await service.hasCrashLogs(), isFalse);
    },
  );

  test('multibyte UTF-8 log stays strictly within maxFileBytes', () async {
    final hugeMultibyte = '漢' * 200000; // ~600 KiB UTF-8
    await service.recordError(
      StateError(hugeMultibyte),
      null,
      source: 'utf8_test',
    );
    final logs = await service.listCrashLogs();
    expect(logs.length, 1);
    final bytes = utf8.encode(await logs.single.readAsString());
    expect(bytes.length, lessThanOrEqualTo(LocalCrashLogService.maxFileBytes));
  });

  test('getCrashLogsDirectory invokes backup exclusion handler', () async {
    final excluded = <String>[];
    final storage = LocalFileStorageService(
      directoryProvider: () async => tempDir,
      backupExclusionHandler: (entity) async => excluded.add(entity.path),
    );
    final logsDir = await storage.getCrashLogsDirectory();
    expect(excluded, contains(logsDir.path));
  });

  test('LocalCrashLogService.appVersion matches pubspec.yaml version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\S+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(LocalCrashLogService.appVersion, match!.group(1));
  });
}
