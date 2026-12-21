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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/onboarding/inputs/onboarding_input.dart';
import '../../../data/repositories/onboarding/onboarding_repository.dart';
import '../../../data/repositories/profile/dtos/system_dto.dart';
import '../../../data/repositories/profile/inputs/profile_input.dart';
import '../../../data/repositories/profile/inputs/reminders_config_input.dart';
import '../../../data/repositories/profile/inputs/system_input.dart';
import '../../../data/repositories/profile/profile_repository.dart';
import '../../../data/repositories/seeds/seed_repository.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/time_of_day_value.dart';
import '../../../data/utils/weekday_time_of_day_value.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/states/common_state.dart';
import './states/profile_state.dart';

enum SeedPackInstallOutcome { installed, skipped, failed }

class ProfileCubit extends Cubit<ProfileState> {
  final ProfileRepository _profileService;
  final OnboardingRepository _onboardingService;
  final SeedRepository _seedRepository;

  final Logger _logger = Logger("Profile Cubit");

  ProfileCubit({
    required ProfileRepository profileRepository,
    OnboardingRepository? onboardingService,
    SeedRepository? seedRepository,
  }) : this._internal(
         profileRepository: profileRepository,
         seedRepository: seedRepository ?? SeedRepository.create(),
         onboardingService: onboardingService,
       );

  ProfileCubit._internal({
    required ProfileRepository profileRepository,
    required SeedRepository seedRepository,
    OnboardingRepository? onboardingService,
  }) : _profileService = profileRepository,
       _seedRepository = seedRepository,
       _onboardingService =
           onboardingService ??
           OnboardingRepository.create(
             profileService: profileRepository,
             seedRepository: seedRepository,
           ),
       super(ProfileState.initial());

  int _seedPackRevision = 0;

  Future<void> loadInitialData() async {
    _logger.info("Loading initial data");
    // Prevent multiple simultaneous calls
    if (isClosed || state.isLoading || state.installingSeedPack != null) {
      _logger.info("Already loading, skipping");
      return;
    }

    emit(state.copyWith(isLoading: true));

    _logger.info("Loading initial data");
    final profileFuture = _profileService.selectProfile();
    final systemFuture = _profileService.selectSystem();
    final remindersConfigFuture = _profileService.selectRemindersConfig();

    _logger.info("Selecting profile");
    final profileResult = await profileFuture;
    _logger.info("Selecting system");
    final systemResult = await systemFuture;
    _logger.info("Selecting reminders config");
    final remindersConfigResult = await remindersConfigFuture;
    if (isClosed) return;

    if (profileResult.isErr()) {
      final error = profileResult.error;
      _logger.warning("Failed to load profile", error);
      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              isInitiated: true,
              isLoading: false,
              error: const Nullable(null),
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.operationFailure.name,
                  description: 'Failed to load profile',
                ),
              ),
              isLoading: false,
              isInitiated: false,
            ),
          );
          return;
      }
    }

    if (systemResult.isErr()) {
      final error = systemResult.error;
      _logger.warning("Failed to load system", error);
      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.notFound.name,
                  description: 'System not found',
                ),
              ),
              isInitiated: true,
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.operationFailure.name,
                  description: 'Failed to load system',
                ),
              ),
              isLoading: false,
              isInitiated: false,
            ),
          );
          return;
      }
    }

    if (remindersConfigResult.isErr()) {
      final error = remindersConfigResult.error;
      _logger.warning("Failed to load reminders config", error);
      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.notFound.name,
                  description: 'Reminders config not found',
                ),
              ),
              isInitiated: true,
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.operationFailure.name,
                  description: 'Failed to load reminders config',
                ),
              ),
              isLoading: false,
              isInitiated: false,
            ),
          );
          return;
      }
    }

    if (systemResult.value.initialSetup != SetUpStatus.completed) {
      _logger.warning('Existing onboarding data is incomplete');
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: SingleErrorTypes.operationFailure.name,
              description: 'Existing development setup is incomplete. Clear app data and try again.',
            ),
          ),
          isInitiated: true,
          isLoading: false,
        ),
      );
      return;
    }

    final (syncResult, seedPackStatusesResult) = await (
      _profileService.syncReminders(remindersConfigResult.value),
      _seedRepository.getSeedPackStatuses(),
    ).wait;
    if (isClosed) return;
    if (syncResult.isErr()) {
      _logger.warning(
        'Failed to reconcile scheduled reminders on startup',
        syncResult.error,
      );
    }
    if (seedPackStatusesResult.isErr()) {
      _logger.warning(
        'Failed to load seed pack statuses on startup',
        seedPackStatusesResult.error,
      );
    }

    _seedPackRevision++;
    _logger.info("Loading initial data completed");
    emit(
      state.copyWith(
        profile: Nullable(profileResult.value),
        system: Nullable(systemResult.value),
        remindersConfig: Nullable(remindersConfigResult.value),
        seedPackStatuses: seedPackStatusesResult.isOk()
            ? seedPackStatusesResult.value
            : const [],
        onboardingDraft: const Nullable(null),
        isInitiated: true,
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> getRemindersConfig() async {
    _logger.info("Getting reminders config");
    if (isClosed || state.isLoading || state.installingSeedPack != null) {
      return;
    }
    emit(state.copyWith(isLoading: true));

    final result = await _profileService.selectRemindersConfig();
    if (isClosed) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get reminders config", error);
      switch (error.type) {
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              remindersConfig: const Nullable(null),
              isLoading: false,
              error: const Nullable(null),
            ),
          );
          return;
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to get reminders config",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    emit(
      state.copyWith(
        remindersConfig: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> upsertRemindersConfig({
    required int profileId,
    required bool workoutsOn,
    TimeOfDayValue? workoutsReminderTime,
    required bool weightRecordsOn,
    WeekdayTimeOfDayValue? weightRecordsReminderTime,
    bool? macroTrackingOn,
    TimeOfDayValue? macroTrackingReminderTime,
  }) async {
    _logger.info("Upserting reminders config for profile $profileId");
    if (isClosed || state.isLoading || state.installingSeedPack != null) {
      return;
    }
    emit(state.copyWith(isLoading: true));

    final existing = state.remindersConfig;
    final defaults = RemindersConfigInput.withDefaultTimes(
      workoutsOn: workoutsOn,
      weightRecordsOn: weightRecordsOn,
      macroTrackingOn: macroTrackingOn ?? workoutsOn,
    );
    final result = await _profileService.upsertRemindersConfig(
      existing == null
          ? RemindersConfigInput(
              workoutsOn: workoutsOn,
              workoutsReminderTime:
                  workoutsReminderTime ?? defaults.workoutsReminderTime,
              weightRecordsOn: weightRecordsOn,
              weightRecordsReminderTime:
                  weightRecordsReminderTime ??
                  defaults.weightRecordsReminderTime,
              macroTrackingOn: macroTrackingOn ?? workoutsOn,
              macroTrackingReminderTime:
                  macroTrackingReminderTime ??
                  defaults.macroTrackingReminderTime,
            )
          : RemindersConfigInput(
              workoutsOn: workoutsOn,
              workoutsReminderTime:
                  workoutsReminderTime ?? existing.workoutsReminderTime,
              weightRecordsOn: weightRecordsOn,
              weightRecordsReminderTime:
                  weightRecordsReminderTime ??
                  existing.weightRecordsReminderTime,
              macroTrackingOn: macroTrackingOn ?? existing.macroTrackingOn,
              macroTrackingReminderTime:
                  macroTrackingReminderTime ??
                  existing.macroTrackingReminderTime,
            ),
      profileId,
    );
    if (isClosed) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to upsert reminders config", error);
      switch (error.type) {
        case OperationErrorTypes.invalidInput:
        case OperationErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to upsert reminders config",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    emit(
      state.copyWith(
        remindersConfig: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> updateRemindersConfig({
    bool? workoutsOn,
    TimeOfDayValue? workoutsReminderTime,
    bool? weightRecordsOn,
    WeekdayTimeOfDayValue? weightRecordsReminderTime,
    bool? macroTrackingOn,
    TimeOfDayValue? macroTrackingReminderTime,
  }) async {
    _logger.info("Updating reminders config");
    final existing = state.remindersConfig;
    if (isClosed ||
        state.isLoading ||
        state.installingSeedPack != null ||
        existing == null) {
      _logger.info("No reminders config loaded or busy, skipping");
      return;
    }

    emit(state.copyWith(isLoading: true));

    final result = await _profileService.updateRemindersConfig(
      RemindersConfigInput(
        workoutsOn: workoutsOn ?? existing.workoutsOn,
        workoutsReminderTime:
            workoutsReminderTime ?? existing.workoutsReminderTime,
        weightRecordsOn: weightRecordsOn ?? existing.weightRecordsOn,
        weightRecordsReminderTime:
            weightRecordsReminderTime ?? existing.weightRecordsReminderTime,
        macroTrackingOn: macroTrackingOn ?? existing.macroTrackingOn,
        macroTrackingReminderTime:
            macroTrackingReminderTime ?? existing.macroTrackingReminderTime,
      ),
    );
    if (isClosed) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to update reminders config", error);
      switch (error.type) {
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    emit(
      state.copyWith(
        remindersConfig: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  void changeSystem({
    required ThemeType theme,
    required Units units,
    required bool notificationsOn,
  }) {
    if (isClosed || state.installingSeedPack != null) return;
    emit(
      state.copyWith(
        system: Nullable(
          state.system?.copyWith(
                theme: theme,
                units: units,
                notificationsOn: notificationsOn,
              ) ??
              SystemDto(
                id: 0,
                initialSetup: SetUpStatus.notStarted,
                theme: theme,
                units: units,
                notificationsOn: notificationsOn,
              ),
        ),
      ),
    );
  }

  Future<bool> requestNotificationPermission() async {
    if (isClosed || state.installingSeedPack != null) return false;
    emit(state.copyWith(error: const Nullable(null)));
    final result = await _onboardingService.requestNotificationPermission();
    if (isClosed) return false;

    if (result.isErr()) {
      _logger.warning(
        'Failed to request notification permission',
        result.error,
      );
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: result.error.type.name,
              description: result.error.description,
            ),
          ),
        ),
      );
      return false;
    }

    return result.value;
  }

  Future<void> onboardProfile({
    required Units units,
    required ThemeType theme,
    required String name,
    required int height,
    required Gender gender,
    required DateTime birthday,
    Set<SeedPack> seedPacks = SeedPack.all,
    required bool notificationsOn,
  }) async {
    _logger.info("Onboarding profile");
    if (isClosed ||
        state.isLoading ||
        state.installingSeedPack != null ||
        state.profile != null) {
      _logger.info("Loading, or profile is already onboarded");
      return;
    }

    final input = OnboardingInput(
      units: units,
      theme: theme,
      name: name,
      height: height,
      gender: gender,
      birthday: birthday,
      seedPacks: seedPacks,
      notificationsOn: notificationsOn,
    );

    emit(
      state.copyWith(
        isLoading: true,
        error: const Nullable(null),
        onboardingDraft: Nullable(input),
      ),
    );
    final result = await _onboardingService.onboard(input);
    if (isClosed) return;

    if (result.isErr()) {
      _logger.severe("Failed to onboard profile", result.error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: result.error.type.name,
              description: result.error.description,
            ),
          ),
          isLoading: false,
        ),
      );
      return;
    }

    _seedPackRevision++;
    final onboarding = result.value;
    _logger.info("Onboarding profile completed");
    emit(
      state.copyWith(
        profile: Nullable(onboarding.profile),
        system: Nullable(onboarding.system),
        remindersConfig: Nullable(onboarding.remindersConfig),
        seedPackStatuses: onboarding.seedPackStatuses,
        onboardingDraft: const Nullable(null),
        isLoading: false,
        isInitiated: true,
        error: const Nullable(null),
      ),
    );
  }

  Future<SeedPackInstallOutcome> installSeedPack(SeedPack pack) async {
    final system = state.system;
    if (isClosed ||
        state.isLoading ||
        state.installingSeedPack != null ||
        state.profile == null ||
        system == null ||
        system.initialSetup != SetUpStatus.completed) {
      return SeedPackInstallOutcome.skipped;
    }

    emit(
      state.copyWith(
        installingSeedPack: Nullable(pack),
        error: const Nullable(null),
      ),
    );

    final result = await _seedRepository.installSeedPacks({
      pack,
    }, units: system.units);

    if (isClosed) return SeedPackInstallOutcome.skipped;

    if (result.isErr()) {
      _logger.severe('Failed to install seed pack ${pack.value}', result.error);
      emit(
        state.copyWith(
          installingSeedPack: const Nullable(null),
          error: Nullable(
            ErrorState(
              type: result.error.type.name,
              description: result.error.description,
            ),
          ),
        ),
      );
      return SeedPackInstallOutcome.failed;
    }

    _seedPackRevision++;
    emit(
      state.copyWith(
        seedPackStatuses: result.value,
        installingSeedPack: const Nullable(null),
        error: const Nullable(null),
      ),
    );
    return SeedPackInstallOutcome.installed;
  }

  Future<void> reloadSeedPackStatuses() async {
    if (isClosed || state.isLoading || state.installingSeedPack != null) {
      return;
    }
    final revision = _seedPackRevision;
    final result = await _seedRepository.getSeedPackStatuses();
    if (isClosed ||
        revision != _seedPackRevision ||
        state.installingSeedPack != null) {
      return;
    }
    if (result.isErr()) {
      _logger.warning('Failed to reload seed pack statuses', result.error);
      return;
    }
    emit(state.copyWith(seedPackStatuses: result.value));
  }

  Future<void> loadSystem() async {
    _logger.info("Loading system");
    if (isClosed ||
        state.isLoading ||
        state.installingSeedPack != null ||
        state.system != null) {
      _logger.info("Already loading, or system is already loaded");
      return;
    }

    emit(state.copyWith(isLoading: true));
    final systemResult = await _profileService.selectSystem();
    if (isClosed) return;
    if (systemResult.isErr()) {
      final error = systemResult.error;
      _logger.warning("Failed to load system", error);
      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          _logger.info("System not found");
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.notFound.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          _logger.severe("Failed to load system", systemResult.error);
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.operationFailure.name,
                  description: 'Failed to load system',
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info("System loaded successfully");
    emit(
      state.copyWith(
        system: Nullable(systemResult.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<bool> updateProfile({
    String? name,
    int? height,
    Gender? gender,
    DateTime? birthday,
  }) async {
    _logger.info("Updating profile...");
    final existing = state.profile;
    if (isClosed ||
        state.isLoading ||
        state.installingSeedPack != null ||
        existing == null) {
      _logger.info("No profile loaded or busy, skipping");
      return false;
    }

    emit(state.copyWith(isLoading: true));
    final result = await _profileService.updateProfile(
      ProfileInput(
        name: name ?? existing.name,
        height: height ?? existing.height,
        gender: gender ?? existing.gender,
        birthday: birthday ?? existing.birthdate,
      ),
    );

    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to update profile", error);
      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          _logger.info("Profile not found");
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
        case SingleErrorTypes.operationFailure:
          _logger.severe("Failed to update profile", result.error);
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.operationFailure.name,
                  description: 'Failed to update profile',
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
      }
    }

    _logger.info("Profile updated successfully");
    emit(
      state.copyWith(
        profile: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<void> updateSystem({Units? units, ThemeType? theme}) async {
    _logger.info("Updating system...");
    final existing = state.system;
    if (isClosed ||
        state.isLoading ||
        state.installingSeedPack != null ||
        existing == null) {
      _logger.info("No system loaded or busy, skipping");
      return;
    }

    emit(state.copyWith(isLoading: true));
    final result = await _profileService.updateSystem(
      SystemInput(
        theme: theme ?? existing.theme,
        units: units ?? existing.units,
        notificationsOn: existing.notificationsOn,
      ),
    );
    if (isClosed) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to update system", error);
      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          _logger.info("System not found");
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          _logger.severe("Failed to update system", result.error);
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: SingleErrorTypes.operationFailure.name,
                  description: 'Failed to update system',
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info("System updated successfully");
    emit(
      state.copyWith(
        system: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> createProfile({
    required String name,
    required int height,
    required Gender gender,
  }) async {
    _logger.info("Creating profile");
    // Use a default birthday (25 years ago) if not provided
    final defaultBirthday = DateTime.now().subtract(
      const Duration(days: 365 * 25),
    );
    await upsertProfile(
      name: name,
      height: height,
      gender: gender,
      birthday: defaultBirthday,
    );
  }

  Future<void> upsertProfile({
    required String name,
    required int height,
    required Gender gender,
    required DateTime birthday,
  }) async {
    _logger.info("Upserting profile...");
    if (isClosed || state.isLoading || state.installingSeedPack != null) {
      _logger.info("Already loading, skipping");
      return;
    }

    emit(state.copyWith(isLoading: true));
    final profileResult = await _profileService.upsertProfile(
      ProfileInput(
        name: name,
        height: height,
        gender: gender,
        birthday: birthday,
      ),
    );
    if (isClosed) return;

    if (profileResult.isErr()) {
      _logger.severe("Failed to upsert profile", profileResult.error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: SingleErrorTypes.operationFailure.name,
              description: 'Failed to create profile',
            ),
          ),
          isLoading: false,
        ),
      );
      return;
    }

    _logger.info("Profile upserted successfully");
    emit(
      state.copyWith(
        profile: Nullable(profileResult.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> createSystem({
    required Units units,
    required ThemeType theme,
    required bool notificationsOn,
  }) async {
    _logger.info("Creating system");
    if (isClosed || state.isLoading || state.installingSeedPack != null) {
      _logger.info("Already loading, skipping");
      return;
    }
    if (state.profile == null) {
      _logger.info("Profile not found, skipping");
      return;
    }

    emit(state.copyWith(isLoading: true));
    final systemResult = await _profileService.upsertSystem(
      SystemInput(theme: theme, units: units, notificationsOn: notificationsOn),
      state.profile!.id,
    );
    if (isClosed) return;

    if (systemResult.isErr()) {
      _logger.severe("Failed to create system", systemResult.error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: SingleErrorTypes.operationFailure.name,
              description: 'Failed to create system',
            ),
          ),
          isLoading: false,
        ),
      );
      return;
    }

    _logger.info("System created successfully");
    emit(
      state.copyWith(
        system: Nullable(systemResult.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }
}
