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

final Map<RegExp, String> _bannedPatterns = {
  RegExp(r'\bthrow\s+(?:const\s+)?ServiceError\b'):
      'Return err(ServiceError(...)) instead of throwing ServiceError.',
  RegExp(r'\bthrow\s+[^;(]*\.error\s*;'):
      'Return err(result.error) instead of throwing result.error.',
  RegExp(r'\bon\s+ServiceError\b'):
      'Do not catch ServiceError; return Result directly from transactions.',
  RegExp(r'\bis\s+ServiceError\b'): 'Do not type-check caught ServiceError; return Result directly from transactions.',
};

/// Replaces comments and string literal contents with spaces while preserving
/// line breaks so regex scans never trigger on comments or copy.
String _stripCommentsAndStrings(String source) {
  final out = StringBuffer();
  final len = source.length;
  var i = 0;

  while (i < len) {
    final c = source[i];
    final next = i + 1 < len ? source[i + 1] : '';

    // Line comment
    if (c == '/' && next == '/') {
      while (i < len && source[i] != '\n') {
        out.write(' ');
        i++;
      }
      continue;
    }

    // Block comment (supports Dart nested /* /* ... */ */)
    if (c == '/' && next == '*') {
      out.write('  ');
      i += 2;
      var depth = 1;
      while (i < len && depth > 0) {
        final cur = source[i];
        final ahead = i + 1 < len ? source[i + 1] : '';
        if (cur == '/' && ahead == '*') {
          out.write('  ');
          i += 2;
          depth++;
          continue;
        }
        if (cur == '*' && ahead == '/') {
          out.write('  ');
          i += 2;
          depth--;
          continue;
        }
        out.write(cur == '\n' ? '\n' : ' ');
        i++;
      }
      continue;
    }

    // Raw strings (r'...', r"...", r'''...''', r"""...""")
    if (c == 'r' && (next == "'" || next == '"')) {
      final quote = next;
      final isTriple =
          i + 3 < len && source[i + 2] == quote && source[i + 3] == quote;
      out.write(isTriple ? '    ' : '  ');
      i += isTriple ? 4 : 2;
      while (i < len) {
        if (isTriple) {
          if (source[i] == quote &&
              i + 2 < len &&
              source[i + 1] == quote &&
              source[i + 2] == quote) {
            out.write('   ');
            i += 3;
            break;
          }
          out.write(source[i] == '\n' ? '\n' : ' ');
          i++;
        } else {
          if (source[i] == '\n') break;
          if (source[i] == quote) {
            out.write(' ');
            i++;
            break;
          }
          out.write(' ');
          i++;
        }
      }
      continue;
    }

    // Triple-quoted strings
    if ((c == "'" || c == '"') &&
        i + 2 < len &&
        source[i + 1] == c &&
        source[i + 2] == c) {
      final quote = c;
      out.write('   ');
      i += 3;
      while (i < len) {
        if (source[i] == r'\' && i + 1 < len) {
          out.write(source[i + 1] == '\n' ? ' \n' : '  ');
          i += 2;
          continue;
        }
        if (source[i] == quote &&
            i + 2 < len &&
            source[i + 1] == quote &&
            source[i + 2] == quote) {
          out.write('   ');
          i += 3;
          break;
        }
        out.write(source[i] == '\n' ? '\n' : ' ');
        i++;
      }
      continue;
    }

    // Single/double-quoted strings
    if (c == "'" || c == '"') {
      final quote = c;
      out.write(' ');
      i++;
      while (i < len && source[i] != '\n') {
        if (source[i] == r'\' && i + 1 < len) {
          out.write('  ');
          i += 2;
          continue;
        }
        if (source[i] == quote) {
          out.write(' ');
          i++;
          break;
        }
        out.write(' ');
        i++;
      }
      continue;
    }

    out.write(c);
    i++;
  }

  return out.toString();
}

int _lineNumberAt(String text, int offset) {
  var line = 1;
  for (var i = 0; i < offset; i++) {
    if (text.codeUnitAt(i) == 10) line++;
  }
  return line;
}

List<String> _findViolations(String path, String source) {
  final stripped = _stripCommentsAndStrings(source);
  final originalLines = source.split('\n');
  final violations = <String>[];
  for (final entry in _bannedPatterns.entries) {
    for (final match in entry.key.allMatches(stripped)) {
      final lineNumber = _lineNumberAt(stripped, match.start);
      final snippet = originalLines[lineNumber - 1].trim();
      violations.add('$path:$lineNumber: ${entry.value}\n    $snippet');
    }
  }
  return violations;
}

void main() {
  test(
    'repositories return Result instead of throwing/catching ServiceError',
    () {
      final repoDir = Directory('lib/src/data/repositories');
      expect(repoDir.existsSync(), isTrue);

      final violations = <String>[];
      final files =
          repoDir
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.path.endsWith('.dart'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));

      for (final file in files) {
        final path = file.path.replaceAll(r'\', '/');
        violations.addAll(_findViolations(path, file.readAsStringSync()));
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found repository ServiceError throw/catch violations:\n'
            '${violations.join('\n')}',
      );
    },
  );

  test('guard catches multi-line throws and ignores comments and strings', () {
    const multilineViolation = '''
void bad() {
  throw
      const ServiceError(type: x, description: 'oops');
  throw
      res.error;
}
''';
    final caught = _findViolations('sample.dart', multilineViolation);
    expect(caught, hasLength(2));
    expect(caught[0], contains('sample.dart:2:'));
    expect(caught[1], contains('sample.dart:4:'));

    const safeSource = '''
// throw ServiceError(type: x, description: 'comment');
/* on ServiceError catch (_) {} */
/* outer /* nested */ throw ServiceError(type: x, description: 'nested'); */
const url = 'https://example.com throw ServiceError';
const msg = "/* keep going */ is ServiceError";
void ok() {
  throw _InternalFailure(stage, result.error.description);
}
''';
    expect(_findViolations('safe.dart', safeSource), isEmpty);
  });
}
