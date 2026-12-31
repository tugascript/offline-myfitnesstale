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

List<String> _discoverFeatureFolders() {
  final uiDir = Directory('lib/src/ui');
  if (!uiDir.existsSync()) return const [];
  return uiDir
      .listSync()
      .whereType<Directory>()
      .map((d) => d.path.replaceAll(r'\', '/').split('/').last)
      .where((name) => name != 'core' && name != 'common')
      .toList()
    ..sort();
}

final List<String> _featureFolders = _discoverFeatureFolders();

final RegExp _allowPattern = RegExp(r'//\s*design-system-allow:\s*\S+');

final Map<RegExp, String> _bannedPrimitives = {
  RegExp(r'(?<![\w.])Scaffold\s*\('): 'AppScaffold',
  RegExp(r'(?<![\w.])BottomNavigationBar\s*\('): 'AppBottomNavBar',
  RegExp(r'(?<![\w.])ExpansionTile\s*\('): 'AppExpandingSection',
  RegExp(r'(?<![\w.])Card\s*\('): 'AppCard',
  RegExp(r'(?<![\w.])ElevatedButton(?:\.icon)?\s*\('): 'AppElevatedButton',
  RegExp(r'(?<![\w.])FilledButton(?:\.icon)?\s*\('):
      'AppElevatedButton / AppOutlinedButton',
  RegExp(r'(?<![\w.])OutlinedButton(?:\.icon)?\s*\('): 'AppOutlinedButton',
  RegExp(r'(?<![\w.])TextButton(?:\.icon)?\s*\('): 'AppTextButton',
  RegExp(r'(?<![\w.])IconButton(?:\.\w+)?\s*\('):
      'AppIconButton / AppEditIconButton / AppDeleteIconButton',
  RegExp(r'(?<![\w.])FloatingActionButton(?:\.\w+)?\s*\('): 'AppFab',
  RegExp(r'(?<![\w.])Text(?:Form)?Field\s*\('): 'AppTextFormField',
  RegExp(r'(?<![\w.])DropdownButton(?:FormField)?(?:<[^>]+>)?\s*\('):
      'AppDropdown',
  RegExp(r'(?<![\w.])Switch(?:ListTile)?\s*\('):
      'AppSwitch / AppSwitchTile / AppIconsSwitch',
  RegExp(r'(?<![\w.])Checkbox(?:ListTile)?\s*\('):
      'AppCheckbox / AppCheckboxTile',
  RegExp(r'(?<![\w.])(?:Alert|Simple)?Dialog\s*\('):
      'AppModal / AppConfirmationDialog',
  RegExp(r'(?<![\w.])show(?:General)?Dialog(?:<[^>]+>)?\s*\('):
      'showAppModal / showAppConfirmationDialog',
  RegExp(r'(?<![\w.])showModalBottomSheet(?:<[^>]+>)?\s*\('):
      'showAppBottomSheet / showAppWheelPicker',
  RegExp(r'(?<![\w.])ModalBottomSheetRoute(?:<[^>]+>)?\s*\('):
      'showAppBottomSheet / showAppWheelPicker',
  RegExp(r'(?<![\w.])ScaffoldMessenger\b'):
      'AppSnackBar.showInfo / showSuccess / showError',
  RegExp(r'(?<![\w.])SnackBar\s*\('):
      'AppSnackBar.showInfo / showSuccess / showError',
  RegExp(r'(?<![\w.])SegmentedButton(?:<[^>]+>)?\s*\('): 'AppSegmentedButton',
  RegExp(r'(?<![\w.])LinearProgressIndicator\s*\('): 'AppLinearProgressBar',
  RegExp(r'(?<![\w.])CircularProgressIndicator(?:\.adaptive)?\s*\('):
      'AppSkeleton / AppPaginatedList (or // design-system-allow: <reason>)',
  RegExp(r'(?<![\w.])(?:Filter|Choice|Action|Input|Raw)?Chip\s*\('):
      'AppChip / AppBadge',
  RegExp(r'(?<![\w.])Cupertino(?:Switch|Button)\s*\('):
      'AppSwitch / AppElevatedButton / AppOutlinedButton',
  RegExp(r'(?<![\w.])showDatePicker\s*\('): 'AppDatePickerField',
  RegExp(r'(?<![\w.])showTimePicker\s*\('): 'AppTimePickerField',
  RegExp(r'(?<![\w.])showDateRangePicker\s*\('): 'AppDateRangeFilterBar',
  RegExp(r'(?<![\w.])(?:Sliver)?Skeletonizer(?:\.\w+)?\s*\('):
      'AppSkeleton / AppSkeleton.sliver',
};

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
  if (_allowPattern.hasMatch(rawLines[lineIndex])) {
    return true;
  }
  if (lineIndex > 0 && _allowPattern.hasMatch(rawLines[lineIndex - 1])) {
    return true;
  }
  return false;
}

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

    // Block comment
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

void main() {
  group('Design System Architecture Guard', () {
    test('lib/src/ui/core/design_system/ has zero domain, common, or feature imports', () {
      final violations = <String>[];
      final featureAlternation = _featureFolders.map(RegExp.escape).join('|');
      final forbiddenImport = RegExp(
        '''(?:import|export)\\s+['"][^'"]*(data/|ui/common/|common/|ui/($featureAlternation)/)''',
      );

      for (final file in _dartFilesIn('lib/src/ui/core/design_system')) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (forbiddenImport.hasMatch(lines[i])) {
            violations.add('${file.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Design system primitives must remain domain-agnostic:\n${violations.join('\n')}',
      );
    });

    test('lib/src/ui/common/ never imports feature folders', () {
      final violations = <String>[];
      final featureAlternation = _featureFolders.map(RegExp.escape).join('|');
      final featureImport = RegExp(
        '''(?:import|export)\\s+['"][^'"]*(?:^|/)($featureAlternation)/''',
      );

      for (final file in _dartFilesIn('lib/src/ui/common')) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.contains('data/repositories/')) {
            continue;
          }
          if (featureImport.hasMatch(line)) {
            violations.add('${file.path}:${i + 1}: ${line.trim()}');
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Shared common/ widgets must not depend on feature folders:\n${violations.join('\n')}',
      );
    });

    test('lib/src/ui/ has zero rounded-corner or circular geometry usages', () {
      final violations = <String>[];
      final roundedPattern = RegExp(
        r'BorderRadius(?:Directional)?\.(?!zero\b)|Radius\.(?:circular|elliptical)\s*\(|(?:RoundedRectangle|ContinuousRectangle|Stadium|Circle|Oval)Border\s*\(|BoxShape\.circle\b|Clip(?:Oval|RRect)\s*\(',
      );

      for (final file in _dartFilesIn('lib/src/ui')) {
        final source = file.readAsStringSync();
        final rawLines = source.split('\n');
        final strippedLines = _stripCommentsAndStrings(source).split('\n');

        for (var i = 0; i < strippedLines.length; i++) {
          if (roundedPattern.hasMatch(strippedLines[i]) &&
              !_hasAllowComment(rawLines, i)) {
            violations.add(
              '${file.path}:${i + 1}: rounded/circular geometry is forbidden (keep surfaces square)',
            );
          }
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('lib/src/ui/ uses aspect-specific MediaQuery.*Of instead of MediaQuery.of', () {
      final violations = <String>[];
      final mediaQueryOfPattern = RegExp(r'\bMediaQuery\.of\s*\(');

      for (final file in _dartFilesIn('lib/src/ui')) {
        final source = file.readAsStringSync();
        final rawLines = source.split('\n');
        final strippedLines = _stripCommentsAndStrings(source).split('\n');

        for (var i = 0; i < strippedLines.length; i++) {
          if (mediaQueryOfPattern.hasMatch(strippedLines[i]) &&
              !_hasAllowComment(rawLines, i)) {
            violations.add(
              '${file.path}:${i + 1}: use aspect-specific MediaQuery.*Of(context) instead of MediaQuery.of(context)',
            );
          }
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('common/ and feature UI files use Design System primitives instead of raw Material widgets', () {
      final violations = <String>[];
      final uiRoots = [
        'lib/src/ui/common',
        for (final feature in _featureFolders) 'lib/src/ui/$feature',
      ];

      for (final root in uiRoots) {
        for (final file in _dartFilesIn(root)) {
          final normalizedPath = file.path.replaceAll(r'\', '/');
          if (normalizedPath.contains('/view_models/') ||
              normalizedPath.contains('/utils/')) {
            continue;
          }

          final source = file.readAsStringSync();
          final rawLines = source.split('\n');
          final strippedLines = _stripCommentsAndStrings(source).split('\n');

          for (var i = 0; i < strippedLines.length; i++) {
            final line = strippedLines[i];
            if (line.trim().isEmpty) continue;

            for (final entry in _bannedPrimitives.entries) {
              if (entry.key.hasMatch(line) && !_hasAllowComment(rawLines, i)) {
                violations.add(
                  '${file.path}:${i + 1}: raw Material primitive detected -> use ${entry.value} (see DESIGN_SYSTEM.md)',
                );
              }
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found ${violations.length} raw Material widget violation(s):\n${violations.join('\n')}',
      );
    });

    test('UI widgets do not accept ThemeData, AppSizes, or AppColorsExtension as constructor fields', () {
      final violations = <String>[];
      final tokenFieldPattern = RegExp(
        r'(?<!static\s)\bfinal\s+(?:ThemeData|AppSizes|AppBarTokens|AppColorsExtension)\b',
      );

      for (final file in _dartFilesIn('lib/src/ui')) {
        final normalizedPath = file.path.replaceAll(r'\', '/');
        if (normalizedPath.contains('/core/themes/') ||
            normalizedPath.contains('/core/design_system/tokens/')) {
          continue;
        }
        final source = file.readAsStringSync();
        final strippedLines = _stripCommentsAndStrings(source).split('\n');
        for (var i = 0; i < strippedLines.length; i++) {
          if (tokenFieldPattern.hasMatch(strippedLines[i])) {
            violations.add(
              '${file.path}:${i + 1}: resolve tokens from BuildContext instead of storing ThemeData/AppSizes/AppColorsExtension',
            );
          }
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('common/ and feature UI files use AppColorsExtension instead of hardcoded Colors.* or Color(0x...)', () {
      final violations = <String>[];
      final colorPattern = RegExp(
        r'\bColors\.(?!transparent\b)[a-zA-Z_]\w*|\bColor\s*\(\s*0x[0-9a-fA-F]+\s*\)',
      );
      final uiRoots = [
        'lib/src/ui/common',
        for (final feature in _featureFolders) 'lib/src/ui/$feature',
      ];

      for (final root in uiRoots) {
        for (final file in _dartFilesIn(root)) {
          final source = file.readAsStringSync();
          final rawLines = source.split('\n');
          final strippedLines = _stripCommentsAndStrings(source).split('\n');

          for (var i = 0; i < strippedLines.length; i++) {
            final line = strippedLines[i];
            if (line.trim().isEmpty) continue;
            if (colorPattern.hasMatch(line) && !_hasAllowComment(rawLines, i)) {
              violations.add(
                '${file.path}:${i + 1}: hardcoded Colors.* detected -> use context.appColors / AppColorsExtension',
              );
            }
          }
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found ${violations.length} hardcoded Colors.* violation(s):\n${violations.join('\n')}',
      );
    });
  });
}
