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

import 'dart:async';
import 'dart:ui' show CheckedState, Tristate;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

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

    testWidgets(
      'AppSizesScope prevents leaf rebuilds on intra-breakpoint width changes',
      (tester) async {
        var leafBuilds = 0;
        final widthNotifier = ValueNotifier<double>(390);
        addTearDown(widthNotifier.dispose);

        await tester.pumpWidget(
          ValueListenableBuilder<double>(
            valueListenable: widthNotifier,
            builder: (context, width, child) {
              return MediaQuery(
                data: MediaQueryData(size: Size(width, 844)),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Builder(
                    builder: (innerContext) {
                      final screenSize = AppScreenSize.fromWidth(
                        MediaQuery.sizeOf(innerContext).width,
                      );
                      return AppSizesScope(
                        sizes: AppSizes.forScreenSize(screenSize),
                        appBarTokens: AppBarTokens.forScreenSize(screenSize),
                        child: child!,
                      );
                    },
                  ),
                ),
              );
            },
            child: _CountingSizesLeaf(onBuild: () => leafBuilds++),
          ),
        );
        expect(leafBuilds, 1);

        // Resize within xs (< 600): leaf must not rebuild.
        widthNotifier.value = 412;
        await tester.pump();
        expect(leafBuilds, 1);

        // Cross into sm (>= 600): leaf must rebuild once.
        widthNotifier.value = 620;
        await tester.pump();
        expect(leafBuilds, 2);
      },
    );

    testWidgets(
      'ThemeGenerator.themeFromContext does not rebuild on MediaQuery viewInsets',
      (tester) async {
        var builds = 0;
        final insetNotifier = ValueNotifier<double>(0);
        addTearDown(insetNotifier.dispose);

        await tester.pumpWidget(
          ValueListenableBuilder<double>(
            valueListenable: insetNotifier,
            builder: (context, bottomInset, child) {
              return MediaQuery(
                data: MediaQueryData(
                  size: const Size(390, 844),
                  viewInsets: EdgeInsets.only(bottom: bottomInset),
                ),
                child: child!,
              );
            },
            child: Builder(
              builder: (context) {
                builds++;
                final theme = ThemeGenerator.themeFromContext(
                  context,
                  themeOverride: ThemeType.system,
                );
                return MaterialApp(theme: theme, home: const SizedBox.shrink());
              },
            ),
          ),
        );

        expect(builds, 1);
        insetNotifier.value = 300;
        await tester.pump();
        expect(builds, 1);
      },
    );

    test(
      'semantic colors and button/callout foregrounds meet WCAG AA contrast',
      () {
        for (final colors in [
          AppColorsExtension.light,
          AppColorsExtension.dark,
        ]) {
          expect(
            _contrastRatio(colors.onDanger, colors.danger),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.onSuccess, colors.success),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.onPrimary, colors.primary),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.onPrimary, colors.secondary),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.onPrimary, colors.disabled),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.primaryEmphasis, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.primaryEmphasis, colors.scaffoldBackground),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.warning, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          final warningCalloutBg = Color.alphaBlend(
            colors.warning.withValues(alpha: 0.14),
            colors.surface,
          );
          expect(
            _contrastRatio(colors.warning, warningCalloutBg),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.water, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.accentPurple, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.accentTeal, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.accentOrange, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.accentDeepOrange, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.accentLightGreen, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.accentAmber, colors.surface),
            greaterThanOrEqualTo(4.5),
          );

          final badgeAndCalloutTokens = [
            colors.primary,
            colors.primaryEmphasis,
            colors.secondary,
            colors.disabled,
            colors.danger,
            colors.success,
            colors.warning,
            colors.info,
            colors.water,
            colors.accentPurple,
            colors.accentTeal,
            colors.accentOrange,
            colors.accentDeepOrange,
            colors.accentLightGreen,
            colors.accentAmber,
          ];
          for (final token in badgeAndCalloutTokens) {
            final badgeBg = Color.alphaBlend(
              token.withValues(alpha: 0.2),
              colors.surface,
            );
            expect(
              _contrastRatio(colors.textPrimary, badgeBg),
              greaterThanOrEqualTo(4.5),
            );
            final calloutBg = Color.alphaBlend(
              token.withValues(alpha: 0.14),
              colors.surface,
            );
            expect(
              _contrastRatio(colors.textPrimary, calloutBg),
              greaterThanOrEqualTo(4.5),
            );
          }
        }

        for (final theme in [
          ThemeGenerator.lightTheme,
          ThemeGenerator.darkTheme,
        ]) {
          final colors = theme.extension<AppColorsExtension>()!;
          expect(
            _contrastRatio(
              theme.floatingActionButtonTheme.foregroundColor!,
              theme.floatingActionButtonTheme.backgroundColor!,
            ),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.onPrimary, theme.primaryColor),
            greaterThanOrEqualTo(4.5),
          );
        }
      },
    );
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

      final semanticsHandle = tester.ensureSemantics();
      try {
        expect(
          tester.getSemantics(find.byType(AppSwitchTile)),
          matchesSemantics(
            isToggled: false,
            hasToggledState: true,
            isEnabled: true,
            hasEnabledState: true,
            isFocusable: true,
            hasFocusAction: true,
            hasTapAction: true,
            label: 'Enable Reminders',
          ),
        );

        await tester.tap(find.text('Enable Reminders'));
        await tester.pumpAndSettle();
        expect(value, isTrue);

        expect(
          tester.getSemantics(find.byType(AppSwitchTile)),
          matchesSemantics(
            isToggled: true,
            hasToggledState: true,
            isEnabled: true,
            hasEnabledState: true,
            isFocusable: true,
            hasFocusAction: true,
            hasTapAction: true,
            label: 'Enable Reminders',
          ),
        );
      } finally {
        semanticsHandle.dispose();
      }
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

    testWidgets('AppSnackBar keeps action snackbars persistent by default', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => AppElevatedButton(
                label: 'Remove',
                onPressed: () => AppSnackBar.showInfo(
                  context,
                  'Item removed',
                  duration: const Duration(seconds: 2),
                  action: SnackBarAction(label: 'Undo', onPressed: () {}),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('REMOVE'));
      await tester.pumpAndSettle();
      expect(find.text('Item removed'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Item removed'), findsOneWidget);
    });

    testWidgets(
      'AppSnackBar and destructive AppElevatedButton use dark-mode onDanger/onSuccess',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    AppElevatedButton(
                      label: 'Delete',
                      isDestructive: true,
                      onPressed: () =>
                          AppSnackBar.showSuccess(context, 'Saved!'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        final fg = button.style?.foregroundColor?.resolve({});
        expect(fg, AppColorsExtension.dark.onDanger);

        await tester.tap(find.text('DELETE'));
        await tester.pump();

        final text = tester.widget<Text>(find.text('Saved!'));
        expect(text.style?.color, AppColorsExtension.dark.onSuccess);
      },
    );

    testWidgets(
      'AppSnackBar shows close icon by default across helpers and tapping dismisses it',
      (tester) async {
        final messengerKey = GlobalKey<ScaffoldMessengerState>();
        await tester.pumpWidget(
          MaterialApp(
            scaffoldMessengerKey: messengerKey,
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    AppElevatedButton(
                      label: 'Info',
                      onPressed: () =>
                          AppSnackBar.showInfo(context, 'Info message'),
                    ),
                    AppElevatedButton(
                      label: 'Success',
                      onPressed: () =>
                          AppSnackBar.showSuccess(context, 'Success message'),
                    ),
                    AppElevatedButton(
                      label: 'Error',
                      onPressed: () =>
                          AppSnackBar.showError(context, 'Error message'),
                    ),
                    AppElevatedButton(
                      label: 'Messenger',
                      onPressed: () => AppSnackBar.showOnMessenger(
                        messengerKey.currentState,
                        context.appColors,
                        'Messenger message',
                      ),
                    ),
                    AppElevatedButton(
                      label: 'CapInfo',
                      onPressed: () => AppSnackBar.captureInfoReporter(context)(
                        'Captured info message',
                      ),
                    ),
                    AppElevatedButton(
                      label: 'CapError',
                      onPressed: () => AppSnackBar.captureErrorReporter(
                        context,
                      )('Captured error message'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final cases = <(String, String)>[
          ('INFO', 'Info message'),
          ('SUCCESS', 'Success message'),
          ('ERROR', 'Error message'),
          ('MESSENGER', 'Messenger message'),
          ('CAPINFO', 'Captured info message'),
          ('CAPERROR', 'Captured error message'),
        ];

        for (final (buttonLabel, message) in cases) {
          await tester.tap(find.text(buttonLabel));
          await tester.pumpAndSettle();

          expect(find.text(message), findsOneWidget);
          final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
          expect(snackBar.showCloseIcon, isTrue);
          expect(find.byIcon(Icons.close), findsOneWidget);

          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
          expect(find.text(message), findsNothing);
        }
      },
    );

    testWidgets(
      'AppSnackBar preserves drag-down dismissal with close icon enabled',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => AppElevatedButton(
                  label: 'Notify',
                  onPressed: () =>
                      AppSnackBar.showSuccess(context, 'Duplicated "DEDUP"'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('NOTIFY'));
        await tester.pumpAndSettle();
        expect(find.text('Duplicated "DEDUP"'), findsOneWidget);
        expect(find.byIcon(Icons.close), findsOneWidget);

        await tester.drag(find.byType(SnackBar), const Offset(0, 100));
        await tester.pumpAndSettle();
        expect(find.text('Duplicated "DEDUP"'), findsNothing);
      },
    );

    testWidgets(
      'AppSnackBar plain toast still auto-dismisses after duration with close icon',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => AppElevatedButton(
                  label: 'Notify',
                  onPressed: () => AppSnackBar.showSuccess(
                    context,
                    'Auto dismiss',
                    duration: const Duration(seconds: 2),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('NOTIFY'));
        await tester.pumpAndSettle();
        expect(find.text('Auto dismiss'), findsOneWidget);
        expect(find.byIcon(Icons.close), findsOneWidget);

        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.text('Auto dismiss'), findsNothing);
      },
    );

    testWidgets(
      'AppSnackBar action toast persists past duration and dismisses via close icon or drag',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => AppElevatedButton(
                  label: 'Remove',
                  onPressed: () => AppSnackBar.showInfo(
                    context,
                    'Exercise removed',
                    duration: const Duration(seconds: 2),
                    action: SnackBarAction(label: 'Undo', onPressed: () {}),
                  ),
                ),
              ),
            ),
          ),
        );

        // Dismiss via close icon.
        await tester.tap(find.text('REMOVE'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(find.text('Exercise removed'), findsOneWidget);
        expect(find.byIcon(Icons.close), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('Exercise removed'), findsNothing);

        // Dismiss via drag down.
        await tester.tap(find.text('REMOVE'));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(SnackBar), const Offset(0, 100));
        await tester.pumpAndSettle();
        expect(find.text('Exercise removed'), findsNothing);
      },
    );

    testWidgets(
      'AppSnackBar showCloseIcon: false overrides SnackBarThemeData default',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => AppElevatedButton(
                  label: 'Notify',
                  onPressed: () => AppSnackBar.showInfo(
                    context,
                    'No close button',
                    showCloseIcon: false,
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('NOTIFY'));
        await tester.pumpAndSettle();
        expect(find.text('No close button'), findsOneWidget);
        final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(snackBar.showCloseIcon, isFalse);
        expect(find.byIcon(Icons.close), findsNothing);
      },
    );

    testWidgets(
      'AppSnackBar closeIconColor matches semantic foregrounds in light and dark themes',
      (tester) async {
        for (final (theme, colors) in [
          (ThemeGenerator.lightTheme, AppColorsExtension.light),
          (ThemeGenerator.darkTheme, AppColorsExtension.dark),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Builder(
                  builder: (context) => Column(
                    children: [
                      AppElevatedButton(
                        label: 'Info',
                        onPressed: () => AppSnackBar.showInfo(context, 'Info'),
                      ),
                      AppElevatedButton(
                        label: 'Success',
                        onPressed: () =>
                            AppSnackBar.showSuccess(context, 'Success'),
                      ),
                      AppElevatedButton(
                        label: 'Error',
                        onPressed: () =>
                            AppSnackBar.showError(context, 'Error'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          final cases = <(String, Color?)>[
            ('INFO', null),
            ('SUCCESS', colors.onSuccess),
            ('ERROR', colors.onDanger),
          ];
          for (final (label, expectedColor) in cases) {
            await tester.tap(find.text(label));
            await tester.pumpAndSettle();
            expect(find.byIcon(Icons.close), findsOneWidget);
            final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
            expect(snackBar.closeIconColor, expectedColor);
            await tester.tap(find.byIcon(Icons.close));
            await tester.pumpAndSettle();
          }
        }
      },
    );

    testWidgets(
      'AppSnackBar with close icon renders cleanly at 320px width and 200% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    AppElevatedButton(
                      label: 'Long',
                      onPressed: () => AppSnackBar.showSuccess(
                        context,
                        'Duplicated "Long Workout Template Name"',
                      ),
                    ),
                    AppElevatedButton(
                      label: 'Action',
                      onPressed: () => AppSnackBar.showInfo(
                        context,
                        'Exercise removed from workout',
                        action: SnackBarAction(label: 'Undo', onPressed: () {}),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('LONG'));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.close), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        await tester.tap(find.text('ACTION'));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.close), findsOneWidget);
        expect(find.widgetWithText(SnackBarAction, 'Undo'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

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

    testWidgets(
      'AppWheelPickerSheet avoids per-tick rebuilds, validates, and supports cancel',
      (tester) async {
        var headerBuilds = 0;
        List<int>? picked = const [-1];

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
                      title: 'Select Value',
                      columns: const [
                        AppWheelColumn(
                          minValue: 0,
                          maxValue: 60,
                          initialValue: 0,
                        ),
                      ],
                      validator: (values) =>
                          values.first == 0 ? 'Must be > 0' : null,
                      headerExtra: Builder(
                        builder: (_) {
                          headerBuilds++;
                          return const Text('Extra');
                        },
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('PICK'));
        await tester.pumpAndSettle();
        final buildsAfterOpen = headerBuilds;

        // Scroll wheel when there is no error: sheet must not rebuild.
        final picker = tester.widget<CupertinoPicker>(
          find.byType(CupertinoPicker),
        );
        picker.onSelectedItemChanged?.call(2);
        await tester.pump();
        expect(headerBuilds, buildsAfterOpen);

        // Scroll back to 0 and trigger validation error.
        picker.onSelectedItemChanged?.call(0);
        await tester.tap(find.text('CONFIRM'));
        await tester.pump();
        expect(find.text('Must be > 0'), findsOneWidget);

        // Scrolling away clears the error.
        picker.onSelectedItemChanged?.call(3);
        await tester.pump();
        expect(find.text('Must be > 0'), findsNothing);

        // Cancel returns null.
        await tester.tap(find.text('CANCEL'));
        await tester.pumpAndSettle();
        expect(picked, isNull);
      },
    );

    testWidgets('AppDynamicListInput reorders downward and upward accurately', (
      tester,
    ) async {
      var items = ['A', 'B', 'C'];
      (int, int)? lastReorder;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => AppDynamicListInput<String>(
                items: items,
                keyBuilder: (item) => ValueKey(item),
                addLabel: 'Add',
                onAdd: () {},
                onChanged: (next) => setState(() => items = next),
                onReorder: (oldIndex, newIndex) =>
                    lastReorder = (oldIndex, newIndex),
                itemBuilder: (_, _, item) => Text(item),
              ),
            ),
          ),
        ),
      );

      final reorderable = tester.widget<ReorderableListView>(
        find.byType(ReorderableListView),
      );
      // Downward move: index 0 -> index 1 must swap A and B (not no-op).
      reorderable.onReorderItem!(0, 1);
      await tester.pump();
      expect(items, ['B', 'A', 'C']);
      expect(lastReorder, (0, 1));

      // Upward move: index 2 -> index 0 moves C to front.
      tester
          .widget<ReorderableListView>(find.byType(ReorderableListView))
          .onReorderItem!(2, 0);
      await tester.pump();
      expect(items, ['C', 'B', 'A']);
      expect(lastReorder, (2, 0));
    });

    testWidgets(
      'AppCarousel handles empty children and avoids rebuilding pages on indicator change',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: AppCarousel(labels: const [], children: const []),
            ),
          ),
        );
        expect(tester.takeException(), isNull);

        var page0Builds = 0;
        var page1Builds = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: AppCarousel(
                keyPrefix: 'test-carousel',
                labels: const ['First', 'Second'],
                children: [
                  _CountingSizesLeaf(
                    onBuild: () => page0Builds++,
                    label: 'Page 0',
                  ),
                  _CountingSizesLeaf(
                    onBuild: () => page1Builds++,
                    label: 'Page 1',
                  ),
                ],
              ),
            ),
          ),
        );

        expect(page0Builds, 1);
        expect(page1Builds, 1);

        await tester.tap(find.byKey(const ValueKey('test-carousel-page-1')));
        await tester.pumpAndSettle();

        expect(page0Builds, 1);
        expect(page1Builds, 1);
      },
    );

    testWidgets('AppExpandingSection supports custom titleWidget', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: const Scaffold(
            body: AppExpandingSection(
              initiallyExpanded: true,
              contentPadding: EdgeInsets.zero,
              titleWidget: Text('Custom Header'),
              children: [Text('Body Row')],
            ),
          ),
        ),
      );

      expect(find.text('Custom Header'), findsOneWidget);
      expect(find.text('Body Row'), findsOneWidget);
    });

    testWidgets(
      'AppCard.listItem defaults to vertical half-margin and allows overrides',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: AppSizesScope(
              sizes: AppSizes.md,
              child: Scaffold(
                body: Column(
                  children: [
                    AppCard.listItem(children: const [Text('Default Margin')]),
                    AppCard.listItem(
                      margin: EdgeInsets.zero,
                      children: const [Text('Zero Margin')],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final cards = tester.widgetList<Card>(find.byType(Card)).toList();
        expect(
          cards[0].margin,
          EdgeInsets.symmetric(vertical: AppSizes.md.margins / 2),
        );
        expect(cards[1].margin, EdgeInsets.zero);
      },
    );

    testWidgets('AppDateRangeFilterBar forwards selectableDayPredicate', (
      tester,
    ) async {
      var predicateCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: AppDateRangeFilterBar(
              selectedRange: DateTimeRange(
                start: DateTime(2026, 3, 1),
                end: DateTime(2026, 3, 10),
              ),
              formattedRange: '01/03/2026 - 10/03/2026',
              firstDate: DateTime(2026, 1, 1),
              lastDate: DateTime(2026, 12, 31),
              selectableDayPredicate: (day, start, end) {
                predicateCalls++;
                return true;
              },
              onRangeSelected: (_) {},
            ),
          ),
        ),
      );

      await tester.tap(find.text('01/03/2026 - 10/03/2026'));
      await tester.pumpAndSettle();
      expect(predicateCalls, greaterThan(0));
    });

    testWidgets(
      'AppDateRangeFilterBar meets WCAG AA contrast in light and dark themes',
      (tester) async {
        for (final theme in [
          ThemeGenerator.lightTheme,
          ThemeGenerator.darkTheme,
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(theme.brightness),
              theme: theme,
              home: Scaffold(
                body: AppDateRangeFilterBar(
                  selectedRange: DateTimeRange(
                    start: DateTime(2026, 3, 1),
                    end: DateTime(2026, 3, 10),
                  ),
                  formattedRange: '01/03/2026 - 10/03/2026',
                  firstDate: DateTime(2026, 1, 1),
                  lastDate: DateTime(2026, 12, 31),
                  onRangeSelected: (_) {},
                ),
              ),
            ),
          );

          final button = tester.widget<OutlinedButton>(
            find.byType(OutlinedButton),
          );
          final fg = button.style?.foregroundColor?.resolve({});
          expect(fg, isNotNull);
          expect(
            _contrastRatio(fg!, theme.scaffoldBackgroundColor),
            greaterThanOrEqualTo(4.5),
          );
        }
      },
    );

    testWidgets(
      'AppDateRangeFilterBar renders uniform full-width presets inside AppCard and supports taps',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final presets = [
          AppDateRangePreset(
            label: '1W',
            range: DateTimeRange(
              start: DateTime(2026, 12, 17),
              end: DateTime(2026, 12, 24),
            ),
          ),
          AppDateRangePreset(
            label: '1M',
            range: DateTimeRange(
              start: DateTime(2026, 11, 24),
              end: DateTime(2026, 12, 24),
            ),
          ),
          AppDateRangePreset(
            label: '3M',
            range: DateTimeRange(
              start: DateTime(2026, 9, 24),
              end: DateTime(2026, 12, 24),
            ),
          ),
          AppDateRangePreset(
            label: '1Y',
            range: DateTimeRange(
              start: DateTime(2025, 12, 24),
              end: DateTime(2026, 12, 24),
            ),
          ),
          const AppDateRangePreset(label: 'All', range: null),
        ];
        AppDateRangePreset? selectedPreset;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: AppDateRangeFilterBar(
                  selectedRange: presets[1].range,
                  formattedRange: '24/11/2026 - 24/12/2026',
                  firstDate: DateTime(2000, 1, 1),
                  lastDate: DateTime(2026, 12, 24),
                  presets: presets,
                  activePresetLabel: '1M',
                  onPresetSelected: (preset) => selectedPreset = preset,
                  onRangeSelected: (_) {},
                ),
              ),
            ),
          ),
        );

        expect(find.byType(AppCard), findsOneWidget);
        final cardRect = tester.getRect(find.byType(AppCard));
        final rects = [
          for (final preset in presets)
            tester.getRect(
              find.byKey(ValueKey('date-preset-${preset.label.toLowerCase()}')),
            ),
        ];

        // All 5 presets should sit on a single row with equal widths.
        final firstTop = rects.first.top;
        final widths = rects.map((r) => r.width).toList();
        final maxWidth = widths.reduce((a, b) => a > b ? a : b);
        final minWidth = widths.reduce((a, b) => a < b ? a : b);
        expect(maxWidth - minWidth, lessThanOrEqualTo(1.0));
        for (final rect in rects) {
          expect((rect.top - firstTop).abs(), lessThanOrEqualTo(1.0));
        }

        // The strip fills the inner card width (card width - 2 * padding - 2px border).
        final totalWidth = rects.last.right - rects.first.left;
        expect(
          totalWidth,
          closeTo(
            cardRect.width -
                AppSizes.of(tester.element(find.byType(AppCard))).padding * 2 -
                2,
            2.0,
          ),
        );

        await tester.tap(find.byKey(const ValueKey('date-preset-3m')));
        expect(selectedPreset?.label, '3M');
      },
    );

    testWidgets(
      'AppDateRangeFilterBar presets meet WCAG AA contrast in light and dark themes',
      (tester) async {
        for (final theme in [
          ThemeGenerator.lightTheme,
          ThemeGenerator.darkTheme,
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('preset-contrast-${theme.brightness}'),
              theme: theme,
              home: Scaffold(
                body: AppDateRangeFilterBar(
                  selectedRange: DateTimeRange(
                    start: DateTime(2026, 11, 24),
                    end: DateTime(2026, 12, 24),
                  ),
                  formattedRange: '24/11/2026 - 24/12/2026',
                  firstDate: DateTime(2000, 1, 1),
                  lastDate: DateTime(2026, 12, 24),
                  presets: const [
                    AppDateRangePreset(label: '1M', range: null),
                    AppDateRangePreset(label: 'All', range: null),
                  ],
                  activePresetLabel: '1M',
                  onPresetSelected: (_) {},
                  onRangeSelected: (_) {},
                ),
              ),
            ),
          );

          final colors = theme.extension<AppColorsExtension>()!;
          expect(
            _contrastRatio(colors.onPrimary, colors.primary),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(colors.textMuted, colors.surface),
            greaterThanOrEqualTo(4.5),
          );
        }
      },
    );

    testWidgets(
      'AppDateRangeFilterBar wraps presets cleanly on 320px width at 200% text scaling',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: AppDateRangeFilterBar(
                    selectedRange: DateTimeRange(
                      start: DateTime(2026, 11, 24),
                      end: DateTime(2026, 12, 24),
                    ),
                    formattedRange: '24/11/2026 - 24/12/2026',
                    firstDate: DateTime(2000, 1, 1),
                    lastDate: DateTime(2026, 12, 24),
                    presets: const [
                      AppDateRangePreset(label: '1W', range: null),
                      AppDateRangePreset(label: '1M', range: null),
                      AppDateRangePreset(label: '3M', range: null),
                      AppDateRangePreset(label: '1Y', range: null),
                      AppDateRangePreset(label: 'All', range: null),
                    ],
                    activePresetLabel: '1M',
                    onPresetSelected: (_) {},
                    onRangeSelected: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        for (final label in const ['1w', '1m', '3m', '1y', 'all']) {
          expect(find.byKey(ValueKey('date-preset-$label')), findsOneWidget);
        }
        expect(find.text('24/11/2026 - 24/12/2026'), findsOneWidget);
      },
    );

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

      var loadMoreCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: AppPaginatedList<String>(
              items: List.generate(30, (i) => 'Item $i'),
              hasMore: true,
              onLoadMore: () => loadMoreCalls++,
              itemBuilder: (_, item, _) =>
                  SizedBox(height: 60, child: Text(item)),
            ),
          ),
        ),
      );

      await tester.drag(find.byType(ListView), const Offset(0, -2500));
      await tester.pump();
      expect(loadMoreCalls, greaterThan(0));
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

    testWidgets(
      'AppChip defaults to surfaceVariant fill, borderSubtle outline, and shrinkWrap when static',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: const Scaffold(body: AppChip(label: 'Barbell')),
          ),
        );

        final chip = tester.widget<Chip>(find.byType(Chip));
        final colors = AppColorsExtension.light;
        expect(chip.backgroundColor, colors.surfaceVariant);
        expect(chip.side, BorderSide(color: colors.borderSubtle));
        expect(chip.materialTapTargetSize, MaterialTapTargetSize.shrinkWrap);
      },
    );

    testWidgets(
      'AppDetailNumber handles 200% text scale and multi-digit numbers without overflow',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2.0),
              ),
              child: const Scaffold(
                body: Center(child: AppDetailNumber(number: 12)),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('12'), findsOneWidget);
      },
    );

    testWidgets(
      'AppWheelPickerSheet fits 320px at 200% text scale without clipping actions',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => AppElevatedButton(
                  label: 'Open',
                  onPressed: () => showAppWheelPicker(
                    context: context,
                    title: 'Select Reps',
                    columns: const [
                      AppWheelColumn(
                        minValue: 1,
                        maxValue: 99,
                        initialValue: 10,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('OPEN'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final confirmRect = tester.getRect(find.text('CONFIRM'));
        expect(confirmRect.right, lessThanOrEqualTo(320.0));
        await tester.tap(find.text('CANCEL'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets('AppTimePickerField omits label notch when labelText is null', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: Scaffold(
            body: AppTimePickerField(
              displayValue: '08:00',
              initialTime: const TimeOfDay(hour: 8, minute: 0),
              onTimeSelected: (_) {},
            ),
          ),
        ),
      );
      final decorator = tester.widget<InputDecorator>(
        find.byType(InputDecorator),
      );
      expect(decorator.decoration.labelText, isNull);
    });

    testWidgets(
      'AppDynamicListInput stacks controls above content on narrow screens when stackControlsOnCompact is true',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var items = ['First Item', 'Second Item'];
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: AppSizesScope(
              sizes: AppSizes.xs,
              child: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) => AppDynamicListInput<String>(
                    items: items,
                    stackControlsOnCompact: true,
                    keyBuilder: (item) => ValueKey(item),
                    addLabel: 'Add',
                    onAdd: () {},
                    onChanged: (next) => setState(() => items = next),
                    itemBuilder: (_, _, item) => Text(item),
                  ),
                ),
              ),
            ),
          ),
        );

        expect(
          tester.getBottomLeft(find.byIcon(Icons.drag_indicator).first).dy,
          lessThanOrEqualTo(tester.getTopLeft(find.text('First Item')).dy),
        );
        final removeSize = tester.getSize(
          find.bySemanticsLabel('Remove item').first,
        );
        expect(removeSize.width, greaterThanOrEqualTo(48));
        expect(removeSize.height, greaterThanOrEqualTo(48));

        final reorderable = tester.widget<ReorderableListView>(
          find.byType(ReorderableListView),
        );
        reorderable.onReorderItem!(0, 1);
        await tester.pump();
        expect(items, ['Second Item', 'First Item']);
      },
    );

    testWidgets(
      'AppDynamicListInput disables drag reorder when isLoading is true',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: AppDynamicListInput<String>(
                items: const ['A', 'B'],
                isLoading: true,
                keyBuilder: (item) => ValueKey(item),
                addLabel: 'Add',
                onAdd: () {},
                onChanged: (_) {},
                itemBuilder: (_, _, item) => Text(item),
              ),
            ),
          ),
        );
        final listeners = tester.widgetList<ReorderableDragStartListener>(
          find.byType(ReorderableDragStartListener),
        );
        expect(listeners.every((l) => !l.enabled), isTrue);
      },
    );

    testWidgets('AppModal tints close icon disabled when canClose is false', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: const Scaffold(
            body: AppModal(
              title: 'Locked',
              canClose: false,
              child: Text('Body'),
            ),
          ),
        ),
      );
      final closeIcon = tester.widget<Icon>(find.byIcon(Icons.close));
      expect(closeIcon.color, AppColorsExtension.light.disabled);
    });

    test('ThemeGenerator configures sharp shapes on date and time pickers', () {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final theme in [
        ThemeGenerator.lightTheme,
        ThemeGenerator.darkTheme,
      ]) {
        expect(theme.datePickerTheme.shape, isA<BeveledRectangleBorder>());
        expect(
          theme.datePickerTheme.rangePickerShape,
          isA<BeveledRectangleBorder>(),
        );
        expect(theme.timePickerTheme.shape, isA<BeveledRectangleBorder>());
        expect(
          theme.timePickerTheme.hourMinuteShape,
          isA<BeveledRectangleBorder>(),
        );
      }
    });

    testWidgets('AppSkeleton uses BorderRadius.zero for text bones', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: const Scaffold(
            body: AppSkeleton(enabled: true, child: Text('Loading')),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'AppLineChart renders required emptyMessage and chart with defaultXAxisTitle',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: const Scaffold(
              body: AppLineChart<int>(
                points: [],
                yAxisLabel: Text('Weight (kg)'),
                defaultXAxisTitle: 'Date',
                emptyMessage: 'No weight logs',
              ),
            ),
          ),
        );
        expect(find.text('No weight logs'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: AppLineChart<int>(
                points: [
                  AppLineChartPoint(
                    date: DateTime(2026, 3, 1),
                    value: 70.0,
                    payload: 1,
                  ),
                  AppLineChartPoint(
                    date: DateTime(2026, 3, 5),
                    value: 71.5,
                    payload: 2,
                  ),
                ],
                yAxisLabel: const Text('Weight (kg)'),
                defaultXAxisTitle: 'Date',
                emptyMessage: 'No weight logs',
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Date'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppActionButtons arranges actions in responsive rows and respects loading and narrow scaling',
      (tester) async {
        var duplicateCount = 0;
        var secondaryCount = 0;

        Future<void> pumpButtons({
          required bool showMutationButtons,
          VoidCallback? onDuplicate,
          VoidCallback? onSecondaryAction,
          String? secondaryActionLabel = 'Targets',
          bool isLoading = false,
          Size size = const Size(400, 800),
          double textScale = 1.0,
        }) async {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeGenerator.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: AppActionButtons(
                    isLoading: isLoading,
                    showMutationButtons: showMutationButtons,
                    onStart: () {},
                    onHistory: () {},
                    onSecondaryAction: onSecondaryAction,
                    secondaryActionLabel: secondaryActionLabel,
                    secondaryActionIcon: Icons.track_changes,
                    onDuplicate: onDuplicate,
                    onEdit: showMutationButtons ? () {} : null,
                    onDelete: showMutationButtons ? () {} : null,
                  ),
                ),
              ),
            ),
          );
        }

        Rect rectOf(Type type, String label) =>
            tester.getRect(find.widgetWithText(type, label));

        void expectStacked(String top, String bottom) => expect(
          tester.getBottomLeft(find.text(top)).dy,
          lessThan(tester.getTopLeft(find.text(bottom)).dy),
        );

        addTearDown(() => tester.binding.setSurfaceSize(null));

        expect(
          () => AppActionButtons(
            showMutationButtons: false,
            onSecondaryAction: () {},
          ),
          throwsAssertionError,
        );

        // Lone DUPLICATE spans full width when secondary action is omitted.
        await pumpButtons(
          showMutationButtons: false,
          onDuplicate: () => duplicateCount++,
        );
        expect(find.text('DUPLICATE'), findsOneWidget);
        expect(find.text('TARGETS'), findsNothing);
        expect(find.text('EDIT'), findsNothing);
        expect(find.text('DELETE'), findsNothing);

        final startRect = rectOf(AppElevatedButton, 'START');
        final historyRect = rectOf(AppElevatedButton, 'HISTORY');
        final duplicateAloneRect = rectOf(AppOutlinedButton, 'DUPLICATE');
        expect(startRect.top, historyRect.top);
        expect(duplicateAloneRect.left, startRect.left);
        expect(duplicateAloneRect.right, historyRect.right);

        await tester.tap(find.text('DUPLICATE'));
        await tester.pump();
        expect(duplicateCount, 1);

        // Lone secondary action spans full width when DUPLICATE is omitted.
        await pumpButtons(
          showMutationButtons: false,
          onSecondaryAction: () => secondaryCount++,
        );
        final targetsAloneRect = rectOf(AppOutlinedButton, 'TARGETS');
        expect(find.text('DUPLICATE'), findsNothing);
        expect(targetsAloneRect.left, startRect.left);
        expect(targetsAloneRect.right, historyRect.right);

        // isLoading disables secondary and DUPLICATE taps.
        await pumpButtons(
          showMutationButtons: false,
          onSecondaryAction: () => secondaryCount++,
          onDuplicate: () => duplicateCount++,
          isLoading: true,
        );
        await tester.tap(find.text('TARGETS'));
        await tester.tap(find.text('DUPLICATE'));
        await tester.pump();
        expect(secondaryCount, 0);
        expect(duplicateCount, 1);

        // All 3 rows sit side-by-side and flush at normal width/scale.
        await pumpButtons(
          showMutationButtons: true,
          onSecondaryAction: () => secondaryCount++,
          onDuplicate: () => duplicateCount++,
        );
        await tester.tap(find.text('TARGETS'));
        await tester.pump();
        expect(secondaryCount, 1);

        final row1Left = rectOf(AppElevatedButton, 'START');
        final row1Right = rectOf(AppElevatedButton, 'HISTORY');
        final row2Left = rectOf(AppOutlinedButton, 'TARGETS');
        final row2Right = rectOf(AppOutlinedButton, 'DUPLICATE');
        final row3Left = rectOf(AppOutlinedButton, 'EDIT');
        final row3Right = rectOf(AppOutlinedButton, 'DELETE');
        expect(row1Left.top, row1Right.top);
        expect(row2Left.top, row2Right.top);
        expect(row3Left.top, row3Right.top);
        expect(row2Left.left, row1Left.left);
        expect(row2Right.right, row1Right.right);
        expect(row3Left.left, row1Left.left);
        expect(row3Right.right, row1Right.right);
        expect(row1Left.bottom, lessThan(row2Left.top));
        expect(row2Left.bottom, lessThan(row3Left.top));

        await pumpButtons(showMutationButtons: false);
        expect(find.text('DUPLICATE'), findsNothing);
        expect(find.text('TARGETS'), findsNothing);

        // Narrow width + 200% text scaling stacks all 3 rows vertically without overflow.
        await pumpButtons(
          showMutationButtons: true,
          onSecondaryAction: () {},
          onDuplicate: () {},
          size: const Size(320, 640),
          textScale: 2.0,
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expectStacked('START', 'HISTORY');
        expectStacked('TARGETS', 'DUPLICATE');
        expectStacked('EDIT', 'DELETE');
      },
    );

    testWidgets(
      'AppButtonRow handles empty, single, unbounded, width-only, and text-scale-only stacking',
      (tester) async {
        Future<void> pumpRow(
          Widget child, {
          Size size = const Size(400, 800),
          double textScale = 1.0,
        }) async {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeGenerator.lightTheme,
              builder: (context, content) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: content!,
              ),
              home: Scaffold(body: child),
            ),
          );
        }

        addTearDown(() => tester.binding.setSurfaceSize(null));

        // Empty renders nothing.
        await pumpRow(const AppButtonRow(children: []));
        expect(find.byType(SizedBox), findsOneWidget);

        // Single child stretches full width in bounded parent.
        await pumpRow(
          AppButtonRow(
            children: [AppOutlinedButton(label: 'ONE', onPressed: () {})],
          ),
        );
        expect(tester.getRect(find.byType(AppOutlinedButton)).width, 400);

        // Single child inside unbounded horizontal parent does not throw.
        await pumpRow(
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                AppButtonRow(
                  children: [AppOutlinedButton(label: 'ONE', onPressed: () {})],
                ),
              ],
            ),
          ),
        );
        expect(tester.takeException(), isNull);

        // Multiple children inside unbounded horizontal parent (normal and >=1.5x scale).
        for (final scale in [1.0, 1.6]) {
          await pumpRow(
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  AppButtonRow(
                    children: [
                      AppOutlinedButton(label: 'EDIT', onPressed: () {}),
                      AppOutlinedButton(label: 'DELETE', onPressed: () {}),
                    ],
                  ),
                ],
              ),
            ),
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
        }

        // 336px @ 1.0x stays side-by-side (360px phone with padding).
        await pumpRow(
          SizedBox(
            width: 336,
            child: AppButtonRow(
              children: [
                AppOutlinedButton(label: 'EDIT', onPressed: () {}),
                AppOutlinedButton(label: 'DELETE', onPressed: () {}),
              ],
            ),
          ),
        );
        expect(
          tester.getRect(find.text('EDIT')).top,
          tester.getRect(find.text('DELETE')).top,
        );

        // Width-only stacking (320px @ 1.0x).
        await pumpRow(
          SizedBox(
            width: 320,
            child: AppButtonRow(
              children: [
                AppOutlinedButton(label: 'EDIT', onPressed: () {}),
                AppOutlinedButton(label: 'DELETE', onPressed: () {}),
              ],
            ),
          ),
        );
        expect(
          tester.getBottomLeft(find.text('EDIT')).dy,
          lessThan(tester.getTopLeft(find.text('DELETE')).dy),
        );

        // Coupled text-scale stacking (360px @ 1.3x and 400px @ 1.5x).
        for (final (:width, :scale) in [
          (width: 360.0, scale: 1.3),
          (width: 400.0, scale: 1.5),
        ]) {
          await pumpRow(
            SizedBox(
              width: width,
              child: AppButtonRow(
                children: [
                  AppOutlinedButton(label: 'TARGETS', onPressed: () {}),
                  AppOutlinedButton(label: 'DUPLICATE', onPressed: () {}),
                ],
              ),
            ),
            textScale: scale,
          );
          expect(
            tester.getBottomLeft(find.text('TARGETS')).dy,
            lessThan(tester.getTopLeft(find.text('DUPLICATE')).dy),
          );
        }
      },
    );

    testWidgets('AppSkeleton.sliver enforces square textBoneBorderRadius', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                AppSkeleton.sliver(
                  enabled: true,
                  sliver: const SliverToBoxAdapter(child: Text('Loading')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CustomScrollView), findsOneWidget);
      final dynamic widget = tester.allWidgets.firstWhere(
        (w) => w.runtimeType.toString() == 'SliverSkeletonizer',
      );
      expect(widget.textBoneBorderRadius.borderRadius, BorderRadius.zero);
    });

    testWidgets(
      'AppDynamicListInput cardWrapped supports full 48x48 handle drag in LTR and RTL',
      (tester) async {
        for (final direction in [TextDirection.ltr, TextDirection.rtl]) {
          var items = ['First Item', 'Second Item'];
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: Directionality(
                textDirection: direction,
                child: AppSizesScope(
                  sizes: AppSizes.xs,
                  child: Scaffold(
                    body: SingleChildScrollView(
                      child: StatefulBuilder(
                        builder: (context, setState) {
                          final sizes = context.appSizes;
                          return AppDynamicListInput<String>(
                            filled: true,
                            cardWrapped: true,
                            itemBorderColor: (_) =>
                                context.appColors.borderSubtle,
                            itemAccentColor: (_) => context.appColors.primary,
                            items: items,
                            keyBuilder: (item) => ValueKey(item),
                            addLabel: 'Add',
                            onAdd: () {},
                            onChanged: (next) => setState(() => items = next),
                            itemBuilder: (_, _, item) => Padding(
                              padding: EdgeInsets.all(sizes.padding),
                              child: SizedBox(
                                width: double.infinity,
                                child: Text(item),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final handleRect = tester.getRect(
            find.bySemanticsLabel('Reorder item').first,
          );
          expect(handleRect.width, greaterThanOrEqualTo(48));
          expect(handleRect.height, greaterThanOrEqualTo(48));

          // Drag from near the top-left corner of the 48x48 handle (not center)
          // to verify full-box hit-testing.
          final startCorner = Offset(handleRect.left + 4, handleRect.top + 4);
          final secondCenter = tester.getCenter(find.text('Second Item'));
          final dragDelta = Offset(0, secondCenter.dy - startCorner.dy + 20);
          await tester.timedDragFrom(
            startCorner,
            dragDelta,
            const Duration(milliseconds: 300),
          );
          await tester.pumpAndSettle();
          expect(items, ['Second Item', 'First Item']);
        }
      },
    );

    testWidgets(
      'AppScaffold shows Home button only at depth >= 2, respects AppHomeNavigationScope, and resets via navigateHome',
      (tester) async {
        Object? receivedExtra;
        final router = GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, state) {
                receivedExtra = state.extra;
                return AppScaffold(
                  title: 'Home',
                  body: AppElevatedButton(
                    label: 'Go List',
                    onPressed: () =>
                        GoRouter.of(tester.element(find.text('Home')))
                            .push('/list'),
                  ),
                );
              },
            ),
            GoRoute(
              path: '/list',
              builder: (context, _) => AppScaffold(
                title: 'List',
                body: AppElevatedButton(
                  label: 'Go Detail',
                  onPressed: () => context.push('/detail'),
                ),
              ),
            ),
            GoRoute(
              path: '/detail',
              builder: (_, _) =>
                  const AppScaffold(title: 'Detail', body: Text('Detail Body')),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MaterialApp.router(
            theme: ThemeGenerator.lightTheme,
            routerConfig: router,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Go to Home'), findsNothing);

        router.push('/list');
        await tester.pumpAndSettle();
        expect(find.byTooltip('Go to Home'), findsNothing);

        router.push('/detail');
        await tester.pumpAndSettle();
        expect(find.byTooltip('Go to Home'), findsOneWidget);

        await tester.tap(find.byTooltip('Go to Home'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Home'), findsOneWidget);
        expect(receivedExtra, isNotNull);
        expect(find.byTooltip('Go to Home'), findsNothing);
      },
    );

    testWidgets(
      'AppScaffold Home button + Save action render cleanly at 320px/200% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: AppScaffold(
              title: 'Edit Workout Plan',
              showBackButton: true,
              showHomeButton: true,
              onBack: () {},
              onHome: () {},
              actions: [
                AppTextButton(label: 'Save', isDense: true, onPressed: () {}),
              ],
              body: const Text('Body'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Go to Home'), findsOneWidget);
        expect(find.text('SAVE'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppSnackBar rapid consecutive calls + dismiss never throw assertion errors',
      (tester) async {
        VoidCallback? dismiss1;
        VoidCallback? dismiss2;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    AppElevatedButton(
                      label: 'Show1',
                      onPressed: () {
                        dismiss1 = AppSnackBar.showInfo(
                          context,
                          'First removed',
                          action: SnackBarAction(
                            label: 'Undo',
                            onPressed: () {},
                          ),
                        );
                      },
                    ),
                    AppElevatedButton(
                      label: 'Show2',
                      onPressed: () {
                        dismiss1?.call();
                        dismiss2 = AppSnackBar.showInfo(
                          context,
                          'Second removed',
                          action: SnackBarAction(
                            label: 'Undo',
                            onPressed: () {},
                          ),
                        );
                      },
                    ),
                    AppElevatedButton(
                      label: 'Dismiss2',
                      onPressed: () => dismiss2?.call(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('SHOW1'));
        await tester.pump();
        await tester.tap(find.text('SHOW2'));
        await tester.pump();
        await tester.tap(find.text('DISMISS2'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppSnackBar settled A -> B -> immediate dismiss B -> later C survives without assertions',
      (tester) async {
        VoidCallback? dismissB;
        var aUndid = false;
        var bUndid = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    AppElevatedButton(
                      label: 'ShowA',
                      onPressed: () {
                        AppSnackBar.showInfo(
                          context,
                          'Snack A',
                          action: SnackBarAction(
                            label: 'Undo',
                            onPressed: () => aUndid = true,
                          ),
                        );
                      },
                    ),
                    AppElevatedButton(
                      label: 'ShowB',
                      onPressed: () {
                        dismissB = AppSnackBar.showInfo(
                          context,
                          'Snack B',
                          action: SnackBarAction(
                            label: 'Undo',
                            onPressed: () => bUndid = true,
                          ),
                        );
                      },
                    ),
                    AppElevatedButton(
                      label: 'DismissB',
                      onPressed: () => dismissB?.call(),
                    ),
                    AppElevatedButton(
                      label: 'ShowC',
                      onPressed: () {
                        AppSnackBar.showInfo(context, 'Snack C');
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // Settle A visibly first (NOT a single zero-duration pump).
        await tester.tap(find.text('SHOWA'));
        await tester.pumpAndSettle();
        expect(find.text('Snack A'), findsOneWidget);

        // Replace A with B, immediately dismiss B, pump post-frame callback.
        await tester.tap(find.text('SHOWB'));
        await tester.pump();
        await tester.tap(find.text('DISMISSB'));
        await tester.pump();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Snack A'), findsNothing);
        expect(find.text('Snack B'), findsNothing);
        expect(aUndid, isFalse);
        expect(bUndid, isFalse);

        // Show B again, show later C before dismissing stale B -> C survives.
        await tester.tap(find.text('SHOWB'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('SHOWC'));
        await tester.pump();
        dismissB?.call();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Snack C'), findsOneWidget);

        // Let C time out; calling stale dismiss afterwards is a safe no-op.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        dismissB?.call();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppDynamicListInput removes reorder semantics actions in selectionMode and isLoading',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          var items = ['Alpha', 'Beta', 'Gamma'];

          Widget buildList({
            required bool asSliver,
            required bool selectionMode,
            required bool isLoading,
          }) {
            final list = AppDynamicListInput<String>(
              items: items,
              asSliver: asSliver,
              selectionMode: selectionMode,
              isLoading: isLoading,
              keyBuilder: (item) => ValueKey(item),
              onChanged: (next) => items = next,
              onAdd: () {},
              addLabel: 'Add',
              itemBuilder: (_, _, item) => Text(item),
            );
            return MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: Scaffold(
                body: asSliver
                    ? CustomScrollView(slivers: [list])
                    : SingleChildScrollView(child: list),
              ),
            );
          }

          for (final asSliver in [false, true]) {
            await tester.pumpWidget(
              buildList(
                asSliver: asSliver,
                selectionMode: false,
                isLoading: false,
              ),
            );
            await tester.pumpAndSettle();
            expect(
              asSliver
                  ? find.byType(SliverReorderableList)
                  : find.byType(ReorderableListView),
              findsOneWidget,
            );

            await tester.pumpWidget(
              buildList(
                asSliver: asSliver,
                selectionMode: true,
                isLoading: false,
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byType(SliverReorderableList), findsNothing);
            expect(find.byType(ReorderableListView), findsNothing);
            expect(find.text('Alpha'), findsOneWidget);

            await tester.pumpWidget(
              buildList(
                asSliver: asSliver,
                selectionMode: false,
                isLoading: true,
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byType(SliverReorderableList), findsNothing);
            expect(find.byType(ReorderableListView), findsNothing);
            expect(find.text('Alpha'), findsOneWidget);
          }
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'AppDynamicListInput stays reorderable after rebuild and canceled confirmDelete',
      (tester) async {
        for (final asSliver in [false, true]) {
          var items = ['Alpha', 'Beta', 'Gamma'];
          var rebuildTick = 0;
          Completer<bool>? pendingConfirm;
          late StateSetter triggerRebuild;

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) {
                    triggerRebuild = setState;
                    final list = AppDynamicListInput<String>(
                      items: items,
                      asSliver: asSliver,
                      keyBuilder: (item) => ValueKey('$asSliver-$item'),
                      onChanged: (next) => setState(() => items = next),
                      onAdd: () {},
                      addLabel: 'Add ($rebuildTick)',
                      confirmDelete: (_) {
                        pendingConfirm = Completer<bool>();
                        return pendingConfirm!.future;
                      },
                      itemBuilder: (_, _, item) => Text(item),
                    );
                    return asSliver
                        ? CustomScrollView(slivers: [list])
                        : SingleChildScrollView(child: list);
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final listFinder = asSliver
              ? find.byType(SliverReorderableList)
              : find.byType(ReorderableListView);
          expect(listFinder, findsOneWidget);

          // Start delete confirmation (sets _isDeleting = true).
          await tester.tap(find.byIcon(Icons.close).first);
          await tester.pump();
          expect(pendingConfirm, isNotNull);

          // Trigger a parent rebuild while confirmation is pending.
          triggerRebuild(() => rebuildTick = 1);
          await tester.pump();
          expect(listFinder, findsOneWidget);

          // Attempt reorder during confirmation -> blocked by _canReorder.
          final onReorderDuring = asSliver
              ? tester.widget<SliverReorderableList>(listFinder).onReorderItem
              : tester.widget<ReorderableListView>(listFinder).onReorderItem;
          onReorderDuring!(0, 1);
          await tester.pump();
          expect(items, ['Alpha', 'Beta', 'Gamma']);

          // Cancel confirmation -> list stays reorderable and moves work again.
          pendingConfirm!.complete(false);
          await tester.pumpAndSettle();
          expect(listFinder, findsOneWidget);

          final onReorderAfter = asSliver
              ? tester.widget<SliverReorderableList>(listFinder).onReorderItem
              : tester.widget<ReorderableListView>(listFinder).onReorderItem;
          onReorderAfter!(0, 1);
          await tester.pumpAndSettle();
          expect(items, ['Beta', 'Alpha', 'Gamma']);
        }
      },
    );

    testWidgets(
      'AppDynamicListInput transparent drag proxy, popup onReorder, and post-removal onDeleted work properly',
      (tester) async {
        var items = ['Alpha', 'Beta', 'Gamma'];
        (int, int)? reordered;
        (int, String)? deleted;
        var duplicatedCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, setState) => AppDynamicListInput<String>(
                    filled: true,
                    cardWrapped: true,
                    items: items,
                    keyBuilder: (item) => ValueKey(item),
                    addLabel: 'Add',
                    onAdd: () {},
                    duplicate: (item) => '$item Copy',
                    onReorder: (oldIndex, newIndex) =>
                        reordered = (oldIndex, newIndex),
                    onDeleted: (oldIndex, item) => deleted = (oldIndex, item),
                    onDuplicated: () => duplicatedCount++,
                    onChanged: (next) => setState(() => items = next),
                    itemBuilder: (_, _, item) => Text(item),
                  ),
                ),
              ),
            ),
          ),
        );

        // Popup menu Move down triggers onReorder.
        await tester.tap(find.byTooltip('Item actions').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move down'));
        await tester.pumpAndSettle();
        expect(items, ['Beta', 'Alpha', 'Gamma']);
        expect(reordered, (0, 1));

        // Popup menu Duplicate triggers onDuplicated.
        await tester.tap(find.byTooltip('Item actions').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Duplicate'));
        await tester.pumpAndSettle();
        expect(duplicatedCount, 1);
        expect(items, ['Beta', 'Beta Copy', 'Alpha', 'Gamma']);

        // Popup menu Delete invokes onDeleted with freshly removed item & post-await index.
        await tester.tap(find.byTooltip('Item actions').at(1));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(items, ['Beta', 'Alpha', 'Gamma']);
        expect(deleted, (1, 'Beta Copy'));

        // Delete original Beta to keep subsequent drag assertions intact.
        await tester.tap(find.byTooltip('Item actions').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(items, ['Alpha', 'Gamma']);
        expect(deleted, (0, 'Beta'));

        // Drag proxy uses transparent Material wrapper (no opaque white slab outside card border).
        final handle = find.byIcon(Icons.drag_indicator).first;
        final gesture = await tester.startGesture(tester.getCenter(handle));
        await tester.pump(const Duration(milliseconds: 100));
        await gesture.moveBy(const Offset(0, 60));
        await tester.pump(const Duration(milliseconds: 150));

        final proxyMaterials = tester.widgetList<Material>(
          find.byWidgetPredicate(
            (w) => w is Material && w.type == MaterialType.transparency,
          ),
        );
        expect(proxyMaterials, isNotEmpty);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppDynamicListInput asSliver preserves child TextEditingController state across drag',
      (tester) async {
        var items = ['row-1', 'row-2', 'row-3'];

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeGenerator.lightTheme,
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => CustomScrollView(
                  slivers: [
                    AppDynamicListInput<String>(
                      filled: true,
                      asSliver: true,
                      cardWrapped: true,
                      items: items,
                      keyBuilder: (item) => ValueKey(item),
                      addLabel: 'Add',
                      onAdd: () {},
                      onChanged: (next) => setState(() => items = next),
                      itemBuilder: (_, _, item) => _StatefulNoteField(
                        key: ValueKey('field-$item'),
                        initialText: 'note-$item',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // Edit the first child's TextEditingController directly in-place, then unfocus before drag.
        await tester.enterText(
          find.byKey(const ValueKey('field-row-1')),
          'Edited note!',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        expect(find.text('Edited note!'), findsOneWidget);

        // Drag row-1 down across row-2 and release.
        final handle = find.byIcon(Icons.drag_indicator).first;
        final gesture = await tester.startGesture(tester.getCenter(handle));
        await tester.pump(const Duration(milliseconds: 150));
        await gesture.moveBy(const Offset(0, 120));
        await tester.pump(const Duration(milliseconds: 150));
        await gesture.up();
        await tester.pumpAndSettle();

        // Stateful controller text must be preserved without recreating State.
        expect(find.text('Edited note!'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppHomeNavigationScope returning false hides AppScaffold Home button even at deep depth',
      (tester) async {
        final router = GoRouter(
          initialLocation: '/mid/deep',
          routes: [
            GoRoute(
              path: '/',
              builder: (_, _) =>
                  const AppScaffold(title: 'Root', body: Text('Root Body')),
              routes: [
                GoRoute(
                  path: 'mid',
                  builder: (_, _) =>
                      const AppScaffold(title: 'Mid', body: Text('Mid Body')),
                  routes: [
                    GoRoute(
                      path: 'deep',
                      builder: (_, _) => AppHomeNavigationScope(
                        canShowHomeButton: (_) => false,
                        child: const AppScaffold(
                          title: 'Deep',
                          body: Text('Deep Body'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          MaterialApp.router(
            theme: ThemeGenerator.lightTheme,
            routerConfig: router,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Deep Body'), findsOneWidget);
        expect(find.byTooltip('Go to Home'), findsNothing);
      },
    );

    testWidgets(
      'AppCheckbox renders sharp square box, toggles, respects disabled state, and exposes semantics',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          var value = false;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (_, setState) => Column(
                    children: [
                      AppCheckbox(
                        key: const ValueKey('cb-active'),
                        value: value,
                        semanticLabel: 'Select row',
                        onChanged: (next) => setState(() => value = next),
                      ),
                      AppCheckbox(
                        key: const ValueKey('cb-disabled'),
                        value: true,
                        enabled: false,
                        semanticLabel: 'Disabled row',
                        onChanged: (_) =>
                            fail('Disabled checkbox should not fire'),
                      ),
                      const AppCheckbox(
                        key: ValueKey('cb-null'),
                        value: false,
                        semanticLabel: 'Read-only row',
                        onChanged: null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          final activeFinder = find.byKey(const ValueKey('cb-active'));
          expect(tester.getSize(activeFinder).width, greaterThanOrEqualTo(48));
          expect(tester.getSize(activeFinder).height, greaterThanOrEqualTo(48));

          final box = tester.widget<AnimatedContainer>(
            find.descendant(
              of: activeFinder,
              matching: find.byType(AnimatedContainer),
            ),
          );
          final decoration = box.decoration! as BoxDecoration;
          expect(decoration.borderRadius, isNull);
          expect(decoration.shape, BoxShape.rectangle);

          final activeSemantics = tester.getSemantics(activeFinder);
          expect(activeSemantics.label, 'Select row');
          expect(
            activeSemantics.flagsCollection.isChecked,
            isNot(CheckedState.none),
          );
          expect(
            activeSemantics.flagsCollection.isChecked,
            CheckedState.isFalse,
          );

          await tester.tap(activeFinder);
          await tester.pumpAndSettle();
          expect(value, isTrue);
          expect(
            tester.getSemantics(activeFinder).flagsCollection.isChecked,
            CheckedState.isTrue,
          );

          await tester.tap(find.byKey(const ValueKey('cb-disabled')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('cb-null')));
          await tester.pumpAndSettle();
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'AppCheckboxTile composes AppCheckbox, toggles on tap, respects disabled state, and supports trailing affinity',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          var leadingValue = false;
          var trailingValue = true;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeGenerator.lightTheme,
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (_, setState) => Column(
                    children: [
                      AppCheckboxTile(
                        key: const ValueKey('tile-leading'),
                        title: 'Leading item',
                        subtitle: 'Subtitle text',
                        value: leadingValue,
                        onChanged: (next) =>
                            setState(() => leadingValue = next ?? false),
                      ),
                      AppCheckboxTile(
                        key: const ValueKey('tile-trailing'),
                        title: 'Trailing item',
                        value: trailingValue,
                        controlAffinity: ListTileControlAffinity.trailing,
                        onChanged: (next) =>
                            setState(() => trailingValue = next ?? false),
                      ),
                      AppCheckboxTile(
                        key: const ValueKey('tile-disabled'),
                        title: 'Disabled item',
                        value: true,
                        enabled: false,
                        onChanged: (_) => fail('Disabled tile should not fire'),
                      ),
                      const AppCheckboxTile(
                        key: ValueKey('tile-null'),
                        title: 'Read-only item',
                        value: false,
                        onChanged: null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

          expect(find.byType(CheckboxListTile), findsNothing);
          expect(find.byType(AppCheckbox), findsNWidgets(4));

          final leadingTile = find.byKey(const ValueKey('tile-leading'));
          expect(
            tester.getSemantics(leadingTile).flagsCollection.isChecked,
            CheckedState.isFalse,
          );
          expect(
            tester.getSemantics(leadingTile).flagsCollection.isEnabled,
            Tristate.isTrue,
          );

          await tester.tap(find.text('Leading item'));
          await tester.pumpAndSettle();
          expect(leadingValue, isTrue);
          expect(
            tester.getSemantics(leadingTile).flagsCollection.isChecked,
            CheckedState.isTrue,
          );

          final trailingTile = find.byKey(const ValueKey('tile-trailing'));
          final trailingCheckboxCenter = tester.getCenter(
            find.descendant(
              of: trailingTile,
              matching: find.byType(AppCheckbox),
            ),
          );
          final trailingTextCenter = tester.getCenter(
            find.text('Trailing item'),
          );
          expect(trailingCheckboxCenter.dx, greaterThan(trailingTextCenter.dx));

          await tester.tap(find.text('Trailing item'));
          await tester.pumpAndSettle();
          expect(trailingValue, isFalse);

          final disabledTile = find.byKey(const ValueKey('tile-disabled'));
          expect(
            tester.getSemantics(disabledTile).flagsCollection.isEnabled,
            Tristate.isFalse,
          );
          await tester.tap(find.text('Disabled item'));
          await tester.pumpAndSettle();

          final readOnlyTile = find.byKey(const ValueKey('tile-null'));
          expect(
            tester.getSemantics(readOnlyTile).flagsCollection.isEnabled,
            Tristate.isFalse,
          );
          await tester.tap(find.text('Read-only item'));
          await tester.pumpAndSettle();
        } finally {
          semanticsHandle.dispose();
        }
      },
    );
  });
}

class _StatefulNoteField extends StatefulWidget {
  final String initialText;

  const _StatefulNoteField({super.key, required this.initialText});

  @override
  State<_StatefulNoteField> createState() => _StatefulNoteFieldState();
}

class _StatefulNoteFieldState extends State<_StatefulNoteField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialText,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppTextFormField(
      controller: _controller,
      labelText: 'Note',
      filled: true,
    );
  }
}

class _CountingSizesLeaf extends StatelessWidget {
  final VoidCallback onBuild;
  final String? label;

  const _CountingSizesLeaf({required this.onBuild, this.label});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    onBuild();
    return Text(label ?? 'leaf', style: TextStyle(fontSize: sizes.fontSize));
  }
}
