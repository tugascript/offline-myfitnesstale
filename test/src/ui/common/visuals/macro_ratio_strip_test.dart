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

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/ui/common/common.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';

Widget _wrap(Widget child, {ThemeData? theme, double textScale = 1.0}) {
  return MaterialApp(
    theme: theme ?? ThemeGenerator.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(320, 640),
        disableAnimations: true,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

void main() {
  group('MacroColors', () {
    test('uses distinct hues from Calories in both Light and Dark themes', () {
      for (final colors in [
        AppColorsExtension.light,
        AppColorsExtension.dark,
      ]) {
        final p = MacroColors.protein(colors);
        final c = MacroColors.carbs(colors);
        final f = MacroColors.fat(colors);

        expect(p, colors.info);
        expect(c, colors.accentTeal);
        expect(f, colors.accentPurple);
        expect({p, c, f, colors.primaryEmphasis}.length, 4);
      }
    });
  });

  group('MacroRatioStrip', () {
    testWidgets('computes 4/4/9 calorie-weighted shares and semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        // P: 25*4=100, C: 25*4=100, F: 22.222...*9=200 => 25% / 25% / 50%
        await tester.pumpWidget(
          _wrap(
            const MacroRatioStrip(
              protein: 25,
              carbs: 25,
              fat: 200 / 9,
              showLegend: true,
            ),
            textScale: 2.0,
          ),
        );

        final semantics = tester.getSemantics(
          find.bySemanticsLabel('Macro split'),
        );
        expect(semantics.label, 'Macro split');
        expect(semantics.value, 'Protein 25%, Carbs 25%, Fat 50%');
        expect(find.text('Protein 25%'), findsOneWidget);
        expect(find.text('Carbs 25%'), findsOneWidget);
        expect(find.text('Fat 50%'), findsOneWidget);
        expect(tester.takeException(), isNull);
        // Flush async GoogleFonts system-font relayout callback before teardown.
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      } finally {
        handle.dispose();
      }
    });

    testWidgets('handles all-zero macros and single-macro foods', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _wrap(
            const MacroRatioStrip(
              protein: 0,
              carbs: 0,
              fat: 0,
              emptyLabel: 'No macros logged yet',
            ),
          ),
        );
        expect(find.text('No macros logged yet'), findsOneWidget);
        expect(
          tester.getSemantics(find.bySemanticsLabel('Macro split')).value,
          'No macros logged yet',
        );

        await tester.pumpWidget(
          _wrap(
            const MacroRatioStrip(
              protein: 0,
              carbs: 0,
              fat: 14,
              showLegend: true,
            ),
            theme: ThemeGenerator.darkTheme,
          ),
        );
        expect(find.text('Fat 100%'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    });

    testWidgets('bypasses TweenAnimationBuilder when animate is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              disableAnimations: false,
            ),
            child: Scaffold(
              body: MacroRatioStrip(
                protein: 30,
                carbs: 40,
                fat: 10,
                animate: false,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.byWidgetPredicate((w) => w is TweenAnimationBuilder),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
