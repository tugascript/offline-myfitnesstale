import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sqflite/sqflite.dart';

import 'package:myfitnesstale/src/data/services/notifications/local_notifications_service.dart';
import 'package:myfitnesstale/src/data/services/sqlite/database_helper.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_goal_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/weight_record_model.dart';
import 'package:myfitnesstale/src/ui/core/design_system/design_system.dart';
import 'package:myfitnesstale/src/ui/home/widgets/profile/profile_edit_form.dart';

import 'support/device_test_harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final harness = DeviceTestHarness();

  testWidgets(
    'persists profile, units, theme, and reminder preferences after restart',
    (tester) async {
      const permissionsChannel = MethodChannel(
        'flutter.baseflow.com/permissions/methods',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final notificationsService = LocalNotificationsService.create();
      final status = await Permission.notification.status;
      final mockPermissions = !status.isGranted;
      if (mockPermissions) {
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
        name: 'Settings Journey',
        preloadWorkouts: false,
      );

      await harness.selectBottomNavigation(tester, 'Profile');
      await harness.tapAndWait(
        tester,
        control: find.byKey(const ValueKey('profile-edit')),
        destination: find.byType(ProfileEditForm),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Name'),
        'Updated Settings Journey',
      );
      final saveProfile = find.text('SAVE');
      await tester.ensureVisible(saveProfile);
      await tester.tap(saveProfile);
      await harness.pumpUntilFound(
        tester,
        find.text('Updated Settings Journey'),
      );
      await harness.pumpUntilAbsent(tester, find.byType(ProfileEditForm));

      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('profile-app-settings')),
      );
      await _chooseDropdownValue<Units>(
        tester,
        containerKey: const ValueKey('profile-units-selector'),
        label: 'IMPERIAL',
      );
      await _chooseDropdownValue<ThemeType>(
        tester,
        containerKey: const ValueKey('profile-theme-selector'),
        label: 'DARK',
      );

      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('profile-reminders-settings')),
      );
      await _setSwitch(tester, const ValueKey('reminder-workouts'), true);
      await _setSwitch(tester, const ValueKey('reminder-weight-records'), true);

      await harness.restartPreservingData(tester);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.selectBottomNavigation(tester, 'Profile');
      await harness.pumpUntilFound(
        tester,
        find.text('Updated Settings Journey'),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('profile-app-settings')),
      );
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('profile-reminders-settings')),
      );
      expect(
        tester
            .widget<AppDropdown<Units>>(
              find.descendant(
                of: find.byKey(const ValueKey('profile-units-selector')),
                matching: find.byType(AppDropdown<Units>),
              ),
            )
            .value,
        Units.imperial,
      );
      expect(
        tester
            .widget<AppDropdown<ThemeType>>(
              find.descendant(
                of: find.byKey(const ValueKey('profile-theme-selector')),
                matching: find.byType(AppDropdown<ThemeType>),
              ),
            )
            .value,
        ThemeType.dark,
      );
      expect(
        tester
            .widget<AppSwitch>(find.byKey(const ValueKey('reminder-workouts')))
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<AppSwitch>(
              find.byKey(const ValueKey('reminder-weight-records')),
            )
            .value,
        isTrue,
      );
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );

  testWidgets(
    'creates, edits, restores, and deletes weight records and goals',
    (tester) async {
      addTearDown(() => harness.dispose(tester));
      await harness.launchFresh(tester);
      await harness.onboard(
        tester,
        name: 'Weight Journey',
        preloadWorkouts: false,
      );

      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-records',
        page: find.textContaining('Weight Records'),
      );
      await tester.tap(find.byKey(const ValueKey('weight-record-add')));
      await harness.pumpUntilFound(tester, find.text('LOG WEIGHT'));
      await _enterField(tester, 'Weight', '82.50');
      await _enterField(tester, 'Body Fat Percentage', '18.50');
      await tester.tap(find.text('LOG WEIGHT'));
      await harness.pumpUntilFound(tester, find.textContaining('82.50 KG'));

      await tester.tap(find.byKey(const ValueKey('latest-weight-record-edit')));
      await harness.pumpUntilFound(tester, find.text('UPDATE WEIGHT RECORD'));
      await _enterField(tester, 'Weight', '81.25');
      await _enterField(tester, 'Body Fat Percentage', '17.50');
      await tester.tap(find.text('UPDATE WEIGHT RECORD'));
      await harness.pumpUntilFound(tester, find.textContaining('81.25 KG'));

      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.selectBottomNavigation(tester, 'Home');
      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-goal',
        page: find.textContaining('Weight Goals'),
      );
      await tester.tap(find.byKey(const ValueKey('weight-goal-add')));
      await harness.pumpUntilFound(tester, find.text('CREATE WEIGHT GOAL'));
      await _enterField(tester, 'Weight', '75.00');
      await tester.tap(find.text('CREATE WEIGHT GOAL'));
      await harness.pumpUntilFound(tester, find.textContaining('75.00 KG'));

      await tester.tap(find.byKey(const ValueKey('active-weight-goal-edit')));
      await harness.pumpUntilFound(tester, find.text('UPDATE WEIGHT GOAL'));
      await _enterField(tester, 'Weight', '76.00');
      await tester.tap(find.text('UPDATE WEIGHT GOAL'));
      await harness.pumpUntilFound(tester, find.textContaining('76.00 KG'));

      await harness.restartPreservingData(tester);
      await harness.pumpUntilFound(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      final db = await DatabaseHelper().db;
      expect(await _count(db, WeightRecord.table), 1);
      expect(await _count(db, WeightGoal.table), 1);

      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-records',
        page: find.textContaining('Weight Records'),
      );
      await harness.pumpUntilFound(tester, find.textContaining('81.25 KG'));
      await tester.tap(
        find.byKey(const ValueKey('latest-weight-record-delete')),
      );
      await harness.pumpUntilFound(tester, find.text('DELETE WEIGHT RECORD'));
      await tester.tap(find.text('DELETE'));
      await harness.pumpUntilFound(tester, find.text('No weight records'));

      await harness.pageBack(
        tester,
        find.byKey(const ValueKey('main-bottom-navigation')),
      );
      await harness.selectBottomNavigation(tester, 'Home');
      await harness.openQuickAction(
        tester,
        category: 'weight',
        destination: 'weight-goal',
        page: find.textContaining('Weight Goals'),
      );
      await harness.pumpUntilFound(tester, find.textContaining('76.00 KG'));
      await tester.tap(find.byKey(const ValueKey('active-weight-goal-delete')));
      await harness.pumpUntilFound(tester, find.text('DELETE WEIGHT GOAL'));
      await tester.tap(find.text('DELETE'));
      await harness.pumpUntilFound(tester, find.text('No weight goals'));
      expect(await _count(db, WeightRecord.table), 0);
      expect(await _count(db, WeightGoal.table), 0);
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}

Future<void> _chooseDropdownValue<T>(
  WidgetTester tester, {
  required Key containerKey,
  required String label,
}) async {
  final selector = find.descendant(
    of: find.byKey(containerKey),
    matching: find.byType(AppDropdown<T>),
  );
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (selector.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(selector, findsOneWidget);
  await tester.ensureVisible(selector);
  await tester.tap(selector);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(label).last);
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _setSwitch(WidgetTester tester, Key key, bool value) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  final current = tester.widget<AppSwitch>(finder);
  if (current.value != value) {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }
  expect(tester.widget<AppSwitch>(finder).value, value);
}

Future<void> _enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<int> _count(Database db, String table) async {
  return Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM $table'),
      ) ??
      0;
}
