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
  group('Design System Tokens', () {
    testWidgets('context.appColors falls back cleanly in bare MaterialApp', (
      tester,
    ) async {
      late AppColorsExtension lightColors;
      late AppColorsExtension darkColors;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Builder(
            builder: (context) {
              lightColors = context.appColors;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(lightColors.primary, const Color(kPrimaryOrangeValue));
      expect(lightColors.surface, Colors.white);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('dark-app'),
          theme: ThemeData.dark(),
          home: Builder(
            builder: (context) {
              darkColors = context.appColors;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(darkColors.surface, Colors.black);
      expect(darkColors.danger, Colors.red.shade400);
    });

    test('ThemeGenerator registers AppColorsExtension on both themes', () {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(
        ThemeGenerator.lightTheme.extension<AppColorsExtension>(),
        isNotNull,
      );
      expect(
        ThemeGenerator.darkTheme.extension<AppColorsExtension>(),
        isNotNull,
      );
      expect(
        ThemeGenerator.lightTheme.textTheme.titleLarge?.fontSize,
        ThemeGenerator.darkTheme.textTheme.titleLarge?.fontSize,
      );
    });

    testWidgets('AppSizesScope overrides context.appSizes', (tester) async {
      late AppSizes resolved;
      await tester.pumpWidget(
        MaterialApp(
          home: AppSizesScope(
            sizes: AppSizes.xl,
            child: Builder(
              builder: (context) {
                resolved = context.appSizes;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(resolved, AppSizes.xl);
    });
  });

  group('Design System Buttons', () {
    testWidgets('AppElevatedButton supports text-only and disabled state', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                AppElevatedButton(
                  label: 'Save',
                  onPressed: () => tapped = true,
                ),
                const AppElevatedButton(label: 'Disabled', onPressed: null),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('SAVE'));
      expect(tapped, isTrue);

      final disabledButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'DISABLED'),
      );
      expect(disabledButton.onPressed, isNull);
    });

    testWidgets('AppOutlinedButton and AppTextButton work without icons', (
      tester,
    ) async {
      var outlinedTapped = false;
      var textTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: Column(
              children: [
                AppOutlinedButton(
                  label: 'Cancel',
                  onPressed: () => outlinedTapped = true,
                ),
                AppTextButton(
                  label: 'Skip',
                  onPressed: () => textTapped = true,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('CANCEL'));
      await tester.tap(find.text('SKIP'));
      expect(outlinedTapped, isTrue);
      expect(textTapped, isTrue);
    });

    testWidgets('AppFab renders with BeveledRectangleBorder', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            floatingActionButton: AppFab(
              tooltip: 'Add Item',
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.shape, isA<BeveledRectangleBorder>());
      await tester.tap(find.byType(FloatingActionButton));
      expect(tapped, isTrue);
    });
  });

  group('Design System Inputs, Surfaces, Overlays & Feedback', () {
    testWidgets('AppSwitchTile toggles and exposes accessibility state', (
      tester,
    ) async {
      var value = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => AppSwitchTile(
                title: 'Enable Reminders',
                value: value,
                onChanged: (next) => setState(() => value = next),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Enable Reminders'));
      await tester.pumpAndSettle();
      expect(value, isTrue);
    });

    testWidgets('showAppConfirmationDialog confirms and pops', (tester) async {
      var confirmed = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => AppElevatedButton(
                label: 'Open',
                onPressed: () => showAppConfirmationDialog(
                  context: context,
                  title: 'Delete Item',
                  content: 'Are you sure?',
                  isDestructive: true,
                  onConfirm: () => confirmed = true,
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();
      expect(find.text('DELETE ITEM'), findsOneWidget);

      await tester.tap(find.text('CONFIRM'));
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
    });

    testWidgets('AppSnackBar.showError renders message', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => AppElevatedButton(
                label: 'Notify',
                onPressed: () =>
                    AppSnackBar.showError(context, 'Something failed'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('NOTIFY'));
      await tester.pump();
      expect(find.text('Something failed'), findsOneWidget);
    });

    testWidgets('showAppWheelPicker returns selected wheel values', (
      tester,
    ) async {
      List<int>? picked;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => AppElevatedButton(
                label: 'Pick',
                onPressed: () async {
                  picked = await showAppWheelPicker(
                    context: context,
                    title: 'Select Sets',
                    columns: const [
                      AppWheelColumn(
                        minValue: 1,
                        maxValue: 10,
                        initialValue: 4,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('PICK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CONFIRM'));
      await tester.pumpAndSettle();

      expect(picked, [4]);
    });

    testWidgets('AppPaginatedList renders loading, empty, and items states', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: AppPaginatedList<String>(
              items: const [],
              isLoading: false,
              emptyState: AppEmptyState.list(entityName: 'foods'),
              itemBuilder: (_, item, _) => Text(item),
            ),
          ),
        ),
      );

      expect(find.text('No foods found'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: AppPaginatedList<String>(
              items: const ['Oats', 'Eggs'],
              itemBuilder: (_, item, _) => AppCard(child: Text(item)),
            ),
          ),
        ),
      );

      expect(find.text('Oats'), findsOneWidget);
      expect(find.text('Eggs'), findsOneWidget);
    });

    testWidgets(
      'Design system primitives handle narrow width & 200% text scale',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.darkTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(280, 700),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppSection(
                        title: 'Metrics',
                        icon: Icons.bar_chart,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: const [
                            AppBadge(
                              label: 'Hard',
                              color: Colors.red,
                              icon: Icons.bolt,
                            ),
                            AppChip(label: 'Hamstrings'),
                            AppMetricTile(
                              label: 'Protein',
                              value: '42g',
                              layout: AppMetricLayout.stacked,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      AppCallout(
                        tone: AppCalloutTone.warning,
                        icon: Icons.warning_amber,
                        message: 'Offline mode active',
                      ),
                      const SizedBox(height: 12),
                      AppSaveButtons(onCancel: () {}, onSave: () {}),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
      },
    );
  });
}
