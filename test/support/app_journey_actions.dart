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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Environment-specific timing and visibility strategy for journey helpers.
final class JourneyWaitStrategy {
  final Duration defaultTimeout;
  final Duration pollStep;
  final Duration postMatchSettle;
  final Duration actionDelay;
  final bool pumpAfterGo;
  final Future<void> Function(WidgetTester tester, Duration delay) waitStep;
  final Future<void> Function(WidgetTester tester, Duration settle)
  settleAfterMatch;
  final Future<void> Function(
    WidgetTester tester,
    Finder finder, {
    required double alignment,
  })
  ensureVisible;

  const JourneyWaitStrategy({
    required this.defaultTimeout,
    required this.pollStep,
    required this.postMatchSettle,
    required this.actionDelay,
    required this.pumpAfterGo,
    required this.waitStep,
    required this.settleAfterMatch,
    required this.ensureVisible,
  });

  static final JourneyWaitStrategy hostFfi = JourneyWaitStrategy(
    defaultTimeout: const Duration(seconds: 15),
    pollStep: const Duration(milliseconds: 25),
    postMatchSettle: const Duration(milliseconds: 100),
    actionDelay: const Duration(milliseconds: 250),
    pumpAfterGo: true,
    waitStep: (tester, delay) async {
      await tester.runAsync(() => Future<void>.delayed(delay));
      await tester.pump(delay);
    },
    settleAfterMatch: (tester, settle) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(settle);
    },
    ensureVisible: (tester, finder, {required alignment}) async {
      await Scrollable.ensureVisible(
        tester.element(finder),
        alignment: alignment,
        duration: Duration.zero,
      );
    },
  );

  static final JourneyWaitStrategy device = JourneyWaitStrategy(
    defaultTimeout: const Duration(seconds: 30),
    pollStep: const Duration(milliseconds: 100),
    // Cupertino transitions remain mounted longer than Material transitions.
    // Wait until the incoming route is fully interactive before continuing.
    postMatchSettle: const Duration(milliseconds: 450),
    actionDelay: const Duration(milliseconds: 300),
    pumpAfterGo: false,
    waitStep: (tester, delay) => tester.pump(delay),
    settleAfterMatch: (tester, settle) => tester.pump(settle),
    ensureVisible: (tester, finder, {required alignment}) =>
        tester.ensureVisible(finder),
  );
}

/// Shared navigation and wait actions for both host FFI E2E and device tests.
mixin AppJourneyActions {
  GoRouter get router;
  JourneyWaitStrategy get waitStrategy;

  Future<void> tapAndWait(
    WidgetTester tester, {
    required Finder control,
    required Finder destination,
  }) async {
    await tester.ensureVisible(control);
    await tester.tap(control);
    await pumpUntilFound(tester, destination);
    expect(find.textContaining('Not Found'), findsNothing);
  }

  Future<void> openQuickAction(
    WidgetTester tester, {
    required String category,
    required String destination,
    required Finder page,
  }) async {
    final card = find.byKey(ValueKey('quick-action-category-$category'));
    await pumpUntilFound(tester, card);
    await waitStrategy.ensureVisible(tester, card, alignment: 0.3);
    await tester.pump(waitStrategy.actionDelay);
    await tester.tap(card);

    final row = find.byKey(ValueKey('quick-action-$destination'));
    await pumpUntilFound(tester, row);
    await waitStrategy.ensureVisible(tester, row, alignment: 0.5);
    await tester.pump(waitStrategy.actionDelay);
    await tester.tap(row);
    await pumpUntilFound(tester, page);
    await pumpUntilAbsent(
      tester,
      find.byKey(const ValueKey('quick-action-sheet-close')),
    );
    expect(find.textContaining('Not Found'), findsNothing);
  }

  Future<void> goAndWait(
    WidgetTester tester, {
    required String location,
    required Finder destination,
  }) async {
    router.go(location);
    if (waitStrategy.pumpAfterGo) {
      await tester.pump();
      await tester.pump(waitStrategy.actionDelay);
    }
    await pumpUntilFound(tester, destination);
    expect(find.textContaining('Not Found'), findsNothing);
  }

  Future<void> selectBottomNavigation(WidgetTester tester, String label) async {
    const indices = {'Home': 0, 'Plan': 1, 'Macros': 2, 'Profile': 3};
    final index = indices[label];
    if (index == null) {
      throw ArgumentError.value(label, 'label', 'Unknown bottom destination');
    }

    final navigation = find.byKey(const ValueKey('main-bottom-navigation'));
    expect(navigation, findsOneWidget);
    final rect = tester.getRect(navigation);
    await tester.tapAt(
      Offset(
        rect.left + (rect.width * (index + 0.5) / indices.length),
        rect.center.dy,
      ),
    );
    await tester.pump(waitStrategy.actionDelay);
    expect(tester.widget<BottomNavigationBar>(navigation).currentIndex, index);
  }

  Future<void> pageBack(WidgetTester tester, Finder destination) async {
    final backButton = find.byIcon(Icons.arrow_back_ios);
    expect(backButton, findsOneWidget);
    await tester.tap(backButton);
    await pumpUntilAbsent(tester, backButton);
    await pumpUntilFound(tester, destination);
  }

  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    Duration? timeout,
    Duration? step,
  }) => _pumpUntil(tester, finder, present: true, timeout: timeout, step: step);

  Future<void> pumpUntilAbsent(
    WidgetTester tester,
    Finder finder, {
    Duration? timeout,
    Duration? step,
  }) =>
      _pumpUntil(tester, finder, present: false, timeout: timeout, step: step);

  Future<void> _pumpUntil(
    WidgetTester tester,
    Finder finder, {
    required bool present,
    Duration? timeout,
    Duration? step,
  }) async {
    final effectiveTimeout = timeout ?? waitStrategy.defaultTimeout;
    final effectiveStep = step ?? waitStrategy.pollStep;
    final deadline = DateTime.now().add(effectiveTimeout);

    while (DateTime.now().isBefore(deadline)) {
      if (finder.evaluate().isNotEmpty == present) {
        await waitStrategy.settleAfterMatch(
          tester,
          waitStrategy.postMatchSettle,
        );
        return;
      }
      await waitStrategy.waitStep(tester, effectiveStep);
    }

    if (finder.evaluate().isNotEmpty == present) {
      await waitStrategy.settleAfterMatch(tester, waitStrategy.postMatchSettle);
      return;
    }

    final expectation = present ? '' : ' to disappear';
    throw TestFailure(
      'Timed out waiting for ${finder.describeMatch(Plurality.one)}$expectation',
    );
  }
}
