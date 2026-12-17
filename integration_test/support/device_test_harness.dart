import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/my_app.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/routing/app_router.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';

import '../../test/support/app_journey_actions.dart';

final class DeviceTestHarness with AppJourneyActions {
  GoRouter? _router;

  @override
  GoRouter get router => _router!;

  @override
  JourneyWaitStrategy get waitStrategy => JourneyWaitStrategy.device;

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
    final nameField = find.widgetWithText(TextFormField, 'Name');
    await tester.ensureVisible(nameField);
    await tester.enterText(nameField, name);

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
    await waitForHomeReady(
      tester,
      userName: name,
      timeout: const Duration(minutes: 2),
    );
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
