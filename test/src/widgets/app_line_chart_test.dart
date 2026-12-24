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

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/core/themes/theme_generator.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  testWidgets(
    'AppLineChart downsamples >180 points preserving endpoints & peaks and hides dots when dense',
    (tester) async {
      final start = DateTime(2024, 1, 1);
      final points = List<AppLineChartPoint<int>>.generate(1000, (i) {
        final value = i == 500 ? 500.0 : 50.0 + (i % 7);
        return AppLineChartPoint<int>(
          date: start.add(Duration(days: i)),
          value: value,
          payload: i,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: AppLineChart<int>(
              points: points,
              yAxisLabel: const Text('Value'),
              defaultXAxisTitle: 'Date',
              emptyMessage: 'Empty',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final lineChart = tester.widget<LineChart>(find.byType(LineChart));
      final bar = lineChart.data.lineBarsData.single;
      expect(bar.spots.length, AppLineChart.defaultMaxDisplayPoints);
      expect(bar.dotData.show, isFalse);
      // Endpoints and the sharp spike at index 500 must be preserved.
      expect(bar.spots.first.y, points.first.value);
      expect(bar.spots.last.y, points.last.value);
      expect(bar.spots.any((s) => s.y == 500.0), isTrue);
      // Multi-year span (2024 -> 2026) should include year ticks (e.g. '25).
      expect(find.textContaining("'2"), findsWidgets);
      await tester.runAsync(() async {
        await GoogleFonts.pendingFonts().catchError((_) => const []);
      });
      await tester.pump();
    },
  );

  testWidgets(
    'AppLineChart keeps dots visible when plotted points <= denseDotThreshold and omits year on single-year spans',
    (tester) async {
      final start = DateTime(2026, 3, 1);
      final points = List<AppLineChartPoint<int>>.generate(
        20,
        (i) => AppLineChartPoint<int>(
          date: start.add(Duration(days: i * 3)),
          value: 80.0 + i,
          payload: i,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: AppLineChart<int>(
              points: points,
              yAxisLabel: const Text('Weight'),
              defaultXAxisTitle: 'Date',
              emptyMessage: 'Empty',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final lineChart = tester.widget<LineChart>(find.byType(LineChart));
      final bar = lineChart.data.lineBarsData.single;
      expect(bar.spots.length, 20);
      expect(bar.dotData.show, isTrue);
      expect(find.textContaining("'26"), findsNothing);
    },
  );

  testWidgets(
    'AppLineChart renders a single X-axis date tick for a single-point series',
    (tester) async {
      final pointDate = DateTime(2026, 12, 24, 10, 50);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: AppLineChart<int>(
              points: [
                AppLineChartPoint<int>(
                  date: pointDate,
                  value: 153.5,
                  payload: 1,
                ),
              ],
              yAxisLabel: const Text('Est. 1RM (kg)'),
              defaultXAxisTitle: 'Date',
              emptyMessage: 'Empty',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Dec 24'), findsOneWidget);
    },
  );

  testWidgets(
    'AppLineChart preserves both global min and max when timestamps are identical',
    (tester) async {
      final sameTime = DateTime(2026, 6, 1, 12, 0);
      final points = List.generate(1000, (i) {
        final value = switch (i) {
          500 => 120.0,
          501 => 20.0,
          _ => 80.0,
        };
        return AppLineChartPoint<int>(date: sameTime, value: value, payload: i);
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeGenerator.defaultTheme,
          home: Scaffold(
            body: AppLineChart<int>(
              points: points,
              yAxisLabel: const Text('Weight (kg)'),
              defaultXAxisTitle: 'Date',
              emptyMessage: 'Empty',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chart = tester.widget<LineChart>(find.byType(LineChart));
      final ys = chart.data.lineBarsData.first.spots.map((s) => s.y).toList();
      expect(ys, hasLength(AppLineChart.defaultMaxDisplayPoints));
      expect(ys, contains(120.0));
      expect(ys, contains(20.0));
    },
  );
}
