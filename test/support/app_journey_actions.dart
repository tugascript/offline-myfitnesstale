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

// WARNING: Imported by `integration_test/` device journeys. Do NOT import
// `sqflite_common_ffi`, `test_database.dart`, or other host-only helpers here.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/home/screens/home_screen.dart';

/// Environment-specific timing and visibility strategy for journey helpers.
final class JourneyWaitStrategy {
  final Duration defaultTimeout;
  final Duration pollStep;
  final Duration postMatchSettle;
  final Duration actionDelay;
  final Future<void> Function(WidgetTester tester, Duration delay) waitStep;
  final Future<void> Function(WidgetTester tester, Duration settle)
  settleAfterMatch;
  final Future<void> Function(WidgetTester tester) afterGo;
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
    required this.waitStep,
    required this.settleAfterMatch,
    required this.afterGo,
    required this.ensureVisible,
  });

  static final JourneyWaitStrategy hostFfi = JourneyWaitStrategy(
    defaultTimeout: const Duration(seconds: 15),
    pollStep: const Duration(milliseconds: 25),
    // Longer than Material's 300ms route transition so dismissing routes unmount.
    postMatchSettle: const Duration(milliseconds: 350),
    actionDelay: const Duration(milliseconds: 250),
    waitStep: (tester, delay) async {
      await tester.runAsync(() => Future<void>.delayed(delay));
      await tester.pump(delay);
    },
    settleAfterMatch: (tester, settle) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(settle);
      await tester.pump();
    },
    afterGo: (tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    },
    ensureVisible: (tester, finder, {required alignment}) async {
      await Scrollable.ensureVisible(
        tester.element(finder),
        alignment: alignment,
        duration: Duration.zero,
      );
      await tester.pump();
    },
  );

  static final JourneyWaitStrategy device = JourneyWaitStrategy(
    defaultTimeout: const Duration(seconds: 30),
    pollStep: const Duration(milliseconds: 100),
    // Cupertino transitions remain mounted longer than Material transitions.
    // Wait until the incoming route is fully interactive before continuing.
    postMatchSettle: const Duration(milliseconds: 450),
    actionDelay: const Duration(milliseconds: 300),
    waitStep: (tester, delay) => tester.pump(delay),
    settleAfterMatch: (tester, settle) => tester.pump(settle),
    afterGo: (tester) => tester.pump(),
    ensureVisible: (tester, finder, {required alignment}) async {
      await tester.ensureVisible(finder);
      await tester.pump();
    },
  );
}

/// Shared navigation and wait actions for both host FFI E2E and device tests.
mixin AppJourneyActions {
  GoRouter get router;
  JourneyWaitStrategy get waitStrategy;

  void _assertNoRouteError() {
    expect(find.textContaining('Not Found'), findsNothing);
    expect(find.byType(AppEntityErrorScreen), findsNothing);
  }

  /// Waits until onboarding/startup finishes and `HomeScreen`'s skeleton is
  /// disabled so `QuickActionsWidget` and bottom navigation are interactive.
  Future<void> waitForHomeReady(
    WidgetTester tester, {
    required String userName,
    Duration? timeout,
    Duration? step,
  }) async {
    final effectiveTimeout = timeout ?? waitStrategy.defaultTimeout;
    final effectiveStep = step ?? waitStrategy.pollStep;
    if (effectiveStep <= Duration.zero) {
      throw ArgumentError.value(effectiveStep, 'step', 'Must be positive');
    }

    final navFinder = find.byKey(const ValueKey('main-bottom-navigation'));
    final welcomeFinder = find.textContaining('Welcome back $userName!');
    final skeletonFinder = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byType(AppSkeleton),
    );

    bool isReady() {
      if (navFinder.evaluate().isEmpty || welcomeFinder.evaluate().isEmpty) {
        return false;
      }
      final skeletons = skeletonFinder.evaluate();
      if (skeletons.isEmpty) return false;
      final skeleton = tester.widget<AppSkeleton>(skeletonFinder.first);
      return !skeleton.enabled;
    }

    final deadline = DateTime.now().add(effectiveTimeout);
    while (DateTime.now().isBefore(deadline)) {
      if (isReady()) {
        await waitStrategy.settleAfterMatch(
          tester,
          waitStrategy.postMatchSettle,
        );
        return;
      }
      await waitStrategy.waitStep(tester, effectiveStep);
    }

    if (isReady()) {
      await waitStrategy.settleAfterMatch(tester, waitStrategy.postMatchSettle);
      return;
    }

    throw TestFailure(
      'Timed out waiting for HomeScreen to finish loading for "$userName"',
    );
  }

  Future<void> tapAndWait(
    WidgetTester tester, {
    required Finder control,
    required Finder destination,
  }) async {
    await waitStrategy.ensureVisible(tester, control, alignment: 0.5);
    await tester.tap(control);
    await tester.pump();
    await pumpUntilFound(tester, destination);
    _assertNoRouteError();
  }

  Future<void> openQuickAction(
    WidgetTester tester, {
    required String category,
    required String destination,
    required Finder page,
  }) async {
    final card = find.byKey(ValueKey('quick-action-category-$category'));
    if (card.evaluate().isEmpty) {
      await pumpUntilFound(tester, card);
    }
    await waitStrategy.ensureVisible(tester, card, alignment: 0.3);
    await tester.pump(waitStrategy.actionDelay);
    await tester.tap(card);

    final row = find.byKey(ValueKey('quick-action-$destination'));
    await pumpUntilFound(tester, row);
    await waitStrategy.ensureVisible(tester, row, alignment: 0.5);
    await tester.pump(waitStrategy.actionDelay);
    await tester.tap(row);
    // QuickActionsWidget awaits sheet completion before pushing the route,
    // so wait for sheet dismissal first to avoid matching the sheet's own text.
    await pumpUntilAbsent(
      tester,
      find.byKey(const ValueKey('quick-action-sheet-close')),
    );
    await pumpUntilFound(tester, page);
    _assertNoRouteError();
  }

  Future<void> goAndWait(
    WidgetTester tester, {
    required String location,
    required Finder destination,
  }) async {
    router.go(location);
    await waitStrategy.afterGo(tester);
    await pumpUntilFound(tester, destination);
    _assertNoRouteError();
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
    if (effectiveStep <= Duration.zero) {
      throw ArgumentError.value(effectiveStep, 'step', 'Must be positive');
    }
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
