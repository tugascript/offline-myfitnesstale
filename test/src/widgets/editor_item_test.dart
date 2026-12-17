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
                style: sheet ? EditorFormStyle.sheet : EditorFormStyle.page,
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
            if (!sheet) {
              await tester.pumpAndSettle();
              await tester.tap(find.text('DISCARD'));
            }
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(saved, done ? 2 : 1);
        }
      },
    );
  }

  testWidgets(
    'openEditorForm sheet handles keyboard viewInsets at 320x568 and 2.0x text scale without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(2.0),
            viewInsets: EdgeInsets.only(bottom: 280),
          ),
          child: MaterialApp(
            home: Scaffold(
              body: EditorItem<int>(
                title: 'Squat',
                summary: '3 x 8',
                style: EditorFormStyle.sheet,
                copy: () => 0,
                form: (_, value, replace) => const SizedBox(height: 240),
                commit: (_) {},
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Squat'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('DONE'), findsOneWidget);
    },
  );

  testWidgets(
    'openEditorForm page pops immediately when clean and confirms discard when dirty',
    (tester) async {
      int saved = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EditorItem<int>(
              title: 'Deadlift',
              summary: '3 x 5',
              style: EditorFormStyle.page,
              copy: () => saved,
              form: (_, value, replace) => AppTextButton(
                label: 'Bump',
                onPressed: () => replace(value + 1),
              ),
              commit: (value) => saved = value,
            ),
          ),
        ),
      );

      // Clean back -> pops immediately with no confirmation dialog.
      await tester.tap(find.text('Deadlift'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('Deadlift'), findsOneWidget);

      // Dirty back -> prompts, Keep editing keeps page open, Discard pops without commit.
      await tester.tap(find.text('Deadlift'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BUMP'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await tester.tap(find.text('KEEP EDITING'));
      await tester.pumpAndSettle();
      expect(find.text('BUMP'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('DISCARD'));
      await tester.pumpAndSettle();
      expect(saved, 0);
      expect(find.text('Deadlift'), findsOneWidget);

      // Done -> commits without prompting.
      await tester.tap(find.text('Deadlift'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('BUMP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(saved, 1);
    },
  );
}
