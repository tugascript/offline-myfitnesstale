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
import 'package:myfitnesstale/src/ui/macros/widgets/tracker/water_level_gauge.dart';

Widget _harness({
  required Widget child,
  ThemeData? theme,
  bool disableAnimations = false,
  double textScale = 1.0,
}) {
  return MaterialApp(
    theme: theme ?? ThemeGenerator.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(320, 640),
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('AppSegmentedGauge', () {
    testWidgets('handles boundary, overfill, negative, and NaN values', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        final colors = AppColorsExtension.light;
        for (final testCase in <({double value, String expectedPct})>[
          (value: 0.0, expectedPct: '0%'),
          (value: 0.5, expectedPct: '50%'),
          (value: 1.0, expectedPct: '100%'),
          (value: 1.25, expectedPct: '125%'),
          (value: -0.1, expectedPct: '0%'),
          (value: double.nan, expectedPct: '0%'),
          (value: double.infinity, expectedPct: '0%'),
        ]) {
          await tester.pumpWidget(
            _harness(
              disableAnimations: true,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AppSegmentedGauge(
                  value: testCase.value,
                  overfillColor: colors.warning,
                  semanticsLabel: 'Progress',
                ),
              ),
            ),
          );

          final semantics = tester.getSemantics(find.byType(AppSegmentedGauge));
          expect(semantics.label, 'Progress');
          expect(semantics.value, testCase.expectedPct);
          expect(tester.takeException(), isNull);
        }
        // Flush async GoogleFonts system-font relayout callback before teardown.
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      } finally {
        handle.dispose();
      }
    });

    testWidgets('snaps immediately when disableAnimations toggles mid-tween', (
      tester,
    ) async {
      final disableNotifier = ValueNotifier<bool>(false);
      addTearDown(disableNotifier.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.lightTheme,
          home: ValueListenableBuilder<bool>(
            valueListenable: disableNotifier,
            builder: (_, disable, _) => MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 640),
                disableAnimations: disable,
              ),
              child: const Scaffold(
                body: AppSegmentedGauge(
                  value: 0.8,
                  semanticsLabel: 'Plan progress',
                ),
              ),
            ),
          ),
        ),
      );

      // Start tween and advance partially.
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);

      // Flip reduced motion ON with constant target value.
      disableNotifier.value = true;
      await tester.pump();
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('renders inside AppCarousel without dry-layout assertion', (
      tester,
    ) async {
      await tester.pumpWidget(
        _harness(
          disableAnimations: true,
          child: AppCarousel(
            labels: const ['Tab 1'],
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppSegmentedGauge(value: 0.6),
                  const SizedBox(height: 8),
                  AppStackedRatioBar(
                    segments: [
                      AppRatioSegment(
                        value: 100,
                        color: AppColorsExtension.light.info,
                        label: 'P',
                      ),
                      AppRatioSegment(
                        value: 200,
                        color: AppColorsExtension.light.accentTeal,
                        label: 'C',
                      ),
                      AppRatioSegment(
                        value: 50,
                        color: AppColorsExtension.light.accentPurple,
                        label: 'F',
                      ),
                    ],
                    showLegend: true,
                  ),
                  const SizedBox(height: 8),
                  const WaterLevelGauge(currentMl: 1250, targetMl: 2500),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('AppStackedRatioBar', () {
    testWidgets('handles normal, single-segment, and all-zero totals', (
      tester,
    ) async {
      final colors = AppColorsExtension.light;

      await tester.pumpWidget(
        _harness(
          disableAnimations: true,
          textScale: 2.0,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: AppStackedRatioBar(
              segments: [
                AppRatioSegment(value: 0, color: colors.info, label: 'P'),
                AppRatioSegment(value: 0, color: colors.accentTeal, label: 'C'),
                AppRatioSegment(
                  value: 100,
                  color: colors.accentPurple,
                  label: 'F',
                ),
              ],
              showLegend: true,
            ),
          ),
        ),
      );
      expect(find.text('F 100%'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        _harness(
          disableAnimations: true,
          child: AppStackedRatioBar(
            segments: [
              AppRatioSegment(value: 0, color: colors.info, label: 'P'),
              AppRatioSegment(value: 0, color: colors.accentTeal, label: 'C'),
            ],
            emptyLabel: 'No data',
          ),
        ),
      );
      expect(find.text('No data'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('handles segment length changes safely during rebuild', (
      tester,
    ) async {
      final colors = AppColorsExtension.light;

      await tester.pumpWidget(
        _harness(
          child: AppStackedRatioBar(
            segments: [
              AppRatioSegment(value: 50, color: colors.info, label: 'A'),
              AppRatioSegment(value: 50, color: colors.accentTeal, label: 'B'),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await tester.pumpWidget(
        _harness(
          child: AppStackedRatioBar(
            segments: [
              AppRatioSegment(value: 40, color: colors.info, label: 'A'),
              AppRatioSegment(value: 40, color: colors.accentTeal, label: 'B'),
              AppRatioSegment(
                value: 20,
                color: colors.accentPurple,
                label: 'C',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('bypasses TweenAnimationBuilder when animate is false', (
      tester,
    ) async {
      final colors = AppColorsExtension.light;

      await tester.pumpWidget(
        _harness(
          disableAnimations: false,
          child: AppStackedRatioBar(
            animate: false,
            segments: [
              AppRatioSegment(value: 40, color: colors.info, label: 'P'),
              AppRatioSegment(value: 60, color: colors.accentTeal, label: 'C'),
            ],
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

  group('AppIllustration', () {
    testWidgets('exposes semanticsLabel and handles missing asset fallback', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _harness(
            disableAnimations: true,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIllustration.emblem(
                  assetPath: 'assets/svgs/categories/exercises.svg',
                  semanticsLabel: 'Exercises emblem',
                ),
                AppIllustration.emptyState(
                  assetPath: 'assets/svgs/does_not_exist.svg',
                  excludeFromSemantics: true,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Exercises emblem'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    });
  });

  group('WaterLevelGauge', () {
    testWidgets('handles zero, partial, over-target, and zero target', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        for (final testCase in <({int current, int target, String expected})>[
          (current: 0, target: 2500, expected: '0 of 2500 ml (0%)'),
          (current: 1250, target: 2500, expected: '1250 of 2500 ml (50%)'),
          (current: 3000, target: 2500, expected: '3000 of 2500 ml (120%)'),
          (current: 500, target: 0, expected: '500 of 0 ml (0%)'),
        ]) {
          await tester.pumpWidget(
            _harness(
              disableAnimations: true,
              child: WaterLevelGauge(
                currentMl: testCase.current,
                targetMl: testCase.target,
              ),
            ),
          );
          final semantics = tester.getSemantics(find.byType(WaterLevelGauge));
          expect(semantics.value, testCase.expected);
          expect(tester.takeException(), isNull);
        }
      } finally {
        handle.dispose();
      }
    });
  });

  group('AppSkeleton integration & dark theme', () {
    testWidgets('renders cleanly inside AppSkeleton at 320px/200% in Dark', (
      tester,
    ) async {
      final dark = AppColorsExtension.dark;
      await tester.pumpWidget(
        _harness(
          theme: ThemeGenerator.darkTheme,
          disableAnimations: true,
          textScale: 2.0,
          child: AppSkeleton(
            enabled: true,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppSegmentedGauge(value: 0.7),
                  const SizedBox(height: 8),
                  AppStackedRatioBar(
                    segments: [
                      AppRatioSegment(value: 30, color: dark.info, label: 'P'),
                      AppRatioSegment(
                        value: 40,
                        color: dark.accentTeal,
                        label: 'C',
                      ),
                      AppRatioSegment(
                        value: 30,
                        color: dark.accentPurple,
                        label: 'F',
                      ),
                    ],
                    showLegend: true,
                  ),
                  const SizedBox(height: 8),
                  const WaterLevelGauge(currentMl: 1000, targetMl: 2000),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
