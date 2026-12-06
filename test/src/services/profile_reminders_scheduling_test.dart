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

import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/inputs/onboarding_input.dart';
import 'package:myfitnesstale/src/data/repositories/onboarding/onboarding_repository.dart';
import 'package:myfitnesstale/src/data/repositories/profile/inputs/profile_input.dart';
import 'package:myfitnesstale/src/data/repositories/profile/inputs/reminders_config_input.dart';
import 'package:myfitnesstale/src/data/repositories/profile/profile_repository.dart';
import 'package:myfitnesstale/src/data/services/notifications/local_notifications_service.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/time_of_day_value.dart';
import 'package:myfitnesstale/src/data/utils/weekday_time_of_day_value.dart';
import 'package:myfitnesstale/src/ui/home/view_models/profile_cubit.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../support/test_database.dart';

final class _SpyNotificationsClient implements LocalNotificationsClient {
  bool shouldThrowOnSchedule = false;
  bool shouldThrowOnCancel = false;
  int? failOnScheduleId;
  Future<void> Function(int id)? onBeforeSchedule;
  final Map<int, tz.TZDateTime> scheduledDates = {};
  final List<int> cancelledIds = [];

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
  }) async {
    await onBeforeSchedule?.call(id);
    if (shouldThrowOnSchedule || failOnScheduleId == id) {
      throw StateError('Simulated OS scheduling failure for id $id');
    }
    scheduledDates[id] = scheduledDate;
  }

  @override
  Future<void> cancel({required int id}) async {
    if (shouldThrowOnCancel) {
      throw StateError('Simulated OS cancel failure for id $id');
    }
    cancelledIds.add(id);
    scheduledDates.remove(id);
  }

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async {
    return scheduledDates.keys
        .map((id) => PendingNotificationRequest(id, null, null, null))
        .toList();
  }
}

void main() {
  final testDatabase = TestDatabase();

  setUpAll(testDatabase.initialize);
  tearDown(testDatabase.clearOnboardingTables);
  tearDownAll(testDatabase.destroy);

  OnboardingInput buildOnboardingInput({required bool notificationsOn}) {
    return OnboardingInput(
      units: Units.metric,
      theme: ThemeType.system,
      name: 'Reminder Tester',
      height: 175,
      gender: Gender.other,
      birthday: DateTime(1992, 5, 10),
      createWorkouts: false,
      notificationsOn: notificationsOn,
    );
  }

  test(
    'updateRemindersConfig persists and schedules/cancels OS notifications',
    () async {
      final spy = _SpyNotificationsClient();
      final notificationsService = LocalNotificationsService(
        client: spy,
        timezoneNameResolver: () async => 'UTC',
        nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
      );
      final profileRepo = ProfileRepository.create(null, notificationsService);
      final onboardingRepo = OnboardingRepository.create(
        profileService: profileRepo,
      );

      final onboardResult = await onboardingRepo.onboard(
        buildOnboardingInput(notificationsOn: false),
      );
      expect(onboardResult.isOk(), isTrue);
      expect(spy.scheduledDates, isEmpty);

      final updateResult = await profileRepo.updateRemindersConfig(
        const RemindersConfigInput(
          workoutsOn: true,
          workoutsReminderTime: TimeOfDayValue(hour: 7, minute: 45),
          macroTrackingOn: true,
          macroTrackingReminderTime: TimeOfDayValue(hour: 19, minute: 30),
          weightRecordsOn: true,
          weightRecordsReminderTime: WeekdayTimeOfDayValue(
            dayOfWeek: DayOfWeek.friday,
            timeOfDay: TimeOfDayValue(hour: 9, minute: 15),
          ),
        ),
      );
      expect(updateResult.isOk(), isTrue);
      expect(
        spy.scheduledDates.keys,
        containsAll(LocalNotificationsService.allReminderIds),
      );
      expect(
        spy.scheduledDates[LocalNotificationsService.workoutsReminderId]?.hour,
        7,
      );
      expect(
        spy
            .scheduledDates[LocalNotificationsService.workoutsReminderId]
            ?.minute,
        45,
      );
      expect(
        spy
            .scheduledDates[LocalNotificationsService.weightRecordsReminderId]
            ?.weekday,
        DateTime.friday,
      );

      // Disable macro tracking -> cancels only macro tracking
      final disableMacroResult = await profileRepo.updateRemindersConfig(
        const RemindersConfigInput(
          workoutsOn: true,
          workoutsReminderTime: TimeOfDayValue(hour: 7, minute: 45),
          macroTrackingOn: false,
          macroTrackingReminderTime: TimeOfDayValue(hour: 19, minute: 30),
          weightRecordsOn: true,
          weightRecordsReminderTime: WeekdayTimeOfDayValue(
            dayOfWeek: DayOfWeek.friday,
            timeOfDay: TimeOfDayValue(hour: 9, minute: 15),
          ),
        ),
      );
      expect(disableMacroResult.isOk(), isTrue);
      expect(spy.scheduledDates.keys, [
        LocalNotificationsService.workoutsReminderId,
        LocalNotificationsService.weightRecordsReminderId,
      ]);
    },
  );

  test('updateRemindersConfig rolls back SQLite and returns error when OS scheduling fails', () async {
    final spy = _SpyNotificationsClient();
    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final onboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );

    final onboardResult = await onboardingRepo.onboard(
      buildOnboardingInput(notificationsOn: false),
    );
    expect(onboardResult.isOk(), isTrue);

    spy.shouldThrowOnSchedule = true;
    final failedUpdate = await profileRepo.updateRemindersConfig(
      RemindersConfigInput.withDefaultTimes(
        workoutsOn: true,
        weightRecordsOn: false,
        macroTrackingOn: false,
      ),
    );
    expect(failedUpdate.isErr(), isTrue);
    expect(failedUpdate.error.description, 'Failed to schedule reminders');

    final persisted = await profileRepo.selectRemindersConfig();
    expect(persisted.isOk(), isTrue);
    expect(persisted.value.workoutsOn, isFalse);
  });

  test('updateRemindersConfig rolls back partial OS mutations when a later reminder fails', () async {
    final spy = _SpyNotificationsClient();
    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final onboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );

    await onboardingRepo.onboard(buildOnboardingInput(notificationsOn: false));
    expect(spy.scheduledDates, isEmpty);

    // Fail on macro tracking (1002) after workouts (1001) already succeeded.
    spy.failOnScheduleId = LocalNotificationsService.macroTrackingReminderId;
    final failedUpdate = await profileRepo.updateRemindersConfig(
      RemindersConfigInput.withDefaultTimes(
        workoutsOn: true,
        weightRecordsOn: false,
        macroTrackingOn: true,
      ),
    );
    expect(failedUpdate.isErr(), isTrue);
    expect(failedUpdate.error.description, 'Failed to schedule reminders');

    // Both SQLite and OS must be rolled back to the previous all-off state.
    final persisted = await profileRepo.selectRemindersConfig();
    expect(persisted.isOk(), isTrue);
    expect(persisted.value.workoutsOn, isFalse);
    expect(persisted.value.macroTrackingOn, isFalse);
    expect(spy.scheduledDates, isEmpty);
  });

  test('upsertRemindersConfig without transaction schedules on success and rolls back insert and update on failure', () async {
    final spy = _SpyNotificationsClient();
    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final profileResult = await profileRepo.upsertProfile(
      ProfileInput(
        name: 'Upsert Tester',
        height: 175,
        gender: Gender.other,
        birthday: DateTime(1992, 5, 10),
      ),
    );
    expect(profileResult.isOk(), isTrue);
    final profileId = profileResult.value.id;

    // 1. Insert rollback when partial OS scheduling fails
    spy.failOnScheduleId = LocalNotificationsService.macroTrackingReminderId;
    final failedInsert = await profileRepo.upsertRemindersConfig(
      RemindersConfigInput.withDefaultTimes(
        workoutsOn: true,
        weightRecordsOn: false,
        macroTrackingOn: true,
      ),
      profileId,
    );
    expect(failedInsert.isErr(), isTrue);
    expect((await profileRepo.selectRemindersConfig()).isErr(), isTrue);
    expect(spy.scheduledDates, isEmpty);

    // 2. Clean insert succeeds and schedules workouts only
    spy.failOnScheduleId = null;
    final inserted = await profileRepo.upsertRemindersConfig(
      RemindersConfigInput.withDefaultTimes(
        workoutsOn: true,
        weightRecordsOn: false,
        macroTrackingOn: false,
      ),
      profileId,
    );
    expect(inserted.isOk(), isTrue);
    expect(spy.scheduledDates.keys, [
      LocalNotificationsService.workoutsReminderId,
    ]);

    // 3. Update via upsert rolls back SQLite and restores prior OS schedule
    spy.failOnScheduleId = LocalNotificationsService.macroTrackingReminderId;
    final failedUpsertUpdate = await profileRepo.upsertRemindersConfig(
      RemindersConfigInput.withDefaultTimes(
        workoutsOn: false,
        weightRecordsOn: false,
        macroTrackingOn: true,
      ),
      profileId,
    );
    expect(failedUpsertUpdate.isErr(), isTrue);
    final persisted = await profileRepo.selectRemindersConfig();
    expect(persisted.isOk(), isTrue);
    expect(persisted.value.workoutsOn, isTrue);
    expect(persisted.value.macroTrackingOn, isFalse);
    expect(spy.scheduledDates.keys, [
      LocalNotificationsService.workoutsReminderId,
    ]);
  });

  test('onboarding does not schedule notifications if transaction rolls back, and schedules after commit', () async {
    final spy = _SpyNotificationsClient();
    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);

    final failingOnboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
      afterStage: (stage) {
        if (stage == OnboardingStage.reminders) {
          throw StateError('Abort after reminders stage');
        }
      },
    );

    final failedResult = await failingOnboardingRepo.onboard(
      buildOnboardingInput(notificationsOn: true),
    );
    expect(failedResult.isErr(), isTrue);
    expect(spy.scheduledDates, isEmpty);
    expect(spy.cancelledIds, isEmpty);

    final succeedingOnboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );
    final okResult = await succeedingOnboardingRepo.onboard(
      buildOnboardingInput(notificationsOn: true),
    );
    expect(okResult.isOk(), isTrue);
    expect(
      spy.scheduledDates.keys,
      containsAll(LocalNotificationsService.allReminderIds),
    );
  });

  test('ProfileCubit.loadInitialData reconciles OS notifications with persisted reminders', () async {
    final spy = _SpyNotificationsClient();
    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final onboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );

    await onboardingRepo.onboard(buildOnboardingInput(notificationsOn: true));
    spy.scheduledDates.clear();
    spy.cancelledIds.clear();

    final cubit = ProfileCubit(
      profileRepository: profileRepo,
      onboardingService: onboardingRepo,
    );
    addTearDown(cubit.close);

    await cubit.loadInitialData();

    expect(cubit.state.isInitiated, isTrue);
    expect(cubit.state.error, isNull);
    expect(
      spy.scheduledDates.keys,
      containsAll(LocalNotificationsService.allReminderIds),
    );
  });

  test(
    'updateRemindersConfig rolls back SQLite when timezone resolution fails',
    () async {
      final spy = _SpyNotificationsClient();
      final notificationsService = LocalNotificationsService(
        client: spy,
        timezoneNameResolver: () async => throw StateError('no timezone'),
        nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
      );
      final profileRepo = ProfileRepository.create(null, notificationsService);
      final onboardingRepo = OnboardingRepository.create(
        profileService: profileRepo,
      );

      await onboardingRepo.onboard(
        buildOnboardingInput(notificationsOn: false),
      );

      final failedUpdate = await profileRepo.updateRemindersConfig(
        RemindersConfigInput.withDefaultTimes(
          workoutsOn: true,
          weightRecordsOn: false,
          macroTrackingOn: false,
        ),
      );
      expect(failedUpdate.isErr(), isTrue);
      expect(failedUpdate.error.description, 'Failed to schedule reminders');

      final persisted = await profileRepo.selectRemindersConfig();
      expect(persisted.isOk(), isTrue);
      expect(persisted.value.workoutsOn, isFalse);
      expect(spy.scheduledDates, isEmpty);
    },
  );

  test('onboarding resets reminders to disabled when post-commit OS scheduling fails', () async {
    final spy = _SpyNotificationsClient()
      ..failOnScheduleId = LocalNotificationsService.macroTrackingReminderId;
    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final onboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );

    final result = await onboardingRepo.onboard(
      buildOnboardingInput(notificationsOn: true),
    );
    expect(result.isOk(), isTrue);
    expect(result.value.remindersConfig.workoutsOn, isFalse);
    expect(result.value.remindersConfig.macroTrackingOn, isFalse);
    expect(result.value.remindersConfig.weightRecordsOn, isFalse);

    final persisted = await profileRepo.selectRemindersConfig();
    expect(persisted.isOk(), isTrue);
    expect(persisted.value.workoutsOn, isFalse);
    expect(persisted.value.macroTrackingOn, isFalse);
    expect(persisted.value.weightRecordsOn, isFalse);
    expect(spy.scheduledDates, isEmpty);
  });

  test('idempotent onboard replay does not wipe existing enabled reminders when OS sync fails', () async {
    final spy = _SpyNotificationsClient();
    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final onboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );

    final first = await onboardingRepo.onboard(
      buildOnboardingInput(notificationsOn: true),
    );
    expect(first.isOk(), isTrue);
    expect(first.value.remindersConfig.workoutsOn, isTrue);

    // Simulate transient OS scheduling failure on a subsequent idempotent replay.
    spy.shouldThrowOnSchedule = true;
    final replay = await onboardingRepo.onboard(
      buildOnboardingInput(notificationsOn: true),
    );
    expect(replay.isOk(), isTrue);
    expect(replay.value.remindersConfig.workoutsOn, isTrue);
    expect(replay.value.remindersConfig.macroTrackingOn, isTrue);
    expect(replay.value.remindersConfig.weightRecordsOn, isTrue);

    final persisted = await profileRepo.selectRemindersConfig();
    expect(persisted.isOk(), isTrue);
    expect(persisted.value.workoutsOn, isTrue);
    expect(persisted.value.macroTrackingOn, isTrue);
    expect(persisted.value.weightRecordsOn, isTrue);
  });

  test('onboarding still disables reminders in SQLite even if both OS schedule and cancel throw', () async {
    final spy = _SpyNotificationsClient()
      ..shouldThrowOnSchedule = true
      ..shouldThrowOnCancel = true;
    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final onboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );

    final result = await onboardingRepo.onboard(
      buildOnboardingInput(notificationsOn: true),
    );
    expect(result.isOk(), isTrue);
    expect(result.value.remindersConfig.workoutsOn, isFalse);
    expect(result.value.remindersConfig.macroTrackingOn, isFalse);
    expect(result.value.remindersConfig.weightRecordsOn, isFalse);

    final persisted = await profileRepo.selectRemindersConfig();
    expect(persisted.isOk(), isTrue);
    expect(persisted.value.workoutsOn, isFalse);
    expect(persisted.value.macroTrackingOn, isFalse);
    expect(persisted.value.weightRecordsOn, isFalse);
  });

  test('serializes overlapping reminder updates so an older failure rollback cannot overwrite a newer success', () async {
    final firstScheduleGate = Completer<void>();
    final firstScheduleStarted = Completer<void>();
    final spy = _SpyNotificationsClient();
    spy.onBeforeSchedule = (id) async {
      if (id == LocalNotificationsService.workoutsReminderId &&
          !firstScheduleStarted.isCompleted) {
        firstScheduleStarted.complete();
        await firstScheduleGate.future;
        throw StateError('First update failed');
      }
    };

    final notificationsService = LocalNotificationsService(
      client: spy,
      timezoneNameResolver: () async => 'UTC',
      nowProvider: (loc) => tz.TZDateTime(loc, 2026, 12, 7, 6, 0),
    );
    final profileRepo = ProfileRepository.create(null, notificationsService);
    final onboardingRepo = OnboardingRepository.create(
      profileService: profileRepo,
    );

    await onboardingRepo.onboard(buildOnboardingInput(notificationsOn: false));

    final firstUpdate = profileRepo.updateRemindersConfig(
      RemindersConfigInput.withDefaultTimes(
        workoutsOn: true,
        weightRecordsOn: false,
        macroTrackingOn: false,
      ),
    );
    await firstScheduleStarted.future;

    // Launch a second update while the first is still mid-scheduling.
    final secondUpdate = profileRepo.updateRemindersConfig(
      RemindersConfigInput.withDefaultTimes(
        workoutsOn: false,
        weightRecordsOn: false,
        macroTrackingOn: true,
      ),
    );

    firstScheduleGate.complete();
    final firstResult = await firstUpdate;
    final secondResult = await secondUpdate;

    expect(firstResult.isErr(), isTrue);
    expect(secondResult.isOk(), isTrue);
    expect(secondResult.value.macroTrackingOn, isTrue);

    final persisted = await profileRepo.selectRemindersConfig();
    expect(persisted.isOk(), isTrue);
    expect(persisted.value.workoutsOn, isFalse);
    expect(persisted.value.macroTrackingOn, isTrue);
    expect(spy.scheduledDates.keys, [
      LocalNotificationsService.macroTrackingReminderId,
    ]);
  });
}
