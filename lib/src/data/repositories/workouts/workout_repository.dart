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

import 'package:logging/logging.dart';
import 'package:sqflite/sqflite.dart';

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/cardio_exercise_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../models/sqlite/workout_cardio_set_exercise_model.dart';
import '../../models/sqlite/workout_cardio_set_model.dart';
import '../../models/sqlite/workout_model.dart';
import '../../models/sqlite/workout_record_model.dart';
import '../../models/sqlite/workout_set_exercise_model.dart';
import '../../models/sqlite/workout_set_exercise_option_model.dart';
import '../../models/sqlite/workout_set_exercise_target_model.dart';
import '../../models/sqlite/workout_set_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../../utils/json_data.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import '../exercises/dtos/exercise_dto.dart';
import '../exercises/exercise_details_loader.dart';
import './dtos/workout_cardio_set_dto.dart';
import './dtos/workout_cardio_set_exercise_dto.dart';
import './dtos/workout_dto.dart';
import './dtos/workout_set_dto.dart';
import './dtos/workout_set_exercise_dto.dart';
import './dtos/workout_set_exercise_option_dto.dart';
import './dtos/workout_set_exercise_target_dto.dart';
import './inputs/workout_cardio_set_exercise_upsert_input.dart';
import './inputs/workout_cardio_set_upsert_input.dart';
import './inputs/workout_input.dart';
import './inputs/workout_registration_input.dart';
import './inputs/workout_set_exercise_target_input.dart';
import './inputs/workout_set_exercise_target_upsert_input.dart';
import './inputs/workout_set_exercise_upsert_input.dart';
import './inputs/workout_set_upsert_input.dart';

final class WorkoutRepository implements Repository {
  final Dao<Workout> _workoutDao;
  final Dao<WorkoutSet> _setDao;
  final Dao<WorkoutSetExercise> _setExerciseDao;
  final Dao<WorkoutSetExerciseOption> _setExerciseOptionDao;
  final Dao<WorkoutSetExerciseTarget> _setExerciseTargetDao;
  final Dao<WorkoutCardioSet> _cardioSetDao;
  final Dao<WorkoutCardioSetExercise> _cardioSetExerciseDao;
  final Dao<Exercise> _exerciseDao;
  final Dao<StrengthExercise> _strengthExerciseDao;
  final Dao<CardioExercise> _cardioExerciseDao;
  final Dao<WorkoutRecord> _workoutRecordDao;

  final Logger _logger = Logger('Workout Repository');

  WorkoutRepository({
    required this._workoutDao,
    required this._setDao,
    required this._setExerciseDao,
    required this._setExerciseOptionDao,
    required this._setExerciseTargetDao,
    required this._cardioSetDao,
    required this._cardioSetExerciseDao,
    required this._exerciseDao,
    required this._strengthExerciseDao,
    required this._cardioExerciseDao,
    required this._workoutRecordDao,
  });

  factory WorkoutRepository.create([DatabaseHelper? databaseHelper]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return WorkoutRepository(
      workoutDao: Dao<Workout>(
        databaseHelper: helper,
        tableName: Workout.table,
        fromMap: Workout.fromMap,
      ),
      setDao: Dao<WorkoutSet>(
        databaseHelper: helper,
        tableName: WorkoutSet.table,
        fromMap: WorkoutSet.fromMap,
      ),
      setExerciseDao: Dao<WorkoutSetExercise>(
        databaseHelper: helper,
        tableName: WorkoutSetExercise.table,
        fromMap: WorkoutSetExercise.fromMap,
      ),
      setExerciseOptionDao: Dao<WorkoutSetExerciseOption>(
        databaseHelper: helper,
        tableName: WorkoutSetExerciseOption.table,
        fromMap: WorkoutSetExerciseOption.fromMap,
      ),
      setExerciseTargetDao: Dao<WorkoutSetExerciseTarget>(
        databaseHelper: helper,
        tableName: WorkoutSetExerciseTarget.table,
        fromMap: WorkoutSetExerciseTarget.fromMap,
      ),
      cardioSetDao: Dao<WorkoutCardioSet>(
        databaseHelper: helper,
        tableName: WorkoutCardioSet.table,
        fromMap: WorkoutCardioSet.fromMap,
      ),
      cardioSetExerciseDao: Dao<WorkoutCardioSetExercise>(
        databaseHelper: helper,
        tableName: WorkoutCardioSetExercise.table,
        fromMap: WorkoutCardioSetExercise.fromMap,
      ),
      exerciseDao: Dao<Exercise>(
        databaseHelper: helper,
        tableName: Exercise.table,
        fromMap: Exercise.fromMap,
      ),
      strengthExerciseDao: Dao<StrengthExercise>(
        databaseHelper: helper,
        tableName: StrengthExercise.table,
        fromMap: StrengthExercise.fromMap,
      ),
      cardioExerciseDao: Dao<CardioExercise>(
        databaseHelper: helper,
        tableName: CardioExercise.table,
        fromMap: CardioExercise.fromMap,
      ),
      workoutRecordDao: Dao<WorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutRecord.table,
        fromMap: WorkoutRecord.fromMap,
      ),
    );
  }

  Future<
    Result<PaginatedDto<WorkoutDto, Workout>, ServiceError<OperationErrorTypes>>
  >
  getWorkouts({
    String? name,
    ExerciseType? type,
    Difficulty? difficulty,
    MuscleGroup? muscleGroup,
    bool isFavorite = false,
    CreatedBy? createdBy,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting workouts');
    final WhereBuilder query = WhereBuilder();

    if (name != null && name.isNotEmpty) {
      query.and(WorkoutColumns.name.like, '%$name%');
    }

    if (type == ExerciseType.cardio) {
      query.and(WorkoutColumns.editorType.equal, EditorType.cardio.value);
    } else if (type == ExerciseType.strength) {
      query.and(WorkoutColumns.editorType.notEqual, EditorType.cardio.value);
    }

    if (difficulty != null) {
      query.and(WorkoutColumns.difficulty.equal, difficulty.value);
    }

    if (muscleGroup != null && type != ExerciseType.cardio) {
      query.and(WorkoutColumns.muscleGroups.like, '%${muscleGroup.value}%');
    }

    if (isFavorite) {
      query.and(WorkoutColumns.isFavorite.equal, 1);
    }

    if (createdBy != null) {
      query.and(WorkoutColumns.createdBy.equal, createdBy.value);
    }

    try {
      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _workoutDao,
        limit: limit,
        offset: offset,
        where: query.where,
        whereArgs: query.args,
        orderBy: [WorkoutColumns.name.orderCaseInsensitiveAsc],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (workouts, total) = pageResult.value;
      _logger.info('Got ${workouts.length} workouts');
      return ok(
        PaginatedDto<WorkoutDto, Workout>.mapData(
          data: workouts,
          mapper: (workout) => WorkoutDto.fromModel(workout),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get workouts', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get workouts',
        ),
      );
    }
  }

  Future<Result<List<WorkoutDto>, ServiceError<OperationErrorTypes>>>
  getAllWorkouts({
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    String name = "",
    bool isFavorite = false,
  }) async {
    _logger.info('Getting all workouts');
    final WhereBuilder query = WhereBuilder();

    if (name.isNotEmpty) {
      query.and(WorkoutColumns.name.like, '%$name%');
    }

    if (type == ExerciseType.cardio) {
      query.and(WorkoutColumns.editorType.equal, EditorType.cardio.value);
    } else if (type == ExerciseType.strength) {
      query.and(WorkoutColumns.editorType.notEqual, EditorType.cardio.value);
    }

    if (muscleGroup != null && type != ExerciseType.cardio) {
      query.and(WorkoutColumns.muscleGroups.like, '%${muscleGroup.value}%');
    }

    if (isFavorite) {
      query.and(WorkoutColumns.isFavorite.equal, 1);
    }

    try {
      final List<Workout> workouts = await _workoutDao.selectMany(
        where: query.where,
        whereArgs: query.args,
        orderBy: [WorkoutColumns.name.orderCaseInsensitiveAsc],
      );
      _logger.info('Got ${workouts.length} workouts');
      return ok(
        workouts.map((workout) => WorkoutDto.fromModel(workout)).toList(),
      );
    } catch (e) {
      _logger.severe('Failed to get all workouts', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get all workouts',
        ),
      );
    }
  }

  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>> getWorkout(
    int id, {
    int? version,
    int? targetsAsOf,
  }) async {
    _logger.info('Getting workout with id $id');
    try {
      final Workout? workout = await _workoutDao.selectOne(id);
      if (workout == null) {
        _logger.warning('Workout with id $id not found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout not found',
          ),
        );
      }

      final int resolvedVersion = version ?? workout.version;
      if (resolvedVersion < 1 || resolvedVersion > workout.version) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout version $resolvedVersion not found',
          ),
        );
      }

      if (workout.editorType == EditorType.cardio) {
        final cardioSetsResult = await _loadWorkoutCardioSets(
          id,
          resolvedVersion,
          SingleErrorTypes.operationFailure,
        );
        if (cardioSetsResult.isErr()) return err(cardioSetsResult.error);
        final cardioSets = cardioSetsResult.value;
        final versionedWorkout = _applyCardioSummary(
          workout,
          cardioSets,
          version: resolvedVersion,
        );
        return ok(
          WorkoutDto.fromModel(versionedWorkout, cardioSets: cardioSets),
        );
      }

      final setsResult = await _loadWorkoutSets(
        id,
        resolvedVersion,
        SingleErrorTypes.operationFailure,
        targetsAsOf: targetsAsOf,
      );
      if (setsResult.isErr()) return err(setsResult.error);
      final sets = setsResult.value;
      final versionedWorkout = _applyStrengthSummary(
        workout,
        sets,
        version: resolvedVersion,
      );
      return ok(WorkoutDto.fromModel(versionedWorkout, sets: sets));
    } catch (e) {
      _logger.severe('Failed to get workout with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout with error: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutDto, ServiceError<OperationErrorTypes>>> createWorkout(
    WorkoutInput input,
  ) async {
    _logger.info('Creating workout with name ${input.name}');
    try {
      final Workout workout = Workout.create(
        name: input.name,
        difficulty: input.difficulty,
        muscleGroups: <MuscleGroup>{},
        description: input.description.value,
        isFavorite: input.isFavorite,
        picture: input.picture.value,
        video: input.video.value,
        phase: input.phase.value,
        editorType: input.editorType,
      );
      final int id = await _workoutDao.insert(workout);
      _logger.info('Created workout with id $id');
      return ok(WorkoutDto.fromModel(workout.copyWith(id: Nullable(id))));
    } catch (e) {
      _logger.severe('Failed to create workout with name ${input.name}', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workout',
        ),
      );
    }
  }

  Future<Result<List<WorkoutDto>, ServiceError<OperationErrorTypes>>>
  createWorkouts(
    List<WorkoutRegistrationInput> workouts, {
    CreatedBy createdBy = CreatedBy.user,
    Transaction? transaction,
  }) async {
    _logger.info("Creating ${workouts.length} workouts...");
    final int now = DateUtilities.getNowUtcUnix();
    for (final workoutInput in workouts) {
      for (final setInput in workoutInput.sets) {
        final int maxAllowedSets = setInput.maxSets ?? setInput.minSets;
        for (final exerciseInput in setInput.exercises) {
          if (exerciseInput.targets.isEmpty) continue;
          final Set<int> allowedExerciseIds = <int>{
            exerciseInput.exercise.id,
            ...exerciseInput.alternativeExercises.map((e) => e.id),
          };
          final validationResult = _validateInlineTargets(
            targets: exerciseInput.targets,
            primaryExerciseId: exerciseInput.exercise.id,
            allowedExerciseIds: allowedExerciseIds,
            maxAllowedSets: maxAllowedSets,
            fallbackEffectiveFrom: now,
            invalidInputType: OperationErrorTypes.invalidInput,
          );
          if (validationResult.isErr()) return err(validationResult.error);
        }
      }
    }
    try {
      Future<Result<List<WorkoutDto>, ServiceError<OperationErrorTypes>>>
      create(Transaction txn) async {
        try {
          final List<WorkoutDto> createdWorkouts = [];

          for (final workoutInput in workouts) {
            int totalSets = 0;
            int totalReps = 0;
            final Set<MuscleGroup> muscleGroups = {};
            final TargetMuscles muscles = TargetMuscles(
              primary: <Muscle>{},
              secondary: <Muscle>{},
            );
            final List<({int totalExercises, int totalReps})> setTotals = [];

            for (final set in workoutInput.sets) {
              final int setNum = (set.maxSets ?? set.minSets);
              totalSets += setNum;
              int setTotalReps = 0;
              for (final exercise in set.exercises) {
                setTotalReps += setNum * (exercise.maxReps ?? exercise.minReps);
                final strengthDetails = exercise.exercise
                    .getDetails<StrengthExerciseDetails>();
                if (strengthDetails != null) {
                  muscleGroups.add(strengthDetails.muscleGroup);
                  muscles.primary.addAll(strengthDetails.muscles.primary);
                  muscles.secondary.addAll(strengthDetails.muscles.secondary);
                  muscles.secondary.removeAll(muscles.primary);
                }
              }
              totalReps += setTotalReps;
              setTotals.add((
                totalExercises: set.exercises.length,
                totalReps: setTotalReps,
              ));
            }

            final workout = Workout.create(
              name: workoutInput.name,
              description: workoutInput.description,
              picture: workoutInput.picture,
              video: workoutInput.video,
              difficulty: workoutInput.difficulty,
              phase: workoutInput.phase,
              muscleGroups: muscleGroups,
              muscles: muscles,
              createdBy: createdBy,
              totalSets: totalSets,
              totalReps: totalReps,
            );

            final int workoutId = await _workoutDao.insert(workout, txn);
            final List<WorkoutSetDto> createdSets = [];

            for (int i = 0; i < workoutInput.sets.length; i++) {
              final setInput = workoutInput.sets[i];
              final setMetric = setTotals[i];
              final set = WorkoutSet.create(
                workoutVersion: workout.version,
                position: i + 1,
                workoutId: workoutId,
                setType: setInput.setType,
                minSets: setInput.minSets,
                maxSets: setInput.maxSets,
                recommendedRestSecs: setInput.recommendedRestSecs,
                maxRestSecs: setInput.maxRestSecs,
                totalExercises: setMetric.totalExercises,
                totalReps: setMetric.totalReps,
                createdBy: createdBy,
              );

              final int setId = await _setDao.insert(set, txn);
              final List<WorkoutSetExerciseDto> createdSetExercises = [];

              for (int j = 0; j < setInput.exercises.length; j++) {
                final exerciseInput = setInput.exercises[j];

                final setExercise = WorkoutSetExercise.create(
                  workoutVersion: workout.version,
                  position: j + 1,
                  workoutId: workoutId,
                  workoutSetId: setId,
                  exerciseId: exerciseInput.exercise.id,
                  minReps: exerciseInput.minReps,
                  maxReps: exerciseInput.maxReps,
                  difficulty: exerciseInput.difficulty,
                  createdBy: createdBy,
                );

                final int setExerciseId = await _setExerciseDao.insert(
                  setExercise,
                  txn,
                );

                final List<WorkoutSetExerciseOptionDto> createdOptions = [];
                for (
                  int k = 0;
                  k < exerciseInput.alternativeExercises.length;
                  k++
                ) {
                  final optionDto = exerciseInput.alternativeExercises[k];

                  final option = WorkoutSetExerciseOption.create(
                    workoutVersion: workout.version,
                    workoutId: workoutId,
                    workoutSetId: setId,
                    workoutSetExerciseId: setExerciseId,
                    exerciseId: optionDto.id,
                    position: k + 1,
                    createdBy: createdBy,
                  );

                  final int optionKey = await _setExerciseOptionDao.insert(
                    option,
                    txn,
                  );

                  createdOptions.add(
                    WorkoutSetExerciseOptionDto.fromModel(
                      option.copyWith(id: Nullable(optionKey)),
                      exercise: optionDto,
                    ),
                  );
                }

                final List<WorkoutSetExerciseTargetDto> createdTargets =
                    exerciseInput.targets.isEmpty
                    ? const []
                    : await _insertTargetsForSetExercise(
                        targets: exerciseInput.targets,
                        workoutId: workoutId,
                        workoutVersion: workout.version,
                        workoutSetId: setId,
                        workoutSetExerciseId: setExerciseId,
                        primaryExerciseId: exerciseInput.exercise.id,
                        fallbackEffectiveFrom: now,
                        createdBy: createdBy,
                        now: now,
                        txn: txn,
                      );

                createdSetExercises.add(
                  WorkoutSetExerciseDto.fromModel(
                    setExercise.copyWith(id: Nullable(setExerciseId)),
                    exercise: exerciseInput.exercise,
                    options: createdOptions,
                    targets: createdTargets.isEmpty ? null : createdTargets,
                  ),
                );
              }

              createdSets.add(
                WorkoutSetDto.fromModel(
                  set.copyWith(id: Nullable(setId)),
                  exercises: createdSetExercises,
                ),
              );
            }

            createdWorkouts.add(
              WorkoutDto.fromModel(
                workout.copyWith(id: Nullable(workoutId)),
                sets: createdSets,
              ),
            );
          }

          return ok(createdWorkouts);
        } catch (e) {
          _logger.severe("Failed to create workouts", e);
          return err(
            ServiceError(
              type: OperationErrorTypes.operationFailure,
              description:
                  'Failed to create workouts with error: ${e.toString()}',
            ),
          );
        }
      }

      final result = transaction != null
          ? await create(transaction)
          : await _workoutDao.startTransaction((txn) async {
              final result = await create(txn);
              // A partial batch must roll back before returning its error.
              if (result.isErr()) throw result.error;
              return result;
            });
      if (result.isErr()) return err(result.error);
      final createdWorkouts = result.value;

      _logger.info("Created ${createdWorkouts.length} workouts");
      return ok(createdWorkouts);
    } on ServiceError<OperationErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe("Failed to create workouts", e);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workouts with error: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>> updateWorkout(
    int id,
    WorkoutInput input,
  ) async {
    _logger.info('Updating workout with id $id');
    try {
      final Workout? workout = await _workoutDao.selectOne(id);
      if (workout == null) {
        _logger.info('Workout with id $id not found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout not found',
          ),
        );
      }

      final bool isCurrentlyCardio = workout.editorType == EditorType.cardio;
      final bool isTargetCardio = input.editorType == EditorType.cardio;
      if (isCurrentlyCardio != isTargetCardio) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Cannot switch a workout between strength and cardio',
          ),
        );
      }

      if (workout.editorType == EditorType.advanced &&
          input.editorType == EditorType.basic) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Cannot downgrade an advanced workout to basic',
          ),
        );
      }

      final Workout updatedWorkout = workout.copyWith(
        name: input.name,
        difficulty: input.difficulty,
        description: input.description,
        picture: input.picture,
        video: input.video,
        phase: input.phase,
        isFavorite: input.isFavorite,
        editorType: input.editorType,
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      await _workoutDao.update(updatedWorkout);
      _logger.info('Updated workout with id $id');
      return ok(WorkoutDto.fromModel(updatedWorkout));
    } catch (e) {
      _logger.severe('Failed to update workout with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout',
        ),
      );
    }
  }

  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutFavorite(int id, bool isFavorite) async {
    _logger.info('Updating workout favorite status with id $id');
    try {
      return await _workoutDao
          .startTransaction<Result<WorkoutDto, ServiceError<SingleErrorTypes>>>(
            (txn) async {
              final Workout? workout = await _workoutDao.selectOne(id, txn);
              if (workout == null) {
                _logger.info('Workout with id $id not found');
                return err(
                  const ServiceError(
                    type: SingleErrorTypes.notFound,
                    description: 'Workout not found',
                  ),
                );
              }

              final Workout updatedWorkout = workout.copyWith(
                isFavorite: isFavorite,
                updatedAt: DateUtilities.getNowUtcUnix(),
              );
              await _workoutDao.update(updatedWorkout, txn);
              _logger.info('Updated workout favorite status with id $id');
              return ok(WorkoutDto.fromModel(updatedWorkout));
            },
          );
    } catch (e) {
      _logger.severe('Failed to update workout favorite status with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkout(
    int id,
  ) async {
    _logger.info('Deleting workout with id $id');
    try {
      final bool deleted = await _workoutDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout not found',
          ),
        );
      }
      _logger.info('Deleted workout with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete workout with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete workout',
        ),
      );
    }
  }

  static const _duplicateWorkoutFailure = ServiceError(
    type: SingleErrorTypes.operationFailure,
    description: 'Failed to duplicate workout',
  );

  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>> duplicateWorkout(
    int id, {
    String? name,
  }) async {
    _logger.info('Duplicating workout with id $id');
    try {
      return await _workoutDao.startTransaction<
        Result<WorkoutDto, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final Workout? source = await _workoutDao.selectOne(id, txn);
        if (source == null) {
          _logger.warning('Workout with id $id not found');
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout not found',
            ),
          );
        }

        final nameResult = await resolveDuplicateName(
          dao: _workoutDao,
          nameColumn: WorkoutColumns.name,
          sourceName: source.name,
          entityLabel: 'workout',
          requestedName: name,
          trx: txn,
        );
        if (nameResult.isErr()) return err(nameResult.error);

        final duplicatedWorkout = Workout.create(
          name: nameResult.value,
          description: source.description,
          picture: source.picture,
          video: source.video,
          difficulty: source.difficulty,
          phase: source.phase,
          muscleGroups: source.muscleGroups,
          muscles: source.muscles,
          totalSets: source.totalSets,
          totalReps: source.totalReps,
          editorType: source.editorType,
          isFavorite: false,
          createdBy: CreatedBy.user,
          version: 1,
        );
        final int newWorkoutId = await _workoutDao.insert(
          duplicatedWorkout,
          txn,
        );
        if (newWorkoutId <= 0) return err(_duplicateWorkoutFailure);

        final createdWorkoutModel = duplicatedWorkout.copyWith(
          id: Nullable(newWorkoutId),
        );
        if (source.editorType == EditorType.cardio) {
          final cloneResult = await _duplicateCardioSets(
            sourceWorkoutId: id,
            sourceVersion: source.version,
            targetWorkoutId: newWorkoutId,
            txn: txn,
          );
          if (cloneResult.isErr()) return err(cloneResult.error);

          final cloned = cloneResult.value;
          final cardioSetDtosResult = await _buildWorkoutCardioSetDtos(
            cardioSets: cloned.sets,
            cardioSetExercises: cloned.exercises,
            failureType: SingleErrorTypes.operationFailure,
            trx: txn,
          );
          if (cardioSetDtosResult.isErr()) {
            return err(cardioSetDtosResult.error);
          }

          final cardioSets = cardioSetDtosResult.value;
          final summarizedWorkout = _applyCardioSummary(
            createdWorkoutModel,
            cardioSets,
          );
          if (summarizedWorkout != createdWorkoutModel) {
            final updated = await _workoutDao.update(summarizedWorkout, txn);
            if (!updated) return err(_duplicateWorkoutFailure);
          }

          return ok(
            WorkoutDto.fromModel(summarizedWorkout, cardioSets: cardioSets),
          );
        }

        final cloneResult = await _duplicateStrengthSets(
          sourceWorkoutId: id,
          sourceVersion: source.version,
          targetWorkoutId: newWorkoutId,
          txn: txn,
        );
        if (cloneResult.isErr()) return err(cloneResult.error);

        final cloned = cloneResult.value;
        final setDtosResult = await _buildWorkoutSetDtos(
          workoutSets: cloned.sets,
          setExercises: cloned.setExercises,
          setExerciseOptions: cloned.options,
          failureType: SingleErrorTypes.operationFailure,
          trx: txn,
        );
        if (setDtosResult.isErr()) return err(setDtosResult.error);

        final sets = setDtosResult.value;
        final summarizedWorkout = _applyStrengthSummary(
          createdWorkoutModel,
          sets,
        );
        if (summarizedWorkout != createdWorkoutModel) {
          final updated = await _workoutDao.update(summarizedWorkout, txn);
          if (!updated) return err(_duplicateWorkoutFailure);
        }

        return ok(WorkoutDto.fromModel(summarizedWorkout, sets: sets));
      });
    } catch (e, stackTrace) {
      _logger.severe('Failed to duplicate workout with id $id', e, stackTrace);
      return err(_duplicateWorkoutFailure);
    }
  }

  Workout _applyCardioSummary(
    Workout workout,
    List<WorkoutCardioSetDto> cardioSets, {
    int? version,
  }) {
    return workout.copyWith(
      version: version ?? workout.version,
      totalSets: cardioSets.fold<int>(0, (total, set) => total + set.rounds),
      totalReps: 0,
      muscleGroups: const <MuscleGroup>{},
      muscles: const TargetMuscles(primary: <Muscle>{}, secondary: <Muscle>{}),
    );
  }

  Workout _applyStrengthSummary(
    Workout workout,
    List<WorkoutSetDto> sets, {
    int? version,
  }) {
    final Set<MuscleGroup> muscleGroups = {};
    final muscles = TargetMuscles(primary: <Muscle>{}, secondary: <Muscle>{});
    for (final set in sets) {
      for (final setExercise in set.exercises ?? const []) {
        final exercise = setExercise.exercise;
        final strengthDetails = exercise?.getDetails<StrengthExerciseDetails>();
        if (strengthDetails == null) continue;
        muscleGroups.add(strengthDetails.muscleGroup);
        muscles.primary.addAll(strengthDetails.muscles.primary);
        muscles.secondary.addAll(strengthDetails.muscles.secondary);
        muscles.secondary.removeAll(muscles.primary);
      }
    }
    return workout.copyWith(
      version: version ?? workout.version,
      totalSets: sets.fold<int>(
        0,
        (total, set) => total + (set.maxSets ?? set.minSets),
      ),
      totalReps: sets.fold<int>(0, (total, set) => total + set.totalReps),
      muscleGroups: muscleGroups,
      muscles: muscles,
    );
  }

  Future<
    Result<
      ({List<WorkoutCardioSet> sets, List<WorkoutCardioSetExercise> exercises}),
      ServiceError<SingleErrorTypes>
    >
  >
  _duplicateCardioSets({
    required int sourceWorkoutId,
    required int sourceVersion,
    required int targetWorkoutId,
    required Transaction txn,
  }) async {
    try {
      final cardioSetQuery = WhereBuilder()
        ..and(WorkoutCardioSetColumns.workoutId.equal, sourceWorkoutId)
        ..and(WorkoutCardioSetColumns.workoutVersion.equal, sourceVersion);
      final sourceCardioSets = await _cardioSetDao.selectMany(
        where: cardioSetQuery.where,
        whereArgs: cardioSetQuery.args,
        orderBy: [WorkoutCardioSetColumns.position.orderAsc],
        trx: txn,
      );
      if (sourceCardioSets.isEmpty) {
        return ok((sets: const [], exercises: const []));
      }

      final cardioExQuery = WhereBuilder()
        ..and(WorkoutCardioSetExerciseColumns.workoutId.equal, sourceWorkoutId)
        ..and(
          WorkoutCardioSetExerciseColumns.workoutVersion.equal,
          sourceVersion,
        );
      final sourceCardioExercises = await _cardioSetExerciseDao.selectMany(
        where: cardioExQuery.where,
        whereArgs: cardioExQuery.args,
        orderBy: [
          WorkoutCardioSetExerciseColumns.workoutCardioSetId.orderAsc,
          WorkoutCardioSetExerciseColumns.position.orderAsc,
        ],
        trx: txn,
      );

      final clonedSets = sourceCardioSets
          .map(
            (set) => WorkoutCardioSet.create(
              position: set.position,
              workoutId: targetWorkoutId,
              workoutVersion: 1,
              setType: set.setType,
              restSecs: set.restSecs,
              rounds: set.rounds,
              createdBy: CreatedBy.user,
            ),
          )
          .toList(growable: false);
      final newSetIds = await _cardioSetDao.insertManyReturningIds(
        clonedSets,
        txn,
      );
      final clonedSetsWithIds = <WorkoutCardioSet>[
        for (int i = 0; i < clonedSets.length; i++)
          clonedSets[i].copyWith(id: Nullable(newSetIds[i])),
      ];

      if (sourceCardioExercises.isEmpty) {
        return ok((sets: clonedSetsWithIds, exercises: const []));
      }

      final setIdMap = <int, int>{
        for (int i = 0; i < sourceCardioSets.length; i++)
          sourceCardioSets[i].id!: newSetIds[i],
      };
      final allClonedExercises = <WorkoutCardioSetExercise>[];
      for (final ex in sourceCardioExercises) {
        final targetSetId = setIdMap[ex.workoutCardioSetId];
        if (targetSetId == null) return err(_duplicateWorkoutFailure);
        allClonedExercises.add(
          WorkoutCardioSetExercise.create(
            position: ex.position,
            workoutId: targetWorkoutId,
            workoutVersion: 1,
            workoutCardioSetId: targetSetId,
            exerciseId: ex.exerciseId,
            restSecs: ex.restSecs,
            mode: ex.mode,
            quantity: ex.quantity,
            createdBy: CreatedBy.user,
          ),
        );
      }
      final newExerciseIds = await _cardioSetExerciseDao.insertManyReturningIds(
        allClonedExercises,
        txn,
      );
      final clonedExercisesWithIds = <WorkoutCardioSetExercise>[
        for (int i = 0; i < allClonedExercises.length; i++)
          allClonedExercises[i].copyWith(id: Nullable(newExerciseIds[i])),
      ];

      return ok((sets: clonedSetsWithIds, exercises: clonedExercisesWithIds));
    } catch (e, stackTrace) {
      _logger.severe(_duplicateWorkoutFailure.description, e, stackTrace);
      return err(_duplicateWorkoutFailure);
    }
  }

  Future<
    Result<
      ({
        List<WorkoutSet> sets,
        List<WorkoutSetExercise> setExercises,
        List<WorkoutSetExerciseOption> options,
      }),
      ServiceError<SingleErrorTypes>
    >
  >
  _duplicateStrengthSets({
    required int sourceWorkoutId,
    required int sourceVersion,
    required int targetWorkoutId,
    required Transaction txn,
  }) async {
    try {
      final setQuery = WhereBuilder()
        ..and(WorkoutSetColumns.workoutId.equal, sourceWorkoutId)
        ..and(WorkoutSetColumns.workoutVersion.equal, sourceVersion);
      final sourceSets = await _setDao.selectMany(
        where: setQuery.where,
        whereArgs: setQuery.args,
        orderBy: [WorkoutSetColumns.position.orderAsc],
        trx: txn,
      );
      if (sourceSets.isEmpty) {
        return ok((sets: const [], setExercises: const [], options: const []));
      }

      final clonedSets = sourceSets
          .map(
            (set) => WorkoutSet.create(
              position: set.position,
              workoutId: targetWorkoutId,
              setType: set.setType,
              minSets: set.minSets,
              maxSets: set.maxSets,
              recommendedRestSecs: set.recommendedRestSecs,
              maxRestSecs: set.maxRestSecs,
              totalExercises: set.totalExercises,
              totalReps: set.totalReps,
              workoutVersion: 1,
              createdBy: CreatedBy.user,
            ),
          )
          .toList(growable: false);
      final newSetIds = await _setDao.insertManyReturningIds(clonedSets, txn);
      final clonedSetsWithIds = <WorkoutSet>[
        for (int i = 0; i < clonedSets.length; i++)
          clonedSets[i].copyWith(id: Nullable(newSetIds[i])),
      ];

      final setExQuery = WhereBuilder()
        ..and(WorkoutSetExerciseColumns.workoutId.equal, sourceWorkoutId)
        ..and(WorkoutSetExerciseColumns.workoutVersion.equal, sourceVersion);
      final sourceSetExercises = await _setExerciseDao.selectMany(
        where: setExQuery.where,
        whereArgs: setExQuery.args,
        orderBy: [
          WorkoutSetExerciseColumns.workoutSetId.orderAsc,
          WorkoutSetExerciseColumns.position.orderAsc,
        ],
        trx: txn,
      );
      if (sourceSetExercises.isEmpty) {
        return ok((
          sets: clonedSetsWithIds,
          setExercises: const [],
          options: const [],
        ));
      }

      final setIdMap = <int, int>{
        for (int i = 0; i < sourceSets.length; i++)
          sourceSets[i].id!: newSetIds[i],
      };
      final clonedSetExercises = <WorkoutSetExercise>[];
      for (final setEx in sourceSetExercises) {
        final targetSetId = setIdMap[setEx.workoutSetId];
        if (targetSetId == null) return err(_duplicateWorkoutFailure);
        clonedSetExercises.add(
          WorkoutSetExercise.create(
            position: setEx.position,
            workoutId: targetWorkoutId,
            workoutVersion: 1,
            workoutSetId: targetSetId,
            exerciseId: setEx.exerciseId,
            minReps: setEx.minReps,
            maxReps: setEx.maxReps,
            toMaxReps: setEx.toMaxReps,
            difficulty: setEx.difficulty,
            createdBy: CreatedBy.user,
          ),
        );
      }
      final newSetExIds = await _setExerciseDao.insertManyReturningIds(
        clonedSetExercises,
        txn,
      );
      final clonedSetExercisesWithIds = <WorkoutSetExercise>[
        for (int i = 0; i < clonedSetExercises.length; i++)
          clonedSetExercises[i].copyWith(id: Nullable(newSetExIds[i])),
      ];

      final optionQuery = WhereBuilder()
        ..and(WorkoutSetExerciseOptionColumns.workoutId.equal, sourceWorkoutId)
        ..and(
          WorkoutSetExerciseOptionColumns.workoutVersion.equal,
          sourceVersion,
        );
      final sourceOptions = await _setExerciseOptionDao.selectMany(
        where: optionQuery.where,
        whereArgs: optionQuery.args,
        orderBy: [
          WorkoutSetExerciseOptionColumns.workoutSetExerciseId.orderAsc,
          WorkoutSetExerciseOptionColumns.position.orderAsc,
        ],
        trx: txn,
      );
      if (sourceOptions.isEmpty) {
        return ok((
          sets: clonedSetsWithIds,
          setExercises: clonedSetExercisesWithIds,
          options: const [],
        ));
      }

      final setExMap = <int, ({int setId, int setExId})>{
        for (int i = 0; i < sourceSetExercises.length; i++)
          sourceSetExercises[i].id!: (
            setId: clonedSetExercises[i].workoutSetId,
            setExId: newSetExIds[i],
          ),
      };
      final allClonedOptions = <WorkoutSetExerciseOption>[];
      for (final opt in sourceOptions) {
        final target = setExMap[opt.workoutSetExerciseId];
        if (target == null) return err(_duplicateWorkoutFailure);
        allClonedOptions.add(
          WorkoutSetExerciseOption.create(
            workoutId: targetWorkoutId,
            workoutSetId: target.setId,
            workoutSetExerciseId: target.setExId,
            workoutVersion: 1,
            exerciseId: opt.exerciseId,
            position: opt.position,
            createdBy: CreatedBy.user,
          ),
        );
      }
      final newOptionIds = await _setExerciseOptionDao.insertManyReturningIds(
        allClonedOptions,
        txn,
      );
      final clonedOptionsWithIds = <WorkoutSetExerciseOption>[
        for (int i = 0; i < allClonedOptions.length; i++)
          allClonedOptions[i].copyWith(id: Nullable(newOptionIds[i])),
      ];

      return ok((
        sets: clonedSetsWithIds,
        setExercises: clonedSetExercisesWithIds,
        options: clonedOptionsWithIds,
      ));
    } catch (e, stackTrace) {
      _logger.severe(_duplicateWorkoutFailure.description, e, stackTrace);
      return err(_duplicateWorkoutFailure);
    }
  }

  Future<Result<List<WorkoutSetDto>, ServiceError<OperationErrorTypes>>>
  getWorkoutSets(int workoutId, {int? version, int? targetsAsOf}) async {
    _logger.info('Getting workout sets with workout id $workoutId');
    try {
      final workout = await _workoutDao.selectOne(workoutId);
      if (workout == null) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout not found',
          ),
        );
      }
      final resolvedVersion = version ?? workout.version;
      if (resolvedVersion < 1 || resolvedVersion > workout.version) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout version $resolvedVersion not found',
          ),
        );
      }

      return await _loadWorkoutSets(
        workoutId,
        resolvedVersion,
        OperationErrorTypes.operationFailure,
        targetsAsOf: targetsAsOf,
      );
    } catch (e) {
      _logger.severe('Error getting workout sets', e);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Error getting workout sets: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<List<WorkoutSetDto>, ServiceError<E>>>
  _loadWorkoutSets<E extends ErrorTypes>(
    int workoutId,
    int resolvedVersion,
    E failureType, {
    int? targetsAsOf,
    Transaction? trx,
  }) async {
    try {
      final setQuery = WhereBuilder()
        ..and(WorkoutSetColumns.workoutId.equal, workoutId)
        ..and(WorkoutSetColumns.workoutVersion.equal, resolvedVersion);
      final List<WorkoutSet> workoutSets = await _setDao.selectMany(
        where: setQuery.where,
        whereArgs: setQuery.args,
        orderBy: [
          WorkoutSetColumns.workoutId.orderAsc,
          WorkoutSetColumns.position.orderAsc,
        ],
        trx: trx,
      );
      if (workoutSets.isEmpty) {
        _logger.info('No workout sets found for workout id $workoutId');
        return ok([]);
      }

      final int resolvedAsOf = targetsAsOf ?? DateUtilities.getNowUtcUnix();
      final setExerciseQuery = WhereBuilder()
        ..and(WorkoutSetExerciseColumns.workoutId.equal, workoutId)
        ..and(WorkoutSetExerciseColumns.workoutVersion.equal, resolvedVersion);
      final optionQuery = WhereBuilder()
        ..and(WorkoutSetExerciseOptionColumns.workoutId.equal, workoutId)
        ..and(
          WorkoutSetExerciseOptionColumns.workoutVersion.equal,
          resolvedVersion,
        );
      final targetQuery = WhereBuilder()
        ..and(WorkoutSetExerciseTargetColumns.workoutId.equal, workoutId)
        ..and(
          WorkoutSetExerciseTargetColumns.workoutVersion.equal,
          resolvedVersion,
        )
        ..and(
          WorkoutSetExerciseTargetColumns.effectiveFrom.lessThanOrEqual,
          resolvedAsOf,
        );
      final (setExercises, setExerciseOptions, setExerciseTargets) = await (
        _setExerciseDao.selectMany(
          where: setExerciseQuery.where,
          whereArgs: setExerciseQuery.args,
          orderBy: [
            WorkoutSetExerciseColumns.workoutSetId.orderAsc,
            WorkoutSetExerciseColumns.position.orderAsc,
          ],
          trx: trx,
        ),
        _setExerciseOptionDao.selectMany(
          where: optionQuery.where,
          whereArgs: optionQuery.args,
          orderBy: [
            WorkoutSetExerciseOptionColumns.workoutSetExerciseId.orderAsc,
            WorkoutSetExerciseOptionColumns.position.orderAsc,
          ],
          trx: trx,
        ),
        _setExerciseTargetDao.selectMany(
          where: targetQuery.where,
          whereArgs: targetQuery.args,
          orderBy: [
            WorkoutSetExerciseTargetColumns.workoutSetExerciseId.orderAsc,
            WorkoutSetExerciseTargetColumns.effectiveFrom.orderDesc,
            WorkoutSetExerciseTargetColumns.id.orderDesc,
          ],
          trx: trx,
        ),
      ).wait;
      if (setExercises.isEmpty) {
        _logger.info(
          'No workout set exercises found for workout id $workoutId',
        );
      }

      return await _buildWorkoutSetDtos(
        workoutSets: workoutSets,
        setExercises: setExercises,
        setExerciseOptions: setExerciseOptions,
        setExerciseTargets: setExerciseTargets,
        failureType: failureType,
        trx: trx,
      );
    } catch (error, stackTrace) {
      _logger.severe('Failed to load workout sets', error, stackTrace);
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load workout sets',
        ),
      );
    }
  }

  Future<Result<List<WorkoutSetDto>, ServiceError<E>>>
  _buildWorkoutSetDtos<E extends ErrorTypes>({
    required List<WorkoutSet> workoutSets,
    required List<WorkoutSetExercise> setExercises,
    required List<WorkoutSetExerciseOption> setExerciseOptions,
    List<WorkoutSetExerciseTarget> setExerciseTargets = const [],
    required E failureType,
    Transaction? trx,
  }) async {
    try {
      if (workoutSets.isEmpty) {
        return ok(const []);
      }
      if (setExercises.isEmpty) {
        return ok(
          workoutSets.map((ws) => WorkoutSetDto.fromModel(ws)).toList(),
        );
      }

      final Set<int> exerciseIds = <int>{
        ...setExercises.map((e) => e.exerciseId),
        ...setExerciseOptions.map((e) => e.exerciseId),
      };
      final Map<int, List<WorkoutSetExercise>> setExerciseMap = setExercises
          .fold<Map<int, List<WorkoutSetExercise>>>({}, (prevVal, se) {
            prevVal.putIfAbsent(se.workoutSetId, () => []).add(se);
            return prevVal;
          });

      final Map<int, List<WorkoutSetExerciseOption>> setExerciseOptionsMap =
          setExerciseOptions.fold<Map<int, List<WorkoutSetExerciseOption>>>(
            {},
            (prevVal, seo) {
              prevVal.putIfAbsent(seo.workoutSetExerciseId, () => []).add(seo);
              return prevVal;
            },
          );
      final Map<int, List<WorkoutSetExerciseTarget>> activeTargetsMap =
          _resolveActiveTargetsBySetExercise(
            setExerciseTargets,
            primaryExerciseIdBySetExerciseId: {
              for (final se in setExercises) se.id!: se.exerciseId,
            },
            optionExerciseIdsBySetExerciseId: {
              for (final entry in setExerciseOptionsMap.entries)
                entry.key: entry.value.map((o) => o.exerciseId).toList(),
            },
          );
      final exercisesResult = await selectManyInChunks(
        failureType: failureType,
        dao: _exerciseDao,
        column: ExerciseColumns.id,
        values: exerciseIds,
        trx: trx,
      );
      if (exercisesResult.isErr()) return err(exercisesResult.error);
      final exerciseMapResult = await hydrateExerciseDtoMap(
        failureType: failureType,
        exercises: exercisesResult.value,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
        trx: trx,
      );
      if (exerciseMapResult.isErr()) return err(exerciseMapResult.error);
      final Map<int, ExerciseDto> exerciseMap = exerciseMapResult.value;

      return ok(
        workoutSets.map((ws) {
          final rawSetExercises = setExerciseMap[ws.id!];
          final exercises = rawSetExercises
              ?.map(
                (se) => WorkoutSetExerciseDto.fromModel(
                  se,
                  exercise: exerciseMap[se.exerciseId],
                  options: setExerciseOptionsMap[se.id]
                      ?.map(
                        (so) => WorkoutSetExerciseOptionDto.fromModel(
                          so,
                          exercise: exerciseMap[so.exerciseId],
                        ),
                      )
                      .toList(),
                  targets: activeTargetsMap[se.id]
                      ?.map(WorkoutSetExerciseTargetDto.fromModel)
                      .toList(),
                ),
              )
              .toList();
          final int resolvedTotalExercises =
              ws.totalExercises == 0 && rawSetExercises != null
              ? rawSetExercises.length
              : ws.totalExercises;
          final int resolvedTotalReps =
              ws.totalReps == 0 && rawSetExercises != null
              ? (ws.maxSets ?? ws.minSets) *
                    rawSetExercises.fold<int>(
                      0,
                      (total, se) => total + (se.maxReps ?? se.minReps),
                    )
              : ws.totalReps;
          final resolvedSet =
              resolvedTotalExercises == ws.totalExercises &&
                  resolvedTotalReps == ws.totalReps
              ? ws
              : ws.copyWith(
                  totalExercises: resolvedTotalExercises,
                  totalReps: resolvedTotalReps,
                );
          return WorkoutSetDto.fromModel(resolvedSet, exercises: exercises);
        }).toList(),
      );
    } catch (error, stackTrace) {
      _logger.severe('Failed to build workout set DTOs', error, stackTrace);
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load workout sets',
        ),
      );
    }
  }

  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  getWorkoutSetExerciseTargetHistory({
    required int workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
  }) async {
    _logger.info(
      'Getting target history for workout set exercise $workoutSetExerciseId',
    );
    try {
      final setExercise = await _setExerciseDao.selectOne(workoutSetExerciseId);
      if (setExercise == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout set exercise not found',
          ),
        );
      }

      final query = WhereBuilder()
        ..and(
          WorkoutSetExerciseTargetColumns.workoutSetExerciseId.equal,
          workoutSetExerciseId,
        );
      if (exerciseId != null) {
        query.and(WorkoutSetExerciseTargetColumns.exerciseId.equal, exerciseId);
      }
      if (setNumber != null) {
        if (setNumber.value == null) {
          query.and(WorkoutSetExerciseTargetColumns.setNumber.isNull);
        } else {
          query.and(
            WorkoutSetExerciseTargetColumns.setNumber.equal,
            setNumber.value,
          );
        }
      }

      final rows = await _setExerciseTargetDao.selectMany(
        where: query.where,
        whereArgs: query.args,
        orderBy: [
          WorkoutSetExerciseTargetColumns.effectiveFrom.orderDesc,
          WorkoutSetExerciseTargetColumns.id.orderDesc,
        ],
      );
      return ok(rows.map(WorkoutSetExerciseTargetDto.fromModel).toList());
    } catch (e, st) {
      _logger.severe(
        'Failed to get workout set exercise target history',
        e,
        st,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout set exercise target history',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> batchUpsertWorkoutSets({
    required int workoutId,
    required List<WorkoutSetUpsertInput> inputs,
  }) async {
    _logger.info('Batch upserting workout sets');
    final int now = DateUtilities.getNowUtcUnix();
    for (final setInput in inputs) {
      final int maxAllowedSets = setInput.maxSets ?? setInput.minSets;
      for (final exerciseInput in setInput.exercises) {
        final targets = exerciseInput.targets;
        if (targets == null || targets.isEmpty) continue;
        final Set<int> allowedExerciseIds = <int>{
          exerciseInput.exerciseId,
          ...?exerciseInput.alternativeExerciseIds,
        };
        final validationResult = _validateInlineTargets(
          targets: targets,
          primaryExerciseId: exerciseInput.exerciseId,
          allowedExerciseIds: allowedExerciseIds,
          maxAllowedSets: maxAllowedSets,
          fallbackEffectiveFrom: now,
          invalidInputType: SingleErrorTypes.invalidInput,
        );
        if (validationResult.isErr()) return err(validationResult.error);
      }
    }
    final exerciseIds = inputs.fold(<int>{}, (previousValue, element) {
      for (final exercise in element.exercises) {
        previousValue.add(exercise.exerciseId);
        if (exercise.alternativeExerciseIds != null) {
          previousValue.addAll(exercise.alternativeExerciseIds!);
        }
      }
      return previousValue;
    });
    try {
      final exercisesResult = await selectManyInChunks(
        failureType: SingleErrorTypes.operationFailure,
        dao: _exerciseDao,
        column: ExerciseColumns.id,
        values: exerciseIds,
      );
      if (exercisesResult.isErr()) return err(exercisesResult.error);
      final exercises = exercisesResult.value;
      if (exercises.length != exerciseIds.length) {
        _logger.warning(
          'Not all exercises found, ${exercises.length} found, ${exerciseIds.length} expected',
        );
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Not all exercises found',
          ),
        );
      }

      final bool hasNonStrength = exercises.any(
        (exercise) => exercise.type != ExerciseType.strength,
      );
      if (hasNonStrength) {
        _logger.warning(
          'Cannot save non-strength exercises in strength workout $workoutId',
        );
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Strength workouts can only contain strength exercises',
          ),
        );
      }

      final exerciseMapResult = await hydrateExerciseDtoMap(
        failureType: SingleErrorTypes.operationFailure,
        exercises: exercises,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (exerciseMapResult.isErr()) return err(exerciseMapResult.error);
      final exerciseMap = exerciseMapResult.value;
      return await _setDao.startTransaction<
        Result<void, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final workout = await _workoutDao.selectOne(workoutId, txn);
        if (workout == null) {
          _logger.warning('Workout with id $workoutId not found');
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout not found',
            ),
          );
        }
        if (workout.editorType == EditorType.cardio) {
          _logger.warning(
            'Cannot save strength sets for cardio workout $workoutId',
          );
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Cannot save strength sets for a cardio workout',
            ),
          );
        }

        final existingSetQuery = WhereBuilder()
          ..and(WorkoutSetColumns.workoutId.equal, workoutId)
          ..and(WorkoutSetColumns.workoutVersion.equal, workout.version);
        final workoutRecords = await _workoutRecordDao.count(
          where: WorkoutRecordColumns.workoutId.equal,
          whereArgs: [workoutId],
          trx: txn,
        );
        final bool updateVersion = workoutRecords > 0;
        final existingSets = await _setDao.selectMany(
          where: existingSetQuery.where,
          whereArgs: existingSetQuery.args,
          trx: txn,
        );
        final Set<int> existingSetIds = existingSets
            .map((set) => set.id!)
            .toSet();

        final (
          List<WorkoutSetUpsertInput> setsToCreate,
          List<WorkoutSetUpsertInput> setsToUpdate,
        ) = inputs.fold(([], []), (previousValue, element) {
          if (element.id == null || updateVersion) {
            previousValue.$1.add(element);
            return previousValue;
          }

          if (existingSetIds.contains(element.id) && !updateVersion) {
            previousValue.$2.add(element);
            return previousValue;
          }

          return previousValue;
        });

        final Set<int> idsToDelete = updateVersion
            ? <int>{}
            : existingSetIds.difference(setsToUpdate.map((e) => e.id!).toSet());

        final int workoutVersion = updateVersion
            ? workout.version + 1
            : workout.version;
        final Map<int, List<WorkoutSetExerciseTarget>>
        carriedForwardTargetsByOldSetExerciseId = {};
        final Map<int, List<WorkoutSetExerciseTarget>>
        existingTargetsBySetExerciseId = {};
        if (updateVersion) {
          final Set<int> carryForwardIds = {
            for (final setInput in setsToCreate)
              for (final ex in setInput.exercises)
                if (ex.id != null && ex.targets == null) ex.id!,
          };
          if (carryForwardIds.isNotEmpty) {
            final prevTargetQuery = WhereBuilder()
              ..and(WorkoutSetExerciseTargetColumns.workoutId.equal, workoutId)
              ..and(
                WorkoutSetExerciseTargetColumns.workoutVersion.equal,
                workout.version,
              )
              ..and(
                WorkoutSetExerciseTargetColumns.effectiveFrom.lessThanOrEqual,
                now,
              );
            final prevTargets = await _setExerciseTargetDao.selectMany(
              where: prevTargetQuery.where,
              whereArgs: prevTargetQuery.args,
              orderBy: [
                WorkoutSetExerciseTargetColumns.workoutSetExerciseId.orderAsc,
                WorkoutSetExerciseTargetColumns.effectiveFrom.orderDesc,
                WorkoutSetExerciseTargetColumns.id.orderDesc,
              ],
              trx: txn,
            );
            final resolvedPrevTargets = _resolveActiveTargetsBySetExercise(
              prevTargets,
            );
            for (final id in carryForwardIds) {
              final list = resolvedPrevTargets[id];
              if (list != null && list.isNotEmpty) {
                carriedForwardTargetsByOldSetExerciseId[id] = list;
              }
            }
          }
        } else {
          final bool needsOrphanPruning = setsToUpdate.any(
            (setInput) => setInput.exercises.any(
              (ex) => ex.id != null && ex.targets == null,
            ),
          );
          if (needsOrphanPruning) {
            final existingTargetQuery = WhereBuilder()
              ..and(WorkoutSetExerciseTargetColumns.workoutId.equal, workoutId)
              ..and(
                WorkoutSetExerciseTargetColumns.workoutVersion.equal,
                workoutVersion,
              );
            final existingTargets = await _setExerciseTargetDao.selectMany(
              where: existingTargetQuery.where,
              whereArgs: existingTargetQuery.args,
              trx: txn,
            );
            for (final target in existingTargets) {
              existingTargetsBySetExerciseId
                  .putIfAbsent(target.workoutSetExerciseId, () => [])
                  .add(target);
            }
          }
        }
        int currentSetCount = updateVersion
            ? 0
            : existingSets.length - idsToDelete.length;
        for (final id in idsToDelete) {
          final result = await _doBatchSetDelete(id, txn);
          if (result.isErr()) throw result.error;
        }

        for (final input in setsToCreate) {
          final result = await _doBatchSetCreate(
            workoutVersion: workoutVersion,
            input: input,
            txn: txn,
            workoutId: workoutId,
            workoutSetsCount: currentSetCount,
            exerciseMap: exerciseMap,
            now: now,
            updateVersion: updateVersion,
            carriedForwardTargetsByOldSetExerciseId:
                carriedForwardTargetsByOldSetExerciseId,
          );
          if (result.isErr()) throw result.error;
          currentSetCount++;
        }

        for (final input in setsToUpdate) {
          final workoutSet = await _setDao.selectOne(input.id!, txn);
          if (workoutSet == null) {
            _logger.warning('Workout set not found');
            continue;
          }

          final int oldPosition = workoutSet.position;
          final updatedWorkoutSet = workoutSet.copyWith(
            setType: input.setType,
            minSets: input.minSets,
            recommendedRestSecs: input.recommendedRestSecs,
            maxSets: Nullable(input.maxSets),
            maxRestSecs: Nullable(input.maxRestSecs),
            totalExercises: input.exercises.length,
            totalReps:
                (input.maxSets ?? input.minSets) *
                input.exercises.fold<int>(0, (previousValue, element) {
                  return previousValue + (element.maxReps ?? element.minReps);
                }),
            position: input.position,
            updatedAt: DateUtilities.getNowUtcUnix(),
          );

          if (oldPosition != input.position) {
            if (oldPosition < input.position) {
              await txn.rawUpdate(
                """
                UPDATE ${WorkoutSet.table}
                SET ${WorkoutSetColumns.position.value} = ${WorkoutSetColumns.position.value} - 1
                WHERE ${WorkoutSetColumns.workoutId.equal}
                  AND ${WorkoutSetColumns.workoutVersion.equal}
                  AND ${WorkoutSetColumns.position.greaterThan}
                  AND ${WorkoutSetColumns.position.lessThanOrEqual};
                """,
                [workoutId, workoutVersion, oldPosition, input.position],
              );
            } else {
              await txn.rawUpdate(
                """
                UPDATE ${WorkoutSet.table}
                SET ${WorkoutSetColumns.position.value} = ${WorkoutSetColumns.position.value} + 1
                WHERE ${WorkoutSetColumns.workoutId.equal}
                  AND ${WorkoutSetColumns.workoutVersion.equal}
                  AND ${WorkoutSetColumns.position.greaterThanOrEqual}
                  AND ${WorkoutSetColumns.position.lessThan};
                """,
                [workoutId, workoutVersion, input.position, oldPosition],
              );
            }
          }

          await _setDao.update(updatedWorkoutSet, txn);

          final (
            List<WorkoutSetExerciseUpsertInput> createSetExercises,
            List<WorkoutSetExerciseUpsertInput> updateSetExercises,
          ) = input.exercises.fold(([], []), (arrs, ex) {
            if (ex.id == null) {
              arrs.$1.add(ex);
            } else {
              arrs.$2.add(ex);
            }
            return arrs;
          });

          final List<WorkoutSetExercise> existingSetExercises =
              await _setExerciseDao.selectMany(
                where: WorkoutSetExerciseColumns.workoutSetId.equal,
                whereArgs: [workoutSet.id!],
                trx: txn,
              );
          final Set<int> setExerciseIdsToKeep = updateSetExercises
              .map((setExercise) => setExercise.id!)
              .toSet();
          final List<int> setExerciseIdsToDelete = existingSetExercises
              .where(
                (setExercise) => !setExerciseIdsToKeep.contains(setExercise.id),
              )
              .map((setExercise) => setExercise.id!)
              .toList();

          if (setExerciseIdsToDelete.isNotEmpty) {
            final targetsDeleted = await deleteManyInChunks(
              failureType: SingleErrorTypes.operationFailure,
              dao: _setExerciseTargetDao,
              column: WorkoutSetExerciseTargetColumns.workoutSetExerciseId,
              values: setExerciseIdsToDelete,
              trx: txn,
            );
            if (targetsDeleted.isErr()) throw targetsDeleted.error;
            final optionsDeleted = await deleteManyInChunks(
              failureType: SingleErrorTypes.operationFailure,
              dao: _setExerciseOptionDao,
              column: WorkoutSetExerciseOptionColumns.workoutSetExerciseId,
              values: setExerciseIdsToDelete,
              trx: txn,
            );
            if (optionsDeleted.isErr()) throw optionsDeleted.error;
            final exercisesDeleted = await deleteManyInChunks(
              failureType: SingleErrorTypes.operationFailure,
              dao: _setExerciseDao,
              column: WorkoutSetExerciseColumns.id,
              values: setExerciseIdsToDelete,
              trx: txn,
            );
            if (exercisesDeleted.isErr()) throw exercisesDeleted.error;
          }

          if (createSetExercises.isNotEmpty) {
            final int setCount =
                existingSetExercises.length - setExerciseIdsToDelete.length;
            for (int i = 0; i < createSetExercises.length; i++) {
              final exerciseInput = createSetExercises[i];
              if (!exerciseMap.containsKey(exerciseInput.exerciseId)) {
                _logger.warning('Exercise not found');
                throw Exception('Exercise not found');
              }

              final result = await _batchCreateSetExercise(
                exerciseInput: exerciseInput,
                index: i,
                setCount: setCount,
                workoutId: workoutId,
                workoutSet: workoutSet,
                txn: txn,
                updatedWorkoutSet: updatedWorkoutSet,
                now: now,
              );
              if (result.isErr()) throw result.error;
            }
          }

          if (updateSetExercises.isNotEmpty) {
            for (int i = 0; i < updateSetExercises.length; i++) {
              final exerciseInput = updateSetExercises[i];
              if (!exerciseMap.containsKey(exerciseInput.exerciseId)) {
                _logger.warning('Exercise not found');
                throw Exception('Exercise not found');
              }

              final result = await _batchUpdateSetExercise(
                exerciseInput: exerciseInput,
                txn: txn,
                workoutSet: updatedWorkoutSet,
                now: now,
                existingTargets:
                    existingTargetsBySetExerciseId[exerciseInput.id!] ??
                    const [],
              );
              if (result.isErr()) throw result.error;
            }
          }
        }

        final updatedSetQuery = WhereBuilder()
          ..and(WorkoutSetColumns.workoutId.equal, workoutId)
          ..and(WorkoutSetColumns.workoutVersion.equal, workoutVersion);
        final List<WorkoutSet> updatedSets = await _setDao.selectMany(
          where: updatedSetQuery.where,
          whereArgs: updatedSetQuery.args,
          trx: txn,
        );
        final int updatedTotalSets = updatedSets.fold(
          0,
          (acc, set) => acc + (set.maxSets ?? set.minSets),
        );
        final int updatedTotalReps = updatedSets.fold(
          0,
          (acc, set) => acc + set.totalReps,
        );

        final updatedSetExerciseQuery = WhereBuilder()
          ..and(WorkoutSetExerciseColumns.workoutId.equal, workoutId)
          ..and(WorkoutSetExerciseColumns.workoutVersion.equal, workoutVersion);
        final List<WorkoutSetExercise> updatedSetExercises =
            await _setExerciseDao.selectMany(
              where: updatedSetExerciseQuery.where,
              whereArgs: updatedSetExerciseQuery.args,
              trx: txn,
            );
        final Set<MuscleGroup> updatedMuscleGroups = {};
        final TargetMuscles updatedMuscles = TargetMuscles(
          primary: <Muscle>{},
          secondary: <Muscle>{},
        );
        if (updatedSetExercises.isNotEmpty) {
          for (final setExercise in updatedSetExercises) {
            final strengthDetails = exerciseMap[setExercise.exerciseId]
                ?.getDetails<StrengthExerciseDetails>();
            if (strengthDetails == null) {
              continue;
            }

            updatedMuscleGroups.add(strengthDetails.muscleGroup);
            updatedMuscles.primary.addAll(strengthDetails.muscles.primary);
            updatedMuscles.secondary.addAll(strengthDetails.muscles.secondary);
            updatedMuscles.secondary.removeAll(updatedMuscles.primary);
          }
        }

        final updatedWorkout = workout.copyWith(
          muscleGroups: updatedMuscleGroups,
          muscles: updatedMuscles,
          totalSets: updatedTotalSets,
          totalReps: updatedTotalReps,
          version: workoutVersion,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutDao.update(updatedWorkout, txn);
        _logger.info('Batch upserting workout sets completed successfully');
        return ok(null);
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe('Error batch upserting workout sets', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Error batch upserting workout sets: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _doBatchSetDelete(
    int id,
    Transaction txn,
  ) async {
    const failure = ServiceError(
      type: SingleErrorTypes.operationFailure,
      description: 'Failed to delete workout set',
    );
    try {
      final workoutSet = await _setDao.selectOne(id, txn);
      if (workoutSet == null) {
        _logger.warning('Workout set with id $id not found');
        return ok(null);
      }

      final int oldPosition = workoutSet.position;
      await txn.delete(
        WorkoutSetExerciseTarget.table,
        where: WorkoutSetExerciseTargetColumns.workoutSetId.equal,
        whereArgs: [id],
      );
      await txn.delete(
        WorkoutSetExerciseOption.table,
        where: WorkoutSetExerciseOptionColumns.workoutSetId.equal,
        whereArgs: [id],
      );
      await txn.delete(
        WorkoutSetExercise.table,
        where: WorkoutSetExerciseColumns.workoutSetId.equal,
        whereArgs: [id],
      );
      await _setDao.deleteOne(id, txn);
      await txn.rawUpdate(
        """
      UPDATE ${WorkoutSet.table}
      SET ${WorkoutSetColumns.position.value} = ${WorkoutSetColumns.position.value} - 1
      WHERE ${WorkoutSetColumns.workoutId.equal}
        AND ${WorkoutSetColumns.workoutVersion.equal}
        AND ${WorkoutSetColumns.position.greaterThan};
      """,
        [workoutSet.workoutId, workoutSet.workoutVersion, oldPosition],
      );
      return ok(null);
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _insertAlternativeExerciseOptions({
    required List<int>? alternativeExerciseIds,
    required int workoutVersion,
    required int workoutId,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required Transaction txn,
  }) async {
    const failure = ServiceError(
      type: SingleErrorTypes.operationFailure,
      description: 'Failed to save alternative exercises',
    );
    try {
      if (alternativeExerciseIds == null || alternativeExerciseIds.isEmpty) {
        return ok(null);
      }

      final options = [
        for (int j = 0; j < alternativeExerciseIds.length; j++)
          WorkoutSetExerciseOption.create(
            workoutVersion: workoutVersion,
            workoutId: workoutId,
            workoutSetId: workoutSetId,
            workoutSetExerciseId: workoutSetExerciseId,
            exerciseId: alternativeExerciseIds[j],
            position: j + 1,
          ),
      ];
      await _setExerciseOptionDao.insertMany(options, txn);
      return ok(null);
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _batchUpdateSetExercise({
    required WorkoutSetExerciseUpsertInput exerciseInput,
    required Transaction txn,
    required WorkoutSet workoutSet,
    required int now,
    List<WorkoutSetExerciseTarget> existingTargets = const [],
  }) async {
    const failure = ServiceError(
      type: SingleErrorTypes.operationFailure,
      description: 'Failed to update workout set exercise',
    );
    try {
      final setExercise = await _setExerciseDao.selectOne(
        exerciseInput.id!,
        txn,
      );
      if (setExercise == null) {
        _logger.warning('Set exercise not found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.operationFailure,
            description: 'Set exercise not found',
          ),
        );
      }
      if (setExercise.workoutSetId != workoutSet.id) {
        _logger.warning('Set exercise does not belong to workout set');
        return err(
          const ServiceError(
            type: SingleErrorTypes.operationFailure,
            description: 'Set exercise does not belong to workout set',
          ),
        );
      }

      final int oldPosition = setExercise.position;
      final updatedSetExercise = setExercise.copyWith(
        exerciseId: exerciseInput.exerciseId,
        position: exerciseInput.position,
        minReps: exerciseInput.minReps,
        maxReps: Nullable(exerciseInput.maxReps),
        toMaxReps: exerciseInput.toMaxReps,
        difficulty: Nullable(exerciseInput.difficulty),
        updatedAt: DateUtilities.getNowUtcUnix(),
      );

      if (oldPosition != exerciseInput.position) {
        if (oldPosition < exerciseInput.position) {
          await txn.rawUpdate(
            """
          UPDATE ${WorkoutSetExercise.table}
          SET ${WorkoutSetExerciseColumns.position.value} = ${WorkoutSetExerciseColumns.position.value} - 1
          WHERE ${WorkoutSetExerciseColumns.workoutSetId.equal}
            AND ${WorkoutSetExerciseColumns.position.greaterThan}
            AND ${WorkoutSetExerciseColumns.position.lessThanOrEqual};
          """,
            [workoutSet.id!, oldPosition, exerciseInput.position],
          );
        } else {
          await txn.rawUpdate(
            """
          UPDATE ${WorkoutSetExercise.table}
          SET ${WorkoutSetExerciseColumns.position.value} = ${WorkoutSetExerciseColumns.position.value} + 1
          WHERE ${WorkoutSetExerciseColumns.workoutSetId.equal}
            AND ${WorkoutSetExerciseColumns.position.greaterThanOrEqual}
            AND ${WorkoutSetExerciseColumns.position.lessThan};
          """,
            [workoutSet.id!, exerciseInput.position, oldPosition],
          );
        }
      }

      await _setExerciseOptionDao.deleteMany(
        where: WorkoutSetExerciseOptionColumns.workoutSetExerciseId.equal,
        whereArgs: [setExercise.id!],
        trx: txn,
      );
      final optionsResult = await _insertAlternativeExerciseOptions(
        alternativeExerciseIds: exerciseInput.alternativeExerciseIds,
        workoutVersion: workoutSet.workoutVersion,
        workoutId: workoutSet.workoutId,
        workoutSetId: workoutSet.id!,
        workoutSetExerciseId: setExercise.id!,
        txn: txn,
      );
      if (optionsResult.isErr()) return err(optionsResult.error);

      final Set<int> allowedExerciseIds = <int>{
        exerciseInput.exerciseId,
        ...?exerciseInput.alternativeExerciseIds,
      };
      final int maxAllowedSets = workoutSet.maxSets ?? workoutSet.minSets;
      final inlineTargets = exerciseInput.targets;
      if (inlineTargets != null) {
        await _setExerciseTargetDao.deleteMany(
          where: WorkoutSetExerciseTargetColumns.workoutSetExerciseId.equal,
          whereArgs: [setExercise.id!],
          trx: txn,
        );
        if (inlineTargets.isNotEmpty) {
          await _insertTargetsForSetExercise(
            targets: inlineTargets,
            workoutId: workoutSet.workoutId,
            workoutVersion: workoutSet.workoutVersion,
            workoutSetId: workoutSet.id!,
            workoutSetExerciseId: setExercise.id!,
            primaryExerciseId: exerciseInput.exerciseId,
            fallbackEffectiveFrom: now,
            createdBy: CreatedBy.user,
            now: now,
            txn: txn,
          );
        }
      } else {
        await _pruneOrphanedTargets(
          existingTargets: existingTargets,
          allowedExerciseIds: allowedExerciseIds,
          maxAllowedSets: maxAllowedSets,
          txn: txn,
        );
      }

      await _setExerciseDao.update(updatedSetExercise, txn);
      return ok(null);
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _batchCreateSetExercise({
    required WorkoutSetExerciseUpsertInput exerciseInput,
    required int index,
    required int setCount,
    required int workoutId,
    required WorkoutSet workoutSet,
    required Transaction txn,
    required WorkoutSet updatedWorkoutSet,
    required int now,
  }) async {
    const failure = ServiceError(
      type: SingleErrorTypes.operationFailure,
      description: 'Failed to create workout set exercise',
    );
    try {
      final newPosition = setCount + 1 + index;
      final setExercisePosition = exerciseInput.position;
      final workoutSetExercise = WorkoutSetExercise.create(
        workoutVersion: workoutSet.workoutVersion,
        position: setExercisePosition,
        workoutId: workoutId,
        workoutSetId: workoutSet.id!,
        exerciseId: exerciseInput.exerciseId,
        minReps: exerciseInput.minReps,
        maxReps: exerciseInput.maxReps,
        toMaxReps: exerciseInput.toMaxReps,
        difficulty: exerciseInput.difficulty,
      );

      if (newPosition > setExercisePosition) {
        await txn.rawUpdate(
          """
        UPDATE ${WorkoutSetExercise.table} SET ${WorkoutSetExerciseColumns.position.value} = ${WorkoutSetExerciseColumns.position.value} + 1
        WHERE ${WorkoutSetExerciseColumns.workoutSetId.equal} AND ${WorkoutSetExerciseColumns.position.greaterThanOrEqual};
        """,
          [updatedWorkoutSet.id!, setExercisePosition],
        );
      }
      final setExerciseId = await _setExerciseDao.insert(
        workoutSetExercise,
        txn,
      );

      final optionsResult = await _insertAlternativeExerciseOptions(
        alternativeExerciseIds: exerciseInput.alternativeExerciseIds,
        workoutVersion: workoutSet.workoutVersion,
        workoutId: workoutId,
        workoutSetId: workoutSet.id!,
        workoutSetExerciseId: setExerciseId,
        txn: txn,
      );
      if (optionsResult.isErr()) return err(optionsResult.error);

      final inlineTargets = exerciseInput.targets;
      if (inlineTargets != null && inlineTargets.isNotEmpty) {
        await _insertTargetsForSetExercise(
          targets: inlineTargets,
          workoutId: workoutId,
          workoutVersion: workoutSet.workoutVersion,
          workoutSetId: workoutSet.id!,
          workoutSetExerciseId: setExerciseId,
          primaryExerciseId: exerciseInput.exerciseId,
          fallbackEffectiveFrom: now,
          createdBy: CreatedBy.user,
          now: now,
          txn: txn,
        );
      }
      return ok(null);
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _doBatchSetCreate({
    required WorkoutSetUpsertInput input,
    required Transaction txn,
    required int workoutId,
    required int workoutVersion,
    required int workoutSetsCount,
    required Map<int, ExerciseDto> exerciseMap,
    required int now,
    required bool updateVersion,
    required Map<int, List<WorkoutSetExerciseTarget>>
    carriedForwardTargetsByOldSetExerciseId,
  }) async {
    const failure = ServiceError(
      type: SingleErrorTypes.operationFailure,
      description: 'Failed to create workout set',
    );
    try {
      final int extraSets = input.maxSets ?? input.minSets;
      final int perSetReps = input.exercises.fold(
        0,
        (acc, exercise) => acc + (exercise.maxReps ?? exercise.minReps),
      );
      final int setTotalReps = extraSets * perSetReps;
      final int newPosition = workoutSetsCount + 1;
      final int setPosition = input.position;

      if (setPosition < newPosition) {
        await txn.rawUpdate(
          """
        UPDATE ${WorkoutSet.table}
        SET ${WorkoutSetColumns.position.value} = ${WorkoutSetColumns.position.value} + 1
        WHERE ${WorkoutSetColumns.workoutId.equal}
          AND ${WorkoutSetColumns.workoutVersion.equal}
          AND ${WorkoutSetColumns.position.greaterThanOrEqual};
        """,
          [workoutId, workoutVersion, setPosition],
        );
      }

      final WorkoutSet workoutSet = WorkoutSet.create(
        workoutVersion: workoutVersion,
        position: setPosition,
        workoutId: workoutId,
        setType: input.setType,
        minSets: input.minSets,
        maxSets: input.maxSets,
        recommendedRestSecs: input.recommendedRestSecs,
        maxRestSecs: input.maxRestSecs,
        totalExercises: input.exercises.length,
        totalReps: setTotalReps,
      );
      final int setId = await _setDao.insert(workoutSet, txn);

      for (int i = 0; i < input.exercises.length; i++) {
        final exerciseInput = input.exercises[i];
        if (!exerciseMap.containsKey(exerciseInput.exerciseId)) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.operationFailure,
              description: 'Exercise not found',
            ),
          );
        }
        final workoutSetExercise = WorkoutSetExercise.create(
          workoutVersion: workoutVersion,
          position: i + 1,
          workoutId: workoutId,
          workoutSetId: setId,
          exerciseId: exerciseInput.exerciseId,
          minReps: exerciseInput.minReps,
          maxReps: exerciseInput.maxReps,
          toMaxReps: exerciseInput.toMaxReps,
          difficulty: exerciseInput.difficulty,
        );
        final setExerciseId = await _setExerciseDao.insert(
          workoutSetExercise,
          txn,
        );

        final optionsResult = await _insertAlternativeExerciseOptions(
          alternativeExerciseIds: exerciseInput.alternativeExerciseIds,
          workoutVersion: workoutVersion,
          workoutId: workoutId,
          workoutSetId: setId,
          workoutSetExerciseId: setExerciseId,
          txn: txn,
        );
        if (optionsResult.isErr()) return err(optionsResult.error);

        final inlineTargets = exerciseInput.targets;
        if (inlineTargets != null) {
          if (inlineTargets.isNotEmpty) {
            await _insertTargetsForSetExercise(
              targets: inlineTargets,
              workoutId: workoutId,
              workoutVersion: workoutVersion,
              workoutSetId: setId,
              workoutSetExerciseId: setExerciseId,
              primaryExerciseId: exerciseInput.exerciseId,
              fallbackEffectiveFrom: now,
              createdBy: CreatedBy.user,
              now: now,
              txn: txn,
            );
          }
        } else if (updateVersion && exerciseInput.id != null) {
          final previousTargets =
              carriedForwardTargetsByOldSetExerciseId[exerciseInput.id!];
          if (previousTargets != null && previousTargets.isNotEmpty) {
            final Set<int> allowedExerciseIds = <int>{
              exerciseInput.exerciseId,
              ...?exerciseInput.alternativeExerciseIds,
            };
            final int maxAllowedSets = input.maxSets ?? input.minSets;
            for (final prev in previousTargets) {
              if (!allowedExerciseIds.contains(prev.exerciseId)) continue;
              if (prev.setNumber != null && prev.setNumber! > maxAllowedSets) {
                continue;
              }
              final carried = WorkoutSetExerciseTarget(
                workoutId: workoutId,
                workoutVersion: workoutVersion,
                workoutSetId: setId,
                workoutSetExerciseId: setExerciseId,
                exerciseId: prev.exerciseId,
                setNumber: prev.setNumber,
                targetReps: prev.targetReps,
                targetWeight: prev.targetWeight,
                effectiveFrom: prev.effectiveFrom,
                createdBy: prev.createdBy,
                createdAt: now,
                updatedAt: now,
              );
              await txn.insert(WorkoutSetExerciseTarget.table, carried.toMap());
            }
          }
        }
      }
      return ok(null);
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  upsertWorkoutTargets({
    required int workoutId,
    required List<WorkoutSetExerciseTargetUpsertInput> targets,
  }) async {
    _logger.info('Upserting ${targets.length} targets for workout $workoutId');
    for (final target in targets) {
      if (target.setNumber != null && target.setNumber! < 1) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Target set number must be at least 1',
          ),
        );
      }
      if (target.targetReps <= 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Target reps must be greater than 0',
          ),
        );
      }
      if (target.targetWeight < 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Target weight cannot be negative',
          ),
        );
      }
      if (target.effectiveFrom != null && target.effectiveFrom! < 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Target effectiveFrom cannot be negative',
          ),
        );
      }
    }

    final int now = DateUtilities.getNowUtcUnix();
    try {
      return await _setExerciseTargetDao.startTransaction<
        Result<
          List<WorkoutSetExerciseTargetDto>,
          ServiceError<SingleErrorTypes>
        >
      >((txn) async {
        final workout = await _workoutDao.selectOne(workoutId, txn);
        if (workout == null) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout not found',
            ),
          );
        }
        if (workout.editorType == EditorType.cardio) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Cannot set strength targets for a cardio workout',
            ),
          );
        }
        if (targets.isEmpty) {
          return ok(const []);
        }

        final setQuery = WhereBuilder()
          ..and(WorkoutSetColumns.workoutId.equal, workoutId)
          ..and(WorkoutSetColumns.workoutVersion.equal, workout.version);
        final setExerciseQuery = WhereBuilder()
          ..and(WorkoutSetExerciseColumns.workoutId.equal, workoutId)
          ..and(
            WorkoutSetExerciseColumns.workoutVersion.equal,
            workout.version,
          );
        final optionQuery = WhereBuilder()
          ..and(WorkoutSetExerciseOptionColumns.workoutId.equal, workoutId)
          ..and(
            WorkoutSetExerciseOptionColumns.workoutVersion.equal,
            workout.version,
          );

        final currentSets = await _setDao.selectMany(
          where: setQuery.where,
          whereArgs: setQuery.args,
          trx: txn,
        );
        final currentSetExercises = await _setExerciseDao.selectMany(
          where: setExerciseQuery.where,
          whereArgs: setExerciseQuery.args,
          trx: txn,
        );
        final currentOptions = await _setExerciseOptionDao.selectMany(
          where: optionQuery.where,
          whereArgs: optionQuery.args,
          trx: txn,
        );

        final Map<int, WorkoutSet> setById = {
          for (final s in currentSets) s.id!: s,
        };
        final Map<int, WorkoutSetExercise> setExerciseById = {
          for (final se in currentSetExercises) se.id!: se,
        };
        final Map<int, Set<int>> allowedExercisesBySetExerciseId = {
          for (final se in currentSetExercises) se.id!: <int>{se.exerciseId},
        };
        for (final opt in currentOptions) {
          allowedExercisesBySetExerciseId[opt.workoutSetExerciseId]?.add(
            opt.exerciseId,
          );
        }

        final Set<(int, int, int?, int)> seenKeys = {};
        final List<
          ({
            WorkoutSetExercise setExercise,
            int resolvedExerciseId,
            int? setNumber,
            int targetReps,
            int targetWeight,
            int resolvedEffectiveFrom,
          })
        >
        validatedEntries = [];

        for (final input in targets) {
          final setExercise = setExerciseById[input.workoutSetExerciseId];
          if (setExercise == null) {
            throw const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Workout set exercise does not belong to the current workout version',
            );
          }
          final workoutSet = setById[setExercise.workoutSetId];
          if (workoutSet == null) {
            throw const ServiceError(
              type: SingleErrorTypes.operationFailure,
              description: 'Parent workout set not found',
            );
          }
          final int maxAllowedSets = workoutSet.maxSets ?? workoutSet.minSets;
          if (input.setNumber != null && input.setNumber! > maxAllowedSets) {
            throw ServiceError(
              type: SingleErrorTypes.invalidInput,
              description:
                  'Target set number ${input.setNumber} exceeds set count $maxAllowedSets',
            );
          }

          final int resolvedExerciseId =
              input.exerciseId ?? setExercise.exerciseId;
          final allowedExercises =
              allowedExercisesBySetExerciseId[setExercise.id!]!;
          if (!allowedExercises.contains(resolvedExerciseId)) {
            throw const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Target exercise is not assigned to this workout set exercise',
            );
          }

          final int resolvedEffectiveFrom = input.effectiveFrom ?? now;
          final key = (
            setExercise.id!,
            resolvedExerciseId,
            input.setNumber,
            resolvedEffectiveFrom,
          );
          if (!seenKeys.add(key)) {
            throw const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Duplicate target entry for the same exercise, set number, and effective timestamp',
            );
          }

          validatedEntries.add((
            setExercise: setExercise,
            resolvedExerciseId: resolvedExerciseId,
            setNumber: input.setNumber,
            targetReps: input.targetReps,
            targetWeight: input.targetWeight,
            resolvedEffectiveFrom: resolvedEffectiveFrom,
          ));
        }

        final existingTargetQuery = WhereBuilder()
          ..and(WorkoutSetExerciseTargetColumns.workoutId.equal, workoutId)
          ..and(
            WorkoutSetExerciseTargetColumns.workoutVersion.equal,
            workout.version,
          );
        final existingTargets = await _setExerciseTargetDao.selectMany(
          where: existingTargetQuery.where,
          whereArgs: existingTargetQuery.args,
          orderBy: [
            WorkoutSetExerciseTargetColumns.effectiveFrom.orderDesc,
            WorkoutSetExerciseTargetColumns.id.orderDesc,
          ],
          trx: txn,
        );
        final Map<(int, int, int?), List<WorkoutSetExerciseTarget>>
        existingByScope = {};
        for (final row in existingTargets) {
          final scope = (
            row.workoutSetExerciseId,
            row.exerciseId,
            row.setNumber,
          );
          existingByScope.putIfAbsent(scope, () => []).add(row);
        }

        final List<WorkoutSetExerciseTargetDto> results = [];
        for (final entry in validatedEntries) {
          final scope = (
            entry.setExercise.id!,
            entry.resolvedExerciseId,
            entry.setNumber,
          );
          final scopeRows = existingByScope[scope];
          WorkoutSetExerciseTarget? latest;
          if (scopeRows != null) {
            for (final row in scopeRows) {
              if (row.effectiveFrom > entry.resolvedEffectiveFrom) continue;
              if (latest == null ||
                  row.effectiveFrom > latest.effectiveFrom ||
                  (row.effectiveFrom == latest.effectiveFrom &&
                      (row.id ?? 0) > (latest.id ?? 0))) {
                latest = row;
              }
            }
          }

          if (latest != null &&
              latest.effectiveFrom == entry.resolvedEffectiveFrom) {
            if (latest.targetReps == entry.targetReps &&
                latest.targetWeight == entry.targetWeight) {
              results.add(WorkoutSetExerciseTargetDto.fromModel(latest));
              continue;
            }
            final updated = latest.copyWith(
              targetReps: entry.targetReps,
              targetWeight: entry.targetWeight,
              updatedAt: now,
            );
            await _setExerciseTargetDao.update(updated, txn);
            if (scopeRows != null) {
              final int idx = scopeRows.indexOf(latest);
              if (idx >= 0) scopeRows[idx] = updated;
            }
            results.add(WorkoutSetExerciseTargetDto.fromModel(updated));
            continue;
          }

          if (latest != null &&
              latest.targetReps == entry.targetReps &&
              latest.targetWeight == entry.targetWeight) {
            results.add(WorkoutSetExerciseTargetDto.fromModel(latest));
            continue;
          }

          final newTarget = WorkoutSetExerciseTarget(
            workoutId: workoutId,
            workoutVersion: workout.version,
            workoutSetId: entry.setExercise.workoutSetId,
            workoutSetExerciseId: entry.setExercise.id!,
            exerciseId: entry.resolvedExerciseId,
            setNumber: entry.setNumber,
            targetReps: entry.targetReps,
            targetWeight: entry.targetWeight,
            effectiveFrom: entry.resolvedEffectiveFrom,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          );
          final int insertedId = await txn.insert(
            WorkoutSetExerciseTarget.table,
            newTarget.toMap(),
          );
          final persisted = newTarget.copyWith(id: Nullable(insertedId));
          existingByScope.putIfAbsent(scope, () => []).add(persisted);
          results.add(WorkoutSetExerciseTargetDto.fromModel(persisted));
        }

        return ok(results);
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e, st) {
      _logger.severe('Failed to upsert workout targets', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to upsert workout targets',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutTarget(
    int targetId,
  ) async {
    _logger.info('Deleting workout target $targetId');
    try {
      final bool deleted = await _setExerciseTargetDao.deleteOne(targetId);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout target not found',
          ),
        );
      }
      return ok(null);
    } catch (e, st) {
      _logger.severe('Failed to delete workout target $targetId', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete workout target',
        ),
      );
    }
  }

  Result<void, ServiceError<E>> _validateInlineTargets<E extends ErrorTypes>({
    required List<WorkoutSetExerciseTargetInput> targets,
    required int primaryExerciseId,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
    required int fallbackEffectiveFrom,
    required E invalidInputType,
  }) {
    final Set<(int, int?, int)> seenKeys = {};
    for (final target in targets) {
      if (target.setNumber != null &&
          (target.setNumber! < 1 || target.setNumber! > maxAllowedSets)) {
        return err(
          ServiceError(
            type: invalidInputType,
            description:
                'Target set number must be between 1 and $maxAllowedSets',
          ),
        );
      }
      if (target.targetReps <= 0) {
        return err(
          ServiceError(
            type: invalidInputType,
            description: 'Target reps must be greater than 0',
          ),
        );
      }
      if (target.targetWeight < 0) {
        return err(
          ServiceError(
            type: invalidInputType,
            description: 'Target weight cannot be negative',
          ),
        );
      }
      if (target.effectiveFrom != null && target.effectiveFrom! < 0) {
        return err(
          ServiceError(
            type: invalidInputType,
            description: 'Target effectiveFrom cannot be negative',
          ),
        );
      }

      final int resolvedExerciseId = target.exerciseId ?? primaryExerciseId;
      if (!allowedExerciseIds.contains(resolvedExerciseId)) {
        return err(
          ServiceError(
            type: invalidInputType,
            description:
                'Target exercise is not assigned to this workout set exercise',
          ),
        );
      }

      final int resolvedEffectiveFrom =
          target.effectiveFrom ?? fallbackEffectiveFrom;
      if (!seenKeys.add((
        resolvedExerciseId,
        target.setNumber,
        resolvedEffectiveFrom,
      ))) {
        return err(
          ServiceError(
            type: invalidInputType,
            description: 'Duplicate target entry for the same exercise, set number, and effective timestamp',
          ),
        );
      }
    }
    return ok(null);
  }

  Map<int, List<WorkoutSetExerciseTarget>> _resolveActiveTargetsBySetExercise(
    List<WorkoutSetExerciseTarget> rows, {
    Map<int, int> primaryExerciseIdBySetExerciseId = const {},
    Map<int, List<int>> optionExerciseIdsBySetExerciseId = const {},
  }) {
    final Map<int, Map<(int, int?), WorkoutSetExerciseTarget>> latestByKey = {};
    for (final row in rows) {
      final perSetExercise = latestByKey.putIfAbsent(
        row.workoutSetExerciseId,
        () => {},
      );
      final key = (row.exerciseId, row.setNumber);
      final existing = perSetExercise[key];
      if (existing == null ||
          row.effectiveFrom > existing.effectiveFrom ||
          (row.effectiveFrom == existing.effectiveFrom &&
              (row.id ?? 0) > (existing.id ?? 0))) {
        perSetExercise[key] = row;
      }
    }

    final Map<int, List<WorkoutSetExerciseTarget>> result = {};
    for (final entry in latestByKey.entries) {
      final int setExerciseId = entry.key;
      final int? primaryExerciseId =
          primaryExerciseIdBySetExerciseId[setExerciseId];
      final List<int> optionIds =
          optionExerciseIdsBySetExerciseId[setExerciseId] ?? const [];
      final Map<int, int> exerciseOrder = {
        ?primaryExerciseId: 0,
        for (int i = 0; i < optionIds.length; i++)
          optionIds[i]: optionIds[i] == primaryExerciseId ? 0 : i + 1,
      };

      final List<WorkoutSetExerciseTarget> resolved =
          entry.value.values.toList()..sort((a, b) {
            final int aOrder = exerciseOrder[a.exerciseId] ?? 1 << 20;
            final int bOrder = exerciseOrder[b.exerciseId] ?? 1 << 20;
            if (aOrder != bOrder) return aOrder.compareTo(bOrder);
            if (a.exerciseId != b.exerciseId) {
              return a.exerciseId.compareTo(b.exerciseId);
            }
            if (a.setNumber == null && b.setNumber != null) return -1;
            if (a.setNumber != null && b.setNumber == null) return 1;
            if (a.setNumber != null && b.setNumber != null) {
              return a.setNumber!.compareTo(b.setNumber!);
            }
            return (a.id ?? 0).compareTo(b.id ?? 0);
          });
      result[setExerciseId] = resolved;
    }
    return result;
  }

  Future<List<WorkoutSetExerciseTargetDto>> _insertTargetsForSetExercise({
    required List<WorkoutSetExerciseTargetInput> targets,
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required int primaryExerciseId,
    required int fallbackEffectiveFrom,
    required CreatedBy createdBy,
    required int now,
    required Transaction txn,
  }) async {
    final List<WorkoutSetExerciseTargetDto> created = [];
    for (final input in targets) {
      final target = WorkoutSetExerciseTarget(
        workoutId: workoutId,
        workoutVersion: workoutVersion,
        workoutSetId: workoutSetId,
        workoutSetExerciseId: workoutSetExerciseId,
        exerciseId: input.exerciseId ?? primaryExerciseId,
        setNumber: input.setNumber,
        targetReps: input.targetReps,
        targetWeight: input.targetWeight,
        effectiveFrom: input.effectiveFrom ?? fallbackEffectiveFrom,
        createdBy: createdBy,
        createdAt: now,
        updatedAt: now,
      );
      final int insertedId = await txn.insert(
        WorkoutSetExerciseTarget.table,
        target.toMap(),
      );
      created.add(
        WorkoutSetExerciseTargetDto.fromModel(
          target.copyWith(id: Nullable(insertedId)),
        ),
      );
    }
    return created;
  }

  Future<void> _pruneOrphanedTargets({
    required List<WorkoutSetExerciseTarget> existingTargets,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
    required Transaction txn,
  }) async {
    if (existingTargets.isEmpty) return;
    final List<int> idsToDelete = [
      for (final target in existingTargets)
        if (!allowedExerciseIds.contains(target.exerciseId) ||
            (target.setNumber != null && target.setNumber! > maxAllowedSets))
          target.id!,
    ];
    if (idsToDelete.isNotEmpty) {
      final deleted = await deleteManyInChunks(
        failureType: SingleErrorTypes.operationFailure,
        dao: _setExerciseTargetDao,
        column: WorkoutSetExerciseTargetColumns.id,
        values: idsToDelete,
        trx: txn,
      );
      if (deleted.isErr()) throw deleted.error;
    }
  }

  Future<Result<List<WorkoutCardioSetDto>, ServiceError<OperationErrorTypes>>>
  getWorkoutCardioSets(int workoutId, {int? version}) async {
    _logger.info('Getting workout cardio sets with workout id $workoutId');
    try {
      final workout = await _workoutDao.selectOne(workoutId);
      if (workout == null) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout not found',
          ),
        );
      }
      final resolvedVersion = version ?? workout.version;
      if (resolvedVersion < 1 || resolvedVersion > workout.version) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout version $resolvedVersion not found',
          ),
        );
      }

      return await _loadWorkoutCardioSets(
        workoutId,
        resolvedVersion,
        OperationErrorTypes.operationFailure,
      );
    } catch (e) {
      _logger.severe('Error getting workout cardio sets', e);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Error getting workout cardio sets: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<List<WorkoutCardioSetDto>, ServiceError<E>>>
  _loadWorkoutCardioSets<E extends ErrorTypes>(
    int workoutId,
    int resolvedVersion,
    E failureType, {
    Transaction? trx,
  }) async {
    try {
      final setQuery = WhereBuilder()
        ..and(WorkoutCardioSetColumns.workoutId.equal, workoutId)
        ..and(WorkoutCardioSetColumns.workoutVersion.equal, resolvedVersion);
      final List<WorkoutCardioSet> cardioSets = await _cardioSetDao.selectMany(
        where: setQuery.where,
        whereArgs: setQuery.args,
        orderBy: [WorkoutCardioSetColumns.position.orderAsc],
        trx: trx,
      );
      if (cardioSets.isEmpty) {
        _logger.info('No workout cardio sets found for workout id $workoutId');
        return ok([]);
      }

      final setExerciseQuery = WhereBuilder()
        ..and(WorkoutCardioSetExerciseColumns.workoutId.equal, workoutId)
        ..and(
          WorkoutCardioSetExerciseColumns.workoutVersion.equal,
          resolvedVersion,
        );
      final List<WorkoutCardioSetExercise> cardioSetExercises =
          await _cardioSetExerciseDao.selectMany(
            where: setExerciseQuery.where,
            whereArgs: setExerciseQuery.args,
            orderBy: [
              WorkoutCardioSetExerciseColumns.workoutCardioSetId.orderAsc,
              WorkoutCardioSetExerciseColumns.position.orderAsc,
            ],
            trx: trx,
          );
      return await _buildWorkoutCardioSetDtos(
        cardioSets: cardioSets,
        cardioSetExercises: cardioSetExercises,
        failureType: failureType,
        trx: trx,
      );
    } catch (error, stackTrace) {
      _logger.severe('Failed to load workout cardio sets', error, stackTrace);
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load workout cardio sets',
        ),
      );
    }
  }

  Future<Result<List<WorkoutCardioSetDto>, ServiceError<E>>>
  _buildWorkoutCardioSetDtos<E extends ErrorTypes>({
    required List<WorkoutCardioSet> cardioSets,
    required List<WorkoutCardioSetExercise> cardioSetExercises,
    required E failureType,
    Transaction? trx,
  }) async {
    try {
      if (cardioSets.isEmpty) {
        return ok(const []);
      }
      if (cardioSetExercises.isEmpty) {
        return ok(
          cardioSets.map((cs) => WorkoutCardioSetDto.fromModel(cs)).toList(),
        );
      }

      final Set<int> exerciseIds = cardioSetExercises
          .map((e) => e.exerciseId)
          .toSet();
      final exercisesResult = await selectManyInChunks(
        failureType: failureType,
        dao: _exerciseDao,
        column: ExerciseColumns.id,
        values: exerciseIds,
        trx: trx,
      );
      if (exercisesResult.isErr()) return err(exercisesResult.error);

      final exerciseMapResult = await hydrateExerciseDtoMap(
        failureType: failureType,
        exercises: exercisesResult.value,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
        trx: trx,
      );
      if (exerciseMapResult.isErr()) return err(exerciseMapResult.error);
      final Map<int, ExerciseDto> exerciseMap = exerciseMapResult.value;
      final Map<int, List<WorkoutCardioSetExercise>> setExerciseMap =
          cardioSetExercises.fold<Map<int, List<WorkoutCardioSetExercise>>>(
            {},
            (acc, se) {
              acc.putIfAbsent(se.workoutCardioSetId, () => []).add(se);
              return acc;
            },
          );

      return ok(
        cardioSets.map((cs) {
          final exercises = setExerciseMap[cs.id!]
              ?.map(
                (se) => WorkoutCardioSetExerciseDto.fromModel(
                  se,
                  exercise: exerciseMap[se.exerciseId],
                ),
              )
              .toList();
          return WorkoutCardioSetDto.fromModel(cs, exercises: exercises);
        }).toList(),
      );
    } catch (error, stackTrace) {
      _logger.severe(
        'Failed to build workout cardio set DTOs',
        error,
        stackTrace,
      );
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load workout cardio sets',
        ),
      );
    }
  }

  Result<void, ServiceError<SingleErrorTypes>> _validateCardioWorkoutSetInputs(
    List<WorkoutCardioSetUpsertInput> inputs,
  ) {
    if (inputs.isEmpty) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'At least one cardio set is required',
        ),
      );
    }

    final Set<int> seenSetIds = {};
    final Set<int> seenExerciseRowIds = {};

    for (final setInput in inputs) {
      if (setInput.id != null && !seenSetIds.add(setInput.id!)) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Duplicate cardio set IDs are not allowed',
          ),
        );
      }
      if (setInput.position < 1) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Cardio set position must be at least 1',
          ),
        );
      }
      if (setInput.rounds < 1) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Cardio set rounds must be at least 1',
          ),
        );
      }
      if (setInput.restSecs < 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Cardio set rest cannot be negative',
          ),
        );
      }
      if (setInput.exercises.isEmpty) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Each cardio set must contain at least one exercise',
          ),
        );
      }
      if (setInput.setType == CardioSetType.constant) {
        if (setInput.rounds != 1) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Constant cardio sets must have exactly 1 round',
            ),
          );
        }
        if (setInput.exercises.length != 1) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Constant cardio sets must have exactly 1 exercise',
            ),
          );
        }
      }

      for (final exerciseInput in setInput.exercises) {
        if (exerciseInput.id != null &&
            !seenExerciseRowIds.add(exerciseInput.id!)) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Duplicate cardio set exercise IDs are not allowed',
            ),
          );
        }
        if (exerciseInput.position < 1) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Cardio exercise position must be at least 1',
            ),
          );
        }
        if (exerciseInput.quantity <= 0) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Cardio exercise quantity must be greater than 0',
            ),
          );
        }
        if (exerciseInput.restSecs < 0) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Cardio exercise rest cannot be negative',
            ),
          );
        }
      }
    }
    return ok(null);
  }

  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>>
  batchUpsertCardioWorkoutSets({
    required int workoutId,
    required List<WorkoutCardioSetUpsertInput> inputs,
  }) async {
    _logger.info('Batch upserting cardio workout sets for workout $workoutId');
    final validationResult = _validateCardioWorkoutSetInputs(inputs);
    if (validationResult.isErr()) return err(validationResult.error);

    final Set<int> exerciseIds = inputs.fold(<int>{}, (acc, setInput) {
      for (final exercise in setInput.exercises) {
        acc.add(exercise.exerciseId);
      }
      return acc;
    });

    try {
      if (exerciseIds.isNotEmpty) {
        final exercisesResult = await selectManyInChunks(
          failureType: SingleErrorTypes.operationFailure,
          dao: _exerciseDao,
          column: ExerciseColumns.id,
          values: exerciseIds,
        );
        if (exercisesResult.isErr()) return err(exercisesResult.error);
        final exercises = exercisesResult.value;
        if (exercises.length != exerciseIds.length) {
          _logger.warning(
            'Not all cardio exercises found, ${exercises.length} found, ${exerciseIds.length} expected',
          );
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Not all exercises found',
            ),
          );
        }

        final bool hasNonCardio = exercises.any(
          (exercise) => exercise.type != ExerciseType.cardio,
        );
        if (hasNonCardio) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description:
                  'Only cardio exercises can be added to a cardio workout',
            ),
          );
        }
      }

      return await _cardioSetDao.startTransaction<
        Result<WorkoutDto, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final workout = await _workoutDao.selectOne(workoutId, txn);
        if (workout == null) {
          _logger.warning('Workout with id $workoutId not found');
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout not found',
            ),
          );
        }
        if (workout.editorType != EditorType.cardio) {
          _logger.warning(
            'Cannot save cardio sets for non-cardio workout $workoutId',
          );
          return err(
            const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Cannot save cardio sets for a strength workout',
            ),
          );
        }

        final int workoutRecords = await _workoutRecordDao.count(
          where: WorkoutRecordColumns.workoutId.equal,
          whereArgs: [workoutId],
          trx: txn,
        );
        final bool updateVersion = workoutRecords > 0;
        final int workoutVersion = updateVersion
            ? workout.version + 1
            : workout.version;

        final existingSetQuery = WhereBuilder()
          ..and(WorkoutCardioSetColumns.workoutId.equal, workoutId)
          ..and(WorkoutCardioSetColumns.workoutVersion.equal, workout.version);
        final List<WorkoutCardioSet> existingSets = await _cardioSetDao
            .selectMany(
              where: existingSetQuery.where,
              whereArgs: existingSetQuery.args,
              trx: txn,
            );
        final Map<int, WorkoutCardioSet> existingSetMap = {
          for (final set in existingSets) set.id!: set,
        };

        final List<WorkoutCardioSetUpsertInput> setsToCreate = [];
        final List<WorkoutCardioSetUpsertInput> setsToUpdate = [];
        for (final input in inputs) {
          if (input.id == null || updateVersion) {
            setsToCreate.add(input);
          } else if (existingSetMap.containsKey(input.id)) {
            setsToUpdate.add(input);
          } else {
            throw const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description: 'Cardio set does not belong to this workout',
            );
          }
        }

        final Set<int> idsToDelete = updateVersion
            ? <int>{}
            : existingSetMap.keys.toSet().difference(
                setsToUpdate.map((e) => e.id!).toSet(),
              );

        if (idsToDelete.isNotEmpty) {
          final exercisesDeleted = await deleteManyInChunks(
            failureType: SingleErrorTypes.operationFailure,
            dao: _cardioSetExerciseDao,
            column: WorkoutCardioSetExerciseColumns.workoutCardioSetId,
            values: idsToDelete,
            trx: txn,
          );
          if (exercisesDeleted.isErr()) throw exercisesDeleted.error;

          final setsDeleted = await deleteManyInChunks(
            failureType: SingleErrorTypes.operationFailure,
            dao: _cardioSetDao,
            column: WorkoutCardioSetColumns.id,
            values: idsToDelete,
            trx: txn,
          );
          if (setsDeleted.isErr()) throw setsDeleted.error;
        }

        final int now = DateUtilities.getNowUtcUnix();
        for (final input in setsToUpdate) {
          final existingSet = existingSetMap[input.id!]!;
          final updatedSet = existingSet.copyWith(
            position: input.position,
            setType: input.setType,
            restSecs: input.restSecs,
            rounds: input.rounds,
            updatedAt: now,
          );
          await _cardioSetDao.update(updatedSet, txn);

          final List<WorkoutCardioSetExercise> existingExercises =
              await _cardioSetExerciseDao.selectMany(
                where: WorkoutCardioSetExerciseColumns.workoutCardioSetId.equal,
                whereArgs: [existingSet.id!],
                trx: txn,
              );
          final Map<int, WorkoutCardioSetExercise> existingExerciseMap = {
            for (final exercise in existingExercises) exercise.id!: exercise,
          };

          final List<WorkoutCardioSetExerciseUpsertInput> exercisesToCreate =
              [];
          final List<WorkoutCardioSetExerciseUpsertInput> exercisesToUpdate =
              [];
          for (final exInput in input.exercises) {
            if (exInput.id == null) {
              exercisesToCreate.add(exInput);
            } else if (existingExerciseMap.containsKey(exInput.id)) {
              exercisesToUpdate.add(exInput);
            } else {
              throw const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description:
                    'Cardio set exercise does not belong to this cardio set',
              );
            }
          }

          final Set<int> exerciseIdsToDelete = existingExerciseMap.keys
              .toSet()
              .difference(exercisesToUpdate.map((e) => e.id!).toSet());
          if (exerciseIdsToDelete.isNotEmpty) {
            final deletedExercises = await deleteManyInChunks(
              failureType: SingleErrorTypes.operationFailure,
              dao: _cardioSetExerciseDao,
              column: WorkoutCardioSetExerciseColumns.id,
              values: exerciseIdsToDelete,
              trx: txn,
            );
            if (deletedExercises.isErr()) throw deletedExercises.error;
          }

          for (final exInput in exercisesToUpdate) {
            final existingExercise = existingExerciseMap[exInput.id!]!;
            final int normalizedRestSecs =
                input.setType == CardioSetType.constant ? 0 : exInput.restSecs;
            await _cardioSetExerciseDao.update(
              existingExercise.copyWith(
                position: exInput.position,
                exerciseId: exInput.exerciseId,
                restSecs: normalizedRestSecs,
                mode: exInput.mode,
                quantity: exInput.quantity,
                updatedAt: now,
              ),
              txn,
            );
          }

          if (exercisesToCreate.isNotEmpty) {
            final newExercises = exercisesToCreate
                .map(
                  (exInput) => WorkoutCardioSetExercise.create(
                    position: exInput.position,
                    workoutId: workoutId,
                    workoutVersion: workoutVersion,
                    workoutCardioSetId: existingSet.id!,
                    exerciseId: exInput.exerciseId,
                    mode: exInput.mode,
                    quantity: exInput.quantity,
                    restSecs: input.setType == CardioSetType.constant
                        ? 0
                        : exInput.restSecs,
                  ),
                )
                .toList();
            await _cardioSetExerciseDao.insertMany(newExercises, txn);
          }
        }

        for (final input in setsToCreate) {
          final cardioSet = WorkoutCardioSet.create(
            position: input.position,
            workoutId: workoutId,
            workoutVersion: workoutVersion,
            setType: input.setType,
            restSecs: input.restSecs,
            rounds: input.rounds,
          );
          final int cardioSetId = await _cardioSetDao.insert(cardioSet, txn);

          final newExercises = input.exercises
              .map(
                (exInput) => WorkoutCardioSetExercise.create(
                  position: exInput.position,
                  workoutId: workoutId,
                  workoutVersion: workoutVersion,
                  workoutCardioSetId: cardioSetId,
                  exerciseId: exInput.exerciseId,
                  mode: exInput.mode,
                  quantity: exInput.quantity,
                  restSecs: input.setType == CardioSetType.constant
                      ? 0
                      : exInput.restSecs,
                ),
              )
              .toList();
          await _cardioSetExerciseDao.insertMany(newExercises, txn);
        }

        final updatedSetQuery = WhereBuilder()
          ..and(WorkoutCardioSetColumns.workoutId.equal, workoutId)
          ..and(WorkoutCardioSetColumns.workoutVersion.equal, workoutVersion);
        final List<WorkoutCardioSet> updatedSets = await _cardioSetDao
            .selectMany(
              where: updatedSetQuery.where,
              whereArgs: updatedSetQuery.args,
              trx: txn,
            );
        final int updatedTotalSets = updatedSets.fold<int>(
          0,
          (acc, set) => acc + set.rounds,
        );

        final updatedWorkout = workout.copyWith(
          muscleGroups: const {},
          muscles: const TargetMuscles(primary: {}, secondary: {}),
          totalSets: updatedTotalSets,
          totalReps: 0,
          version: workoutVersion,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutDao.update(updatedWorkout, txn);
        final loadedSetsResult = await _loadWorkoutCardioSets(
          workoutId,
          workoutVersion,
          SingleErrorTypes.operationFailure,
          trx: txn,
        );
        if (loadedSetsResult.isErr()) throw loadedSetsResult.error;

        _logger.info(
          'Batch upserting cardio workout sets completed successfully',
        );
        return ok(
          WorkoutDto.fromModel(
            updatedWorkout,
            cardioSets: loadedSetsResult.value,
          ),
        );
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe('Error batch upserting cardio workout sets', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Error batch upserting cardio workout sets: ${e.toString()}',
        ),
      );
    }
  }
}
