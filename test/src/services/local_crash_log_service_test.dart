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
        'path=/Users/John Doe/Documents/secret.db trailing context kept',
        '{"password":"json-secret-value","apiKey":"key-val-1","client_secret":"cs-123","x-api-key":"xak-1","passphrase":"pp-1"}',
        "password=\"dq-secret\" token='sq-secret-123'",
        'Cookie: session=cookie-secret-val',
        'Proxy-Authorization: Basic c2VjcmV0OnBhc3M=',
        r'win=C:\Users\Alice\AppData\app.db uri=file:///tmp/my.db enc=alice%40example.com',
        'prefixes sk-1234567890abcdef ghp_123456789012345678901234 AIza12345678901234567890 AKIAIOSFODNN7EXAMPLE xoxb-123456789012',
        'Column "foo" failed because ${'x' * 70} table "bar"',
        'long="${'a' * 80}"',
      ].join('\n');
      final sanitized = LocalCrashLogService.sanitize(raw);
      expect(sanitized, isNot(contains('secret-jwt-123')));
      expect(sanitized, isNot(contains('hunter2')));
      expect(sanitized, isNot(contains('alice@example.com')));
      expect(sanitized, isNot(contains('alice%40example.com')));
      expect(sanitized, isNot(contains('/Users/John')));
      expect(sanitized, contains('trailing context kept'));
      expect(sanitized, isNot(contains('json-secret-value')));
      expect(sanitized, isNot(contains('key-val-1')));
      expect(sanitized, isNot(contains('cs-123')));
      expect(sanitized, isNot(contains('xak-1')));
      expect(sanitized, isNot(contains('pp-1')));
      expect(sanitized, isNot(contains('dq-secret')));
      expect(sanitized, isNot(contains('sq-secret-123')));
      expect(sanitized, isNot(contains('cookie-secret-val')));
      expect(sanitized, isNot(contains('c2VjcmV0OnBhc3M=')));
      expect(sanitized, isNot(contains(r'C:\Users\Alice')));
      expect(sanitized, isNot(contains('file:///tmp/my.db')));
      expect(sanitized, isNot(contains('sk-1234567890abcdef')));
      expect(sanitized, isNot(contains('ghp_123456789012345678901234')));
      expect(sanitized, isNot(contains('AIza12345678901234567890')));
      expect(sanitized, isNot(contains('AKIAIOSFODNN7EXAMPLE')));
      expect(sanitized, isNot(contains('xoxb-123456789012')));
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
      expect(logs.map((f) => f.path).toSet().length, logs.length);
      for (final file in logs) {
        expect(await file.readAsString(), isNot(contains('/data/user/0')));
      }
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

  test('sanitize redacts escaped quotes and multiword passphrases in persisted logs', () async {
    final raw = [
      r'password="abc\"secret-suffix" context=kept',
      r'token="abc\"second-part"',
      r'{"password":"abc\"json-suffix"}',
      'passphrase=alpha beta gamma',
      'passphrase=first second email=bob@example.com',
    ].join('\n');

    await service.recordError(StateError(raw), null, source: 'redaction');
    final logs = await service.listCrashLogs();
    expect(logs, hasLength(1));
    final persisted = await logs.single.readAsString();

    expect(persisted, isNot(contains('secret-suffix')));
    expect(persisted, isNot(contains('second-part')));
    expect(persisted, isNot(contains('json-suffix')));
    expect(persisted, isNot(contains('beta')));
    expect(persisted, isNot(contains('gamma')));
    expect(persisted, isNot(contains('first')));
    expect(persisted, isNot(contains('second')));
    expect(persisted, isNot(contains('bob@example.com')));
    expect(persisted, contains('context=kept'));
    expect(persisted, contains('<redacted>'));
    expect(persisted, contains('<email>'));
  });

  test('LocalCrashLogService.create returns shared singleton', () {
    expect(
      identical(LocalCrashLogService.create(), LocalCrashLogService.create()),
      isTrue,
    );
  });
}
