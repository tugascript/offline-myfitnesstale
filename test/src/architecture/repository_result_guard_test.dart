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

final RegExp _blockCommentPattern = RegExp(r'/\*[\s\S]*?\*/');
final RegExp _lineCommentPattern = RegExp(r'//.*$');

final Map<RegExp, String> _bannedPatterns = {
  RegExp(r'\bthrow\s+(?:const\s+)?ServiceError\b'):
      'Return err(ServiceError(...)) instead of throwing ServiceError.',
  RegExp(r'\bthrow\s+[^;\n(]*\.error\s*;'):
      'Return err(result.error) instead of throwing result.error.',
  RegExp(r'\bon\s+ServiceError\b'):
      'Do not catch ServiceError; return Result directly from transactions.',
  RegExp(r'\bis\s+ServiceError\b'): 'Do not type-check caught ServiceError; return Result directly from transactions.',
};

String _stripComments(String source) {
  final withoutBlock = source.replaceAllMapped(_blockCommentPattern, (match) {
    final text = match.group(0)!;
    return text.replaceAll(RegExp(r'[^\n]'), ' ');
  });
  return withoutBlock
      .split('\n')
      .map((line) => line.replaceFirst(_lineCommentPattern, ''))
      .join('\n');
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
        final stripped = _stripComments(file.readAsStringSync());
        final lines = stripped.split('\n');
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          for (final entry in _bannedPatterns.entries) {
            if (entry.key.hasMatch(line)) {
              violations.add(
                '$path:${i + 1}: ${entry.value}\n    ${line.trim()}',
              );
            }
          }
        }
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
}
