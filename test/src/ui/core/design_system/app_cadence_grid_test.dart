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
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const sampleCells = [
    AppCadenceCell(
      label: 'D1',
      state: AppCadenceCellState.completed,
      semanticsLabel: 'Week 1 Day 1, completed',
    ),
    AppCadenceCell(
      label: 'D2',
      state: AppCadenceCellState.missed,
      semanticsLabel: 'Week 1 Day 2, missed',
    ),
    AppCadenceCell(
      label: 'D3',
      state: AppCadenceCellState.completed,
      isToday: true,
      semanticsLabel: 'Week 1 Day 3, today, completed',
    ),
    AppCadenceCell(
      label: 'D4',
      state: AppCadenceCellState.scheduled,
      semanticsLabel: 'Week 1 Day 4, scheduled',
    ),
    AppCadenceCell(
      label: 'D5',
      state: AppCadenceCellState.optional,
      semanticsLabel: 'Week 1 Day 5, optional',
    ),
    AppCadenceCell(
      label: 'D6',
      state: AppCadenceCellState.rest,
      semanticsLabel: 'Week 1 Day 6, rest day',
    ),
    AppCadenceCell(
      label: 'D7',
      state: AppCadenceCellState.empty,
      semanticsLabel: 'Week 1 Day 7, not scheduled',
    ),
  ];

  for (final (name, theme) in [
    ('light', ThemeGenerator.lightTheme),
    ('dark', ThemeGenerator.darkTheme),
  ]) {
    testWidgets(
      'AppCadenceGrid renders all 6 states + isToday at real 320px/200% scale ($name)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: AppCadenceGrid(cells: sampleCells),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byIcon(Icons.check), findsNWidgets(2));
        expect(find.byIcon(Icons.close), findsOneWidget);
        expect(find.byIcon(Icons.snooze), findsOneWidget);
        expect(
          find.bySemanticsLabel('Week 1 Day 3, today, completed'),
          findsOneWidget,
        );
      },
    );
  }
}
