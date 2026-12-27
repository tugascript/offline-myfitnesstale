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

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  ThemeData? theme,
  bool disableAnimations = true,
  double textScale = 1.0,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme ?? ThemeGenerator.lightTheme,
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(320, 640),
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: Scaffold(body: Center(child: child)),
    ),
  ),
);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('AppSegmentedGauge', () {
    testWidgets('handles boundary, overfill, negative, and NaN values', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        final colors = AppColorsExtension.light;
        for (final (value, expectedPct) in const [
          (0.0, '0%'),
          (0.5, '50%'),
          (1.0, '100%'),
          (1.25, '125%'),
          (-0.1, '0%'),
          (double.nan, '0%'),
          (double.infinity, '0%'),
        ]) {
          await _pump(
            tester,
            AppSegmentedGauge(
              value: value,
              overfillColor: colors.warning,
              semanticsLabel: 'Progress',
            ),
          );
          final semantics = tester.getSemantics(find.byType(AppSegmentedGauge));
          expect(semantics.label, 'Progress');
          expect(semantics.value, expectedPct);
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
                body: AppSegmentedGauge(value: 0.8, semanticsLabel: 'Plan'),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(TweenAnimationBuilder<double>), findsOneWidget);

      disableNotifier.value = true;
      await tester.pump();
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('renders inside AppCarousel and AppSkeleton in Dark/200%', (
      tester,
    ) async {
      final dark = AppColorsExtension.dark;
      final segments = [
        AppRatioSegment(value: 30, color: dark.info, label: 'P'),
        AppRatioSegment(value: 40, color: dark.accentTeal, label: 'C'),
        AppRatioSegment(value: 30, color: dark.accentPurple, label: 'F'),
      ];
      await _pump(
        tester,
        AppCarousel(
          labels: const ['Tab 1'],
          children: [
            AppSkeleton(
              enabled: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppSegmentedGauge(value: 0.6),
                  AppStackedRatioBar(segments: segments, showLegend: true),
                  const WaterLevelGauge(currentMl: 1250, targetMl: 2500),
                ],
              ),
            ),
          ],
        ),
        theme: ThemeGenerator.darkTheme,
        textScale: 2.0,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('AppStackedRatioBar', () {
    testWidgets(
      'handles single-segment, all-zero, rebuild, and animate:false',
      (tester) async {
        final c = AppColorsExtension.light;
        await _pump(
          tester,
          AppStackedRatioBar(
            segments: [
              AppRatioSegment(value: 0, color: c.info, label: 'P'),
              AppRatioSegment(value: 100, color: c.accentPurple, label: 'F'),
            ],
            showLegend: true,
          ),
          textScale: 2.0,
        );
        expect(find.text('F 100%'), findsOneWidget);

        await _pump(
          tester,
          AppStackedRatioBar(
            segments: [AppRatioSegment(value: 0, color: c.info, label: 'P')],
            emptyLabel: 'No data',
          ),
        );
        expect(find.text('No data'), findsOneWidget);

        await _pump(
          tester,
          AppStackedRatioBar(
            animate: false,
            segments: [
              AppRatioSegment(value: 40, color: c.info, label: 'A'),
              AppRatioSegment(value: 60, color: c.accentTeal, label: 'B'),
            ],
          ),
          disableAnimations: false,
        );
        expect(
          find.byWidgetPredicate((w) => w is TweenAnimationBuilder),
          findsNothing,
        );

        // Segment length change during active tween.
        await _pump(
          tester,
          AppStackedRatioBar(
            segments: [
              AppRatioSegment(value: 50, color: c.info, label: 'A'),
              AppRatioSegment(value: 50, color: c.accentTeal, label: 'B'),
            ],
          ),
          disableAnimations: false,
        );
        await tester.pump(const Duration(milliseconds: 50));
        await _pump(
          tester,
          AppStackedRatioBar(
            segments: [
              AppRatioSegment(value: 40, color: c.info, label: 'A'),
              AppRatioSegment(value: 40, color: c.accentTeal, label: 'B'),
              AppRatioSegment(value: 20, color: c.accentPurple, label: 'C'),
            ],
          ),
          disableAnimations: false,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('WaterLevelGauge', () {
    testWidgets('handles boundary values and wires overfill cue', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        for (final (current, target, expected) in const [
          (0, 2500, '0 of 2500 ml (0%)'),
          (1250, 2500, '1250 of 2500 ml (50%)'),
          (3000, 2500, '3000 of 2500 ml (120%)'),
          (500, 0, '500 of 0 ml (0%)'),
        ]) {
          await _pump(
            tester,
            WaterLevelGauge(currentMl: current, targetMl: target),
          );
          expect(
            tester.getSemantics(find.byType(WaterLevelGauge)).value,
            expected,
          );
          final gauge = tester.widget<AppSegmentedGauge>(
            find.byType(AppSegmentedGauge),
          );
          expect(gauge.overfillColor, AppColorsExtension.light.warning);
          expect(tester.takeException(), isNull);
        }
      } finally {
        handle.dispose();
      }
    });
  });

  group('AppIllustration', () {
    testWidgets('exposes semanticsLabel and handles missing asset fallback', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      try {
        await _pump(
          tester,
          const Column(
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
        );
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Exercises emblem'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    });
  });
}
