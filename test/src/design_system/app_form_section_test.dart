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
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final testTheme = ThemeData.light().copyWith(
    cardTheme: const CardThemeData(
      elevation: 0,
      shape: BeveledRectangleBorder(),
    ),
    extensions: [AppColorsExtension.fromBrightness(Brightness.light)],
  );
  final darkTestTheme = ThemeData.dark().copyWith(
    cardTheme: const CardThemeData(
      elevation: 0,
      shape: BeveledRectangleBorder(),
    ),
    extensions: [AppColorsExtension.fromBrightness(Brightness.dark)],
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
        expect(materialCard.shape, const BeveledRectangleBorder());
      },
    );

    test('ThemeGenerator cardTheme uses zero elevation and sharp shape', () {
      expect(ThemeGenerator.lightTheme.cardTheme.elevation, 0);
      expect(ThemeGenerator.darkTheme.cardTheme.elevation, 0);
      expect(
        ThemeGenerator.lightTheme.cardTheme.shape,
        const BeveledRectangleBorder(),
      );
      expect(
        ThemeGenerator.darkTheme.cardTheme.shape,
        const BeveledRectangleBorder(),
      );
    });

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
                    label: '12 added',
                    color: Colors.grey,
                    isCompact: true,
                  ),
                  child: AppTextFormField(
                    filled: true,
                    labelText: 'Calories (kcal)',
                    hintText: 'Enter calories',
                  ),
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

  group('AppTextFormField disabled & loading styling', () {
    for (final (mode, theme) in [
      ('light', testTheme),
      ('dark', darkTestTheme),
    ]) {
      testWidgets('mutes label, hint, text, and icons when disabled ($mode)', (
        tester,
      ) async {
        final disabledColor = theme.extension<AppColorsExtension>()!.disabled;

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: AppTextFormField(
                enabled: false,
                labelText: 'Calories',
                hintText: 'Auto-calculated',
                initialValue: '2000',
                prefixIcon: const Icon(Icons.calculate_outlined),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.enabled, isFalse);
        expect(textField.style?.color, disabledColor);
        expect(textField.decoration?.labelStyle, isA<WidgetStateTextStyle>());
        final labelStyle =
            textField.decoration!.labelStyle! as WidgetStateTextStyle;
        expect(labelStyle.resolve({WidgetState.disabled}).color, disabledColor);
        final floatingLabelStyle =
            textField.decoration!.floatingLabelStyle! as WidgetStateTextStyle;
        expect(
          floatingLabelStyle.resolve({WidgetState.disabled}).color,
          disabledColor,
        );
        expect(textField.decoration?.hintStyle?.color, disabledColor);
        final prefixIconTheme = IconTheme.of(
          tester.element(find.byIcon(Icons.calculate_outlined)),
        );
        expect(prefixIconTheme.color, disabledColor);
      });
    }

    testWidgets(
      'mutes Text suffix and preserves danger label color on disabled error',
      (tester) async {
        final colors = testTheme.extension<AppColorsExtension>()!;
        final formKey = GlobalKey<FormState>();

        await tester.pumpWidget(
          MaterialApp(
            theme: testTheme,
            home: Scaffold(
              body: Form(
                key: formKey,
                child: AppTextFormField(
                  isLoading: true,
                  labelText: 'Calories',
                  initialValue: '2000',
                  suffixIcon: const Text('KG'),
                  validator: (_) => 'Invalid total',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.enabled, isFalse);
        expect(textField.style?.color, colors.disabled);
        final suffixStyle = DefaultTextStyle.of(tester.element(find.text('KG')))
            .style;
        expect(suffixStyle.color, colors.disabled);

        final labelStyle = textField.decoration?.labelStyle;
        expect(labelStyle, isA<WidgetStateTextStyle>());
        final stateLabelStyle = labelStyle! as WidgetStateTextStyle;
        expect(
          stateLabelStyle.resolve({WidgetState.disabled}).color,
          colors.disabled,
        );
        expect(
          stateLabelStyle.resolve({
            WidgetState.disabled,
            WidgetState.error,
          }).color,
          colors.danger,
        );

        expect(formKey.currentState!.validate(), isFalse);
        await tester.pumpAndSettle();
        expect(find.text('Invalid total'), findsOneWidget);
      },
    );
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
      final semantics = tester.getSemantics(find.text('Details'));
      expect(semantics.flagsCollection.isHeader, isTrue);
    });

    testWidgets(
      'keeps trailing inline flush-right and gives title >50% width on 375dp padded phone',
      (tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: testTheme,
            home: const MediaQuery(
              data: MediaQueryData(
                size: Size(375, 667),
                textScaler: TextScaler.linear(1.0),
              ),
              child: Scaffold(
                body: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: AppFormSectionHeader(
                    key: ValueKey('header'),
                    title: 'Block 1 (3 rounds)',
                    trailing: Text('X'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final headerRect = tester.getRect(find.byKey(const ValueKey('header')));
        final titleRect = tester.getRect(find.text('Block 1 (3 rounds)'));
        final trailingRect = tester.getRect(find.text('X'));

        expect(trailingRect.top, lessThan(titleRect.bottom));
        expect(trailingRect.right, closeTo(headerRect.right, 0.5));
        expect(titleRect.width, greaterThan(headerRect.width * 0.5));
      },
    );

    testWidgets('stacks trailing below title at 1.5x text scale', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme,
          home: const MediaQuery(
            data: MediaQueryData(
              size: Size(400, 800),
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(
              body: AppFormSectionHeader(
                title: 'Nutrition',
                trailing: Text('12 added'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final titleRect = tester.getRect(find.text('Nutrition'));
      final trailingRect = tester.getRect(find.text('12 added'));
      expect(trailingRect.top, greaterThanOrEqualTo(titleRect.bottom));
    });

    testWidgets('stacks trailing below title when inner width is under 280dp', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme,
          home: const Scaffold(
            body: SizedBox(
              width: 260,
              child: AppFormSectionHeader(
                title: 'Nutrition',
                trailing: Text('12 added'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final titleRect = tester.getRect(find.text('Nutrition'));
      final trailingRect = tester.getRect(find.text('12 added'));
      expect(trailingRect.top, greaterThanOrEqualTo(titleRect.bottom));
    });

    testWidgets('renders under unbounded horizontal constraints', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: testTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppFormSectionHeader(
                    title: 'Unbounded Title',
                    icon: Icons.tune,
                  ),
                  AppFormSectionHeader(
                    title: 'Unbounded With Trailing',
                    icon: Icons.edit_note,
                    trailing: Text('2'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Unbounded Title'), findsOneWidget);
      expect(find.text('Unbounded With Trailing'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });
  });
}
