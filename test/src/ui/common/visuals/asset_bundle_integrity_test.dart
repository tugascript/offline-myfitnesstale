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

const List<String> _pilotSvgAssets = [
  'assets/svgs/categories/workout_plans.svg',
  'assets/svgs/categories/weight_goals.svg',
  'assets/svgs/categories/exercises.svg',
  'assets/svgs/categories/nutrition.svg',
  'assets/svgs/empty_states/empty_workout_plan.svg',
  'assets/svgs/empty_states/empty_macro_goal.svg',
  'assets/svgs/empty_states/empty_meals.svg',
];

const Set<String> _allowedHexTokens = {
  '#FF6B00',
  '#111111',
  '#777777',
  '#E5E5E5',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Pilot SVG Asset Bundle Integrity', () {
    test('all 7 SVGs meet size, stroke, square-geometry, and token rules', () {
      final hexPattern = RegExp(r'#[0-9A-Fa-f]{3,8}');
      final roundedPattern = RegExp(r'\b(?:rx|ry)\s*=');

      for (final assetPath in _pilotSvgAssets) {
        final file = File(assetPath);
        expect(file.existsSync(), isTrue, reason: 'Missing $assetPath');

        final bytes = file.readAsBytesSync();
        expect(
          bytes.length,
          lessThan(4096),
          reason: '$assetPath exceeds 4 KB (${bytes.length} bytes)',
        );

        final content = file.readAsStringSync();
        expect(content, contains('<svg'));
        expect(content, contains('viewBox="'));
        expect(content, contains('stroke-linecap="square"'));
        expect(content, contains('stroke-linejoin="miter"'));
        expect(
          roundedPattern.hasMatch(content),
          isFalse,
          reason: '$assetPath must not use rounded rx/ry corners',
        );

        final hexMatches = hexPattern
            .allMatches(content)
            .map((m) => m.group(0)!.toUpperCase())
            .toSet();
        expect(
          hexMatches.difference(_allowedHexTokens),
          isEmpty,
          reason:
              '$assetPath contains disallowed hex color(s): '
              '${hexMatches.difference(_allowedHexTokens)}',
        );
      }
    });

    test('all 7 SVGs compile via ThemedSvgLoader', () async {
      final light = AppColorsExtension.light;
      for (final assetPath in _pilotSvgAssets) {
        final loader = ThemedSvgLoader(
          assetName: assetPath,
          accentColor: light.primaryEmphasis,
          primaryStrokeColor: light.textPrimary,
          subtleStrokeColor: light.textSubtle,
          surfaceFillColor: light.surfaceVariant,
          assetBundle: rootBundle,
        );
        final bytes = await loader.loadBytes(null);
        expect(bytes.lengthInBytes, greaterThan(0), reason: assetPath);
      }
    });

    test(
      'THIRD_PARTY_LICENSES.md is bundled and documents every SVG',
      () async {
        final text = await rootBundle.loadString('THIRD_PARTY_LICENSES.md');
        expect(text.trim(), isNotEmpty);
        for (final assetPath in _pilotSvgAssets) {
          expect(text, contains(assetPath));
        }
      },
    );

    test(
      'every SVG under categories/ and empty_states/ has a live consumer',
      () {
        final dartFiles = Directory('lib/src')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .toList();
        final combinedSource = dartFiles
            .map((f) => f.readAsStringSync())
            .join('\n');

        for (final dirPath in const [
          'assets/svgs/categories',
          'assets/svgs/empty_states',
        ]) {
          final dir = Directory(dirPath);
          expect(dir.existsSync(), isTrue, reason: 'Missing $dirPath');
          for (final entity in dir.listSync().whereType<File>()) {
            final normalized = entity.path.replaceAll(r'\', '/');
            expect(
              combinedSource.contains(normalized),
              isTrue,
              reason: 'Unreferenced SVG asset in lib/src: $normalized',
            );
          }
        }
      },
    );
  });
}
