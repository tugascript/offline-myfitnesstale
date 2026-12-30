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

final RegExp _allowPattern = RegExp(r'//\s*sqlite-tx-allow:\s*\S+');

const Set<String> _infrastructureFiles = {
  'lib/src/data/services/sqlite/dao.dart',
  'lib/src/data/services/sqlite/join_dao.dart',
  'lib/src/data/services/sqlite/editor_draft_dao.dart',
  'lib/src/data/services/sqlite/database_helper.dart',
  'lib/src/data/repositories/core/repository_helpers.dart',
  'lib/src/data/repositories/core/picture_file_manager.dart',
};

const Set<String> _staticDaoMethods = {
  'enqueueMultiRowInsert',
  'enqueueDeleteManyInChunks',
  'executeMultiRowInsert',
};

// Positional 1-based index of the Transaction? argument, or 0 for named `trx:`.
const Map<String, int> _daoMethodTrxSpec = {
  'selectLatest': 1,
  'selectFirst': 1,
  'selectOne': 2,
  'insert': 2,
  'insertMany': 2,
  'insertManyReturningIds': 2,
  'update': 2,
  'deleteOne': 2,
  'rawCount': 3,
  'executeRaw': 3,
  'selectMany': 0,
  'count': 0,
  'selectStringColumn': 0,
  'rawQuery': 0,
  'rawSelect': 0,
  'deleteMany': 0,
};

const Map<String, int> _joinDaoMethodTrxSpec = {
  'insert': 2,
  'insertMany': 2,
  'deleteAllByPk1': 2,
  'deleteAllByPk2': 2,
  'selectAllByPk1': 2,
  'selectOne': 3,
  'deleteOne': 3,
  'selectJoined': 3,
  'selectReverseJoined': 3,
  'selectMany': 0,
};

const Map<String, int> _editorDraftDaoMethodTrxSpec = {
  'read': 2,
  'readUnpublished': 2,
  'delete': 2,
  'deleteReturningPayload': 2,
  'write': 3,
};

enum _ReceiverKind { dao, joinDao, editorDraftDao }

List<File> _dartFilesIn(String relativeDir) {
  final dir = Directory(relativeDir);
  if (!dir.existsSync()) return const [];
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}

bool _hasAllowComment(List<String> rawLines, int lineIndex) {
  if (lineIndex >= 0 &&
      lineIndex < rawLines.length &&
      _allowPattern.hasMatch(rawLines[lineIndex])) {
    return true;
  }
  if (lineIndex > 0 && _allowPattern.hasMatch(rawLines[lineIndex - 1])) {
    return true;
  }
  return false;
}

/// Replaces comments and string literal contents with spaces while preserving
/// newlines and tracking Dart `${...}` interpolation braces so brace-depth
/// scanning stays balanced even with nested quotes inside interpolations.
String _stripCommentsAndStrings(String source) {
  final out = StringBuffer();
  final len = source.length;
  var i = 0;

  void scanCode({required bool stopAtBrace}) {
    var braceDepth = 0;
    while (i < len) {
      final c = source[i];
      final next = i + 1 < len ? source[i + 1] : '';

      if (c == '/' && next == '/') {
        while (i < len && source[i] != '\n') {
          out.write(' ');
          i++;
        }
        continue;
      }

      if (c == '/' && next == '*') {
        out.write('  ');
        i += 2;
        while (i < len) {
          if (source[i] == '*' && i + 1 < len && source[i + 1] == '/') {
            out.write('  ');
            i += 2;
            break;
          }
          out.write(source[i] == '\n' ? '\n' : ' ');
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
          if (source[i] == r'$' && i + 1 < len && source[i + 1] == '{') {
            out.write('  ');
            i += 2;
            scanCode(stopAtBrace: true);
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
          if (source[i] == r'$' && i + 1 < len && source[i + 1] == '{') {
            out.write('  ');
            i += 2;
            scanCode(stopAtBrace: true);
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

      if (stopAtBrace) {
        if (c == '{') {
          braceDepth++;
          out.write(' ');
          i++;
          continue;
        }
        if (c == '}') {
          if (braceDepth == 0) {
            out.write(' ');
            i++;
            return;
          }
          braceDepth--;
          out.write(' ');
          i++;
          continue;
        }
        out.write(c == '\n' ? '\n' : ' ');
        i++;
        continue;
      }

      out.write(c);
      i++;
    }
  }

  scanCode(stopAtBrace: false);
  return out.toString();
}

int _findMatching(
  String src,
  int openIndex,
  String openChar,
  String closeChar,
) {
  var depth = 0;
  for (var i = openIndex; i < src.length; i++) {
    final c = src[i];
    if (c == openChar) {
      depth++;
    } else if (c == closeChar) {
      depth--;
      if (depth == 0) return i;
    }
  }
  return src.length - 1;
}

int _findArrowBodyEnd(String src, int start) {
  var parens = 0;
  var braces = 0;
  var brackets = 0;
  for (var i = start; i < src.length; i++) {
    final c = src[i];
    if (c == '(') {
      parens++;
    } else if (c == ')') {
      if (parens == 0 && braces == 0 && brackets == 0) return i;
      parens--;
    } else if (c == '{') {
      braces++;
    } else if (c == '}') {
      if (parens == 0 && braces == 0 && brackets == 0) return i;
      braces--;
    } else if (c == '[') {
      brackets++;
    } else if (c == ']') {
      brackets--;
    } else if ((c == ';' || c == ',') &&
        parens == 0 &&
        braces == 0 &&
        brackets == 0) {
      return i;
    }
  }
  return src.length;
}

List<String> _splitTopLevelArgs(String argsText) {
  final args = <String>[];
  var parens = 0;
  var braces = 0;
  var brackets = 0;
  var start = 0;
  for (var i = 0; i < argsText.length; i++) {
    final c = argsText[i];
    if (c == '(') {
      parens++;
    } else if (c == ')') {
      parens--;
    } else if (c == '{') {
      braces++;
    } else if (c == '}') {
      braces--;
    } else if (c == '[') {
      brackets++;
    } else if (c == ']') {
      brackets--;
    } else if (c == ',' && parens == 0 && braces == 0 && brackets == 0) {
      args.add(argsText.substring(start, i).trim());
      start = i + 1;
    }
  }
  final tail = argsText.substring(start).trim();
  if (tail.isNotEmpty || args.isNotEmpty) args.add(tail);
  return args;
}

Map<String, _ReceiverKind> _discoverReceivers(String stripped) {
  final map = <String, _ReceiverKind>{};
  final joinPat = RegExp(r'\bJoinDao(?:<[^>]*>)?\s+([A-Za-z_]\w*)\b');
  final draftPat = RegExp(r'\bEditorDraftDao\s+([A-Za-z_]\w*)\b');
  final daoPat = RegExp(r'\bDao(?:<[^>]*>)?\s+([A-Za-z_]\w*)\b');
  for (final m in joinPat.allMatches(stripped)) {
    map[m.group(1)!] = _ReceiverKind.joinDao;
  }
  for (final m in draftPat.allMatches(stripped)) {
    map[m.group(1)!] = _ReceiverKind.editorDraftDao;
  }
  for (final m in daoPat.allMatches(stripped)) {
    map.putIfAbsent(m.group(1)!, () => _ReceiverKind.dao);
  }
  return map;
}

int _lineNumber(String src, int offset) =>
    '\n'.allMatches(src.substring(0, offset)).length;

bool _isNamedArg(String arg, String name) =>
    RegExp('^$name\\s*:').hasMatch(arg);

bool _hasTrxArg(String argsText, int spec, String txVar) {
  final args = _splitTopLevelArgs(argsText);
  if (spec == 0) {
    for (final arg in args) {
      if (_isNamedArg(arg, 'trx')) {
        return !RegExp(r'^trx\s*:\s*null\b').hasMatch(arg);
      }
    }
    return false;
  }
  final positional = args
      .where((a) => !RegExp(r'^[A-Za-z_]\w*\s*:').hasMatch(a))
      .toList();
  if (positional.length < spec) return false;
  final candidate = positional[spec - 1];
  return candidate != 'null' &&
      RegExp('\\b(?:$txVar|txn|trx|transaction)\\b').hasMatch(candidate);
}

void _scanBody({
  required String path,
  required String stripped,
  required List<String> rawLines,
  required int bodyStart,
  required int bodyEnd,
  required String txVar,
  required bool isNullableTx,
  required Map<String, _ReceiverKind> receivers,
  required List<String> violations,
}) {
  final body = stripped.substring(bodyStart, bodyEnd);

  // 1. Check direct DAO / JoinDao / EditorDraftDao calls inside tx scope.
  final callPat = RegExp(
    r'((?:[A-Za-z_]\w*\.)?[A-Za-z_]\w*)\.([A-Za-z_]\w*)\s*\(',
  );
  for (final m in callPat.allMatches(body)) {
    final fullReceiver = m.group(1)!;
    final method = m.group(2)!;
    if (fullReceiver == 'Dao' && _staticDaoMethods.contains(method)) continue;
    if (method == 'databaseHelper') continue;

    final simpleReceiver = fullReceiver.split('.').last;
    _ReceiverKind? kind = receivers[simpleReceiver];
    if (kind == null) {
      if (fullReceiver.endsWith('.dao') || simpleReceiver == 'dao') {
        kind = _ReceiverKind.dao;
      } else if (simpleReceiver.toLowerCase().contains('editordraftdao')) {
        kind = _ReceiverKind.editorDraftDao;
      } else if (simpleReceiver.toLowerCase().contains('joindao')) {
        kind = _ReceiverKind.joinDao;
      } else if (simpleReceiver.endsWith('Dao')) {
        kind = _ReceiverKind.dao;
      }
    }
    if (kind == null) continue;

    final specMap = switch (kind) {
      _ReceiverKind.dao => _daoMethodTrxSpec,
      _ReceiverKind.joinDao => _joinDaoMethodTrxSpec,
      _ReceiverKind.editorDraftDao => _editorDraftDaoMethodTrxSpec,
    };
    final spec = specMap[method];
    if (spec == null) continue;

    final openParen = m.end - 1;
    final closeParen = _findMatching(body, openParen, '(', ')');
    final argsText = body.substring(openParen + 1, closeParen);
    final lineIdx = _lineNumber(stripped, bodyStart + m.start);
    if (_hasAllowComment(rawLines, lineIdx)) continue;

    if (!_hasTrxArg(argsText, spec, txVar)) {
      violations.add(
        '$path:${lineIdx + 1}: $fullReceiver.$method(...) inside tx scope ($txVar) omits trx',
      );
    }
  }

  // 2. Check runInTransactionOrSavepoint calls forward `transaction:`.
  final spPat = RegExp(r'\brunInTransactionOrSavepoint\s*(?:<[^>]*>)?\s*\(');
  for (final m in spPat.allMatches(body)) {
    final openParen = m.end - 1;
    final closeParen = _findMatching(body, openParen, '(', ')');
    final argsText = body.substring(openParen + 1, closeParen);
    final lineIdx = _lineNumber(stripped, bodyStart + m.start);
    if (_hasAllowComment(rawLines, lineIdx)) continue;
    final args = _splitTopLevelArgs(argsText);
    final hasTxParam = args.any(
      (a) =>
          _isNamedArg(a, 'transaction') && RegExp('\\b$txVar\\b').hasMatch(a),
    );
    if (!hasTxParam) {
      violations.add(
        '$path:${lineIdx + 1}: runInTransactionOrSavepoint inside tx scope ($txVar) must pass transaction: $txVar',
      );
    }
  }

  // 3. Forbid direct nested startTransaction / runResultTransaction / .transaction.
  if (!isNullableTx) {
    final nestedPat = RegExp(
      r'(?:\bstartTransaction|\brunResultTransaction|\.transaction)\s*(?:<[^>]*>)?\s*\(',
    );
    for (final m in nestedPat.allMatches(body)) {
      final lineIdx = _lineNumber(stripped, bodyStart + m.start);
      if (_hasAllowComment(rawLines, lineIdx)) continue;
      violations.add(
        '$path:${lineIdx + 1}: nested ${m.group(0)!.trim()} inside tx scope ($txVar) can deadlock; thread trx or use runInTransactionOrSavepoint',
      );
    }
  }
}

void main() {
  test('lib/src/data/ has no unthreaded DAO calls or nested transactions', () {
    final violations = <String>[];

    final txCallPat = RegExp(
      r'\b(?:startTransaction|runResultTransaction|runInTransactionOrSavepoint)\s*(?:<[^>]*>)?\s*\(',
    );
    final txFnPat = RegExp(
      r'\b([A-Za-z_]\w*)\s*\(([^()]*\bTransaction(\?)?\s+([A-Za-z_]\w*)[^()]*)\)\s*(?:async\s*)?(\{|=>)',
    );

    for (final file in _dartFilesIn('lib/src/data')) {
      final path = file.path.replaceAll(r'\', '/');
      if (_infrastructureFiles.contains(path)) continue;

      final source = file.readAsStringSync();
      final rawLines = source.split('\n');
      final stripped = _stripCommentsAndStrings(source);
      final receivers = _discoverReceivers(stripped);

      // Scan inline closures passed to startTransaction / runResultTransaction / runInTransactionOrSavepoint.
      for (final m in txCallPat.allMatches(stripped)) {
        final openParen = m.end - 1;
        final closeParen = _findMatching(stripped, openParen, '(', ')');
        final argsText = stripped.substring(openParen + 1, closeParen);
        final closurePat = RegExp(
          r'(?:^|,|\baction\s*:)\s*\(\s*([A-Za-z_]\w*)\s*\)\s*(?:async\s*)?(\{|=>)',
        );
        final cm = closurePat.firstMatch(argsText);
        if (cm != null) {
          final txVar = cm.group(1)!;
          if (txVar != '_') {
            final bodyMarker = cm.group(2)!;
            final markerPos = openParen + 1 + cm.end - bodyMarker.length;
            if (bodyMarker == '{') {
              final end = _findMatching(stripped, markerPos, '{', '}');
              _scanBody(
                path: path,
                stripped: stripped,
                rawLines: rawLines,
                bodyStart: markerPos + 1,
                bodyEnd: end,
                txVar: txVar,
                isNullableTx: false,
                receivers: receivers,
                violations: violations,
              );
            } else {
              final start = markerPos + 2;
              final end = _findArrowBodyEnd(stripped, start);
              _scanBody(
                path: path,
                stripped: stripped,
                rawLines: rawLines,
                bodyStart: start,
                bodyEnd: end,
                txVar: txVar,
                isNullableTx: false,
                receivers: receivers,
                violations: violations,
              );
            }
          }
        }
      }

      // Scan named and local Transaction / Transaction? helper functions.
      for (final m in txFnPat.allMatches(stripped)) {
        final isNullableTx = m.group(3) == '?';
        final txVar = m.group(4)!;
        final bodyMarker = m.group(5)!;
        final markerPos = m.end - bodyMarker.length;
        if (bodyMarker == '{') {
          final end = _findMatching(stripped, markerPos, '{', '}');
          _scanBody(
            path: path,
            stripped: stripped,
            rawLines: rawLines,
            bodyStart: markerPos + 1,
            bodyEnd: end,
            txVar: txVar,
            isNullableTx: isNullableTx,
            receivers: receivers,
            violations: violations,
          );
        } else {
          final start = markerPos + 2;
          final end = _findArrowBodyEnd(stripped, start);
          _scanBody(
            path: path,
            stripped: stripped,
            rawLines: rawLines,
            bodyStart: start,
            bodyEnd: end,
            txVar: txVar,
            isNullableTx: isNullableTx,
            receivers: receivers,
            violations: violations,
          );
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          'Found ${violations.length} SQLite transaction hazard(s):\n${violations.join('\n')}',
    );
  });
}
