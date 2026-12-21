import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/my_app.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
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
    Set<SeedPack>? seedPacks,
  }) async {
    await pumpUntilFound(tester, find.text('Welcome'));
    final nameField = find.widgetWithText(TextFormField, 'Name');
    await tester.ensureVisible(nameField);
    await tester.enterText(nameField, name);

    final selectedPacks = SeedPack.expandDependencies(
      seedPacks ??
          (preloadWorkouts ? SeedPack.all : const {SeedPack.fitnessLibrary}),
    );
    const packKeys = <SeedPack, String>{
      SeedPack.fitnessLibrary: 'onboarding-seed-fitness-library',
      SeedPack.workoutsAndPlans: 'onboarding-seed-workouts-and-plans',
      SeedPack.foods: 'onboarding-seed-foods',
      SeedPack.recipes: 'onboarding-seed-recipes',
    };
    Future<void> setToggle(SeedPack pack, bool desired) async {
      final toggleFinder = find.byKey(ValueKey(packKeys[pack]!));
      final toggleWidget = tester.widget(toggleFinder);
      final currentValue = switch (toggleWidget) {
        AppSwitchTile(:final value) => value,
        CheckboxListTile(:final value) => value ?? false,
        _ => throw StateError(
          'Unexpected seed pack toggle widget: ${toggleWidget.runtimeType}',
        ),
      };
      if (currentValue != desired) {
        await tester.ensureVisible(toggleFinder);
        await tester.tap(toggleFinder);
        await tester.pump();
      }
    }

    // Turn prerequisites on first, then turn unselected dependents off in reverse order.
    for (final pack in SeedPack.installOrder) {
      if (selectedPacks.contains(pack)) {
        await setToggle(pack, true);
      }
    }
    for (final pack in SeedPack.installOrder.reversed) {
      if (!selectedPacks.contains(pack)) {
        await setToggle(pack, false);
      }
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
