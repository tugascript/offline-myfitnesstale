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

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';

const Set<String> _allowedHexTokens = {
  '#FF6B00',
  '#111111',
  '#777777',
  '#E5E5E5',
};

List<String> _discoverBlueprintSvgs() {
  final paths = <String>[];
  for (final dirPath in const [
    'assets/svgs/categories',
    'assets/svgs/empty_states',
    'assets/svgs/navigation',
    'assets/svgs/cardio',
    'assets/svgs/equipment',
    'assets/svgs/nutrition',
  ]) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) continue;
    for (final file in dir.listSync().whereType<File>()) {
      if (file.path.endsWith('.svg')) {
        paths.add(file.path.replaceAll(r'\', '/'));
      }
    }
  }
  paths.sort();
  return paths;
}

String _stripDartComments(String source) {
  final out = StringBuffer();
  final len = source.length;
  var i = 0;
  while (i < len) {
    final c = source[i];
    final next = i + 1 < len ? source[i + 1] : '';
    if (c == '/' && next == '/') {
      while (i < len && source[i] != '\n') {
        i++;
      }
      continue;
    }
    if (c == '/' && next == '*') {
      i += 2;
      while (i < len) {
        if (source[i] == '*' && i + 1 < len && source[i + 1] == '/') {
          i += 2;
          break;
        }
        if (source[i] == '\n') out.write('\n');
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
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all blueprint SVGs satisfy size, geometry, token-color, compilation, license, and usage rules', () async {
    final svgPaths = _discoverBlueprintSvgs();
    expect(svgPaths.length, 50);

    final hexPattern = RegExp(r'#[0-9A-Fa-f]{3,8}');
    final roundedPattern = RegExp(r'\b(?:rx|ry)\s*=');
    final licenseText = await rootBundle.loadString('THIRD_PARTY_LICENSES.md');
    expect(licenseText.trim(), isNotEmpty);

    final combinedSource = Directory('lib/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .map((f) => _stripDartComments(f.readAsStringSync()))
        .join('\n');

    final light = AppColorsExtension.light;
    for (final assetPath in svgPaths) {
      final file = File(assetPath);
      final bytes = file.readAsBytesSync();
      expect(bytes.length, lessThan(4096), reason: '$assetPath > 4 KB');

      final content = file.readAsStringSync();
      expect(content, contains('<svg'));
      final isNavigation = assetPath.startsWith('assets/svgs/navigation/');
      final isThumbnailCategory = const [
        'assets/svgs/cardio/',
        'assets/svgs/equipment/',
        'assets/svgs/nutrition/',
      ].any(assetPath.startsWith);

      if (assetPath.startsWith('assets/svgs/categories/')) {
        expect(content, contains('viewBox="0 0 64 64"'), reason: assetPath);
      } else if (assetPath.startsWith('assets/svgs/empty_states/')) {
        expect(content, contains('viewBox="0 0 160 100"'), reason: assetPath);
      } else if (isNavigation) {
        expect(content, contains('viewBox="0 0 32 32"'), reason: assetPath);
      } else if (isThumbnailCategory) {
        expect(content, contains('viewBox="0 0 64 64"'), reason: assetPath);
      }
      if (isNavigation || isThumbnailCategory) {
        expect(
          content.toUpperCase(),
          isNot(contains('#E5E5E5')),
          reason: '$assetPath must not use opaque #E5E5E5 fills',
        );
      }
      expect(content, contains('stroke-linecap="square"'));
      expect(content, contains('stroke-linejoin="miter"'));
      expect(
        content,
        isNot(contains('stroke-linecap="round"')),
        reason: '$assetPath must not use round linecaps',
      );
      expect(
        content,
        isNot(contains('stroke-linejoin="round"')),
        reason: '$assetPath must not use round linejoins',
      );
      if (isThumbnailCategory ||
          assetPath == 'assets/svgs/empty_states/empty_search.svg') {
        expect(
          content,
          isNot(contains('<polyline')),
          reason: '$assetPath must not use corner-tick polylines',
        );
      }
      expect(roundedPattern.hasMatch(content), isFalse, reason: assetPath);

      final disallowed = hexPattern
          .allMatches(content)
          .map((m) => m.group(0)!.toUpperCase())
          .toSet()
          .difference(_allowedHexTokens);
      expect(disallowed, isEmpty, reason: '$assetPath: $disallowed');

      final loader = ThemedSvgLoader(
        assetName: assetPath,
        accentColor: light.primaryEmphasis,
        primaryStrokeColor: light.textPrimary,
        subtleStrokeColor: light.textSubtle,
        surfaceFillColor: light.surfaceVariant,
        assetBundle: rootBundle,
      );
      expect((await loader.loadBytes(null)).lengthInBytes, greaterThan(0));
      expect(licenseText, contains(assetPath));
      expect(combinedSource, contains(assetPath), reason: assetPath);
    }
  });

  test(
    'lib/src/ui/ contains zero emojis (excluding text checkmark U+2713)',
    () {
      final emojiPattern = RegExp(
        r'[\u200D\uFE0F\u{1F000}-\u{1FAFF}\u2600-\u2712\u2714-\u27BF]',
        unicode: true,
      );
      final violations = <String>[];
      for (final file
          in Directory('lib/src/ui')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final lines = _stripDartComments(file.readAsStringSync()).split('\n');
        for (var i = 0; i < lines.length; i++) {
          if (emojiPattern.hasMatch(lines[i])) {
            violations.add('${file.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    },
  );
}
