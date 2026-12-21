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
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/my_app.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/inputs/onboarding_input.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/onboarding_repository.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/services/notifications/local_notifications_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/routing/app_router.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:timezone/timezone.dart' as tz;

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

final class FullAppE2eHarness {
  final TestDatabase database;
  GoRouter? _router;
  LocalNotificationsService? _notificationsService;

  FullAppE2eHarness(this.database);

  GoRouter get router => _router!;

  LocalNotificationsService get notificationsService =>
      _notificationsService ??= createNoopNotificationsService();

  Future<void> launch(
    WidgetTester tester, {
    String initialLocation = '/',
    Size surfaceSize = const Size(412, 915),
  }) async {
    await disposeWidgetTree(tester);
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    _notificationsService = createNoopNotificationsService();
    _router = AppRouter.createRouter(initialLocation: initialLocation);
    await tester.pumpWidget(
      MyApp(
        routerConfig: _router,
        localNotificationsService: _notificationsService,
      ),
    );
    await tester.pump();
  }

  Future<void> disposeWidgetTree(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    _router?.dispose();
    _router = null;
  }

  Future<void> seedOnboardedUser({
    String name = 'E2E Athlete',
    bool createWorkouts = false,
    Units units = Units.metric,
    ThemeType theme = ThemeType.system,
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
        units: units,
        theme: theme,
        createWorkouts: createWorkouts,
        notificationsOn: false,
      ),
    );
    expect(result.isOk(), isTrue, reason: 'Onboarding seed should succeed');
  }

  Future<void> completeOnboarding(
    WidgetTester tester, {
    String name = 'E2E Athlete',
    bool preloadWorkouts = false,
  }) async {
    await pumpUntilFound(tester, find.text('Welcome'));
    await tester.enterText(find.widgetWithText(TextFormField, 'Name'), name);

    final preloadFinder = find.byKey(
      const ValueKey('onboarding-preload-workouts'),
    );
    if (preloadFinder.evaluate().isNotEmpty) {
      final preloadWidget = tester.widget(preloadFinder);
      final currentValue = switch (preloadWidget) {
        AppSwitchTile(:final value) => value,
        CheckboxListTile(:final value) => value ?? false,
        _ => false,
      };
      if (currentValue != preloadWorkouts) {
        await tester.ensureVisible(preloadFinder);
        await tester.tap(preloadFinder);
        await tester.pump();
      }
    }

    final submit = find.byKey(const ValueKey('onboarding-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await pumpUntilFound(
      tester,
      find.byKey(const ValueKey('main-bottom-navigation')),
      timeout: const Duration(seconds: 20),
    );
  }

  Future<void> openQuickAction(
    WidgetTester tester, {
    required String category,
    required String destination,
    Finder? expectedDestination,
  }) async {
    final card = find.byKey(ValueKey('quick-action-category-$category'));
    await pumpUntilFound(tester, card);
    await Scrollable.ensureVisible(
      tester.element(card),
      alignment: 0.3,
      duration: Duration.zero,
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(card);

    final row = find.byKey(ValueKey('quick-action-$destination'));
    await pumpUntilFound(tester, row);
    await Scrollable.ensureVisible(
      tester.element(row),
      alignment: 0.5,
      duration: Duration.zero,
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(row);
    await pumpUntilAbsent(
      tester,
      find.byKey(const ValueKey('quick-action-sheet-close')),
    );
    if (expectedDestination != null) {
      await pumpUntilFound(tester, expectedDestination);
    }
    expect(find.textContaining('Not Found'), findsNothing);
  }

  Future<void> switchTab(WidgetTester tester, String label) async {
    const indices = {'Home': 0, 'Plan': 1, 'Macros': 2, 'Profile': 3};
    final index = indices[label];
    if (index == null) {
      throw ArgumentError.value(label, 'label', 'Unknown bottom tab');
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
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.widget<BottomNavigationBar>(navigation).currentIndex, index);
  }

  Future<void> goTo(
    WidgetTester tester,
    String location, {
    Finder? expected,
  }) async {
    router.go(location);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    if (expected != null) {
      await pumpUntilFound(tester, expected);
    }
    expect(find.textContaining('Not Found'), findsNothing);
  }

  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 15),
    Duration step = const Duration(milliseconds: 25),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (finder.evaluate().isNotEmpty) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
        return;
      }
      await tester.runAsync(() => Future<void>.delayed(step));
      await tester.pump(step);
    }
    throw TestFailure(
      'Timed out waiting for ${finder.describeMatch(Plurality.one)}',
    );
  }

  Future<void> pumpUntilAbsent(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 15),
    Duration step = const Duration(milliseconds: 25),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (finder.evaluate().isEmpty) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
        return;
      }
      await tester.runAsync(() => Future<void>.delayed(step));
      await tester.pump(step);
    }
    throw TestFailure(
      'Timed out waiting for ${finder.describeMatch(Plurality.one)} to disappear',
    );
  }
}
