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

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myfitnesstale/src/data/services/notifications/local_notifications_service.dart';
import 'package:myfitnesstale/src/ui/core/widgets/layout/sharp_switch.dart';
import 'package:permission_handler/permission_handler.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();
  final notificationsService = LocalNotificationsService.create();

  testWidgets(
    'schedules, updates, cancels, and preserves OS reminder notifications',
    (tester) async {
      const permissionsChannel = MethodChannel(
        'flutter.baseflow.com/permissions/methods',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final status = await Permission.notification.status;
      final mockPermissions = !status.isGranted;
      if (mockPermissions) {
        if (Platform.isIOS) {
          // Request provisional authorization silently (no OS alert) so iOS
          // UNUserNotificationCenter accepts and persists scheduled requests.
          await FlutterLocalNotificationsPlugin()
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(provisional: true);
        }
        // iOS Simulator does not allow granting alert notification permission
        // via `simctl privacy`, so stub only the permission_handler check while
        // keeping `flutter_local_notifications`, `flutter_timezone`, and SQLite real.
        messenger.setMockMethodCallHandler(permissionsChannel, (call) async {
          if (call.method == 'requestPermissions') {
            return <int, int>{17: 1};
          }
          if (call.method == 'checkPermissionStatus') {
            return 1;
          }
          return null;
        });
      }

      addTearDown(() async {
        if (mockPermissions) {
          messenger.setMockMethodCallHandler(permissionsChannel, null);
        }
        await notificationsService.cancelAllReminders();
        await harness.dispose(tester);
      });

      await notificationsService.cancelAllReminders();
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Reminders E2E',
        preloadWorkouts: false,
      );

      // Initially all reminders are off -> no scheduled OS notifications.
      final initialPending = await notificationsService.pendingNotifications();
      expect(
        initialPending.where(
          (n) => LocalNotificationsService.allReminderIds.contains(n.id),
        ),
        isEmpty,
      );

      await harness.selectBottomNavigation(tester, 'Profile');
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('profile-reminders-settings')),
      );

      // 1. Enable Workouts reminder -> OS registers ID 1001
      await _toggleReminderSwitch(
        tester,
        const ValueKey('reminder-workouts'),
        expected: true,
      );
      final afterWorkoutsOn = await _pendingReminderIds(notificationsService);
      expect(afterWorkoutsOn, {LocalNotificationsService.workoutsReminderId});

      // 2. Enable Macro Tracking reminder -> OS registers ID 1002
      await _toggleReminderSwitch(
        tester,
        const ValueKey('reminder-macro-tracking'),
        expected: true,
      );
      final afterMacrosOn = await _pendingReminderIds(notificationsService);
      expect(afterMacrosOn, {
        LocalNotificationsService.workoutsReminderId,
        LocalNotificationsService.macroTrackingReminderId,
      });

      // 3. Enable Weight Records reminder and change day to Friday -> OS registers ID 1003
      await _toggleReminderSwitch(
        tester,
        const ValueKey('reminder-weight-records'),
        expected: true,
      );
      final daySelector = find.byKey(
        const ValueKey('reminder-weight-records-day'),
      );
      await tester.ensureVisible(daySelector);
      await tester.tap(daySelector);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fri').last);
      await tester.pumpAndSettle();

      final afterAllOn = await notificationsService.pendingNotifications();
      final byId = {for (final n in afterAllOn) n.id: n};
      expect(byId.keys, containsAll(LocalNotificationsService.allReminderIds));
      expect(
        byId[LocalNotificationsService.workoutsReminderId]?.title,
        LocalNotificationsService.workoutsReminderTitle,
      );
      expect(
        byId[LocalNotificationsService.macroTrackingReminderId]?.title,
        LocalNotificationsService.macroTrackingReminderTitle,
      );
      expect(
        byId[LocalNotificationsService.weightRecordsReminderId]?.title,
        LocalNotificationsService.weightRecordsReminderTitle,
      );

      // 4. Disable Macro Tracking reminder -> OS cancels ID 1002
      await _toggleReminderSwitch(
        tester,
        const ValueKey('reminder-macro-tracking'),
        expected: false,
      );
      final afterMacrosOff = await _pendingReminderIds(notificationsService);
      expect(afterMacrosOff, {
        LocalNotificationsService.workoutsReminderId,
        LocalNotificationsService.weightRecordsReminderId,
      });

      // 5. Restart app preserving data -> UI & OS pending notifications stay synced
      await harness.restartPreservingData(tester);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.selectBottomNavigation(tester, 'Profile');
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('profile-reminders-settings')),
      );

      expect(
        tester
            .widget<SharpSwitch>(
              find.byKey(const ValueKey('reminder-workouts')),
            )
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<SharpSwitch>(
              find.byKey(const ValueKey('reminder-macro-tracking')),
            )
            .value,
        isFalse,
      );
      expect(
        tester
            .widget<SharpSwitch>(
              find.byKey(const ValueKey('reminder-weight-records')),
            )
            .value,
        isTrue,
      );
      expect(find.text('Fri'), findsOneWidget);

      final afterRestart = await _pendingReminderIds(notificationsService);
      expect(afterRestart, {
        LocalNotificationsService.workoutsReminderId,
        LocalNotificationsService.weightRecordsReminderId,
      });
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

Future<Set<int>> _pendingReminderIds(LocalNotificationsService service) async {
  final pending = await service.pendingNotifications();
  return pending
      .map((n) => n.id)
      .where(LocalNotificationsService.allReminderIds.contains)
      .toSet();
}

Future<void> _toggleReminderSwitch(
  WidgetTester tester,
  Key key, {
  required bool expected,
}) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  expect(tester.widget<SharpSwitch>(finder).value, expected);
}
