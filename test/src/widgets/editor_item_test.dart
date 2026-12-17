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

void main() {
  for (final sheet in [true, false]) {
    testWidgets(
      'Editor item at 200% scale isolates changes until Done (sheet: $sheet)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var saved = 1;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: EditorItem<int>(
                title: 'Bench press',
                summary: '3 sets × 8–12 reps',
                sheet: sheet,
                copy: () => saved,
                form: (_, value, replace) => AppTextButton(
                  label: 'Add',
                  onPressed: () => replace(value + 1),
                ),
                commit: (value) => saved = value,
              ),
            ),
          ),
        );
        for (final done in [false, true]) {
          await tester.tap(find.text('Bench press'));
          await tester.pumpAndSettle();
          if (sheet && !done) {
            final sheetRight = tester
                .getRect(find.byType(AppBottomSheet))
                .right;
            final closeRight = tester.getRect(find.byTooltip('Close')).right;
            expect(sheetRight - closeRight, lessThanOrEqualTo(24));
          }
          await tester.tap(find.text('ADD'));
          await tester.pumpAndSettle();
          expect(saved, 1);
          if (done) {
            await tester.tap(find.text('DONE'));
          } else {
            await tester.binding.handlePopRoute();
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(saved, done ? 2 : 1);
        }
      },
    );
  }
}
