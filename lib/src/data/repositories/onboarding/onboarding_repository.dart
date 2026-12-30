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

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/result.dart';
import '../../models/seeds/seed_asset_loader.dart';
import '../../models/sqlite/cardio_exercise_model.dart';
import '../../models/sqlite/equipment_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/food_model.dart';
import '../../models/sqlite/recipe_model.dart';
import '../../models/sqlite/seed_pack_model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../models/sqlite/system_model.dart';
import '../../models/sqlite/workout_model.dart';
import '../../models/sqlite/workout_plan_model.dart';
import '../../services/permissions/permissions_service.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../utils/enums.dart';
import '../core/repository.dart';
import '../exercises/exercise_repository.dart';
import '../foods/food_repository.dart';
import '../profile/inputs/profile_input.dart';
import '../profile/inputs/reminders_config_input.dart';
import '../profile/inputs/system_input.dart';
import '../seeds/dtos/seed_pack_status_dto.dart';
import '../profile/profile_repository.dart';
import '../recipes/recipe_repository.dart';
import '../seeds/seed_repository.dart';
import '../workout_plans/workout_plan_repository.dart';
import '../workouts/workout_repository.dart';
import './dtos/onboarding_dto.dart';
import './inputs/onboarding_input.dart';

enum OnboardingStage {
  profile,
  system,
  reminders,
  fitnessLibrary,
  workoutsAndPlans,
  foods,
  recipes,
  completion,
}

typedef OnboardingStageCallback = FutureOr<void> Function(
  OnboardingStage stage,
);

final class OnboardingRepository implements Repository {
  final Dao<System> _systemDao;
  final PermissionsService _permissionsService;
  final ProfileRepository _profileService;
  final SeedRepository _seedRepository;
  final OnboardingStageCallback? _afterStage;
  final Logger _logger = Logger('OnboardingRepository');

  OnboardingRepository({
    required this._profileService,
    required this._seedRepository,
    required this._systemDao,
    required this._permissionsService,
    this._afterStage,
  });

  factory OnboardingRepository.create({
    DatabaseHelper? databaseHelper,
    PermissionsService? permissionsService,
    SeedAssetLoader? seedAssetLoader,
    SeedRepository? seedRepository,
    ExerciseRepository? exerciseService,
    ProfileRepository? profileService,
    WorkoutRepository? workoutService,
    WorkoutPlanRepository? workoutPlanService,
    FoodRepository? foodService,
    RecipeRepository? recipeService,
    OnboardingStageCallback? afterStage,
  }) {
    final helper = databaseHelper ?? DatabaseHelper();
    return OnboardingRepository(
      permissionsService: permissionsService ?? PermissionsService.create(),
      profileService: profileService ?? ProfileRepository.create(helper),
      seedRepository:
          seedRepository ??
          SeedRepository.create(
            databaseHelper: helper,
            assetLoader: seedAssetLoader,
            exerciseRepository: exerciseService,
            workoutRepository: workoutService,
            workoutPlanRepository: workoutPlanService,
            foodRepository: foodService,
            recipeRepository: recipeService,
          ),
      systemDao: Dao<System>(
        databaseHelper: helper,
        tableName: System.table,
        fromMap: System.fromMap,
      ),
      afterStage: afterStage,
    );
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  requestNotificationPermission() async {
    try {
      return ok(await _permissionsService.requestNotificationPermission());
    } catch (error, stackTrace) {
      _logger.warning(
        'Notification permission request failed',
        error,
        stackTrace,
      );
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description:
              'Unable to request notification permission. Please try again.',
        ),
      );
    }
  }

  Future<Result<OnboardingDto, ServiceError<OperationErrorTypes>>> onboard(
    OnboardingInput input,
  ) async {
    final Stopwatch? stopwatch = _logger.isLoggable(Level.INFO)
        ? (Stopwatch()..start())
        : null;
    _logger.info(
      () =>
          'Starting onboarding: units=${input.units.value} theme=${input.theme.value} '
          'notificationsOn=${input.notificationsOn} '
          'seedPacks=${input.seedPacks.map((p) => p.value).join(',')}',
    );
    try {
      final existingSystem = await _profileService.selectSystem();
      final alreadyCompleted =
          existingSystem.isOk() &&
          existingSystem.value.initialSetup == SetUpStatus.completed;
      SeedPreloadedBundles? preloadedBundles;
      Map<SeedPack, int>? latestVersionByPack;
      var reusedExisting = false;
      final Result<OnboardingDto, ServiceError<OperationErrorTypes>> result;
      try {
        final versionsResult = await _seedRepository.resolveAllPackVersions();
        if (versionsResult.isOk()) {
          latestVersionByPack = versionsResult.value;
        } else if (!alreadyCompleted) {
          return err(
            _stageError(
              _OnboardingFailure(
                _initialSeedStage(input.seedPacks),
                versionsResult.error.description,
              ),
              StackTrace.current,
            ),
          );
        }

        if (!alreadyCompleted && input.seedPacks.isNotEmpty) {
          final preloadResult = await _seedRepository.preloadBundles(
            input.seedPacks,
          );
          if (preloadResult.isErr()) {
            return err(
              _stageError(
                _OnboardingFailure(
                  _initialSeedStage(input.seedPacks),
                  preloadResult.error.description,
                ),
                StackTrace.current,
              ),
            );
          }
          preloadedBundles = preloadResult.value;
        }

        result = await _systemDao.startTransaction((transaction) async {
          return _onboard(
            transaction,
            input,
            preloadedBundles: preloadedBundles,
            latestVersionByPack: latestVersionByPack,
            onReusedExisting: () => reusedExisting = true,
          );
        });
      } finally {
        _seedRepository.clearAssetCacheIfIdle();
      }
      if (result.isOk()) {
        if (stopwatch != null) {
          stopwatch.stop();
          _logger.info(
            reusedExisting
                ? 'Onboarding already completed; reused existing state in ${stopwatch.elapsedMilliseconds}ms'
                : 'Completed onboarding in ${stopwatch.elapsedMilliseconds}ms',
          );
        }
        final onboarding = result.value;
        final reminders = onboarding.remindersConfig;
        final syncResult = await _profileService.syncReminders(reminders);
        if (syncResult.isErr()) {
          _logger.warning(
            'Onboarding succeeded, but syncing reminders failed',
            syncResult.error,
          );
          final hasEnabledReminder =
              reminders.workoutsOn ||
              reminders.weightRecordsOn ||
              reminders.macroTrackingOn;
          if (!reusedExisting && hasEnabledReminder) {
            final resetResult = await _profileService.disableRemindersLocally();
            if (resetResult.isOk()) {
              return ok(
                onboarding.copyWith(remindersConfig: resetResult.value),
              );
            }
          }
        }
      }
      return result;
    } catch (error, stackTrace) {
      _logger.severe('Onboarding failed unexpectedly', error, stackTrace);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Setup failed. No data was saved. Please try again.',
        ),
      );
    }
  }

  Future<Result<OnboardingDto, ServiceError<OperationErrorTypes>>> _onboard(
    Transaction transaction,
    OnboardingInput input, {
    required SeedPreloadedBundles? preloadedBundles,
    required Map<SeedPack, int>? latestVersionByPack,
    required void Function() onReusedExisting,
  }) async {
    try {
      final existing = await _resolveExistingOrRejectIncomplete(
        transaction,
        latestVersionByPack: latestVersionByPack,
      );
      if (existing.isErr()) return err(existing.error);
      if (existing.value case final existingDto?) {
        onReusedExisting();
        return ok(existingDto);
      }

      final profileResult = await _profileService.upsertProfile(
        ProfileInput(
          name: input.name,
          height: input.height,
          gender: input.gender,
          birthday: input.birthday,
        ),
        transaction,
      );
      final profile = _require(profileResult, OnboardingStage.profile);
      await _stageCompleted(OnboardingStage.profile);

      final systemResult = await _profileService.upsertSystem(
        SystemInput(
          theme: input.theme,
          units: input.units,
          notificationsOn: input.notificationsOn,
        ),
        profile.id,
        transaction,
      );
      _require(systemResult, OnboardingStage.system);
      await _stageCompleted(OnboardingStage.system);

      final remindersResult = await _profileService.upsertRemindersConfig(
        RemindersConfigInput.withDefaultTimes(
          workoutsOn: input.notificationsOn,
          weightRecordsOn: input.notificationsOn,
          macroTrackingOn: input.notificationsOn,
        ),
        profile.id,
        transaction,
      );
      final reminders = _require(remindersResult, OnboardingStage.reminders);
      await _stageCompleted(OnboardingStage.reminders);

      var activeSeedStage = _initialSeedStage(input.seedPacks);
      final seedStatusesResult = await _seedRepository.installSeedPacks(
        input.seedPacks,
        units: input.units,
        source: SeedSource.localJson,
        transaction: transaction,
        assumeEmpty: true,
        preloadedBundles: preloadedBundles,
        latestVersionByPack: latestVersionByPack,
        beforePack: (pack) {
          activeSeedStage = _stageForPack(pack);
        },
        afterPack: (pack) async {
          final stage = _stageForPack(pack);
          try {
            await _afterStage?.call(stage);
          } catch (error) {
            throw SeedPackCallbackException(
              ServiceError(
                type: OperationErrorTypes.operationFailure,
                description: error.toString(),
              ),
            );
          }
        },
      );
      final seedStatuses = _require(seedStatusesResult, activeSeedStage);

      final completionResult = await _profileService.upgradeSystem(
        initialSetup: SetUpStatus.completed,
        transaction: transaction,
      );
      final completedSystem = _require(
        completionResult,
        OnboardingStage.completion,
      );
      await _stageCompleted(OnboardingStage.completion);

      return ok(
        OnboardingDto(
          profile: profile,
          system: completedSystem,
          remindersConfig: reminders,
          seedPackStatuses: seedStatuses,
        ),
      );
    } on _OnboardingFailure catch (error, stackTrace) {
      return err(_stageError(error, stackTrace));
    } catch (error, stackTrace) {
      _logger.severe('Onboarding failed unexpectedly', error, stackTrace);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Setup failed. No data was saved. Please try again.',
        ),
      );
    }
  }

  Future<Result<OnboardingDto?, ServiceError<OperationErrorTypes>>>
  _resolveExistingOrRejectIncomplete(
    Transaction transaction, {
    required Map<SeedPack, int>? latestVersionByPack,
  }) async {
    try {
      final systemResult = await _profileService.selectSystem(transaction);
      if (systemResult.isOk()) {
        if (systemResult.value.initialSetup != SetUpStatus.completed) {
          throw const _OnboardingFailure(
            OnboardingStage.profile,
            'An incomplete development onboarding state already exists. Clear app data and try again.',
            requiresReset: true,
          );
        }

        final profileResult = await _profileService.selectProfile(transaction);
        final remindersResult = await _profileService.selectRemindersConfig(
          transaction,
        );
        if (profileResult.isErr() || remindersResult.isErr()) {
          throw const _OnboardingFailure(
            OnboardingStage.completion,
            'Completed onboarding data is inconsistent',
            requiresReset: true,
          );
        }

        final List<SeedPackStatusDto> seedPackStatuses;
        if (latestVersionByPack == null) {
          seedPackStatuses = const [];
        } else {
          final statusesResult = await _seedRepository.getSeedPackStatuses(
            transaction: transaction,
            latestVersionByPack: latestVersionByPack,
          );
          if (statusesResult.isErr()) {
            _logger.warning(
              'Failed to load seed pack statuses for existing onboarding snapshot',
              statusesResult.error,
            );
          }
          seedPackStatuses = statusesResult.isOk()
              ? statusesResult.value
              : const [];
        }
        return ok(
          OnboardingDto(
            profile: profileResult.value,
            system: systemResult.value,
            remindersConfig: remindersResult.value,
            seedPackStatuses: seedPackStatuses,
          ),
        );
      }

      if (systemResult.error.type != SingleErrorTypes.notFound) {
        throw _OnboardingFailure(
          OnboardingStage.system,
          systemResult.error.description,
        );
      }

      final profile = await _profileService.selectProfile(transaction);
      if (profile.isErr() && profile.error.type != SingleErrorTypes.notFound) {
        throw _OnboardingFailure(
          OnboardingStage.profile,
          profile.error.description,
        );
      }
      final reminders = await _profileService.selectRemindersConfig(
        transaction,
      );
      if (reminders.isErr() &&
          reminders.error.type != SingleErrorTypes.notFound) {
        throw _OnboardingFailure(
          OnboardingStage.reminders,
          reminders.error.description,
        );
      }

      final seedData = await _containsAnyRows(transaction, const [
        Equipment.table,
        Exercise.table,
        StrengthExercise.table,
        CardioExercise.table,
        Workout.table,
        WorkoutPlan.table,
        Food.table,
        Recipe.table,
        SeedPackRecord.table,
      ]);

      if (seedData.isErr()) return err(seedData.error);
      if (profile.isOk() || reminders.isOk() || seedData.value) {
        throw const _OnboardingFailure(
          OnboardingStage.profile,
          'An incomplete development onboarding state already exists. Clear app data and try again.',
          requiresReset: true,
        );
      }

      return ok(null);
    } on _OnboardingFailure catch (error, stackTrace) {
      return err(_stageError(error, stackTrace));
    }
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>> _containsAnyRows(
    Transaction transaction,
    List<String> tables,
  ) async {
    try {
      for (final table in tables) {
        if ((await transaction.query(
          table,
          columns: const ['1'],
          limit: 1,
        )).isNotEmpty) {
          return ok(true);
        }
      }
      return ok(false);
    } catch (error, stackTrace) {
      _logger.severe(
        'Failed to check existing onboarding data',
        error,
        stackTrace,
      );
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Setup failed. No data was saved. Please try again.',
        ),
      );
    }
  }

  ServiceError<OperationErrorTypes> _stageError(
    _OnboardingFailure error,
    StackTrace stackTrace,
  ) {
    _logger.warning(
      'Onboarding failed during ${error.stage.name}: ${error.description}',
      error,
      stackTrace,
    );
    return ServiceError(
      type: OperationErrorTypes.operationFailure,
      description: error.requiresReset
          ? 'Setup could not continue because existing development data is incomplete. Clear app data and try again. This attempt saved no data.'
          : 'Setup failed during ${_stageLabel(error.stage)}. No data was saved. Please try again.',
    );
  }

  T _require<T, E extends ErrorTypes>(
    Result<T, ServiceError<E>> result,
    OnboardingStage stage,
  ) {
    if (result.isErr()) {
      throw _OnboardingFailure(stage, result.error.description);
    }
    return result.value;
  }

  Future<void> _stageCompleted(OnboardingStage stage) async {
    try {
      await _afterStage?.call(stage);
    } catch (error) {
      throw _OnboardingFailure(stage, error.toString());
    }
  }

  OnboardingStage _initialSeedStage(Set<SeedPack> requestedPacks) {
    final expanded = SeedPack.expandDependencies(requestedPacks);
    for (final pack in SeedPack.installOrder) {
      if (expanded.contains(pack)) return _stageForPack(pack);
    }
    return OnboardingStage.fitnessLibrary;
  }

  OnboardingStage _stageForPack(SeedPack pack) => switch (pack) {
    SeedPack.fitnessLibrary => OnboardingStage.fitnessLibrary,
    SeedPack.workoutsAndPlans => OnboardingStage.workoutsAndPlans,
    SeedPack.foods => OnboardingStage.foods,
    SeedPack.recipes => OnboardingStage.recipes,
  };

  String _stageLabel(OnboardingStage stage) {
    return switch (stage) {
      OnboardingStage.profile => 'profile creation',
      OnboardingStage.system => 'settings creation',
      OnboardingStage.reminders => 'reminder setup',
      OnboardingStage.fitnessLibrary => 'fitness library setup',
      OnboardingStage.workoutsAndPlans => 'workout and plan setup',
      OnboardingStage.foods => 'foods setup',
      OnboardingStage.recipes => 'recipes setup',
      OnboardingStage.completion => 'setup completion',
    };
  }
}

final class _OnboardingFailure implements Exception {
  final OnboardingStage stage;
  final String description;
  final bool requiresReset;

  const _OnboardingFailure(
    this.stage,
    this.description, {
    this.requiresReset = false,
  });

  @override
  String toString() => 'OnboardingFailure(${stage.name}, $description)';
}
