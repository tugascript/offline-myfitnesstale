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

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';

void main() {
  group('ThemedSvgLoader', () {
    test('maps all 4 placeholder tokens and preserves 8-digit hex alpha', () {
      final light = AppColorsExtension.light;
      final loader = ThemedSvgLoader(
        assetName: 'assets/svgs/categories/exercises.svg',
        accentColor: light.primaryEmphasis,
        primaryStrokeColor: light.textPrimary,
        subtleStrokeColor: light.textSubtle,
        surfaceFillColor: light.surfaceVariant,
      );

      final mapper = loader.colorMapper!;
      expect(
        mapper.substitute(null, 'path', 'stroke', const Color(0xFFFF6B00)),
        light.primaryEmphasis,
      );
      expect(
        mapper.substitute(null, 'path', 'stroke', const Color(0xFF111111)),
        light.textPrimary,
      );
      expect(
        mapper.substitute(null, 'path', 'stroke', const Color(0xFF777777)),
        light.textSubtle,
      );
      expect(
        mapper.substitute(null, 'rect', 'fill', const Color(0xFFE5E5E5)),
        light.surfaceVariant,
      );

      // Preserve alpha channel on semi-transparent placeholder token.
      const semiAccent = Color(0x80FF6B00);
      final mappedSemi = mapper.substitute(null, 'rect', 'fill', semiAccent);
      expect(
        mappedSemi.toARGB32() & 0x00FFFFFF,
        light.primaryEmphasis.toARGB32() & 0x00FFFFFF,
      );
      expect(mappedSemi.a, closeTo(semiAccent.a, 0.001));

      // Leave unrelated colors untouched.
      const unrelated = Color(0xFF123456);
      expect(mapper.substitute(null, 'path', 'fill', unrelated), unrelated);
    });

    test(
      'produces distinct cacheKeys across Light/Dark and accent overrides',
      () {
        final light = AppColorsExtension.light;
        final dark = AppColorsExtension.dark;

        final lightLoader = ThemedSvgLoader(
          assetName: 'assets/svgs/categories/nutrition.svg',
          accentColor: light.primaryEmphasis,
          primaryStrokeColor: light.textPrimary,
          subtleStrokeColor: light.textSubtle,
          surfaceFillColor: light.surfaceVariant,
          assetBundle: rootBundle,
        );
        final darkLoader = ThemedSvgLoader(
          assetName: 'assets/svgs/categories/nutrition.svg',
          accentColor: dark.primaryEmphasis,
          primaryStrokeColor: dark.textPrimary,
          subtleStrokeColor: dark.textSubtle,
          surfaceFillColor: dark.surfaceVariant,
          assetBundle: rootBundle,
        );
        final overrideLoader = ThemedSvgLoader(
          assetName: 'assets/svgs/categories/nutrition.svg',
          accentColor: light.accentTeal,
          primaryStrokeColor: light.textPrimary,
          subtleStrokeColor: light.textSubtle,
          surfaceFillColor: light.surfaceVariant,
          assetBundle: rootBundle,
        );
        final equalLightLoader = ThemedSvgLoader(
          assetName: 'assets/svgs/categories/nutrition.svg',
          accentColor: light.primaryEmphasis,
          primaryStrokeColor: light.textPrimary,
          subtleStrokeColor: light.textSubtle,
          surfaceFillColor: light.surfaceVariant,
          assetBundle: rootBundle,
        );

        expect(lightLoader, equals(equalLightLoader));
        expect(lightLoader.hashCode, equals(equalLightLoader.hashCode));
        expect(
          lightLoader.cacheKey(null),
          equals(equalLightLoader.cacheKey(null)),
        );

        expect(lightLoader, isNot(equals(darkLoader)));
        expect(
          lightLoader.cacheKey(null),
          isNot(equals(darkLoader.cacheKey(null))),
        );

        expect(lightLoader, isNot(equals(overrideLoader)));
        expect(
          lightLoader.cacheKey(null),
          isNot(equals(overrideLoader.cacheKey(null))),
        );
      },
    );
  });
}
