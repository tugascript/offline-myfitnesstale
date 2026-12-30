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
import 'dart:math';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../storage/local_file_storage_service.dart';

enum CrashLogExportResult { exported, cancelled, empty }

/// Zero-telemetry local crash-log writer storing sanitized, bounded error
/// reports under `<appDocs>/crash_logs/` (excluded from OS backups on both
/// Android and iOS).
final class LocalCrashLogService {
  static const String directoryName =
      LocalFileStorageService.crashLogsFolderName;
  static const String appVersion = '0.1.0+1';
  static const int maxLogFiles = 10;
  static const int maxFileBytes = 256 * 1024; // 256 KiB UTF-8 per log file
  static const int _maxRawContextChars = 8 * 1024;
  static const int _maxRawMessageChars = 32 * 1024;
  static const int _maxRawStackChars = maxFileBytes;
  static const String _truncationSuffix = '\n... (truncated)\n';

  final LocalFileStorageService _fileStorageService;
  final Future<Directory> Function()? _directoryProvider;
  final Logger _logger = Logger('LocalCrashLogService');

  Future<void> _opQueue = Future<void>.value();
  int _writeSequence = 0;

  LocalCrashLogService({
    LocalFileStorageService? fileStorageService,
    this._directoryProvider,
  }) : _fileStorageService =
           fileStorageService ?? LocalCrashLogService._defaultStorage;

  static final LocalCrashLogService shared = LocalCrashLogService();

  static final LocalFileStorageService _defaultStorage =
      LocalFileStorageService();

  static final Random _random = Random();

  factory LocalCrashLogService.create() => shared;

  static final RegExp _bearerOrAuthRegex = RegExp(
    r'(?:(?:Proxy-)?Authorization|Set-Cookie|Cookie)\s*:\s*[^\r\n]+|Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _knownTokenPrefixRegex = RegExp(
    r'\b(?:sk-[A-Za-z0-9_-]{12,}|pk_(?:live|test)_[A-Za-z0-9_-]{10,}|ghp_[A-Za-z0-9]{20,}|AIza[0-9A-Za-z\-_]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,})\b',
  );
  static final RegExp _unquotedPassphraseRegex = RegExp(
    r'''\b(passphrase)(\s*[=:]\s*)(?!["'])([^\r\n,&;]+?)(?=\s+[A-Za-z0-9_-]+\s*[=:]|[,;&\r\n]|$)''',
    caseSensitive: false,
  );
  static final RegExp _secretKvRegex = RegExp(
    r'''(["']?)(password|passwd|passkey|passphrase|token|access[_-]?token|refresh[_-]?token|secret|client[_-]?secret|api[_-]?key|x-api-key|recovery[_-]?key|backup[_-]?key|cookie|set-cookie|proxy-authorization)\1(\s*[=:]\s*)(?:"((?:\\.|[^"\\\r\n])*)"|'((?:\\.|[^'\\\r\n])*)'|([^\s,&;"']+))''',
    caseSensitive: false,
  );
  static final RegExp _jwtOrOAuthRegex = RegExp(
    r'\b(?:eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]*|ya29\.[A-Za-z0-9\-_]+)\b',
  );
  static final RegExp _emailRegex = RegExp(
    r'\b[A-Za-z0-9._%+-]+(?:@|%40)[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b',
    caseSensitive: false,
  );
  static final RegExp _contentUriRegex = RegExp(
    r'content://[^\s,"'
    "'"
    r')]+',
  );
  static final RegExp _fileUriRegex = RegExp(
    r'file://[^\s,"'
    "'"
    r')\]}]+',
    caseSensitive: false,
  );
  static final RegExp _windowsPathRegex = RegExp(
    r'[A-Za-z]:\\[^\s,"'
    "'"
    r')\]}]+',
  );
  static final RegExp _absolutePathRegex = RegExp(
    r'(?:/(?:Users|var|data|storage|private|tmp|home|mnt|sdcard|Library)/(?:[^\r\n,"'
    "'"
    r')\]}\s]| (?=[^/\r\n,"'
    "'"
    r')\]}]*/))+)',
  );
  static final RegExp _singleQuotedLiteralRegex = RegExp(
    r"'(?:\\.|[^'\\\r\n]){20,}'",
  );
  static final RegExp _longQuotedValueRegex = RegExp(
    r'"(?:\\.|[^"\\\r\n]){64,}"',
  );

  /// Best-effort sanitizer that strips absolute device paths, content/file
  /// URIs, credentials/tokens, emails, long SQL literals, and long
  /// double-quoted values from crash diagnostics.
  static String sanitize(String input) {
    return input
        .replaceAll(_bearerOrAuthRegex, '<redacted-auth>')
        .replaceAll(_jwtOrOAuthRegex, '<redacted-token>')
        .replaceAll(_knownTokenPrefixRegex, '<redacted-token>')
        .replaceAllMapped(
          _unquotedPassphraseRegex,
          (m) => '${m.group(1) ?? ''}${m.group(2) ?? '='}<redacted>',
        )
        .replaceAllMapped(_secretKvRegex, (m) {
          final quote = m.group(1) ?? '';
          final key = m.group(2) ?? '';
          final sep = m.group(3) ?? '=';
          if (m.group(4) != null) return '$quote$key$quote$sep"<redacted>"';
          if (m.group(5) != null) return "$quote$key$quote$sep'<redacted>'";
          return '$quote$key$quote$sep<redacted>';
        })
        .replaceAll(_emailRegex, '<email>')
        .replaceAll(_contentUriRegex, '<uri>')
        .replaceAll(_fileUriRegex, '<uri>')
        .replaceAll(_windowsPathRegex, '<path>')
        .replaceAll(_absolutePathRegex, '<path>')
        .replaceAll(_singleQuotedLiteralRegex, "'<redacted>'")
        .replaceAll(_longQuotedValueRegex, '"<redacted>"');
  }

  static String _capRaw(String input, int maxChars) {
    if (input.length <= maxChars) return input;
    return '${input.substring(0, maxChars)}$_truncationSuffix';
  }

  static String _formatFixedUtcStamp(DateTime utc) {
    String pad2(int n) => n.toString().padLeft(2, '0');
    String pad3(int n) => n.toString().padLeft(3, '0');
    return '${utc.year.toString().padLeft(4, '0')}'
        '${pad2(utc.month)}${pad2(utc.day)}T'
        '${pad2(utc.hour)}${pad2(utc.minute)}${pad2(utc.second)}_'
        '${pad3(utc.millisecond)}${pad3(utc.microsecond)}';
  }

  /// Truncates [input] to at most [maxBytes] UTF-8 bytes without splitting
  /// UTF-16 surrogate pairs or multi-byte UTF-8 sequences.
  static String _truncateUtf8(String input, int maxBytes) {
    final encoded = utf8.encode(input);
    if (encoded.length <= maxBytes) {
      return input;
    }
    final suffixBytes = utf8.encode(_truncationSuffix);
    final budget = maxBytes - suffixBytes.length;
    if (budget <= 0) {
      return _truncationSuffix;
    }
    var end = budget;
    // Back up past any UTF-8 continuation bytes (10xxxxxx).
    while (end > 0 && (encoded[end] & 0xC0) == 0x80) {
      end--;
    }
    return '${utf8.decode(encoded.sublist(0, end), allowMalformed: true)}$_truncationSuffix';
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final next = _opQueue.then((_) => action());
    _opQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<Directory> _getLogsDirectory() async {
    final override = _directoryProvider;
    if (override != null) {
      final dir = await override();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }
    return _fileStorageService.getCrashLogsDirectory();
  }

  /// Writes a sanitized crash log entry and rotates older logs so at most
  /// [maxLogFiles] files remain. Serialized to prevent filename collisions and
  /// races with export/clear. Never throws.
  Future<void> recordError(
    Object error,
    StackTrace? stackTrace, {
    String source = 'platform',
    String? context,
  }) => _serialized(() async {
    try {
      final dir = await _getLogsDirectory();
      final now = DateTime.now().toUtc();
      final seq = (++_writeSequence).toString().padLeft(6, '0');
      final nonce = _random.nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0');
      final stamp = _formatFixedUtcStamp(now);
      final fileName = 'crash_${stamp}_${seq}_$nonce.log';
      final file = File(p.join(dir.path, fileName));

      final rawBody = StringBuffer()
        ..writeln('timestamp_utc: ${now.toIso8601String()}')
        ..writeln('app_version: $appVersion')
        ..writeln('platform: ${Platform.operatingSystem}')
        ..writeln('source: $source')
        ..writeln('error_type: ${error.runtimeType}');
      if (context != null && context.trim().isNotEmpty) {
        final cappedContext = _capRaw(context.trim(), _maxRawContextChars);
        rawBody.writeln('context: ${sanitize(cappedContext)}');
      }
      final String sanitizedMessage;
      if (error is DatabaseException) {
        final code = error.getResultCode();
        sanitizedMessage = code != null
            ? 'DatabaseException (sqlite_code=$code, details redacted)'
            : 'DatabaseException (details redacted)';
      } else {
        sanitizedMessage = sanitize(
          _capRaw(error.toString(), _maxRawMessageChars),
        );
      }
      final cappedStack = _capRaw(
        stackTrace?.toString() ?? '(none)',
        _maxRawStackChars,
      );
      rawBody
        ..writeln('message: $sanitizedMessage')
        ..writeln('stack_trace:')
        ..writeln(sanitize(cappedStack));

      final content = _truncateUtf8(rawBody.toString(), maxFileBytes);
      await file.writeAsString(content, flush: true);
      await _rotateLogs(dir);
    } catch (e) {
      _logger.warning('Failed to persist local crash log: $e');
    }
  });

  Future<void> _rotateLogs(Directory dir) async {
    final files = await _listLogsInternal(dir);
    if (files.length <= maxLogFiles) return;
    final toDelete = files.sublist(maxLogFiles);
    for (final file in toDelete) {
      try {
        await file.delete();
      } catch (e) {
        _logger.warning('Failed to rotate old crash log ${file.path}: $e');
      }
    }
  }

  Future<List<File>> _listLogsInternal(Directory dir) async {
    if (!await dir.exists()) return const [];
    final files = <File>[];
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.log')) {
        files.add(entity);
      }
    }
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Returns stored crash logs ordered newest-first. Prunes any leftover files
  /// beyond [maxLogFiles] if a previous write was interrupted before rotation.
  Future<List<File>> listCrashLogs() => _serialized(() async {
    try {
      final dir = await _getLogsDirectory();
      final files = await _listLogsInternal(dir);
      if (files.length > maxLogFiles) {
        await _rotateLogs(dir);
        return files.sublist(0, maxLogFiles);
      }
      return files;
    } catch (e, st) {
      _logger.warning('Failed to list local crash logs', e, st);
      return const [];
    }
  });

  Future<bool> hasCrashLogs() async => (await listCrashLogs()).isNotEmpty;

  /// Merges all local crash logs into a single `.txt` file and presents the
  /// native save/share sheet. Releases `_opQueue` before presenting the native
  /// sheet so concurrent error writes are not blocked.
  Future<CrashLogExportResult> exportCrashLogs() async {
    final staged = await _serialized<File?>(() async {
      final dir = await _getLogsDirectory();
      final files = await _listLogsInternal(dir);
      if (files.isEmpty) return null;

      final buffer = StringBuffer();
      for (var i = 0; i < files.length; i++) {
        if (i > 0) {
          buffer.writeln('\n${'=' * 48}\n');
        }
        if (!await files[i].exists()) continue;
        buffer.write(await files[i].readAsString());
      }

      return _fileStorageService.saveExportBytes(
        Uint8List.fromList(utf8.encode(buffer.toString())),
        extension: 'txt',
        prefix: 'my_fitness_tale_crash_logs',
      );
    });
    if (staged == null) return CrashLogExportResult.empty;

    try {
      final exported = await _fileStorageService.presentExportFile(
        staged,
        mimeType: 'text/plain',
      );
      return exported
          ? CrashLogExportResult.exported
          : CrashLogExportResult.cancelled;
    } finally {
      await _fileStorageService.deleteFileQuietly(
        staged,
        'staged crash log export',
      );
    }
  }

  /// Deletes all locally saved crash logs. Returns `true` only if every log
  /// file was deleted successfully.
  Future<bool> clearCrashLogs() => _serialized(() async {
    final dir = await _getLogsDirectory();
    final files = await _listLogsInternal(dir);
    var allDeleted = true;
    for (final file in files) {
      try {
        await file.delete();
      } catch (e) {
        allDeleted = false;
        _logger.warning('Failed to delete crash log ${file.path}: $e');
      }
    }
    return allDeleted;
  });
}
