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
  testWidgets('toggles collapsed/expanded child visibility and badge count', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppCollapsibleFilters(
            toggleKey: ValueKey('filters-toggle'),
            activeFilterCount: 0,
            child: Text('Inner Filter Content'),
          ),
        ),
      ),
    );

    expect(find.text('Inner Filter Content'), findsNothing);
    expect(find.byType(AppBadge), findsNothing);
    expect(find.text('Clear'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('filters-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Inner Filter Content'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('filters-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Inner Filter Content'), findsNothing);
  });

  testWidgets(
    'shows active filter count badge, calls onClearAll, and fits 320px at 200% text scaling',
    (tester) async {
      const size = Size(320, 568);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var cleared = false;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(8),
                child: AppCollapsibleFilters(
                  toggleKey: const ValueKey('filters-toggle'),
                  activeFilterCount: 3,
                  initiallyExpanded: true,
                  onClearAll: () => cleared = true,
                  child: const Text('Expanded Filters'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Expanded Filters'), findsOneWidget);

      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(cleared, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
