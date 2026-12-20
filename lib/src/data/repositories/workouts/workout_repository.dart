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
import '../../models/sqlite/model.dart';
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
import './inputs/workout_cardio_set_upsert_input.dart';
import './inputs/workout_input.dart';
import './inputs/workout_registration_input.dart';
import './inputs/workout_set_exercise_target_upsert_input.dart';
import './inputs/workout_set_exercise_upsert_input.dart';
import './inputs/workout_set_upsert_input.dart';
import './workout_target_store.dart';

class WorkoutRepository implements Repository {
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

  static final Logger _logger = Logger('Workout Repository');
  final WorkoutTargetStore _targetStore;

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
  }) : _targetStore = WorkoutTargetStore(
         workoutDao: _workoutDao,
         setDao: _setDao,
         setExerciseDao: _setExerciseDao,
         setExerciseOptionDao: _setExerciseOptionDao,
         setExerciseTargetDao: _setExerciseTargetDao,
         logger: _logger,
       );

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
    final validationResult = _targetStore.validateInlineTargetEntries(
      entries: [
        for (final workoutInput in workouts)
          for (final setInput in workoutInput.sets)
            for (final exerciseInput in setInput.exercises)
              (
                targets: exerciseInput.targets,
                primaryExerciseId: exerciseInput.exercise.id,
                allowedExerciseIds: <int>{
                  exerciseInput.exercise.id,
                  ...exerciseInput.alternativeExercises.map((e) => e.id),
                },
                maxAllowedSets: setInput.maxSets ?? setInput.minSets,
              ),
      ],
      now: now,
      invalidInputType: OperationErrorTypes.invalidInput,
    );
    if (validationResult.isErr()) return err(validationResult.error);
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

                final targetsResult = await _targetStore
                    .insertTargetsForSetExercise(
                      targets: exerciseInput.targets,
                      workoutId: workoutId,
                      workoutVersion: workout.version,
                      workoutSetId: setId,
                      workoutSetExerciseId: setExerciseId,
                      primaryExerciseId: exerciseInput.exercise.id,
                      createdBy: createdBy,
                      now: now,
                      txn: txn,
                      failureType: OperationErrorTypes.operationFailure,
                    );
                if (targetsResult.isErr()) return err(targetsResult.error);

                final activeModels = targetsResult.value
                    .where((target) => target.effectiveFrom <= now)
                    .toList();
                final resolvedMap = _targetStore
                    .resolveActiveTargetsBySetExercise(
                      activeModels,
                      primaryExerciseIdBySetExerciseId: {
                        setExerciseId: exerciseInput.exercise.id,
                      },
                      optionExerciseIdsBySetExerciseId: {
                        setExerciseId: exerciseInput.alternativeExercises
                            .map((e) => e.id)
                            .toList(),
                      },
                    );
                final resolvedTargets =
                    resolvedMap[setExerciseId]
                        ?.map(WorkoutSetExerciseTargetDto.fromModel)
                        .toList() ??
                    const <WorkoutSetExerciseTargetDto>[];

                createdSetExercises.add(
                  WorkoutSetExerciseDto.fromModel(
                    setExercise.copyWith(id: Nullable(setExerciseId)),
                    exercise: exerciseInput.exercise,
                    options: createdOptions,
                    targets: resolvedTargets.isEmpty ? null : resolvedTargets,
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
          setExerciseTargets: cloned.activeTargets,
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
        List<WorkoutSetExerciseTarget> activeTargets,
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
        return ok((
          sets: const [],
          setExercises: const [],
          options: const [],
          activeTargets: const [],
        ));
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
          activeTargets: const [],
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

      final setExMap = <int, ({int setId, int setExId})>{
        for (int i = 0; i < sourceSetExercises.length; i++)
          sourceSetExercises[i].id!: (
            setId: clonedSetExercises[i].workoutSetId,
            setExId: newSetExIds[i],
          ),
      };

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
      List<WorkoutSetExerciseOption> clonedOptionsWithIds = const [];
      if (sourceOptions.isNotEmpty) {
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
        clonedOptionsWithIds = <WorkoutSetExerciseOption>[
          for (int i = 0; i < allClonedOptions.length; i++)
            allClonedOptions[i].copyWith(id: Nullable(newOptionIds[i])),
        ];
      }

      final int now = DateUtilities.getNowUtcUnix();
      final activeTargetsResult = await _targetStore.loadActiveVersionTargets(
        workoutId: sourceWorkoutId,
        workoutVersion: sourceVersion,
        effectiveAtOrBefore: now,
        failureType: SingleErrorTypes.operationFailure,
        trx: txn,
      );
      if (activeTargetsResult.isErr()) return err(activeTargetsResult.error);
      final futureTargetsResult = await _targetStore.loadFutureVersionTargets(
        workoutId: sourceWorkoutId,
        workoutVersion: sourceVersion,
        effectiveAfter: now,
        failureType: SingleErrorTypes.operationFailure,
        trx: txn,
      );
      if (futureTargetsResult.isErr()) return err(futureTargetsResult.error);

      final resolvedActive = _targetStore.resolveActiveTargetsBySetExercise(
        activeTargetsResult.value,
      );
      final clonedActiveTargets = <WorkoutSetExerciseTarget>[];
      for (final activeList in resolvedActive.values) {
        for (final sourceTarget in activeList) {
          final target = setExMap[sourceTarget.workoutSetExerciseId];
          if (target == null) return err(_duplicateWorkoutFailure);
          clonedActiveTargets.add(
            WorkoutSetExerciseTarget(
              workoutId: targetWorkoutId,
              workoutVersion: 1,
              workoutSetId: target.setId,
              workoutSetExerciseId: target.setExId,
              exerciseId: sourceTarget.exerciseId,
              setNumber: sourceTarget.setNumber,
              targetReps: sourceTarget.targetReps,
              targetWeight: sourceTarget.targetWeight,
              effectiveFrom: sourceTarget.effectiveFrom,
              createdBy: CreatedBy.user,
              createdAt: now,
              updatedAt: now,
            ),
          );
        }
      }

      final clonedFutureTargets = <WorkoutSetExerciseTarget>[];
      for (final sourceTarget in futureTargetsResult.value) {
        final target = setExMap[sourceTarget.workoutSetExerciseId];
        if (target == null) return err(_duplicateWorkoutFailure);
        clonedFutureTargets.add(
          WorkoutSetExerciseTarget(
            workoutId: targetWorkoutId,
            workoutVersion: 1,
            workoutSetId: target.setId,
            workoutSetExerciseId: target.setExId,
            exerciseId: sourceTarget.exerciseId,
            setNumber: sourceTarget.setNumber,
            targetReps: sourceTarget.targetReps,
            targetWeight: sourceTarget.targetWeight,
            effectiveFrom: sourceTarget.effectiveFrom,
            createdBy: CreatedBy.user,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      final allClonedTargets = <WorkoutSetExerciseTarget>[
        ...clonedActiveTargets,
        ...clonedFutureTargets,
      ];
      List<WorkoutSetExerciseTarget> clonedActiveTargetsWithIds = const [];
      if (allClonedTargets.isNotEmpty) {
        final newTargetIds = await _setExerciseTargetDao.insertManyReturningIds(
          allClonedTargets,
          txn,
        );
        clonedActiveTargetsWithIds = <WorkoutSetExerciseTarget>[
          for (int i = 0; i < clonedActiveTargets.length; i++)
            clonedActiveTargets[i].copyWith(id: Nullable(newTargetIds[i])),
        ];
      }

      return ok((
        sets: clonedSetsWithIds,
        setExercises: clonedSetExercisesWithIds,
        options: clonedOptionsWithIds,
        activeTargets: clonedActiveTargetsWithIds,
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
      final (
        setExercises,
        setExerciseOptions,
        setExerciseTargetsResult,
      ) = await (
        _setExerciseDao.selectMany(
          where: setExerciseQuery.where,
          whereArgs: setExerciseQuery.args,
          orderBy: [
            WorkoutSetExerciseColumns.workoutSetId.orderAsc,
            WorkoutSetExerciseColumns.position.orderAsc,
          ],
        ),
        _setExerciseOptionDao.selectMany(
          where: optionQuery.where,
          whereArgs: optionQuery.args,
          orderBy: [
            WorkoutSetExerciseOptionColumns.workoutSetExerciseId.orderAsc,
            WorkoutSetExerciseOptionColumns.position.orderAsc,
          ],
        ),
        _targetStore.loadActiveVersionTargets(
          workoutId: workoutId,
          workoutVersion: resolvedVersion,
          effectiveAtOrBefore: resolvedAsOf,
          failureType: failureType,
        ),
      ).wait;
      if (setExerciseTargetsResult.isErr()) {
        return err(setExerciseTargetsResult.error);
      }
      final setExerciseTargets = setExerciseTargetsResult.value;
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
          _targetStore.resolveActiveTargetsBySetExercise(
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
    Result<
      Map<int, List<WorkoutSetExerciseTargetDto>>,
      ServiceError<SingleErrorTypes>
    >
  >
  getActiveWorkoutTargets({
    required int workoutId,
    int? version,
    int? targetsAsOf,
  }) {
    _logger.info('Getting active workout targets for workout $workoutId');
    return _targetStore.getActiveWorkoutTargets(
      workoutId: workoutId,
      version: version,
      targetsAsOf: targetsAsOf,
    );
  }

  Future<
    Result<
      PaginatedDto<WorkoutSetExerciseTargetDto, WorkoutSetExerciseTarget>,
      ServiceError<SingleErrorTypes>
    >
  >
  getWorkoutSetExerciseTargetHistory({
    required int workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) {
    _logger.info(
      'Getting target history for workout set exercise $workoutSetExerciseId',
    );
    return _targetStore.getHistory(
      workoutSetExerciseId: workoutSetExerciseId,
      exerciseId: exerciseId,
      setNumber: setNumber,
      limit: limit,
      offset: offset,
    );
  }

  Future<Result<Map<int, ExerciseDto>, ServiceError<SingleErrorTypes>>>
  _loadAndValidateExercisesForBatch({
    required Set<int> exerciseIds,
    required ExerciseType expectedType,
    required String wrongTypeError,
    required int workoutId,
  }) async {
    if (exerciseIds.isEmpty) return ok(const {});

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

    if (exercises.any((e) => e.type != expectedType)) {
      _logger.warning(
        'Cannot save non-${expectedType.value} exercises in workout $workoutId',
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: wrongTypeError,
        ),
      );
    }

    return hydrateExerciseDtoMap(
      failureType: SingleErrorTypes.operationFailure,
      exercises: exercises,
      strengthExerciseDao: _strengthExerciseDao,
      cardioExerciseDao: _cardioExerciseDao,
    );
  }

  void _enqueueDeleteManyInChunks(
    Batch batch, {
    required String tableName,
    required Columns column,
    required Iterable<int> values,
  }) {
    final valueList = values is List<int>
        ? values
        : values.toList(growable: false);
    if (valueList.isEmpty) return;
    for (int i = 0; i < valueList.length; i += kMaxSqlVariables) {
      final end = i + kMaxSqlVariables > valueList.length
          ? valueList.length
          : i + kMaxSqlVariables;
      final chunk = valueList.sublist(i, end);
      batch.delete(
        tableName,
        where: column.inList(chunk.length),
        whereArgs: chunk,
      );
    }
  }

  Future<
    Result<({Workout workout, bool isNew}), ServiceError<SingleErrorTypes>>
  >
  _resolveWorkoutForBatch(
    Transaction txn, {
    required int workoutId,
    required WorkoutInput? creation,
    required bool isCardio,
    int totalSets = 0,
    int totalReps = 0,
    Set<MuscleGroup> muscleGroups = const <MuscleGroup>{},
    TargetMuscles muscles = const TargetMuscles(
      primary: <Muscle>{},
      secondary: <Muscle>{},
    ),
  }) async {
    if (creation != null) {
      final bool incompatible = isCardio
          ? creation.editorType != EditorType.cardio
          : creation.editorType == EditorType.cardio;
      if (incompatible && workoutId == 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Incompatible workout type',
          ),
        );
      }
    }

    if (creation != null && workoutId == 0) {
      final model = Workout.create(
        name: creation.name,
        difficulty: creation.difficulty,
        muscleGroups: muscleGroups,
        muscles: muscles,
        totalSets: totalSets,
        totalReps: totalReps,
        description: creation.description.value,
        isFavorite: creation.isFavorite,
        picture: creation.picture.value,
        video: creation.video.value,
        phase: creation.phase.value,
        editorType: creation.editorType,
      );
      final insertedId = await _workoutDao.insert(model, txn);
      if (insertedId <= 0) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'A workout with this name already exists',
          ),
        );
      }
      return ok((
        workout: model.copyWith(id: Nullable(insertedId)),
        isNew: true,
      ));
    }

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

    if (isCardio) {
      if (creation != null && creation.editorType != EditorType.cardio) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Incompatible workout type',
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
    } else {
      if (creation != null &&
          creation.editorType != workout.editorType &&
          !(workout.editorType == EditorType.basic &&
              creation.editorType == EditorType.advanced)) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Incompatible workout type',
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
    }

    return ok((workout: workout, isNew: false));
  }

  Future<ServiceError<SingleErrorTypes>?> _ensureUniqueWorkoutName(
    Transaction txn, {
    required String name,
    required int version,
    required int excludeId,
  }) async {
    final duplicateWhere = WhereBuilder()
      ..and(WorkoutColumns.name.equal, name)
      ..and(WorkoutColumns.version.equal, version)
      ..and(WorkoutColumns.id.notEqual, excludeId);
    final duplicateCount = await _workoutDao.count(
      where: duplicateWhere.where,
      whereArgs: duplicateWhere.args,
      trx: txn,
    );
    if (duplicateCount > 0) {
      return const ServiceError(
        type: SingleErrorTypes.invalidInput,
        description: 'A workout with this name already exists',
      );
    }
    return null;
  }

  ({
    int totalSets,
    int totalReps,
    Set<MuscleGroup> muscleGroups,
    TargetMuscles muscles,
  })
  _computeStrengthWorkoutTotals(
    List<WorkoutSetUpsertInput> inputs,
    Map<int, ExerciseDto> exerciseMap,
  ) {
    int totalSets = 0;
    int totalReps = 0;
    final muscleGroups = <MuscleGroup>{};
    final primaryMuscles = <Muscle>{};
    final secondaryMuscles = <Muscle>{};

    for (final setInput in inputs) {
      final int setMultiplier = setInput.maxSets ?? setInput.minSets;
      int perSetReps = 0;
      for (final exerciseInput in setInput.exercises) {
        perSetReps += exerciseInput.maxReps ?? exerciseInput.minReps;
        final strengthDetails = exerciseMap[exerciseInput.exerciseId]
            ?.getDetails<StrengthExerciseDetails>();
        if (strengthDetails != null) {
          muscleGroups.add(strengthDetails.muscleGroup);
          primaryMuscles.addAll(strengthDetails.muscles.primary);
          secondaryMuscles.addAll(strengthDetails.muscles.secondary);
        }
      }
      totalSets += setMultiplier;
      totalReps += setMultiplier * perSetReps;
    }

    secondaryMuscles.removeAll(primaryMuscles);
    return (
      totalSets: totalSets,
      totalReps: totalReps,
      muscleGroups: muscleGroups,
      muscles: TargetMuscles(
        primary: primaryMuscles,
        secondary: secondaryMuscles,
      ),
    );
  }

  void _collectAlternativeExerciseOptions({
    required List<WorkoutSetExerciseOption> optionModels,
    required List<int>? alternativeExerciseIds,
    required int workoutVersion,
    required int workoutId,
    required int workoutSetId,
    required int workoutSetExerciseId,
  }) {
    if (alternativeExerciseIds == null || alternativeExerciseIds.isEmpty) {
      return;
    }
    for (int j = 0; j < alternativeExerciseIds.length; j++) {
      optionModels.add(
        WorkoutSetExerciseOption.create(
          workoutVersion: workoutVersion,
          workoutId: workoutId,
          workoutSetId: workoutSetId,
          workoutSetExerciseId: workoutSetExerciseId,
          exerciseId: alternativeExerciseIds[j],
          position: j + 1,
        ),
      );
    }
  }

  Future<void> _deleteStrengthSetsBatch(
    Transaction txn,
    Set<int> setIds,
  ) async {
    if (setIds.isEmpty) return;

    final targetsDeleted = await deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setExerciseTargetDao,
      column: WorkoutSetExerciseTargetColumns.workoutSetId,
      values: setIds,
      trx: txn,
    );
    if (targetsDeleted.isErr()) throw targetsDeleted.error;

    final optionsDeleted = await deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setExerciseOptionDao,
      column: WorkoutSetExerciseOptionColumns.workoutSetId,
      values: setIds,
      trx: txn,
    );
    if (optionsDeleted.isErr()) throw optionsDeleted.error;

    final exercisesDeleted = await deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setExerciseDao,
      column: WorkoutSetExerciseColumns.workoutSetId,
      values: setIds,
      trx: txn,
    );
    if (exercisesDeleted.isErr()) throw exercisesDeleted.error;

    final setsDeleted = await deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setDao,
      column: WorkoutSetColumns.id,
      values: setIds,
      trx: txn,
    );
    if (setsDeleted.isErr()) throw setsDeleted.error;
  }

  Future<void> _createStrengthSetsBatch({
    required Transaction txn,
    required Batch writeBatch,
    required List<WorkoutSetExerciseOption> optionModels,
    required List<WorkoutSetUpsertInput> setsToCreate,
    required int workoutId,
    required int workoutVersion,
    required Map<int, List<WorkoutSetExerciseTarget>>
    carriedForwardTargetsByOldSetExerciseId,
    required int now,
  }) async {
    if (setsToCreate.isEmpty) return;

    final setModels = <WorkoutSet>[
      for (final input in setsToCreate)
        WorkoutSet.create(
          workoutVersion: workoutVersion,
          position: input.position,
          workoutId: workoutId,
          setType: input.setType,
          minSets: input.minSets,
          maxSets: input.maxSets,
          recommendedRestSecs: input.recommendedRestSecs,
          maxRestSecs: input.maxRestSecs,
          totalExercises: input.exercises.length,
          totalReps:
              (input.maxSets ?? input.minSets) *
              input.exercises.fold<int>(
                0,
                (acc, exercise) => acc + (exercise.maxReps ?? exercise.minReps),
              ),
        ),
    ];
    final setIds = await _setDao.insertManyReturningIds(setModels, txn);

    final exerciseModels = <WorkoutSetExercise>[];
    final exerciseInputs = <WorkoutSetExerciseUpsertInput>[];
    final exerciseParentSetIds = <int>[];
    final exerciseParentMaxSets = <int>[];

    for (int sIdx = 0; sIdx < setsToCreate.length; sIdx++) {
      final input = setsToCreate[sIdx];
      final setId = setIds[sIdx];
      final maxAllowedSets = input.maxSets ?? input.minSets;
      for (int eIdx = 0; eIdx < input.exercises.length; eIdx++) {
        final exInput = input.exercises[eIdx];
        exerciseModels.add(
          WorkoutSetExercise.create(
            workoutVersion: workoutVersion,
            position: exInput.position,
            workoutId: workoutId,
            workoutSetId: setId,
            exerciseId: exInput.exerciseId,
            minReps: exInput.minReps,
            maxReps: exInput.maxReps,
            toMaxReps: exInput.toMaxReps,
            difficulty: exInput.difficulty,
          ),
        );
        exerciseInputs.add(exInput);
        exerciseParentSetIds.add(setId);
        exerciseParentMaxSets.add(maxAllowedSets);
      }
    }

    final setExerciseIds = exerciseModels.isEmpty
        ? const <int>[]
        : await _setExerciseDao.insertManyReturningIds(exerciseModels, txn);

    for (int idx = 0; idx < exerciseInputs.length; idx++) {
      final exInput = exerciseInputs[idx];
      final setId = exerciseParentSetIds[idx];
      final setExerciseId = setExerciseIds[idx];

      _collectAlternativeExerciseOptions(
        optionModels: optionModels,
        alternativeExerciseIds: exInput.alternativeExerciseIds,
        workoutVersion: workoutVersion,
        workoutId: workoutId,
        workoutSetId: setId,
        workoutSetExerciseId: setExerciseId,
      );

      final inlineTargets = exInput.targets;
      if (inlineTargets != null) {
        _targetStore.enqueueInlineTargets(
          batch: writeBatch,
          targets: inlineTargets,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          workoutSetId: setId,
          workoutSetExerciseId: setExerciseId,
          primaryExerciseId: exInput.exerciseId,
          createdBy: CreatedBy.user,
          now: now,
        );
      }
      if (exInput.id != null &&
          (inlineTargets == null || exInput.replacePrimaryTargetsOnly)) {
        final previousTargets =
            carriedForwardTargetsByOldSetExerciseId[exInput.id!];
        final carryAllowedExerciseIds =
            (inlineTargets != null && exInput.replacePrimaryTargetsOnly)
            ? <int>{...?exInput.alternativeExerciseIds}
                  .difference(<int>{exInput.exerciseId})
            : <int>{exInput.exerciseId, ...?exInput.alternativeExerciseIds};
        if (previousTargets != null && carryAllowedExerciseIds.isNotEmpty) {
          _targetStore.enqueueCarryForwardTargets(
            batch: writeBatch,
            previousTargets: previousTargets,
            workoutId: workoutId,
            workoutVersion: workoutVersion,
            workoutSetId: setId,
            workoutSetExerciseId: setExerciseId,
            allowedExerciseIds: carryAllowedExerciseIds,
            maxAllowedSets: exerciseParentMaxSets[idx],
            now: now,
          );
        }
      }
    }
  }

  Future<void> _updateStrengthSetsBatch({
    required Transaction txn,
    required Batch writeBatch,
    required List<WorkoutSetExerciseOption> optionModels,
    required List<WorkoutSetUpsertInput> setsToUpdate,
    required Map<int, WorkoutSet> existingSetMap,
    required int workoutId,
    required int workoutVersion,
    required int now,
  }) async {
    if (setsToUpdate.isEmpty) return;

    final existingExercisesWhere = WhereBuilder()
      ..and(WorkoutSetExerciseColumns.workoutId.equal, workoutId)
      ..and(WorkoutSetExerciseColumns.workoutVersion.equal, workoutVersion);
    final allExistingExercises = await _setExerciseDao.selectMany(
      where: existingExercisesWhere.where,
      whereArgs: existingExercisesWhere.args,
      trx: txn,
    );
    final existingExercisesBySetId = <int, List<WorkoutSetExercise>>{};
    final existingExerciseById = <int, WorkoutSetExercise>{};
    for (final existingEx in allExistingExercises) {
      existingExercisesBySetId
          .putIfAbsent(existingEx.workoutSetId, () => [])
          .add(existingEx);
      existingExerciseById[existingEx.id!] = existingEx;
    }

    final setExerciseIdsToDelete = <int>{};
    final createExerciseModels = <WorkoutSetExercise>[];
    final createExerciseInputs = <WorkoutSetExerciseUpsertInput>[];
    final createExerciseParentSets = <WorkoutSet>[];
    final updateExercises =
        <
          ({
            WorkoutSet workoutSet,
            WorkoutSetExerciseUpsertInput input,
            WorkoutSetExercise existing,
          })
        >[];
    final exerciseIdsNeedingOptionClear = <int>[];
    final exerciseIdsNeedingFullTargetClear = <int>[];

    for (final input in setsToUpdate) {
      final workoutSet = existingSetMap[input.id!]!;
      final updatedWorkoutSet = workoutSet.copyWith(
        setType: input.setType,
        minSets: input.minSets,
        recommendedRestSecs: input.recommendedRestSecs,
        maxSets: Nullable(input.maxSets),
        maxRestSecs: Nullable(input.maxRestSecs),
        totalExercises: input.exercises.length,
        totalReps:
            (input.maxSets ?? input.minSets) *
            input.exercises.fold<int>(
              0,
              (acc, element) => acc + (element.maxReps ?? element.minReps),
            ),
        position: input.position,
        updatedAt: now,
      );
      writeBatch.update(
        WorkoutSet.table,
        updatedWorkoutSet.toMap(),
        where: WorkoutSetColumns.id.equal,
        whereArgs: [updatedWorkoutSet.id],
      );

      final existingForSet =
          existingExercisesBySetId[workoutSet.id!] ?? const [];
      final keepIds = <int>{};
      for (final exInput in input.exercises) {
        if (exInput.id == null) {
          createExerciseModels.add(
            WorkoutSetExercise.create(
              workoutVersion: workoutSet.workoutVersion,
              position: exInput.position,
              workoutId: workoutId,
              workoutSetId: workoutSet.id!,
              exerciseId: exInput.exerciseId,
              minReps: exInput.minReps,
              maxReps: exInput.maxReps,
              toMaxReps: exInput.toMaxReps,
              difficulty: exInput.difficulty,
            ),
          );
          createExerciseInputs.add(exInput);
          createExerciseParentSets.add(updatedWorkoutSet);
        } else {
          final existingEx = existingExerciseById[exInput.id!];
          if (existingEx == null) {
            throw const ServiceError(
              type: SingleErrorTypes.operationFailure,
              description: 'Set exercise not found',
            );
          }
          if (existingEx.workoutSetId != workoutSet.id) {
            throw const ServiceError(
              type: SingleErrorTypes.operationFailure,
              description: 'Set exercise does not belong to workout set',
            );
          }
          keepIds.add(exInput.id!);
          updateExercises.add((
            workoutSet: updatedWorkoutSet,
            input: exInput,
            existing: existingEx,
          ));
          exerciseIdsNeedingOptionClear.add(exInput.id!);
          if (exInput.targets != null && !exInput.replacePrimaryTargetsOnly) {
            exerciseIdsNeedingFullTargetClear.add(exInput.id!);
          }
        }
      }

      for (final existingEx in existingForSet) {
        if (!keepIds.contains(existingEx.id)) {
          setExerciseIdsToDelete.add(existingEx.id!);
        }
      }
    }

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

    if (exerciseIdsNeedingOptionClear.isNotEmpty) {
      _enqueueDeleteManyInChunks(
        writeBatch,
        tableName: WorkoutSetExerciseOption.table,
        column: WorkoutSetExerciseOptionColumns.workoutSetExerciseId,
        values: exerciseIdsNeedingOptionClear,
      );
    }

    if (exerciseIdsNeedingFullTargetClear.isNotEmpty) {
      _enqueueDeleteManyInChunks(
        writeBatch,
        tableName: WorkoutSetExerciseTarget.table,
        column: WorkoutSetExerciseTargetColumns.workoutSetExerciseId,
        values: exerciseIdsNeedingFullTargetClear,
      );
    }

    final createdExerciseIds = createExerciseModels.isEmpty
        ? const <int>[]
        : await _setExerciseDao.insertManyReturningIds(
            createExerciseModels,
            txn,
          );
    for (int idx = 0; idx < createExerciseInputs.length; idx++) {
      final exInput = createExerciseInputs[idx];
      final parentSet = createExerciseParentSets[idx];
      final setExerciseId = createdExerciseIds[idx];
      _collectAlternativeExerciseOptions(
        optionModels: optionModels,
        alternativeExerciseIds: exInput.alternativeExerciseIds,
        workoutVersion: parentSet.workoutVersion,
        workoutId: workoutId,
        workoutSetId: parentSet.id!,
        workoutSetExerciseId: setExerciseId,
      );
      if (exInput.targets != null) {
        _targetStore.enqueueInlineTargets(
          batch: writeBatch,
          targets: exInput.targets!,
          workoutId: workoutId,
          workoutVersion: parentSet.workoutVersion,
          workoutSetId: parentSet.id!,
          workoutSetExerciseId: setExerciseId,
          primaryExerciseId: exInput.exerciseId,
          createdBy: CreatedBy.user,
          now: now,
        );
      }
    }

    for (final item in updateExercises) {
      final workoutSet = item.workoutSet;
      final exInput = item.input;
      final existingEx = item.existing;
      final updatedEx = existingEx.copyWith(
        exerciseId: exInput.exerciseId,
        position: exInput.position,
        minReps: exInput.minReps,
        maxReps: Nullable(exInput.maxReps),
        toMaxReps: exInput.toMaxReps,
        difficulty: Nullable(exInput.difficulty),
        updatedAt: now,
      );
      writeBatch.update(
        WorkoutSetExercise.table,
        updatedEx.toMap(),
        where: WorkoutSetExerciseColumns.id.equal,
        whereArgs: [updatedEx.id],
      );

      _collectAlternativeExerciseOptions(
        optionModels: optionModels,
        alternativeExerciseIds: exInput.alternativeExerciseIds,
        workoutVersion: workoutSet.workoutVersion,
        workoutId: workoutId,
        workoutSetId: workoutSet.id!,
        workoutSetExerciseId: existingEx.id!,
      );

      final allowedExerciseIds = <int>{
        exInput.exerciseId,
        ...?exInput.alternativeExerciseIds,
      };
      final int maxAllowedSets = workoutSet.maxSets ?? workoutSet.minSets;
      final inlineTargets = exInput.targets;
      if (inlineTargets != null) {
        if (exInput.replacePrimaryTargetsOnly) {
          writeBatch.delete(
            WorkoutSetExerciseTarget.table,
            where:
                '${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.equal} '
                'AND ${WorkoutSetExerciseTargetColumns.exerciseId.equal}',
            whereArgs: [existingEx.id!, exInput.exerciseId],
          );
          _targetStore.enqueuePruneOrphanedTargets(
            batch: writeBatch,
            workoutSetExerciseId: existingEx.id!,
            allowedExerciseIds: allowedExerciseIds,
            maxAllowedSets: maxAllowedSets,
          );
        }
        _targetStore.enqueueInlineTargets(
          batch: writeBatch,
          targets: inlineTargets,
          workoutId: workoutId,
          workoutVersion: workoutSet.workoutVersion,
          workoutSetId: workoutSet.id!,
          workoutSetExerciseId: existingEx.id!,
          primaryExerciseId: exInput.exerciseId,
          createdBy: CreatedBy.user,
          now: now,
        );
      } else {
        _targetStore.enqueuePruneOrphanedTargets(
          batch: writeBatch,
          workoutSetExerciseId: existingEx.id!,
          allowedExerciseIds: allowedExerciseIds,
          maxAllowedSets: maxAllowedSets,
        );
      }
    }
  }

  Future<Result<int, ServiceError<SingleErrorTypes>>> batchUpsertWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<WorkoutSetUpsertInput> inputs,
  }) async {
    _logger.info('Batch upserting workout sets');
    final int now = DateUtilities.getNowUtcUnix();
    final validationResult = _targetStore.validateInlineTargetEntries(
      entries: [
        for (final setInput in inputs)
          for (final exerciseInput in setInput.exercises)
            if (exerciseInput.targets != null)
              (
                targets: exerciseInput.targets!,
                primaryExerciseId: exerciseInput.exerciseId,
                allowedExerciseIds: exerciseInput.replacePrimaryTargetsOnly
                    ? <int>{exerciseInput.exerciseId}
                    : <int>{
                        exerciseInput.exerciseId,
                        ...?exerciseInput.alternativeExerciseIds,
                      },
                maxAllowedSets: setInput.maxSets ?? setInput.minSets,
              ),
      ],
      now: now,
      invalidInputType: SingleErrorTypes.invalidInput,
    );
    if (validationResult.isErr()) return err(validationResult.error);

    final exerciseIds = <int>{};
    for (final setInput in inputs) {
      for (final exercise in setInput.exercises) {
        exerciseIds.add(exercise.exerciseId);
        if (exercise.alternativeExerciseIds != null) {
          exerciseIds.addAll(exercise.alternativeExerciseIds!);
        }
      }
    }

    try {
      final exerciseMapResult = await _loadAndValidateExercisesForBatch(
        exerciseIds: exerciseIds,
        expectedType: ExerciseType.strength,
        wrongTypeError: 'Strength workouts can only contain strength exercises',
        workoutId: workoutId,
      );
      if (exerciseMapResult.isErr()) return err(exerciseMapResult.error);
      final exerciseMap = exerciseMapResult.value;
      final precomputedTotals = (workoutId == 0 && creation != null)
          ? _computeStrengthWorkoutTotals(inputs, exerciseMap)
          : null;

      return await _setDao.startTransaction<
        Result<int, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final workoutResult = await _resolveWorkoutForBatch(
          txn,
          workoutId: workoutId,
          creation: creation,
          isCardio: false,
          totalSets: precomputedTotals?.totalSets ?? 0,
          totalReps: precomputedTotals?.totalReps ?? 0,
          muscleGroups:
              precomputedTotals?.muscleGroups ?? const <MuscleGroup>{},
          muscles:
              precomputedTotals?.muscles ??
              const TargetMuscles(primary: <Muscle>{}, secondary: <Muscle>{}),
        );
        if (workoutResult.isErr()) return err(workoutResult.error);
        final (:workout, :isNew) = workoutResult.value;
        workoutId = workout.id!;

        final bool updateVersion;
        final List<WorkoutSet> existingSets;
        if (isNew) {
          updateVersion = false;
          existingSets = const [];
        } else {
          final workoutRecords = await _workoutRecordDao.count(
            where: WorkoutRecordColumns.workoutId.equal,
            whereArgs: [workoutId],
            trx: txn,
          );
          updateVersion = workoutRecords > 0;
          final existingSetQuery = WhereBuilder()
            ..and(WorkoutSetColumns.workoutId.equal, workoutId)
            ..and(WorkoutSetColumns.workoutVersion.equal, workout.version);
          existingSets = await _setDao.selectMany(
            where: existingSetQuery.where,
            whereArgs: existingSetQuery.args,
            trx: txn,
          );
        }

        final int workoutVersion = updateVersion
            ? workout.version + 1
            : workout.version;
        if (!isNew &&
            (updateVersion ||
                (creation != null && creation.name != workout.name))) {
          final nameError = await _ensureUniqueWorkoutName(
            txn,
            name: creation?.name ?? workout.name,
            version: workoutVersion,
            excludeId: workoutId,
          );
          if (nameError != null) return err(nameError);
        }

        final existingSetMap = <int, WorkoutSet>{
          for (final set in existingSets) set.id!: set,
        };
        final setsToCreate = <WorkoutSetUpsertInput>[];
        final setsToUpdate = <WorkoutSetUpsertInput>[];
        final survivingInputs = <WorkoutSetUpsertInput>[];
        final updatedSetIds = <int>{};
        final seenSetIds = <int>{};
        final seenExerciseIds = <int>{};
        for (final input in inputs) {
          if (isNew && input.id != null) {
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description: 'New workouts cannot reference existing set IDs',
              ),
            );
          }
          if (input.id != null && !seenSetIds.add(input.id!)) {
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description: 'Duplicate set IDs are not allowed',
              ),
            );
          }
          for (final ex in input.exercises) {
            if (ex.id != null && !seenExerciseIds.add(ex.id!)) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description: 'Duplicate set exercise IDs are not allowed',
                ),
              );
            }
          }
          if (input.id == null || updateVersion) {
            setsToCreate.add(input);
            survivingInputs.add(input);
          } else if (existingSetMap.containsKey(input.id)) {
            setsToUpdate.add(input);
            survivingInputs.add(input);
            updatedSetIds.add(input.id!);
          } else {
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description: 'Workout set does not belong to this workout',
              ),
            );
          }
        }

        final idsToDelete = updateVersion
            ? const <int>{}
            : existingSetMap.keys.toSet().difference(updatedSetIds);

        final Map<int, List<WorkoutSetExerciseTarget>>
        carriedForwardTargetsByOldSetExerciseId;
        if (updateVersion) {
          final carryResult = await _targetStore.loadCarryForwardTargets(
            workoutId: workoutId,
            sourceVersion: workout.version,
            setsToCreate: setsToCreate,
            now: now,
            txn: txn,
          );
          if (carryResult.isErr()) return err(carryResult.error);
          carriedForwardTargetsByOldSetExerciseId = carryResult.value;
        } else {
          carriedForwardTargetsByOldSetExerciseId = const {};
        }

        final writeBatch = txn.batch();
        final optionModels = <WorkoutSetExerciseOption>[];
        await _deleteStrengthSetsBatch(txn, idsToDelete);

        await _createStrengthSetsBatch(
          txn: txn,
          writeBatch: writeBatch,
          optionModels: optionModels,
          setsToCreate: setsToCreate,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          carriedForwardTargetsByOldSetExerciseId:
              carriedForwardTargetsByOldSetExerciseId,
          now: now,
        );

        await _updateStrengthSetsBatch(
          txn: txn,
          writeBatch: writeBatch,
          optionModels: optionModels,
          setsToUpdate: setsToUpdate,
          existingSetMap: existingSetMap,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          now: now,
        );

        if (!isNew) {
          final totals = _computeStrengthWorkoutTotals(
            survivingInputs,
            exerciseMap,
          );
          final updatedWorkout = workout.copyWith(
            name: creation?.name,
            difficulty: creation?.difficulty,
            isFavorite: creation?.isFavorite,
            description: creation?.description,
            picture: creation?.picture,
            video: creation?.video,
            phase: creation?.phase,
            editorType: creation?.editorType,
            muscleGroups: totals.muscleGroups,
            muscles: totals.muscles,
            totalSets: totals.totalSets,
            totalReps: totals.totalReps,
            version: workoutVersion,
            updatedAt: now,
          );
          writeBatch.update(
            Workout.table,
            updatedWorkout.toMap(),
            where: WorkoutColumns.id.equal,
            whereArgs: [updatedWorkout.id],
          );
        }

        if (writeBatch.length > 0) {
          await writeBatch.commit(noResult: true);
        }

        if (optionModels.isNotEmpty) {
          try {
            await _setExerciseOptionDao.insertMany(optionModels, txn);
          } catch (error, stackTrace) {
            _logger.severe(
              'Failed to save alternative exercises',
              error,
              stackTrace,
            );
            return err(
              const ServiceError(
                type: SingleErrorTypes.operationFailure,
                description: 'Failed to save alternative exercises',
              ),
            );
          }
        }
        _logger.info('Batch upserting workout sets completed successfully');
        return ok(workoutId);
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe('Error batch upserting workout sets', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Error batch upserting workout sets',
        ),
      );
    }
  }

  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  upsertWorkoutTargets({
    required int workoutId,
    required List<WorkoutSetExerciseTargetUpsertInput> targets,
  }) {
    _logger.info('Upserting ${targets.length} targets for workout $workoutId');
    return _targetStore.upsertWorkoutTargets(
      workoutId: workoutId,
      targets: targets,
    );
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutTarget({
    required int workoutId,
    required int targetId,
  }) {
    _logger.info('Deleting workout target $targetId for workout $workoutId');
    return _targetStore.deleteWorkoutTarget(
      workoutId: workoutId,
      targetId: targetId,
    );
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

  Future<List<WorkoutCardioSetDto>> _createCardioSetsBatch({
    required Transaction txn,
    required List<WorkoutCardioSetUpsertInput> setsToCreate,
    required int workoutId,
    required int workoutVersion,
    required Map<int, ExerciseDto> exerciseMap,
  }) async {
    if (setsToCreate.isEmpty) return const [];

    final setModels = <WorkoutCardioSet>[
      for (final input in setsToCreate)
        WorkoutCardioSet.create(
          position: input.position,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          setType: input.setType,
          restSecs: input.restSecs,
          rounds: input.rounds,
        ),
    ];
    final setIds = await _cardioSetDao.insertManyReturningIds(setModels, txn);
    final hydratedSets = [
      for (int i = 0; i < setModels.length; i++)
        setModels[i].copyWith(id: Nullable(setIds[i])),
    ];

    final exerciseModels = <WorkoutCardioSetExercise>[];
    final exerciseSetIndices = <int>[];
    for (int sIdx = 0; sIdx < setsToCreate.length; sIdx++) {
      final input = setsToCreate[sIdx];
      final setId = setIds[sIdx];
      for (final exInput in input.exercises) {
        exerciseModels.add(
          WorkoutCardioSetExercise.create(
            position: exInput.position,
            workoutId: workoutId,
            workoutVersion: workoutVersion,
            workoutCardioSetId: setId,
            exerciseId: exInput.exerciseId,
            mode: exInput.mode,
            quantity: exInput.quantity,
            restSecs: input.setType == CardioSetType.constant
                ? 0
                : exInput.restSecs,
          ),
        );
        exerciseSetIndices.add(sIdx);
      }
    }

    final exerciseIds = exerciseModels.isEmpty
        ? const <int>[]
        : await _cardioSetExerciseDao.insertManyReturningIds(
            exerciseModels,
            txn,
          );
    final exercisesBySetIdx = <int, List<WorkoutCardioSetExerciseDto>>{};
    for (int i = 0; i < exerciseModels.length; i++) {
      final model = exerciseModels[i].copyWith(id: Nullable(exerciseIds[i]));
      exercisesBySetIdx
          .putIfAbsent(exerciseSetIndices[i], () => [])
          .add(
            WorkoutCardioSetExerciseDto.fromModel(
              model,
              exercise: exerciseMap[model.exerciseId],
            ),
          );
    }

    return [
      for (int sIdx = 0; sIdx < hydratedSets.length; sIdx++)
        WorkoutCardioSetDto.fromModel(
          hydratedSets[sIdx],
          exercises: (exercisesBySetIdx[sIdx] ?? [])
            ..sort((a, b) => a.position.compareTo(b.position)),
        ),
    ];
  }

  Future<List<WorkoutCardioSetDto>> _updateCardioSetsBatch({
    required Transaction txn,
    required Batch writeBatch,
    required List<WorkoutCardioSetUpsertInput> setsToUpdate,
    required Map<int, WorkoutCardioSet> existingSetMap,
    required int workoutId,
    required int workoutVersion,
    required Map<int, ExerciseDto> exerciseMap,
    required int now,
  }) async {
    if (setsToUpdate.isEmpty) return const [];

    final existingExercisesWhere = WhereBuilder()
      ..and(WorkoutCardioSetExerciseColumns.workoutId.equal, workoutId)
      ..and(
        WorkoutCardioSetExerciseColumns.workoutVersion.equal,
        workoutVersion,
      );
    final allExistingExercises = await _cardioSetExerciseDao.selectMany(
      where: existingExercisesWhere.where,
      whereArgs: existingExercisesWhere.args,
      trx: txn,
    );
    final existingExercisesBySetId = <int, List<WorkoutCardioSetExercise>>{};
    final existingExerciseById = <int, WorkoutCardioSetExercise>{};
    for (final existingEx in allExistingExercises) {
      existingExercisesBySetId
          .putIfAbsent(existingEx.workoutCardioSetId, () => [])
          .add(existingEx);
      existingExerciseById[existingEx.id!] = existingEx;
    }

    final updatedSets = <WorkoutCardioSet>[];
    final exerciseIdsToDelete = <int>{};
    final createExerciseModels = <WorkoutCardioSetExercise>[];
    final createExerciseSetIndices = <int>[];
    final exercisesBySetIdx = <int, List<WorkoutCardioSetExerciseDto>>{};

    for (int sIdx = 0; sIdx < setsToUpdate.length; sIdx++) {
      final input = setsToUpdate[sIdx];
      final existingSet = existingSetMap[input.id!]!;
      final updatedSet = existingSet.copyWith(
        position: input.position,
        setType: input.setType,
        restSecs: input.restSecs,
        rounds: input.rounds,
        updatedAt: now,
      );
      updatedSets.add(updatedSet);
      writeBatch.update(
        WorkoutCardioSet.table,
        updatedSet.toMap(),
        where: WorkoutCardioSetColumns.id.equal,
        whereArgs: [updatedSet.id],
      );

      final existingForSet =
          existingExercisesBySetId[existingSet.id!] ?? const [];
      final keepIds = <int>{};
      final dtoList = exercisesBySetIdx.putIfAbsent(sIdx, () => []);

      for (final exInput in input.exercises) {
        final int normalizedRestSecs = input.setType == CardioSetType.constant
            ? 0
            : exInput.restSecs;
        if (exInput.id == null) {
          createExerciseModels.add(
            WorkoutCardioSetExercise.create(
              position: exInput.position,
              workoutId: workoutId,
              workoutVersion: workoutVersion,
              workoutCardioSetId: existingSet.id!,
              exerciseId: exInput.exerciseId,
              mode: exInput.mode,
              quantity: exInput.quantity,
              restSecs: normalizedRestSecs,
            ),
          );
          createExerciseSetIndices.add(sIdx);
        } else {
          final existingEx = existingExerciseById[exInput.id!];
          if (existingEx == null ||
              existingEx.workoutCardioSetId != existingSet.id) {
            throw const ServiceError(
              type: SingleErrorTypes.invalidInput,
              description:
                  'Cardio set exercise does not belong to this cardio set',
            );
          }
          keepIds.add(exInput.id!);
          final updatedEx = existingEx.copyWith(
            position: exInput.position,
            exerciseId: exInput.exerciseId,
            restSecs: normalizedRestSecs,
            mode: exInput.mode,
            quantity: exInput.quantity,
            updatedAt: now,
          );
          writeBatch.update(
            WorkoutCardioSetExercise.table,
            updatedEx.toMap(),
            where: WorkoutCardioSetExerciseColumns.id.equal,
            whereArgs: [updatedEx.id],
          );
          dtoList.add(
            WorkoutCardioSetExerciseDto.fromModel(
              updatedEx,
              exercise: exerciseMap[updatedEx.exerciseId],
            ),
          );
        }
      }

      for (final existingEx in existingForSet) {
        if (!keepIds.contains(existingEx.id)) {
          exerciseIdsToDelete.add(existingEx.id!);
        }
      }
    }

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

    if (createExerciseModels.isNotEmpty) {
      final createdIds = await _cardioSetExerciseDao.insertManyReturningIds(
        createExerciseModels,
        txn,
      );
      for (int i = 0; i < createExerciseModels.length; i++) {
        final model = createExerciseModels[i].copyWith(
          id: Nullable(createdIds[i]),
        );
        exercisesBySetIdx[createExerciseSetIndices[i]]!.add(
          WorkoutCardioSetExerciseDto.fromModel(
            model,
            exercise: exerciseMap[model.exerciseId],
          ),
        );
      }
    }

    return [
      for (int sIdx = 0; sIdx < updatedSets.length; sIdx++)
        WorkoutCardioSetDto.fromModel(
          updatedSets[sIdx],
          exercises: (exercisesBySetIdx[sIdx] ?? [])
            ..sort((a, b) => a.position.compareTo(b.position)),
        ),
    ];
  }

  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>>
  batchUpsertCardioWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<WorkoutCardioSetUpsertInput> inputs,
  }) async {
    _logger.info('Batch upserting cardio workout sets for workout $workoutId');
    final validationResult = _validateCardioWorkoutSetInputs(inputs);
    if (validationResult.isErr()) return err(validationResult.error);

    final exerciseIds = <int>{};
    for (final setInput in inputs) {
      for (final exercise in setInput.exercises) {
        exerciseIds.add(exercise.exerciseId);
      }
    }

    try {
      final exerciseMapResult = await _loadAndValidateExercisesForBatch(
        exerciseIds: exerciseIds,
        expectedType: ExerciseType.cardio,
        wrongTypeError:
            'Only cardio exercises can be added to a cardio workout',
        workoutId: workoutId,
      );
      if (exerciseMapResult.isErr()) return err(exerciseMapResult.error);
      final exerciseMap = exerciseMapResult.value;
      final int updatedTotalSets = inputs.fold<int>(
        0,
        (acc, set) => acc + set.rounds,
      );

      return await _cardioSetDao.startTransaction<
        Result<WorkoutDto, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final workoutResult = await _resolveWorkoutForBatch(
          txn,
          workoutId: workoutId,
          creation: creation,
          isCardio: true,
          totalSets: (workoutId == 0 && creation != null)
              ? updatedTotalSets
              : 0,
        );
        if (workoutResult.isErr()) return err(workoutResult.error);
        final (:workout, :isNew) = workoutResult.value;
        workoutId = workout.id!;

        final bool updateVersion;
        final List<WorkoutCardioSet> existingSets;
        if (isNew) {
          updateVersion = false;
          existingSets = const [];
        } else {
          final int workoutRecords = await _workoutRecordDao.count(
            where: WorkoutRecordColumns.workoutId.equal,
            whereArgs: [workoutId],
            trx: txn,
          );
          updateVersion = workoutRecords > 0;
          final existingSetQuery = WhereBuilder()
            ..and(WorkoutCardioSetColumns.workoutId.equal, workoutId)
            ..and(
              WorkoutCardioSetColumns.workoutVersion.equal,
              workout.version,
            );
          existingSets = await _cardioSetDao.selectMany(
            where: existingSetQuery.where,
            whereArgs: existingSetQuery.args,
            trx: txn,
          );
        }

        final int workoutVersion = updateVersion
            ? workout.version + 1
            : workout.version;
        if (!isNew &&
            (updateVersion ||
                (creation != null && creation.name != workout.name))) {
          final nameError = await _ensureUniqueWorkoutName(
            txn,
            name: creation?.name ?? workout.name,
            version: workoutVersion,
            excludeId: workoutId,
          );
          if (nameError != null) return err(nameError);
        }

        final Map<int, WorkoutCardioSet> existingSetMap = {
          for (final set in existingSets) set.id!: set,
        };
        final setsToCreate = <WorkoutCardioSetUpsertInput>[];
        final setsToUpdate = <WorkoutCardioSetUpsertInput>[];
        final updatedSetIds = <int>{};
        for (final input in inputs) {
          if (input.id == null || updateVersion) {
            setsToCreate.add(input);
          } else if (existingSetMap.containsKey(input.id)) {
            setsToUpdate.add(input);
            updatedSetIds.add(input.id!);
          } else {
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description: 'Cardio set does not belong to this workout',
              ),
            );
          }
        }

        final idsToDelete = updateVersion
            ? const <int>{}
            : existingSetMap.keys.toSet().difference(updatedSetIds);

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
        final writeBatch = txn.batch();
        final updatedDtos = await _updateCardioSetsBatch(
          txn: txn,
          writeBatch: writeBatch,
          setsToUpdate: setsToUpdate,
          existingSetMap: existingSetMap,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          exerciseMap: exerciseMap,
          now: now,
        );

        final createdDtos = await _createCardioSetsBatch(
          txn: txn,
          setsToCreate: setsToCreate,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          exerciseMap: exerciseMap,
        );

        final allCardioSetDtos = [...updatedDtos, ...createdDtos]
          ..sort((a, b) => a.position.compareTo(b.position));

        final Workout updatedWorkout;
        if (isNew) {
          updatedWorkout = workout;
        } else {
          updatedWorkout = workout.copyWith(
            name: creation?.name,
            difficulty: creation?.difficulty,
            isFavorite: creation?.isFavorite,
            description: creation?.description,
            picture: creation?.picture,
            video: creation?.video,
            phase: creation?.phase,
            editorType: creation?.editorType,
            muscleGroups: const {},
            muscles: const TargetMuscles(primary: {}, secondary: {}),
            totalSets: updatedTotalSets,
            totalReps: 0,
            version: workoutVersion,
            updatedAt: now,
          );
          writeBatch.update(
            Workout.table,
            updatedWorkout.toMap(),
            where: WorkoutColumns.id.equal,
            whereArgs: [updatedWorkout.id],
          );
        }

        if (writeBatch.length > 0) {
          await writeBatch.commit(noResult: true);
        }

        _logger.info(
          'Batch upserting cardio workout sets completed successfully',
        );
        return ok(
          WorkoutDto.fromModel(updatedWorkout, cardioSets: allCardioSetDtos),
        );
      });
    } on ServiceError<SingleErrorTypes> catch (error) {
      return err(error);
    } catch (e) {
      _logger.severe('Error batch upserting cardio workout sets', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Error batch upserting cardio workout sets',
        ),
      );
    }
  }
}
