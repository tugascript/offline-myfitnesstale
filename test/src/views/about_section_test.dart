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
import 'package:myfitnesstale/src/data/services/diagnostics/local_crash_log_service.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/about_section.dart';

void main() {
  void setNarrowViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget wrap(
    Widget child, {
    Brightness brightness = Brightness.light,
    double textScale = 1.0,
  }) {
    return MaterialApp(
      theme: brightness == Brightness.dark
          ? ThemeData.dark()
          : ThemeData.light(),
      builder: (context, appChild) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: appChild!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }

  for (final brightness in Brightness.values) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets(
        'AboutSection renders without overflow and meets 48dp targets at 320px/${(textScale * 100).round()}% (${brightness.name})',
        (tester) async {
          setNarrowViewport(tester);
          final handle = tester.ensureSemantics();
          try {
            await tester.pumpWidget(
              wrap(
                const AboutSection(),
                brightness: brightness,
                textScale: textScale,
              ),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(
              find.textContaining('v${LocalCrashLogService.appVersion}'),
              findsOneWidget,
            );
            expect(find.textContaining('GNU GPL v3.0'), findsOneWidget);
            expect(
              find.textContaining(AboutSection.sourceRepositoryUrl),
              findsOneWidget,
            );
            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
          } finally {
            handle.dispose();
          }
        },
      );
    }
  }

  testWidgets(
    'Privacy button opens offline AppModal at 320px/200% and closes cleanly',
    (tester) async {
      setNarrowViewport(tester);
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(wrap(const AboutSection(), textScale: 2.0));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('about-privacy-button')));
        await tester.pumpAndSettle();

        expect(find.byType(AppModal), findsOneWidget);
        expect(find.text('Privacy & Data'), findsOneWidget);
        expect(find.text('On-device storage'), findsOneWidget);
        expect(find.text('Zero telemetry'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

        await tester.tap(find.byKey(const ValueKey('about-privacy-close')));
        await tester.pumpAndSettle();

        expect(find.byType(AppModal), findsNothing);
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'Open-source licenses button opens Flutter LicensePage at 320px/200%',
    (tester) async {
      setNarrowViewport(tester);

      await tester.pumpWidget(wrap(const AboutSection(), textScale: 2.0));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('about-licenses-button')));
      await tester.pumpAndSettle();

      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('My Fitness Tale'), findsOneWidget);
      expect(find.text(LocalCrashLogService.appVersion), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
