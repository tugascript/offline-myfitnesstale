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
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/constants/equipment_constants.dart';
import '../../models/constants/exercise_constants.dart';
import '../../models/constants/workout_constants.dart';
import '../../models/constants/workout_plan_constants.dart';
import '../../models/sqlite/cardio_exercise_model.dart';
import '../../models/sqlite/equipment_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../models/sqlite/system_model.dart';
import '../../models/sqlite/workout_model.dart';
import '../../models/sqlite/workout_plan_model.dart';
import '../../services/permissions/permissions_service.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../core/repository.dart';
import '../exercises/dtos/equipment_dto.dart';
import '../exercises/dtos/exercise_dto.dart';
import '../exercises/exercise_repository.dart';
import '../exercises/inputs/exercise_input.dart';
import '../profile/inputs/profile_input.dart';
import '../profile/inputs/reminders_config_input.dart';
import '../profile/inputs/system_input.dart';
import '../profile/profile_repository.dart';
import '../workout_plans/dtos/workout_plan_dto.dart';
import '../workout_plans/inputs/workout_plan_day_registration_input.dart';
import '../workout_plans/inputs/workout_plan_registration_input.dart';
import '../workout_plans/inputs/workout_plan_week_registration_input.dart';
import '../workout_plans/inputs/workout_plan_workout_registration_input.dart';
import '../workout_plans/workout_plan_repository.dart';
import '../workouts/dtos/workout_dto.dart';
import '../workouts/inputs/workout_registration_input.dart';
import '../workouts/inputs/workout_set_exercise_registration_input.dart';
import '../workouts/inputs/workout_set_registration_input.dart';
import '../workouts/workout_repository.dart';
import './dtos/onboarding_dto.dart';
import './inputs/onboarding_input.dart';

enum OnboardingStage {
  equipments,
  exercises,
  profile,
  system,
  reminders,
  workouts,
  workoutPlan,
  completion,
}

typedef OnboardingStageCallback = FutureOr<void> Function(
  OnboardingStage stage,
);

final class OnboardingRepository implements Repository {
  final Dao<System> _systemDao;
  final PermissionsService _permissionsService;
  final ExerciseRepository _exerciseService;
  final ProfileRepository _profileService;
  final WorkoutRepository _workoutService;
  final WorkoutPlanRepository _workoutPlanService;
  final OnboardingStageCallback? _afterStage;
  final Logger _logger = Logger('OnboardingRepository');

  OnboardingRepository({
    required this._exerciseService,
    required this._profileService,
    required this._workoutService,
    required this._workoutPlanService,
    required this._systemDao,
    required this._permissionsService,
    this._afterStage,
  });

  factory OnboardingRepository.create({
    DatabaseHelper? databaseHelper,
    PermissionsService? permissionsService,
    ExerciseRepository? exerciseService,
    ProfileRepository? profileService,
    WorkoutRepository? workoutService,
    WorkoutPlanRepository? workoutPlanService,
    OnboardingStageCallback? afterStage,
  }) {
    final helper = databaseHelper ?? DatabaseHelper();
    return OnboardingRepository(
      permissionsService: permissionsService ?? PermissionsService.create(),
      exerciseService: exerciseService ?? ExerciseRepository.create(helper),
      profileService: profileService ?? ProfileRepository.create(helper),
      workoutService: workoutService ?? WorkoutRepository.create(helper),
      workoutPlanService:
          workoutPlanService ?? WorkoutPlanRepository.create(helper),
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
    try {
      var reusedExisting = false;
      final result = await _systemDao.startTransaction((transaction) async {
        final transactionResult = await _onboard(
          transaction,
          input,
          onReusedExisting: () => reusedExisting = true,
        );
        if (transactionResult.isErr()) throw transactionResult.error;
        return transactionResult;
      });
      if (result.isOk()) {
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
            final resetResult = await _profileService.updateRemindersConfig(
              RemindersConfigInput(
                workoutsOn: false,
                workoutsReminderTime: reminders.workoutsReminderTime,
                weightRecordsOn: false,
                weightRecordsReminderTime: reminders.weightRecordsReminderTime,
                macroTrackingOn: false,
                macroTrackingReminderTime: reminders.macroTrackingReminderTime,
              ),
            );
            if (resetResult.isOk()) {
              return ok(
                OnboardingDto(
                  profile: onboarding.profile,
                  system: onboarding.system,
                  remindersConfig: resetResult.value,
                ),
              );
            }
          }
        }
      }
      return result;
    } on ServiceError<OperationErrorTypes> catch (error) {
      return err(error);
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
    required void Function() onReusedExisting,
  }) async {
    try {
      final existing = await _resolveExistingOrRejectIncomplete(transaction);
      if (existing.isErr()) return err(existing.error);
      if (existing.value case final existingDto?) {
        onReusedExisting();
        return ok(existingDto);
      }

      final equipmentResult = await _exerciseService.createEquipments(
        kEquipmentNames.toList(),
        createdBy: CreatedBy.system,
        transaction: transaction,
      );
      final equipments = _require(equipmentResult, OnboardingStage.equipments);
      await _stageCompleted(OnboardingStage.equipments);

      final equipmentByName = <String, EquipmentDto>{
        for (final equipment in equipments) equipment.name: equipment,
      };
      final exerciseResult = await _exerciseService.createExercises(
        kInitialExercises
            .map(
              (exercise) => ExerciseInput(
                name: exercise.name,
                details: StrengthExerciseDetails(
                  muscleGroup: exercise.muscleGroup,
                  muscles: exercise.muscles,
                  weightProgress: exercise.weightProgress,
                ),
                equipmentIds: exercise.equipments
                    .map((name) => equipmentByName[name]?.id)
                    .nonNulls
                    .toSet(),
                difficulty: Nullable(exercise.difficulty),
              ),
            )
            .toList(),
        createdBy: CreatedBy.system,
        transaction: transaction,
      );
      final exercises = _require(exerciseResult, OnboardingStage.exercises);
      await _stageCompleted(OnboardingStage.exercises);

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

      if (input.createWorkouts) {
        final workouts = _require(
          await _createWorkouts(transaction, exercises),
          OnboardingStage.workouts,
        );
        await _stageCompleted(OnboardingStage.workouts);
        _require(
          await _createWorkoutPlan(transaction, workouts),
          OnboardingStage.workoutPlan,
        );
        await _stageCompleted(OnboardingStage.workoutPlan);
      }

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

  Future<Result<List<WorkoutDto>, ServiceError<OperationErrorTypes>>>
  _createWorkouts(Transaction transaction, List<ExerciseDto> exercises) async {
    final exerciseByName = <String, ExerciseDto>{
      for (final exercise in exercises) exercise.name: exercise,
    };
    final result = await _workoutService.createWorkouts(
      kStandardWorkouts
          .map(
            (workout) => WorkoutRegistrationInput(
              name: workout.name,
              description: workout.description,
              difficulty: workout.difficulty,
              phase: workout.phase,
              sets: workout.sets
                  .map(
                    (set) => WorkoutSetRegistrationInput(
                      setType: set.setType,
                      minSets: set.minSets,
                      maxSets: set.maxSets,
                      recommendedRestSecs: set.recommendedRestSecs,
                      maxRestSecs: set.maxRestSecs,
                      exercises: set.exercises
                          .map(
                            (exercise) => WorkoutSetExerciseRegistrationInput(
                              exercise: exerciseByName[exercise.exerciseName]!,
                              minReps: exercise.minReps,
                              maxReps: exercise.maxReps,
                              difficulty: exercise.difficulty,
                              alternativeExercises: exercise
                                  .exerciseOptionsNames
                                  .map((name) => exerciseByName[name]!)
                                  .toList(),
                            ),
                          )
                          .toList(),
                    ),
                  )
                  .toList(),
            ),
          )
          .toList(),
      createdBy: CreatedBy.system,
      transaction: transaction,
    );
    return result;
  }

  Future<Result<List<WorkoutPlanDto>, ServiceError<OperationErrorTypes>>>
  _createWorkoutPlan(Transaction transaction, List<WorkoutDto> workouts) async {
    final workoutByName = <String, WorkoutDto>{
      for (final workout in workouts) workout.name: workout,
    };
    final result = await _workoutPlanService.createWorkoutPlans(
      [
        WorkoutPlanRegistrationInput(
          name: kWorkoutPlanData.name,
          description: kWorkoutPlanData.description,
          difficulty: kWorkoutPlanData.difficulty,
          weeks: kWorkoutPlanData.weeks
              .map(
                (week) => WorkoutPlanWeekRegistrationInput(
                  startWeek: week.startWeek,
                  endWeek: week.endWeek,
                  phase: week.phase,
                  days: week.days
                      .map(
                        (day) => WorkoutPlanDayRegistrationInput(
                          workouts: day.workouts
                              .map(
                                (workout) =>
                                    WorkoutPlanWorkoutRegistrationInput(
                                      workout:
                                          workoutByName[workout.workoutName]!,
                                      timeOfDay: workout.timeOfDay,
                                    ),
                              )
                              .toList(),
                        ),
                      )
                      .toList(),
                ),
              )
              .toList(),
        ),
      ],
      createdBy: CreatedBy.system,
      transaction: transaction,
    );
    return result;
  }

  Future<Result<OnboardingDto?, ServiceError<OperationErrorTypes>>>
  _resolveExistingOrRejectIncomplete(Transaction transaction) async {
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

        return ok(
          OnboardingDto(
            profile: profileResult.value,
            system: systemResult.value,
            remindersConfig: remindersResult.value,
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
      final reminders = await _profileService.selectRemindersConfig(
        transaction,
      );

      final seedData = await _containsAnyRows(transaction, const [
        Equipment.table,
        Exercise.table,
        StrengthExercise.table,
        CardioExercise.table,
        Workout.table,
        WorkoutPlan.table,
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

  String _stageLabel(OnboardingStage stage) {
    return switch (stage) {
      OnboardingStage.equipments => 'equipment setup',
      OnboardingStage.exercises => 'exercise setup',
      OnboardingStage.profile => 'profile creation',
      OnboardingStage.system => 'settings creation',
      OnboardingStage.reminders => 'reminder setup',
      OnboardingStage.workouts => 'workout setup',
      OnboardingStage.workoutPlan => 'workout-plan setup',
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
