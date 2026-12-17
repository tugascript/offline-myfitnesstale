import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:myfitnesstale/my_app.dart';

import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/routing/app_router.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';

final class DeviceTestHarness {
  GoRouter? _router;

  GoRouter get router => _router!;

  Future<void> launchFresh(
    WidgetTester tester, {
    BackupRepository? backupRepository,
  }) async {
    await _disposeWidgetTree(tester);
    final databaseHelper = DatabaseHelper();
    await databaseHelper.useIntegrationTestDatabaseForTesting();
    await databaseHelper.deleteIntegrationTestDatabaseForTesting();
    await databaseHelper.initialize();
    await _launch(tester, backupRepository: backupRepository);
  }

  Future<void> restartPreservingData(
    WidgetTester tester, {
    BackupRepository? backupRepository,
  }) async {
    await _disposeWidgetTree(tester);
    await DatabaseHelper().resetForTesting();
    await DatabaseHelper().initialize();
    await _launch(tester, backupRepository: backupRepository);
  }

  Future<void> dispose(WidgetTester tester) async {
    await _disposeWidgetTree(tester);
    final databaseHelper = DatabaseHelper();
    await databaseHelper.useIntegrationTestDatabaseForTesting();
    try {
      await databaseHelper.deleteIntegrationTestDatabaseForTesting();
    } finally {
      await databaseHelper.useProductionDatabaseForTesting();
    }
  }

  Future<void> onboard(
    WidgetTester tester, {
    required String name,
    required bool preloadWorkouts,
  }) async {
    await pumpUntilFound(tester, find.text('Welcome'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), name);

    final preloadFinder = find.byKey(
      const ValueKey('onboarding-preload-workouts'),
    );
    final preloadWidget = tester.widget(preloadFinder);
    final currentPreloadValue = switch (preloadWidget) {
      AppSwitchTile(:final value) => value,
      CheckboxListTile(:final value) => value ?? false,
      _ => throw StateError(
        'Unexpected preload toggle widget: ${preloadWidget.runtimeType}',
      ),
    };
    if (currentPreloadValue != preloadWorkouts) {
      await tester.ensureVisible(preloadFinder);
      await tester.tap(preloadFinder);
      await tester.pump();
    }

    final submit = find.byKey(const ValueKey('onboarding-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await pumpUntilAbsent(
      tester,
      find.text('Welcome'),
      timeout: const Duration(minutes: 2),
    );
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('main-bottom-navigation')),
      timeout: const Duration(minutes: 2),
    );
  }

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
    await tester.ensureVisible(card);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(card);
    final row = find.byKey(ValueKey('quick-action-$destination'));
    await pumpUntilFound(tester, row);
    await tester.ensureVisible(row);
    await tester.pump(const Duration(milliseconds: 300));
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
    await tester.pump(const Duration(milliseconds: 300));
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
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (finder.evaluate().isEmpty) {
      throw TestFailure(
        'Timed out waiting for ${finder.describeMatch(Plurality.one)}',
      );
    }
    // Cupertino transitions remain mounted longer than Material transitions.
    // Wait until the incoming route is fully interactive before continuing.
    await tester.pump(const Duration(milliseconds: 450));
  }

  Future<void> pumpUntilAbsent(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (finder.evaluate().isNotEmpty && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (finder.evaluate().isNotEmpty) {
      throw TestFailure(
        'Timed out waiting for ${finder.describeMatch(Plurality.one)} to disappear',
      );
    }
    await tester.pump(const Duration(milliseconds: 450));
  }

  Future<void> _launch(
    WidgetTester tester, {
    BackupRepository? backupRepository,
  }) async {
    _router = AppRouter.createRouter();
    await tester.pumpWidget(
      MyApp(routerConfig: _router, backupRepository: backupRepository),
    );
    await tester.pump();
  }

  Future<void> _disposeWidgetTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    _router?.dispose();
    _router = null;
  }
}
