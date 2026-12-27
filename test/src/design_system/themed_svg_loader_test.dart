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

ThemedSvgLoader _makeLoader(
  AppColorsExtension colors, {
  String assetName = 'assets/svgs/categories/nutrition.svg',
  Color? accent,
}) => ThemedSvgLoader(
  assetName: assetName,
  accentColor: accent ?? colors.primaryEmphasis,
  primaryStrokeColor: colors.textPrimary,
  subtleStrokeColor: colors.textSubtle,
  surfaceFillColor: colors.surfaceVariant,
  assetBundle: rootBundle,
);

void main() {
  group('ThemedSvgLoader', () {
    test('maps all 4 placeholder tokens and preserves 8-digit hex alpha', () {
      final light = AppColorsExtension.light;
      final mapper = _makeLoader(
        light,
        assetName: 'assets/svgs/categories/exercises.svg',
      ).colorMapper!;

      final cases = <(Color, Color)>[
        (const Color(0xFFFF6B00), light.primaryEmphasis),
        (const Color(0xFF111111), light.textPrimary),
        (const Color(0xFF777777), light.textSubtle),
        (const Color(0xFFE5E5E5), light.surfaceVariant),
        (const Color(0xFF123456), const Color(0xFF123456)),
      ];
      for (final (input, expected) in cases) {
        expect(mapper.substitute(null, 'path', 'stroke', input), expected);
      }

      const semiAccent = Color(0x80FF6B00);
      final mappedSemi = mapper.substitute(null, 'rect', 'fill', semiAccent);
      expect(
        mappedSemi.toARGB32() & 0x00FFFFFF,
        light.primaryEmphasis.toARGB32() & 0x00FFFFFF,
      );
      expect(mappedSemi.a, closeTo(semiAccent.a, 0.001));
    });

    test('isolates cacheKeys across Light/Dark and accent overrides', () {
      final light = AppColorsExtension.light;
      final lightA = _makeLoader(light);
      final lightB = _makeLoader(light);
      final dark = _makeLoader(AppColorsExtension.dark);
      final override = _makeLoader(light, accent: light.accentTeal);

      expect(lightA, equals(lightB));
      expect(lightA.hashCode, equals(lightB.hashCode));
      expect(lightA.cacheKey(null), equals(lightB.cacheKey(null)));

      for (final other in [dark, override]) {
        expect(lightA, isNot(equals(other)));
        expect(lightA.cacheKey(null), isNot(equals(other.cacheKey(null))));
      }
    });
  });
}
