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

List<String> _discoverPilotSvgs() {
  final paths = <String>[];
  for (final dirPath in const [
    'assets/svgs/categories',
    'assets/svgs/empty_states',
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all pilot SVGs satisfy size, geometry, token-color, compilation, license, and usage rules', () async {
    final svgPaths = _discoverPilotSvgs();
    expect(svgPaths.length, 7);

    final hexPattern = RegExp(r'#[0-9A-Fa-f]{3,8}');
    final roundedPattern = RegExp(r'\b(?:rx|ry)\s*=');
    final licenseText = await rootBundle.loadString('THIRD_PARTY_LICENSES.md');
    expect(licenseText.trim(), isNotEmpty);

    final combinedSource = Directory('lib/src')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .map((f) => f.readAsStringSync())
        .join('\n');

    final light = AppColorsExtension.light;
    for (final assetPath in svgPaths) {
      final file = File(assetPath);
      final bytes = file.readAsBytesSync();
      expect(bytes.length, lessThan(4096), reason: '$assetPath > 4 KB');

      final content = file.readAsStringSync();
      expect(content, contains('<svg'));
      expect(content, contains('viewBox="'));
      expect(content, contains('stroke-linecap="square"'));
      expect(content, contains('stroke-linejoin="miter"'));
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
}
