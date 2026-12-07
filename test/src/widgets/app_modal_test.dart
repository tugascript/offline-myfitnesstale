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
import 'package:myfitnesstale/src/ui/core/sizes/data_display_sizes.dart';
import 'package:myfitnesstale/src/ui/core/sizes/screen_size.dart';
import 'package:myfitnesstale/src/ui/core/widgets/layout/app_modal.dart';

void main() {
  final sizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.md);

  testWidgets('renders title before close button and child content', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppModal(
            sizes: sizes,
            title: 'Create Exercise',
            child: const Text('Modal Body'),
          ),
        ),
      ),
    );

    final titleFinder = find.text('Create Exercise');
    final closeFinder = find.byIcon(Icons.close);

    expect(titleFinder, findsOneWidget);
    expect(closeFinder, findsOneWidget);
    expect(find.text('Modal Body'), findsOneWidget);
    expect(
      tester.getTopLeft(titleFinder).dx,
      lessThan(tester.getTopLeft(closeFinder).dx),
    );
  });

  testWidgets('renders optional icon before title when provided', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppModal(
            sizes: sizes,
            title: 'Set Backup Passkey',
            icon: Icons.lock,
            child: const Text('Passkey Body'),
          ),
        ),
      ),
    );

    final iconFinder = find.byIcon(Icons.lock);
    final titleFinder = find.text('Set Backup Passkey');
    final closeFinder = find.byIcon(Icons.close);

    expect(iconFinder, findsOneWidget);
    expect(titleFinder, findsOneWidget);
    expect(
      tester.getTopLeft(iconFinder).dx,
      lessThan(tester.getTopLeft(titleFinder).dx),
    );
    expect(
      tester.getTopLeft(titleFinder).dx,
      lessThan(tester.getTopLeft(closeFinder).dx),
    );
  });

  testWidgets('tapping close button pops dialog', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (_) => AppModal(
                    sizes: sizes,
                    title: 'Test Modal',
                    child: const Text('Body'),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(AppModal), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(AppModal), findsNothing);
  });

  testWidgets('wraps long title cleanly on narrow width and 2x text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final xsSizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.xs);

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: Scaffold(
          body: AppModal(
            sizes: xsSizes,
            title: 'Edit Very Long Exercise Name Record Title',
            icon: Icons.lock,
            child: const Text('Body'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.text('Edit Very Long Exercise Name Record Title'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  testWidgets('uses theme cardColor as Dialog backgroundColor', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.light().copyWith(
          cardColor: Colors.white,
          scaffoldBackgroundColor: Colors.grey[100],
        ),
        home: Scaffold(
          body: AppModal(
            sizes: sizes,
            title: 'Create Food',
            child: const Text('Body'),
          ),
        ),
      ),
    );

    final dialog = tester.widget<Dialog>(find.byType(Dialog));
    expect(dialog.backgroundColor, Colors.white);
  });

  testWidgets('tapping close button respects PopScope canPop', (tester) async {
    var canPop = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showDialog<void>(
                  context: context,
                  builder: (_) => StatefulBuilder(
                    builder: (context, setModalState) => PopScope(
                      canPop: canPop,
                      child: AppModal(
                        sizes: sizes,
                        title: 'Guarded Modal',
                        child: TextButton(
                          onPressed: () => setModalState(() => canPop = true),
                          child: const Text('Unlock'),
                        ),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(AppModal), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(AppModal), findsOneWidget);

    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(AppModal), findsNothing);
  });

  testWidgets(
    'closeButtonKey and canClose control InkWell, tap target, and semantics',
    (tester) async {
      const closeKey = ValueKey('custom-close-btn');
      final xsSizes = DataDisplaySizes.getDataDisplaySizes(ScreenSize.xs);
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AppModal(
                sizes: xsSizes,
                title: 'Unlocked Modal',
                icon: Icons.lock_open,
                closeButtonKey: closeKey,
                canClose: true,
                child: const Text('Unlocked Body'),
              ),
            ),
          ),
        );

        final closeFinder = find.byKey(closeKey);
        expect(closeFinder, findsOneWidget);
        expect(tester.widget<InkWell>(closeFinder).onTap, isNotNull);
        final closeSize = tester.getSize(closeFinder);
        expect(closeSize.width, greaterThanOrEqualTo(48));
        expect(closeSize.height, greaterThanOrEqualTo(48));
        expect(
          tester.getSemantics(closeFinder),
          matchesSemantics(
            label: 'Close',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
            hasFocusAction: true,
            hasTapAction: true,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AppModal(
                sizes: xsSizes,
                title: 'Locked Modal',
                icon: Icons.lock,
                closeButtonKey: closeKey,
                canClose: false,
                child: const Text('Locked Body'),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(tester.widget<InkWell>(closeFinder).onTap, isNull);
        expect(
          tester.getSemantics(closeFinder),
          matchesSemantics(
            label: 'Close',
            isButton: true,
            hasEnabledState: true,
            isEnabled: false,
          ),
        );
      } finally {
        semanticsHandle.dispose();
      }
    },
  );
}
