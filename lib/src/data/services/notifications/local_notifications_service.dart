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

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:logging/logging.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../repositories/profile/dtos/reminders_config_dto.dart';
import '../../utils/time_of_day_value.dart';
import '../../utils/weekday_time_of_day_value.dart';

typedef TimezoneNameResolver = Future<String> Function();
typedef NowProvider = tz.TZDateTime Function(tz.Location location);

/// Abstraction over [FlutterLocalNotificationsPlugin] for testability.
abstract interface class LocalNotificationsClient {
  Future<void> initialize(InitializationSettings settings);

  Future<void> zonedSchedule({
    required int id,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? title,
    String? body,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  });

  Future<void> cancel({required int id});

  Future<List<PendingNotificationRequest>> pendingNotificationRequests();
}

final class _PluginLocalNotificationsClient
    implements LocalNotificationsClient {
  final FlutterLocalNotificationsPlugin _plugin;

  _PluginLocalNotificationsClient([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  @override
  Future<void> initialize(InitializationSettings settings) async {
    await _plugin.initialize(settings: settings);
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
    await _plugin.zonedSchedule(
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
    await _plugin.cancel(id: id);
  }

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() {
    return _plugin.pendingNotificationRequests();
  }
}

final class _NoOpLocalNotificationsClient implements LocalNotificationsClient {
  const _NoOpLocalNotificationsClient();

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
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async {
    return const [];
  }
}

final class LocalNotificationsService {
  static const int workoutsReminderId = 1001;
  static const int macroTrackingReminderId = 1002;
  static const int weightRecordsReminderId = 1003;

  static const List<int> allReminderIds = [
    workoutsReminderId,
    macroTrackingReminderId,
    weightRecordsReminderId,
  ];

  static const String remindersChannelId = 'myfitnesstale_reminders';
  static const String remindersChannelName = 'Reminders';
  static const String remindersChannelDescription =
      'Scheduled workout, macro tracking, and weight record reminders';

  static const String workoutsReminderTitle = '🏋️ Workout Reminder';
  static const String workoutsReminderBody =
      'Time to train! Stay consistent with your fitness tale. 💪';
  static const String workoutsReminderPayload = 'workouts';

  static const String macroTrackingReminderTitle = '🥗 Macro Tracking Reminder';
  static const String macroTrackingReminderBody =
      "Don't forget to log your meals and macros for today! 📊";
  static const String macroTrackingReminderPayload = 'macro_tracking';

  static const String weightRecordsReminderTitle =
      '⚖️ Weight Check-In Reminder';
  static const String weightRecordsReminderBody =
      'Time to log your weekly weight record and track your progress! 📈';
  static const String weightRecordsReminderPayload = 'weight_records';

  static const NotificationDetails _reminderNotificationDetails =
      NotificationDetails(
        android: AndroidNotificationDetails(
          remindersChannelId,
          remindersChannelName,
          channelDescription: remindersChannelDescription,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      );

  static const InitializationSettings _initializationSettings =
      InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );

  static bool _timeZonesInitialized = false;
  static final Logger _logger = Logger('LocalNotificationsService');

  final LocalNotificationsClient _client;
  final TimezoneNameResolver _timezoneNameResolver;
  final NowProvider _nowProvider;

  bool _isInitialized = false;
  Future<void>? _initFuture;

  LocalNotificationsService({
    LocalNotificationsClient? client,
    TimezoneNameResolver? timezoneNameResolver,
    NowProvider? nowProvider,
  }) : _client = client ?? _defaultClient(),
       _timezoneNameResolver =
           timezoneNameResolver ?? _defaultTimezoneNameResolver,
       _nowProvider = nowProvider ?? tz.TZDateTime.now;

  factory LocalNotificationsService.create({
    LocalNotificationsClient? client,
    TimezoneNameResolver? timezoneNameResolver,
    NowProvider? nowProvider,
  }) {
    return LocalNotificationsService(
      client: client,
      timezoneNameResolver: timezoneNameResolver,
      nowProvider: nowProvider,
    );
  }

  static LocalNotificationsClient _defaultClient() {
    if (Platform.isAndroid || Platform.isIOS) {
      return _PluginLocalNotificationsClient();
    }
    return const _NoOpLocalNotificationsClient();
  }

  static Future<String> _defaultTimezoneNameResolver() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return 'UTC';
    }
    final info = await FlutterTimezone.getLocalTimezone();
    return info.identifier;
  }

  static void _ensureTimeZonesLoaded() {
    if (_timeZonesInitialized) return;
    tz_data.initializeTimeZones();
    _timeZonesInitialized = true;
  }

  Future<void> initialize({bool requireLocalTimezone = false}) async {
    Future<void> ensureBaseInitialized() async {
      final inFlight = _initFuture;
      if (inFlight != null) {
        await inFlight;
        return;
      }

      Future<void> run() async {
        _ensureTimeZonesLoaded();
        await _configureLocalTimezone(throwOnError: false);
        if (_isInitialized) return;
        await _client.initialize(_initializationSettings);
        _isInitialized = true;
      }

      final future = run();
      _initFuture = future;
      try {
        await future;
      } finally {
        if (identical(_initFuture, future)) {
          _initFuture = null;
        }
      }
    }

    await ensureBaseInitialized();
    if (requireLocalTimezone) {
      await _configureLocalTimezone(throwOnError: true);
    }
  }

  Future<void> _configureLocalTimezone({required bool throwOnError}) async {
    try {
      final timezoneName = await _timezoneNameResolver();
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (error, stackTrace) {
      if (throwOnError) {
        _logger.severe(
          'Failed to resolve local timezone while scheduling reminders',
          error,
          stackTrace,
        );
        rethrow;
      }
      _logger.warning(
        'Failed to resolve local timezone; falling back to UTC',
        error,
        stackTrace,
      );
      tz.setLocalLocation(tz.UTC);
    }
  }

  Future<void> syncReminders(
    RemindersConfigDto config, {
    bool preserveUnchanged = true,
  }) async {
    final hasEnabledReminder =
        config.workoutsOn || config.macroTrackingOn || config.weightRecordsOn;
    await initialize();

    if (hasEnabledReminder) {
      try {
        await _configureLocalTimezone(throwOnError: true);
      } catch (timezoneError, timezoneStackTrace) {
        await _cancelDisabledReminders(config);
        Error.throwWithStackTrace(timezoneError, timezoneStackTrace);
      }
    }

    final now = _nowProvider(tz.local);
    final timezoneName = tz.local.name;

    Map<int, PendingNotificationRequest>? pendingById;
    if (preserveUnchanged && hasEnabledReminder) {
      try {
        final pending = await _client.pendingNotificationRequests();
        pendingById = {for (final request in pending) request.id: request};
      } catch (error, stackTrace) {
        _logger.warning(
          'Failed to inspect pending notifications; rescheduling all enabled reminders',
          error,
          stackTrace,
        );
      }
    }

    final workoutsPayload = _dailyPayload(
      workoutsReminderPayload,
      timezoneName,
      config.workoutsReminderTime,
    );
    final macroPayload = _dailyPayload(
      macroTrackingReminderPayload,
      timezoneName,
      config.macroTrackingReminderTime,
    );
    final weightPayload = _weeklyPayload(
      weightRecordsReminderPayload,
      timezoneName,
      config.weightRecordsReminderTime,
    );

    final operations = <Future<_ReminderSyncAction> Function()>[
      () => _syncReminder(
        id: workoutsReminderId,
        enabled: config.workoutsOn,
        title: workoutsReminderTitle,
        body: workoutsReminderBody,
        scheduledDate: nextDailyInstance(now, config.workoutsReminderTime),
        matchDateTimeComponents: DateTimeComponents.time,
        payload: workoutsPayload,
        preserveIfMatching: pendingById?[workoutsReminderId],
      ),
      () => _syncReminder(
        id: macroTrackingReminderId,
        enabled: config.macroTrackingOn,
        title: macroTrackingReminderTitle,
        body: macroTrackingReminderBody,
        scheduledDate: nextDailyInstance(now, config.macroTrackingReminderTime),
        matchDateTimeComponents: DateTimeComponents.time,
        payload: macroPayload,
        preserveIfMatching: pendingById?[macroTrackingReminderId],
      ),
      () => _syncReminder(
        id: weightRecordsReminderId,
        enabled: config.weightRecordsOn,
        title: weightRecordsReminderTitle,
        body: weightRecordsReminderBody,
        scheduledDate: nextWeeklyInstance(
          now,
          config.weightRecordsReminderTime,
        ),
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: weightPayload,
        preserveIfMatching: pendingById?[weightRecordsReminderId],
      ),
    ];

    var scheduledCount = 0;
    var preservedCount = 0;
    var cancelledCount = 0;
    Object? firstError;
    StackTrace? firstStackTrace;
    for (final operation in operations) {
      try {
        switch (await operation()) {
          case _ReminderSyncAction.scheduled:
            scheduledCount++;
          case _ReminderSyncAction.preserved:
            preservedCount++;
          case _ReminderSyncAction.cancelled:
            cancelledCount++;
        }
      } catch (error, stackTrace) {
        firstError ??= error;
        firstStackTrace ??= stackTrace;
      }
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace!);
    }
    _logger.info(
      () =>
          'Synced local reminders: timezone=$timezoneName '
          'scheduled=$scheduledCount preserved=$preservedCount '
          'cancelled=$cancelledCount',
    );
  }

  static String _dailyPayload(
    String basePayload,
    String timezoneName,
    TimeOfDayValue time,
  ) => '$basePayload|$timezoneName|$time';

  static String _weeklyPayload(
    String basePayload,
    String timezoneName,
    WeekdayTimeOfDayValue schedule,
  ) =>
      '$basePayload|$timezoneName|${schedule.dayOfWeek.name}|${schedule.timeOfDay}';

  Future<_ReminderSyncAction> _syncReminder({
    required int id,
    required bool enabled,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required DateTimeComponents matchDateTimeComponents,
    required String payload,
    PendingNotificationRequest? preserveIfMatching,
  }) async {
    try {
      if (enabled) {
        if (preserveIfMatching != null &&
            preserveIfMatching.payload == payload &&
            preserveIfMatching.title == title &&
            preserveIfMatching.body == body) {
          return _ReminderSyncAction.preserved;
        }
        await _client.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: _reminderNotificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: matchDateTimeComponents,
          payload: payload,
        );
        return _ReminderSyncAction.scheduled;
      } else {
        await _client.cancel(id: id);
        return _ReminderSyncAction.cancelled;
      }
    } catch (error, stackTrace) {
      _logger.warning(
        () => 'Failed to sync reminder id=$id',
        error,
        stackTrace,
      );
      rethrow;
    }
  }

  Future<List<PendingNotificationRequest>> pendingNotifications() async {
    await initialize();
    return _client.pendingNotificationRequests();
  }

  Future<void> _cancelDisabledReminders(RemindersConfigDto config) async {
    final disabledIds = <int>[
      if (!config.workoutsOn) workoutsReminderId,
      if (!config.macroTrackingOn) macroTrackingReminderId,
      if (!config.weightRecordsOn) weightRecordsReminderId,
    ];
    for (final id in disabledIds) {
      try {
        await _client.cancel(id: id);
      } catch (error, stackTrace) {
        _logger.warning(
          'Failed to cancel disabled reminder $id after timezone failure',
          error,
          stackTrace,
        );
      }
    }
  }

  Future<void> cancelAllReminders() async {
    await initialize();
    Object? firstError;
    StackTrace? firstStackTrace;
    for (final id in allReminderIds) {
      try {
        await _client.cancel(id: id);
      } catch (error, stackTrace) {
        _logger.warning(
          () => 'Failed to cancel reminder id=$id',
          error,
          stackTrace,
        );
        firstError ??= error;
        firstStackTrace ??= stackTrace;
      }
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstStackTrace!);
    }
  }

  /// Computes the next daily occurrence of [time] strictly after [now].
  ///
  /// If a candidate calendar day falls inside a DST spring-forward gap where
  /// [time] does not exist, advances to the next day so the recurring
  /// wall-clock hour and minute are preserved.
  static tz.TZDateTime nextDailyInstance(
    tz.TZDateTime now,
    TimeOfDayValue time,
  ) {
    return _nextValidLocalDateTime(
      now: now,
      initialDayOffset: 0,
      stepDays: 1,
      hour: time.hour,
      minute: time.minute,
    );
  }

  /// Computes the next weekly occurrence of [schedule] strictly after [now].
  ///
  /// If a candidate calendar day falls inside a DST spring-forward gap where
  /// [schedule.timeOfDay] does not exist, advances by 7 days so the recurring
  /// weekday, hour, and minute are preserved.
  static tz.TZDateTime nextWeeklyInstance(
    tz.TZDateTime now,
    WeekdayTimeOfDayValue schedule,
  ) {
    final targetWeekday = schedule.dayOfWeek.value;
    final daysUntilTarget = (targetWeekday - now.weekday + 7) % 7;
    return _nextValidLocalDateTime(
      now: now,
      initialDayOffset: daysUntilTarget,
      stepDays: 7,
      hour: schedule.hour,
      minute: schedule.minute,
    );
  }

  static tz.TZDateTime _nextValidLocalDateTime({
    required tz.TZDateTime now,
    required int initialDayOffset,
    required int stepDays,
    required int hour,
    required int minute,
  }) {
    var dayOffset = initialDayOffset;
    for (var attempt = 0; attempt < 8; attempt++) {
      final candidate = tz.TZDateTime(
        now.location,
        now.year,
        now.month,
        now.day + dayOffset,
        hour,
        minute,
      );
      if (candidate.isAfter(now) &&
          candidate.hour == hour &&
          candidate.minute == minute) {
        return candidate;
      }
      dayOffset += stepDays;
    }
    return tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day + dayOffset,
      hour,
      minute,
    );
  }
}

enum _ReminderSyncAction { scheduled, preserved, cancelled }
