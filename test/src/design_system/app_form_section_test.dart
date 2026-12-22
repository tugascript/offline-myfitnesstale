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
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';

void main() {
  final testTheme = ThemeData.light().copyWith(
    cardTheme: const CardThemeData(elevation: 0),
    extensions: [AppColorsExtension.fromBrightness(Brightness.light)],
  );

  group('AppFormSection', () {
    testWidgets(
      'renders Title Case title, icon, subtitle, trailing, and flat borderless AppCard',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: testTheme,
            home: const Scaffold(
              body: AppFormSection(
                title: 'Basics',
                icon: Icons.tune,
                subtitle: 'Core details for this item',
                trailing: Text('Optional'),
                child: Text('Form body'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final titleText = tester.widget<Text>(find.text('Basics'));
        expect(titleText.style?.fontWeight, FontWeight.bold);
        expect(
          titleText.style?.fontSize,
          AppSizes.forWidth(800).sectionTitleFontSize,
        );
        expect(find.byIcon(Icons.tune), findsOneWidget);
        expect(find.text('Core details for this item'), findsOneWidget);
        expect(find.text('Optional'), findsOneWidget);
        expect(find.text('Form body'), findsOneWidget);

        final card = tester.widget<AppCard>(find.byType(AppCard));
        expect(card.fullWidth, isTrue);
        expect(card.elevation, isNull);
        expect(card.borderColor, isNull);

        final materialCardFinder = find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(Card),
        );
        final materialCard = tester.widget<Card>(materialCardFinder);
        final cardElement = tester.element(materialCardFinder);
        final effectiveElevation =
            materialCard.elevation ?? CardTheme.of(cardElement).elevation;
        expect(effectiveElevation, 0);
      },
    );

    testWidgets('renders child directly when wrapInCard is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme,
          home: const Scaffold(
            body: AppFormSection(
              title: 'Schedule',
              wrapInCard: false,
              child: Text('Direct child'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Direct child'), findsOneWidget);
      expect(find.byType(AppCard), findsNothing);
    });

    testWidgets('uses custom borderColor when provided', (tester) async {
      const customColor = Colors.red;

      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme,
          home: const Scaffold(
            body: AppFormSection(
              title: 'Ingredients',
              borderColor: customColor,
              child: Text('Body'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final card = tester.widget<AppCard>(find.byType(AppCard));
      expect(card.borderColor, customColor);
    });

    testWidgets('handles 320px width and 2.0x text scaling without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme,
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(8),
                child: AppFormSection(
                  title: 'Nutrition per Serving',
                  icon: Icons.pie_chart_outline,
                  subtitle: 'Enter values per default serving size',
                  trailing: AppBadge(
                    label: '3',
                    color: Colors.grey,
                    isCompact: true,
                  ),
                  child: Text('Form fields content'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('AppFormSectionHeader', () {
    testWidgets('renders title, optional icon, and trailing widget', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme,
          home: const Scaffold(
            body: AppFormSectionHeader(
              title: 'Details',
              icon: Icons.edit_note,
              trailing: Text('2'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final titleText = tester.widget<Text>(find.text('Details'));
      expect(titleText.style?.fontWeight, FontWeight.bold);
      expect(
        titleText.style?.fontSize,
        AppSizes.forWidth(800).sectionTitleFontSize,
      );
      expect(find.byIcon(Icons.edit_note), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });
  });
}
