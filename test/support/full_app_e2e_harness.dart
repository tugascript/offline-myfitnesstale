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

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/my_app.dart';
import 'package:myfitnesstale/src/data/repositories/backup/backup_repository.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/inputs/onboarding_input.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/onboarding_repository.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/services/notifications/local_notifications_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/routing/app_router.dart';
import 'package:timezone/timezone.dart' as tz;

import 'app_journey_actions.dart';
import 'test_database.dart';

final class NoopLocalNotificationsClient implements LocalNotificationsClient {
  @override
  Future<void> initialize(InitializationSettings settings) async {}

  @override
  Future<void> zonedSchedule({
    required int id,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? title,
    String? body,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {}

  @override
  Future<void> cancel({required int id}) async {}

  @override
  Future<List<PendingNotificationRequest>>
  pendingNotificationRequests() async => const [];
}

LocalNotificationsService createNoopNotificationsService() {
  return LocalNotificationsService(
    client: NoopLocalNotificationsClient(),
    timezoneNameResolver: () async => 'UTC',
    nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 21, 9, 0),
  );
}

final class FullAppE2eHarness with AppJourneyActions {
  GoRouter? _router;
  LocalNotificationsService? _notificationsService;
  bool _hasViewOverrides = false;

  @override
  GoRouter get router => _router!;

  @override
  JourneyWaitStrategy get waitStrategy => JourneyWaitStrategy.hostFfi;

  LocalNotificationsService get notificationsService =>
      _notificationsService ??= createNoopNotificationsService();

  Future<void> launch(
    WidgetTester tester, {
    Size surfaceSize = const Size(412, 915),
    BackupRepository? backupRepository,
  }) async {
    await disposeWidgetTree(tester);
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    _hasViewOverrides = true;

    final service = notificationsService;
    _router = AppRouter.createRouter();
    await tester.pumpWidget(
      MyApp(
        routerConfig: _router,
        localNotificationsService: service,
        backupRepository: backupRepository,
      ),
    );
    await tester.pump();
  }

  Future<void> disposeWidgetTree(WidgetTester tester) async {
    // Unmount first so any MainNavigationScreen warm-up timers are cancelled
    // before waiting for in-flight SQLite FFI futures to drain.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    _router?.dispose();
    _router = null;
    _notificationsService = null;
    svg.cache.clear();
    if (_hasViewOverrides) {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      _hasViewOverrides = false;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
  }

  /// Must be called inside `tester.runAsync(...)` under `testWidgets`.
  Future<void> seedOnboardedUser({
    String name = 'E2E Athlete',
    bool createWorkouts = false,
    Set<SeedPack>? seedPacks,
  }) async {
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final onboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );
    final result = await onboardingRepo.onboard(
      OnboardingInput(
        name: name,
        height: 178,
        gender: Gender.other,
        birthday: DateTime(1994, 4, 12),
        units: Units.metric,
        theme: ThemeType.system,
        seedPacks:
            seedPacks ??
            (createWorkouts
                ? const {SeedPack.fitnessLibrary, SeedPack.workoutsAndPlans}
                : const {SeedPack.fitnessLibrary}),
        notificationsOn: false,
      ),
    );
    expect(
      result.isOk(),
      isTrue,
      reason: result.isErr()
          ? 'Onboarding seed failed: ${result.error.description}'
          : null,
    );
  }
}

/// Runs a host E2E test with a fresh isolated SQLite database and guaranteed
/// widget-tree teardown before database disposal.
Future<void> runIsolatedHostE2e(
  WidgetTester tester,
  Future<void> Function(FullAppE2eHarness harness, TestDatabase database) body,
) async {
  final database = TestDatabase();
  final harness = FullAppE2eHarness();
  try {
    await tester.runAsync(database.initialize);
    await body(harness, database);
  } finally {
    try {
      await harness.disposeWidgetTree(tester);
    } finally {
      await tester.runAsync(database.destroy);
    }
  }
}
