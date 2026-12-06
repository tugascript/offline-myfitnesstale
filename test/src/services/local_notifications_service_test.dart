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
import 'package:myfitnesstale/src/data/repositories/profile/dtos/reminders_config_dto.dart';
import 'package:myfitnesstale/src/data/services/notifications/local_notifications_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/time_of_day_value.dart';
import 'package:myfitnesstale/src/data/utils/weekday_time_of_day_value.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

final class _ScheduledCall {
  final int id;
  final tz.TZDateTime scheduledDate;
  final NotificationDetails notificationDetails;
  final AndroidScheduleMode androidScheduleMode;
  final String? title;
  final String? body;
  final String? payload;
  final DateTimeComponents? matchDateTimeComponents;

  const _ScheduledCall({
    required this.id,
    required this.scheduledDate,
    required this.notificationDetails,
    required this.androidScheduleMode,
    this.title,
    this.body,
    this.payload,
    this.matchDateTimeComponents,
  });
}

final class _FakeLocalNotificationsClient implements LocalNotificationsClient {
  int initializeCalls = 0;
  int scheduleCalls = 0;
  int? failScheduleOnId;
  int? failCancelOnId;
  InitializationSettings? lastInitSettings;
  final Map<int, _ScheduledCall> scheduledById = {};
  final List<int> cancelledIds = [];

  @override
  Future<void> initialize(InitializationSettings settings) async {
    initializeCalls++;
    lastInitSettings = settings;
  }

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
  }) async {
    if (failScheduleOnId == id) {
      throw StateError('Simulated schedule failure for $id');
    }
    scheduleCalls++;
    scheduledById[id] = _ScheduledCall(
      id: id,
      scheduledDate: scheduledDate,
      notificationDetails: notificationDetails,
      androidScheduleMode: androidScheduleMode,
      title: title,
      body: body,
      payload: payload,
      matchDateTimeComponents: matchDateTimeComponents,
    );
  }

  @override
  Future<void> cancel({required int id}) async {
    if (failCancelOnId == id) {
      throw StateError('Simulated cancel failure for $id');
    }
    cancelledIds.add(id);
    scheduledById.remove(id);
  }

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async {
    return scheduledById.values
        .map(
          (call) => PendingNotificationRequest(
            call.id,
            call.title,
            call.body,
            call.payload,
          ),
        )
        .toList();
  }
}

void main() {
  setUpAll(() {
    tz_data.initializeTimeZones();
  });

  group('LocalNotificationsService.nextDailyInstance', () {
    test('schedules later today when target time is in the future', () {
      final loc = tz.getLocation('Pacific/Auckland');
      final now = tz.TZDateTime(loc, 2026, 12, 7, 7, 30); // Mon 07:30

      final next = LocalNotificationsService.nextDailyInstance(
        now,
        const TimeOfDayValue(hour: 8, minute: 0),
      );

      expect(next, tz.TZDateTime(loc, 2026, 12, 7, 8, 0));
    });

    test('schedules tomorrow when target time already passed today', () {
      final loc = tz.getLocation('Pacific/Auckland');
      final now = tz.TZDateTime(loc, 2026, 12, 7, 9, 15);

      final next = LocalNotificationsService.nextDailyInstance(
        now,
        const TimeOfDayValue(hour: 8, minute: 0),
      );

      expect(next, tz.TZDateTime(loc, 2026, 12, 8, 8, 0));
    });

    test('schedules tomorrow when target time equals current minute', () {
      final loc = tz.getLocation('Pacific/Auckland');
      final now = tz.TZDateTime(loc, 2026, 12, 7, 8, 0);

      final next = LocalNotificationsService.nextDailyInstance(
        now,
        const TimeOfDayValue(hour: 8, minute: 0),
      );

      expect(next, tz.TZDateTime(loc, 2026, 12, 8, 8, 0));
    });

    test('preserves wall-clock hour across DST spring-forward transition', () {
      final loc = tz.getLocation('America/New_York');
      // 2026-03-08 is US DST spring-forward (02:00 -> 03:00).
      final now = tz.TZDateTime(loc, 2026, 3, 7, 9, 0);

      final next = LocalNotificationsService.nextDailyInstance(
        now,
        const TimeOfDayValue(hour: 8, minute: 30),
      );

      expect(next, tz.TZDateTime(loc, 2026, 3, 8, 8, 30));
      expect(next.hour, 8);
      expect(next.minute, 30);
    });

    test('preserves wall-clock hour across DST fall-back transition', () {
      final loc = tz.getLocation('America/New_York');
      // 2026-11-01 is US DST fall-back (02:00 -> 01:00).
      final now = tz.TZDateTime(loc, 2026, 10, 31, 9, 0);

      final next = LocalNotificationsService.nextDailyInstance(
        now,
        const TimeOfDayValue(hour: 8, minute: 30),
      );

      expect(next, tz.TZDateTime(loc, 2026, 11, 1, 8, 30));
      expect(next.hour, 8);
      expect(next.minute, 30);
    });

    test('skips DST spring-forward gap day so recurring hour and minute are preserved', () {
      final loc = tz.getLocation('America/New_York');
      // 2026-03-08 jumps from 01:59 -> 03:00, so 02:30 does not exist on Mar 8.
      final now = tz.TZDateTime(loc, 2026, 3, 7, 9, 0);

      final next = LocalNotificationsService.nextDailyInstance(
        now,
        const TimeOfDayValue(hour: 2, minute: 30),
      );

      expect(next, tz.TZDateTime(loc, 2026, 3, 9, 2, 30));
      expect(next.hour, 2);
      expect(next.minute, 30);
    });
  });

  group('LocalNotificationsService.nextWeeklyInstance', () {
    test('schedules later weekday in the same week', () {
      final loc = tz.getLocation('America/New_York');
      // 2026-12-07 is Monday
      final now = tz.TZDateTime(loc, 2026, 12, 7, 10, 0);

      final next = LocalNotificationsService.nextWeeklyInstance(
        now,
        const WeekdayTimeOfDayValue(
          dayOfWeek: DayOfWeek.friday,
          timeOfDay: TimeOfDayValue(hour: 8, minute: 30),
        ),
      );

      expect(next, tz.TZDateTime(loc, 2026, 12, 11, 8, 30));
      expect(next.weekday, DateTime.friday);
    });

    test('wraps earlier weekday to next week', () {
      final loc = tz.getLocation('America/New_York');
      // 2026-12-10 is Thursday
      final now = tz.TZDateTime(loc, 2026, 12, 10, 10, 0);

      final next = LocalNotificationsService.nextWeeklyInstance(
        now,
        const WeekdayTimeOfDayValue(
          dayOfWeek: DayOfWeek.monday,
          timeOfDay: TimeOfDayValue(hour: 8, minute: 0),
        ),
      );

      expect(next, tz.TZDateTime(loc, 2026, 12, 14, 8, 0));
      expect(next.weekday, DateTime.monday);
    });

    test('schedules today when same weekday and time is later', () {
      final loc = tz.getLocation('America/New_York');
      // 2026-12-07 is Monday 07:00
      final now = tz.TZDateTime(loc, 2026, 12, 7, 7, 0);

      final next = LocalNotificationsService.nextWeeklyInstance(
        now,
        const WeekdayTimeOfDayValue(
          dayOfWeek: DayOfWeek.monday,
          timeOfDay: TimeOfDayValue(hour: 8, minute: 0),
        ),
      );

      expect(next, tz.TZDateTime(loc, 2026, 12, 7, 8, 0));
    });

    test('schedules next week when same weekday and time already passed', () {
      final loc = tz.getLocation('America/New_York');
      // 2026-12-07 is Monday 08:00
      final now = tz.TZDateTime(loc, 2026, 12, 7, 8, 0);

      final next = LocalNotificationsService.nextWeeklyInstance(
        now,
        const WeekdayTimeOfDayValue(
          dayOfWeek: DayOfWeek.monday,
          timeOfDay: TimeOfDayValue(hour: 8, minute: 0),
        ),
      );

      expect(next, tz.TZDateTime(loc, 2026, 12, 14, 8, 0));
    });

    test('handles Sunday to Monday wrap-around', () {
      final loc = tz.getLocation('UTC');
      // 2026-12-13 is Sunday
      final now = tz.TZDateTime(loc, 2026, 12, 13, 21, 0);

      final next = LocalNotificationsService.nextWeeklyInstance(
        now,
        const WeekdayTimeOfDayValue(
          dayOfWeek: DayOfWeek.monday,
          timeOfDay: TimeOfDayValue(hour: 7, minute: 15),
        ),
      );

      expect(next, tz.TZDateTime(loc, 2026, 12, 14, 7, 15));
      expect(next.weekday, DateTime.monday);
    });

    test(
      'preserves wall-clock hour across DST transition for weekly rollover',
      () {
        final loc = tz.getLocation('America/New_York');
        // 2026-03-08 is US DST spring-forward; same-day time already passed -> next Sunday 2026-03-15.
        // 2026-03-01 is Sunday before DST; time already passed -> 2026-03-08 (after DST).
        final now = tz.TZDateTime(loc, 2026, 3, 1, 9, 0);

        final next = LocalNotificationsService.nextWeeklyInstance(
          now,
          const WeekdayTimeOfDayValue(
            dayOfWeek: DayOfWeek.sunday,
            timeOfDay: TimeOfDayValue(hour: 8, minute: 0),
          ),
        );

        expect(next, tz.TZDateTime(loc, 2026, 3, 8, 8, 0));
        expect(next.hour, 8);
        expect(next.minute, 0);
        expect(next.weekday, DateTime.sunday);
      },
    );

    test('skips DST spring-forward gap date for weekly recurrence to preserve hour and minute', () {
      final loc = tz.getLocation('America/New_York');
      // 2026-03-08 is Sunday DST spring-forward where 02:30 does not exist.
      final now = tz.TZDateTime(loc, 2026, 3, 1, 9, 0);

      final next = LocalNotificationsService.nextWeeklyInstance(
        now,
        const WeekdayTimeOfDayValue(
          dayOfWeek: DayOfWeek.sunday,
          timeOfDay: TimeOfDayValue(hour: 2, minute: 30),
        ),
      );

      expect(next, tz.TZDateTime(loc, 2026, 3, 15, 2, 30));
      expect(next.weekday, DateTime.sunday);
      expect(next.hour, 2);
      expect(next.minute, 30);
    });
  });

  group('LocalNotificationsService.syncReminders', () {
    test('schedules all three reminders with emoji copy and repeat rules', () async {
      final client = _FakeLocalNotificationsClient();
      final service = LocalNotificationsService(
        client: client,
        timezoneNameResolver: () async => 'Europe/Lisbon',
        nowProvider: (loc) =>
            tz.TZDateTime(loc, 2026, 12, 7, 6, 0), // Mon 06:00
      );

      await service.syncReminders(
        const RemindersConfigDto(
          id: 1,
          workoutsOn: true,
          workoutsReminderTime: TimeOfDayValue(hour: 8, minute: 30),
          macroTrackingOn: true,
          macroTrackingReminderTime: TimeOfDayValue(hour: 20, minute: 15),
          weightRecordsOn: true,
          weightRecordsReminderTime: WeekdayTimeOfDayValue(
            dayOfWeek: DayOfWeek.wednesday,
            timeOfDay: TimeOfDayValue(hour: 9, minute: 0),
          ),
        ),
      );

      expect(client.initializeCalls, 1);
      expect(client.lastInitSettings?.iOS?.requestAlertPermission, isFalse);
      expect(client.lastInitSettings?.iOS?.requestBadgePermission, isFalse);
      expect(client.lastInitSettings?.iOS?.requestSoundPermission, isFalse);
      expect(client.cancelledIds, isEmpty);
      expect(client.scheduledById.keys, containsAll([1001, 1002, 1003]));

      final workouts =
          client.scheduledById[LocalNotificationsService.workoutsReminderId]!;
      expect(workouts.title, LocalNotificationsService.workoutsReminderTitle);
      expect(workouts.body, LocalNotificationsService.workoutsReminderBody);
      expect(
        workouts.payload,
        '${LocalNotificationsService.workoutsReminderPayload}|Europe/Lisbon|08:30',
      );
      expect(workouts.matchDateTimeComponents, DateTimeComponents.time);
      expect(
        workouts.androidScheduleMode,
        AndroidScheduleMode.inexactAllowWhileIdle,
      );
      expect(workouts.scheduledDate.hour, 8);
      expect(workouts.scheduledDate.minute, 30);

      final macros = client
          .scheduledById[LocalNotificationsService.macroTrackingReminderId]!;
      expect(
        macros.title,
        LocalNotificationsService.macroTrackingReminderTitle,
      );
      expect(macros.matchDateTimeComponents, DateTimeComponents.time);
      expect(macros.scheduledDate.hour, 20);
      expect(macros.scheduledDate.minute, 15);

      final weight = client
          .scheduledById[LocalNotificationsService.weightRecordsReminderId]!;
      expect(
        weight.title,
        LocalNotificationsService.weightRecordsReminderTitle,
      );
      expect(
        weight.matchDateTimeComponents,
        DateTimeComponents.dayOfWeekAndTime,
      );
      expect(weight.scheduledDate.weekday, DateTime.wednesday);
      expect(weight.scheduledDate.hour, 9);
      expect(weight.scheduledDate.minute, 0);

      final pending = await service.pendingNotifications();
      expect(pending.map((p) => p.id), containsAll([1001, 1002, 1003]));
    });

    test(
      'schedules enabled reminders and cancels disabled reminders',
      () async {
        final client = _FakeLocalNotificationsClient();
        final service = LocalNotificationsService(
          client: client,
          timezoneNameResolver: () async => 'UTC',
          nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
        );

        await service.syncReminders(
          const RemindersConfigDto(
            id: 1,
            workoutsOn: true,
            workoutsReminderTime: TimeOfDayValue(hour: 8, minute: 0),
            macroTrackingOn: false,
            macroTrackingReminderTime: TimeOfDayValue(hour: 20, minute: 0),
            weightRecordsOn: false,
            weightRecordsReminderTime: WeekdayTimeOfDayValue.defaultReminder,
          ),
        );

        expect(client.scheduledById.keys, [
          LocalNotificationsService.workoutsReminderId,
        ]);
        expect(client.cancelledIds, [
          LocalNotificationsService.macroTrackingReminderId,
          LocalNotificationsService.weightRecordsReminderId,
        ]);
      },
    );

    test(
      'throws when timezone lookup fails and at least one reminder is enabled',
      () async {
        final client = _FakeLocalNotificationsClient();
        final service = LocalNotificationsService(
          client: client,
          timezoneNameResolver: () async => throw StateError('unsupported'),
          nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
        );

        await expectLater(
          service.syncReminders(
            const RemindersConfigDto(
              id: 1,
              workoutsOn: true,
              workoutsReminderTime: TimeOfDayValue(hour: 7, minute: 0),
              macroTrackingOn: false,
              macroTrackingReminderTime: TimeOfDayValue(hour: 20, minute: 0),
              weightRecordsOn: false,
              weightRecordsReminderTime: WeekdayTimeOfDayValue.defaultReminder,
            ),
          ),
          throwsA(isA<StateError>()),
        );

        expect(client.scheduledById, isEmpty);
        expect(client.cancelledIds, [
          LocalNotificationsService.macroTrackingReminderId,
          LocalNotificationsService.weightRecordsReminderId,
        ]);
      },
    );

    test(
      'cancels disabled reminders without failing when timezone lookup fails',
      () async {
        final client = _FakeLocalNotificationsClient();
        final service = LocalNotificationsService(
          client: client,
          timezoneNameResolver: () async => throw StateError('unsupported'),
          nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
        );

        await service.syncReminders(
          const RemindersConfigDto(
            id: 1,
            workoutsOn: false,
            workoutsReminderTime: TimeOfDayValue(hour: 7, minute: 0),
            macroTrackingOn: false,
            macroTrackingReminderTime: TimeOfDayValue(hour: 20, minute: 0),
            weightRecordsOn: false,
            weightRecordsReminderTime: WeekdayTimeOfDayValue.defaultReminder,
          ),
        );

        expect(tz.local, tz.UTC);
        expect(client.scheduledById, isEmpty);
        expect(client.cancelledIds, LocalNotificationsService.allReminderIds);
      },
    );

    test('cancelAllReminders cancels all reminder IDs', () async {
      final client = _FakeLocalNotificationsClient();
      final service = LocalNotificationsService(
        client: client,
        timezoneNameResolver: () async => 'UTC',
      );

      await service.cancelAllReminders();

      expect(client.cancelledIds, LocalNotificationsService.allReminderIds);
    });

    test('syncReminders continues reconciling later reminders when an earlier one throws', () async {
      final client = _FakeLocalNotificationsClient()
        ..failScheduleOnId = LocalNotificationsService.workoutsReminderId;
      final service = LocalNotificationsService(
        client: client,
        timezoneNameResolver: () async => 'UTC',
        nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
      );

      await expectLater(
        service.syncReminders(
          const RemindersConfigDto(
            id: 1,
            workoutsOn: true,
            workoutsReminderTime: TimeOfDayValue(hour: 8, minute: 0),
            macroTrackingOn: false,
            macroTrackingReminderTime: TimeOfDayValue(hour: 20, minute: 0),
            weightRecordsOn: true,
            weightRecordsReminderTime: WeekdayTimeOfDayValue.defaultReminder,
          ),
        ),
        throwsA(isA<StateError>()),
      );

      expect(client.cancelledIds, [
        LocalNotificationsService.macroTrackingReminderId,
      ]);
      expect(client.scheduledById.keys, [
        LocalNotificationsService.weightRecordsReminderId,
      ]);
    });

    test('cancelAllReminders attempts remaining IDs even when an earlier cancel throws', () async {
      final client = _FakeLocalNotificationsClient()
        ..failCancelOnId = LocalNotificationsService.workoutsReminderId;
      final service = LocalNotificationsService(
        client: client,
        timezoneNameResolver: () async => 'UTC',
      );

      await expectLater(
        service.cancelAllReminders(),
        throwsA(isA<StateError>()),
      );

      expect(client.cancelledIds, [
        LocalNotificationsService.macroTrackingReminderId,
        LocalNotificationsService.weightRecordsReminderId,
      ]);
    });

    test('syncReminders with preserveUnchanged skips unchanged pending reminders and reschedules changed or timezone-shifted ones', () async {
      var currentTimezone = 'Europe/Lisbon';
      final client = _FakeLocalNotificationsClient();
      final service = LocalNotificationsService(
        client: client,
        timezoneNameResolver: () async => currentTimezone,
        nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 8, 5),
      );

      const initialConfig = RemindersConfigDto(
        id: 1,
        workoutsOn: true,
        workoutsReminderTime: TimeOfDayValue(hour: 8, minute: 0),
        macroTrackingOn: true,
        macroTrackingReminderTime: TimeOfDayValue(hour: 20, minute: 0),
        weightRecordsOn: false,
        weightRecordsReminderTime: WeekdayTimeOfDayValue.defaultReminder,
      );

      await service.syncReminders(initialConfig);
      expect(client.scheduleCalls, 2);

      // Re-syncing with identical config & timezone preserves pending reminders by default.
      await service.syncReminders(initialConfig);
      expect(client.scheduleCalls, 2);

      // Changing macro time reschedules only macro tracking, preserving workouts.
      await service.syncReminders(
        initialConfig.copyWith(
          macroTrackingReminderTime: const TimeOfDayValue(hour: 21, minute: 0),
        ),
      );
      expect(client.scheduleCalls, 3);

      // Changing timezone reschedules both enabled reminders.
      currentTimezone = 'America/New_York';
      await service.syncReminders(
        initialConfig.copyWith(
          macroTrackingReminderTime: const TimeOfDayValue(hour: 21, minute: 0),
        ),
      );
      expect(client.scheduleCalls, 5);
    });
  });
}
