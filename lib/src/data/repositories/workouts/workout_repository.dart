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

import 'dart:typed_data';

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
import '../../services/sqlite/editor_draft_dao.dart';
import '../../services/storage/local_file_storage_service.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/isolate_mapper.dart';
import '../../utils/exercise_details.dart';
import '../../utils/json_data.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/picture_file_manager.dart';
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
import './inputs/workout_set_upsert_input.dart';
import './workout_batch_upsert_store.dart';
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
  final PictureFileManager _pictureFileManager;
  final EditorDraftDao _editorDraftDao;
  late final WorkoutBatchUpsertStore _batchUpsertStore =
      WorkoutBatchUpsertStore(
        workoutDao: _workoutDao,
        setDao: _setDao,
        setExerciseDao: _setExerciseDao,
        setExerciseOptionDao: _setExerciseOptionDao,
        setExerciseTargetDao: _setExerciseTargetDao,
        cardioSetDao: _cardioSetDao,
        cardioSetExerciseDao: _cardioSetExerciseDao,
        exerciseDao: _exerciseDao,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
        workoutRecordDao: _workoutRecordDao,
        targetStore: _targetStore,
        logger: _logger,
      );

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
    EditorDraftDao? editorDraftDao,
    LocalFileStorageService? localFileStorageService,
  }) : _editorDraftDao =
           editorDraftDao ?? EditorDraftDao(_workoutDao.databaseHelper),
       _targetStore = WorkoutTargetStore(
         workoutDao: _workoutDao,
         setDao: _setDao,
         setExerciseDao: _setExerciseDao,
         setExerciseOptionDao: _setExerciseOptionDao,
         setExerciseTargetDao: _setExerciseTargetDao,
         logger: _logger,
       ),
       _pictureFileManager = PictureFileManager(
         databaseHelper: _workoutDao.databaseHelper,
         storageService: localFileStorageService,
       );

  Future<Result<String, ServiceError<OperationErrorTypes>>> savePictureBytes(
    Uint8List bytes, {
    required String prefix,
  }) async {
    try {
      return ok(
        await _pictureFileManager.saveUploadedBytes(bytes, prefix: prefix),
      );
    } catch (e, st) {
      _logger.warning('Failed to save picture for prefix=$prefix', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to save picture',
        ),
      );
    }
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  deletePictureIfUnreferenced(String? uri) =>
      _pictureFileManager.deleteIfUnreferencedResult(uri);

  factory WorkoutRepository.create([
    DatabaseHelper? databaseHelper,
    LocalFileStorageService? localFileStorageService,
  ]) {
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
      localFileStorageService: localFileStorageService,
    );
  }

  Future<Result<PaginatedDto<WorkoutDto>, ServiceError<OperationErrorTypes>>>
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
    final pageRequestResult = validatePageRequest(
      limit: limit,
      offset: offset,
      invalidInputType: OperationErrorTypes.invalidInput,
    );
    if (pageRequestResult.isErr()) return err(pageRequestResult.error);
    final WhereBuilder query = WhereBuilder();

    final trimmedName = name?.trim();
    if (trimmedName != null && trimmedName.isNotEmpty) {
      query.and(WorkoutColumns.name.like, '%$trimmedName%');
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
        pagination: pageRequestResult.value,
        where: query.where,
        whereArgs: query.args,
        orderBy: [WorkoutColumns.name.orderCaseInsensitiveAsc],
        isolateDecodeThreshold: kJsonModelIsolateThreshold,
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (workouts, total) = pageResult.value;
      _logger.info('Got ${workouts.length} workouts');
      return ok(
        PaginatedDto.mapData<WorkoutDto, Workout>(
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

    final trimmedName = name.trim();
    if (trimmedName.isNotEmpty) {
      query.and(WorkoutColumns.name.like, '%$trimmedName%');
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
        isolateDecodeThreshold: kJsonModelIsolateThreshold,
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
        final cardioSetsResult = await _batchUpsertStore.loadWorkoutCardioSets(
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

  Future<Result<Map<String, WorkoutDto>, ServiceError<OperationErrorTypes>>>
  getWorkoutsByNames(Set<String> names, {Transaction? transaction}) async {
    if (names.isEmpty) return ok(const {});
    try {
      final result = await selectManyInChunks(
        failureType: OperationErrorTypes.operationFailure,
        dao: _workoutDao,
        column: WorkoutColumns.name,
        values: names,
        orderBy: [WorkoutColumns.version.orderAsc, WorkoutColumns.id.orderAsc],
        trx: transaction,
      );
      if (result.isErr()) return err(result.error);
      return ok({
        for (final workout in result.value)
          workout.name: WorkoutDto.fromModel(workout),
      });
    } catch (e, st) {
      _logger.severe('Failed to load workouts by names', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to load workouts',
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
          if (workouts.isEmpty) return ok(const []);

          final workoutModels = <Workout>[];
          final strengthSetTotals =
              <int, List<({int totalExercises, int totalReps})>>{};

          for (var wIdx = 0; wIdx < workouts.length; wIdx++) {
            final workoutInput = workouts[wIdx];
            if (workoutInput.editorType == EditorType.cardio) {
              if (workoutInput.cardioSets.isEmpty) {
                return err(
                  const ServiceError(
                    type: OperationErrorTypes.invalidInput,
                    description:
                        'Cardio workouts must contain at least one set',
                  ),
                );
              }
              for (final cardioSet in workoutInput.cardioSets) {
                if (cardioSet.rounds < 1 ||
                    cardioSet.restSecs < 0 ||
                    cardioSet.exercises.isEmpty) {
                  return err(
                    const ServiceError(
                      type: OperationErrorTypes.invalidInput,
                      description: 'Invalid cardio set configuration',
                    ),
                  );
                }
                if (cardioSet.setType == CardioSetType.constant &&
                    (cardioSet.rounds != 1 ||
                        cardioSet.exercises.length != 1)) {
                  return err(
                    const ServiceError(
                      type: OperationErrorTypes.invalidInput,
                      description: 'Constant cardio sets must have 1 round and 1 exercise',
                    ),
                  );
                }
                for (final ex in cardioSet.exercises) {
                  if (ex.quantity <= 0 ||
                      ex.restSecs < 0 ||
                      ex.exercise.type != ExerciseType.cardio) {
                    return err(
                      const ServiceError(
                        type: OperationErrorTypes.invalidInput,
                        description: 'Invalid cardio exercise configuration',
                      ),
                    );
                  }
                }
              }
              final totalSets = workoutInput.cardioSets.fold<int>(
                0,
                (acc, s) => acc + s.rounds,
              );
              workoutModels.add(
                Workout.create(
                  name: workoutInput.name,
                  description: workoutInput.description,
                  picture: workoutInput.picture,
                  video: workoutInput.video,
                  difficulty: workoutInput.difficulty,
                  phase: workoutInput.phase,
                  muscleGroups: const {},
                  muscles: const TargetMuscles(primary: {}, secondary: {}),
                  editorType: EditorType.cardio,
                  createdBy: createdBy,
                  totalSets: totalSets,
                  totalReps: 0,
                ),
              );
              continue;
            }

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

            strengthSetTotals[wIdx] = setTotals;
            workoutModels.add(
              Workout.create(
                name: workoutInput.name,
                description: workoutInput.description,
                picture: workoutInput.picture,
                video: workoutInput.video,
                difficulty: workoutInput.difficulty,
                phase: workoutInput.phase,
                muscleGroups: muscleGroups,
                muscles: muscles,
                editorType: workoutInput.editorType,
                createdBy: createdBy,
                totalSets: totalSets,
                totalReps: totalReps,
              ),
            );
          }

          final workoutIds = await _workoutDao.insertManyReturningIds(
            workoutModels,
            txn,
          );

          // Batch cardio child rows level-by-level.
          final cardioSetModels = <WorkoutCardioSet>[];
          final cardioSetRanges = <int, ({int start, int length})>{};
          for (var wIdx = 0; wIdx < workouts.length; wIdx++) {
            final workoutInput = workouts[wIdx];
            if (workoutInput.editorType != EditorType.cardio) continue;
            final start = cardioSetModels.length;
            final workoutId = workoutIds[wIdx];
            final workoutVersion = workoutModels[wIdx].version;
            for (var i = 0; i < workoutInput.cardioSets.length; i++) {
              final setInput = workoutInput.cardioSets[i];
              cardioSetModels.add(
                WorkoutCardioSet.create(
                  position: i + 1,
                  workoutId: workoutId,
                  workoutVersion: workoutVersion,
                  setType: setInput.setType,
                  restSecs: setInput.restSecs,
                  rounds: setInput.rounds,
                  createdBy: createdBy,
                ),
              );
            }
            cardioSetRanges[wIdx] = (
              start: start,
              length: cardioSetModels.length - start,
            );
          }

          final cardioSetIds = cardioSetModels.isNotEmpty
              ? await _cardioSetDao.insertManyReturningIds(cardioSetModels, txn)
              : const <int>[];

          final cardioExModels = <WorkoutCardioSetExercise>[];
          final cardioExRanges = <({int start, int length})>[];
          var flatCardioSetIdx = 0;
          for (var wIdx = 0; wIdx < workouts.length; wIdx++) {
            final workoutInput = workouts[wIdx];
            if (workoutInput.editorType != EditorType.cardio) continue;
            final workoutId = workoutIds[wIdx];
            final workoutVersion = workoutModels[wIdx].version;
            for (var i = 0; i < workoutInput.cardioSets.length; i++) {
              final setInput = workoutInput.cardioSets[i];
              final cardioSetId = cardioSetIds[flatCardioSetIdx++];
              final start = cardioExModels.length;
              for (var j = 0; j < setInput.exercises.length; j++) {
                final exInput = setInput.exercises[j];
                cardioExModels.add(
                  WorkoutCardioSetExercise.create(
                    position: j + 1,
                    workoutId: workoutId,
                    workoutVersion: workoutVersion,
                    workoutCardioSetId: cardioSetId,
                    exerciseId: exInput.exercise.id,
                    mode: exInput.mode,
                    quantity: exInput.quantity,
                    restSecs: setInput.setType == CardioSetType.constant
                        ? 0
                        : exInput.restSecs,
                    createdBy: createdBy,
                  ),
                );
              }
              cardioExRanges.add((
                start: start,
                length: cardioExModels.length - start,
              ));
            }
          }

          final cardioExIds = cardioExModels.isNotEmpty
              ? await _cardioSetExerciseDao.insertManyReturningIds(
                  cardioExModels,
                  txn,
                )
              : const <int>[];

          // Batch strength child rows level-by-level.
          final setModels = <WorkoutSet>[];
          final setRanges = <int, ({int start, int length})>{};
          for (var wIdx = 0; wIdx < workouts.length; wIdx++) {
            final workoutInput = workouts[wIdx];
            if (workoutInput.editorType == EditorType.cardio) continue;
            final start = setModels.length;
            final workoutId = workoutIds[wIdx];
            final workoutVersion = workoutModels[wIdx].version;
            final setTotals = strengthSetTotals[wIdx]!;
            for (var i = 0; i < workoutInput.sets.length; i++) {
              final setInput = workoutInput.sets[i];
              final setMetric = setTotals[i];
              setModels.add(
                WorkoutSet.create(
                  workoutVersion: workoutVersion,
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
                ),
              );
            }
            setRanges[wIdx] = (start: start, length: setModels.length - start);
          }

          final setIds = setModels.isNotEmpty
              ? await _setDao.insertManyReturningIds(setModels, txn)
              : const <int>[];

          final setExModels = <WorkoutSetExercise>[];
          final setExRanges = <({int start, int length})>[];
          var flatSetIdx = 0;
          for (var wIdx = 0; wIdx < workouts.length; wIdx++) {
            final workoutInput = workouts[wIdx];
            if (workoutInput.editorType == EditorType.cardio) continue;
            final workoutId = workoutIds[wIdx];
            final workoutVersion = workoutModels[wIdx].version;
            for (var i = 0; i < workoutInput.sets.length; i++) {
              final setInput = workoutInput.sets[i];
              final setId = setIds[flatSetIdx++];
              final start = setExModels.length;
              for (var j = 0; j < setInput.exercises.length; j++) {
                final exerciseInput = setInput.exercises[j];
                setExModels.add(
                  WorkoutSetExercise.create(
                    workoutVersion: workoutVersion,
                    position: j + 1,
                    workoutId: workoutId,
                    workoutSetId: setId,
                    exerciseId: exerciseInput.exercise.id,
                    minReps: exerciseInput.minReps,
                    maxReps: exerciseInput.maxReps,
                    difficulty: exerciseInput.difficulty,
                    createdBy: createdBy,
                  ),
                );
              }
              setExRanges.add((
                start: start,
                length: setExModels.length - start,
              ));
            }
          }

          final setExIds = setExModels.isNotEmpty
              ? await _setExerciseDao.insertManyReturningIds(setExModels, txn)
              : const <int>[];

          final optionModels = <WorkoutSetExerciseOption>[];
          final optionRanges = <({int start, int length})>[];
          final targetResultsByFlatExIdx =
              <int, List<WorkoutSetExerciseTargetDto>>{};
          flatSetIdx = 0;
          var flatExIdx = 0;
          for (var wIdx = 0; wIdx < workouts.length; wIdx++) {
            final workoutInput = workouts[wIdx];
            if (workoutInput.editorType == EditorType.cardio) continue;
            final workoutId = workoutIds[wIdx];
            final workoutVersion = workoutModels[wIdx].version;
            for (var i = 0; i < workoutInput.sets.length; i++) {
              final setInput = workoutInput.sets[i];
              final setId = setIds[flatSetIdx++];
              for (var j = 0; j < setInput.exercises.length; j++) {
                final exerciseInput = setInput.exercises[j];
                final currentFlatExIdx = flatExIdx++;
                final setExerciseId = setExIds[currentFlatExIdx];
                final start = optionModels.length;
                for (
                  var k = 0;
                  k < exerciseInput.alternativeExercises.length;
                  k++
                ) {
                  optionModels.add(
                    WorkoutSetExerciseOption.create(
                      workoutVersion: workoutVersion,
                      workoutId: workoutId,
                      workoutSetId: setId,
                      workoutSetExerciseId: setExerciseId,
                      exerciseId: exerciseInput.alternativeExercises[k].id,
                      position: k + 1,
                      createdBy: createdBy,
                    ),
                  );
                }
                optionRanges.add((
                  start: start,
                  length: optionModels.length - start,
                ));

                if (exerciseInput.targets.isNotEmpty) {
                  final targetsResult = await _targetStore
                      .insertTargetsForSetExercise(
                        targets: exerciseInput.targets,
                        workoutId: workoutId,
                        workoutVersion: workoutVersion,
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
                  final resolved = resolvedMap[setExerciseId]
                      ?.map(WorkoutSetExerciseTargetDto.fromModel)
                      .toList();
                  if (resolved != null && resolved.isNotEmpty) {
                    targetResultsByFlatExIdx[currentFlatExIdx] = resolved;
                  }
                }
              }
            }
          }

          final optionIds = optionModels.isNotEmpty
              ? await _setExerciseOptionDao.insertManyReturningIds(
                  optionModels,
                  txn,
                )
              : const <int>[];

          // Reconstruct DTOs in original input order.
          final createdWorkouts = <WorkoutDto>[];
          flatCardioSetIdx = 0;
          flatSetIdx = 0;
          flatExIdx = 0;
          for (var wIdx = 0; wIdx < workouts.length; wIdx++) {
            final workoutInput = workouts[wIdx];
            final workout = workoutModels[wIdx].copyWith(
              id: Nullable(workoutIds[wIdx]),
            );
            if (workoutInput.editorType == EditorType.cardio) {
              final sRange = cardioSetRanges[wIdx]!;
              final createdCardioSets = <WorkoutCardioSetDto>[];
              for (var i = 0; i < workoutInput.cardioSets.length; i++) {
                final setInput = workoutInput.cardioSets[i];
                final gSetIdx = sRange.start + i;
                final eRange = cardioExRanges[flatCardioSetIdx++];
                createdCardioSets.add(
                  WorkoutCardioSetDto.fromModel(
                    cardioSetModels[gSetIdx].copyWith(
                      id: Nullable(cardioSetIds[gSetIdx]),
                    ),
                    exercises: [
                      for (var j = 0; j < setInput.exercises.length; j++)
                        WorkoutCardioSetExerciseDto.fromModel(
                          cardioExModels[eRange.start + j].copyWith(
                            id: Nullable(cardioExIds[eRange.start + j]),
                          ),
                          exercise: setInput.exercises[j].exercise,
                        ),
                    ],
                  ),
                );
              }
              createdWorkouts.add(
                WorkoutDto.fromModel(workout, cardioSets: createdCardioSets),
              );
              continue;
            }

            final sRange = setRanges[wIdx]!;
            final createdSets = <WorkoutSetDto>[];
            for (var i = 0; i < workoutInput.sets.length; i++) {
              final setInput = workoutInput.sets[i];
              final gSetIdx = sRange.start + i;
              final eRange = setExRanges[flatSetIdx++];
              final createdSetExercises = <WorkoutSetExerciseDto>[];
              for (var j = 0; j < setInput.exercises.length; j++) {
                final exInput = setInput.exercises[j];
                final currentFlatExIdx = flatExIdx++;
                final gExIdx = eRange.start + j;
                final oRange = optionRanges[currentFlatExIdx];
                final createdOptions = <WorkoutSetExerciseOptionDto>[
                  for (var k = 0; k < exInput.alternativeExercises.length; k++)
                    WorkoutSetExerciseOptionDto.fromModel(
                      optionModels[oRange.start + k].copyWith(
                        id: Nullable(optionIds[oRange.start + k]),
                      ),
                      exercise: exInput.alternativeExercises[k],
                    ),
                ];
                createdSetExercises.add(
                  WorkoutSetExerciseDto.fromModel(
                    setExModels[gExIdx].copyWith(
                      id: Nullable(setExIds[gExIdx]),
                    ),
                    exercise: exInput.exercise,
                    options: createdOptions,
                    targets: targetResultsByFlatExIdx[currentFlatExIdx],
                  ),
                );
              }
              createdSets.add(
                WorkoutSetDto.fromModel(
                  setModels[gSetIdx].copyWith(id: Nullable(setIds[gSetIdx])),
                  exercises: createdSetExercises,
                ),
              );
            }
            createdWorkouts.add(
              WorkoutDto.fromModel(workout, sets: createdSets),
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

      return await runInTransactionOrSavepoint(
        dao: _workoutDao,
        savepoint: 'mft_create_workouts',
        transaction: transaction,
        action: create,
      );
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
      await _pictureFileManager.cleanupReplacedOrDeleted(
        workout.picture,
        newPicture: updatedWorkout.picture,
      );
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
    final txResult =
        await runResultTransaction<
          ({PictureData? picture, String? draftPayload}),
          SingleErrorTypes
        >(
          dao: _workoutDao,
          logger: _logger,
          failureType: SingleErrorTypes.operationFailure,
          failureDescription: 'Failed to delete workout',
          logMessage: 'Failed to delete workout with id $id',
          action: (txn) async {
            final existing = await _workoutDao.selectOne(id, txn);
            final bool deleted = await _workoutDao.deleteOne(id, txn);
            if (!deleted) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Workout not found',
                ),
              );
            }
            final deletedDraftPayload = await _editorDraftDao
                .deleteReturningPayload('workout:$id', txn);
            return ok((
              picture: existing?.picture,
              draftPayload: deletedDraftPayload,
            ));
          },
        );
    if (txResult.isErr()) return err(txResult.error);

    await _pictureFileManager.cleanupReplacedOrDeleted(txResult.value.picture);
    await _pictureFileManager.cleanupDraftPayloadPictures(
      txResult.value.draftPayload,
      alreadyCleanedPicture: txResult.value.picture,
    );
    _logger.info('Deleted workout with id $id');
    return ok(null);
  }

  static const _duplicateWorkoutFailure = ServiceError(
    type: SingleErrorTypes.operationFailure,
    description: 'Failed to duplicate workout',
  );

  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>> duplicateWorkout(
    int id, {
    String? name,
    bool hydrateDetails = true,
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
          if (!hydrateDetails && DatabaseHelper().supportsWindowFunctions) {
            final sqlResult = await _duplicateCardioSetsSql(
              sourceWorkoutId: id,
              sourceVersion: source.version,
              targetWorkoutId: newWorkoutId,
              workout: createdWorkoutModel,
              txn: txn,
            );
            if (sqlResult.isErr()) return err(sqlResult.error);
            final persistResult = await _persistSummaryIfChanged(
              createdWorkoutModel,
              sqlResult.value,
              txn,
            );
            if (persistResult.isErr()) return err(persistResult.error);
            return ok(WorkoutDto.fromModel(persistResult.value));
          }

          final cloneResult = await _duplicateCardioSets(
            sourceWorkoutId: id,
            sourceVersion: source.version,
            targetWorkoutId: newWorkoutId,
            hydrateDetails: hydrateDetails,
            txn: txn,
          );
          if (cloneResult.isErr()) return err(cloneResult.error);

          final cloned = cloneResult.value;
          if (!hydrateDetails) {
            final summarizedWorkout = _applyCardioSummaryFromRounds(
              createdWorkoutModel,
              cloned.sets.fold<int>(0, (total, set) => total + set.rounds),
            );
            final persistResult = await _persistSummaryIfChanged(
              createdWorkoutModel,
              summarizedWorkout,
              txn,
            );
            if (persistResult.isErr()) return err(persistResult.error);
            return ok(WorkoutDto.fromModel(persistResult.value));
          }

          final cardioSetDtosResult = await _batchUpsertStore
              .buildWorkoutCardioSetDtos(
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
          final persistResult = await _persistSummaryIfChanged(
            createdWorkoutModel,
            summarizedWorkout,
            txn,
          );
          if (persistResult.isErr()) return err(persistResult.error);

          return ok(
            WorkoutDto.fromModel(persistResult.value, cardioSets: cardioSets),
          );
        }

        if (!hydrateDetails && DatabaseHelper().supportsWindowFunctions) {
          final sqlResult = await _duplicateStrengthSetsSql(
            sourceWorkoutId: id,
            sourceVersion: source.version,
            targetWorkoutId: newWorkoutId,
            workout: createdWorkoutModel,
            txn: txn,
          );
          if (sqlResult.isErr()) return err(sqlResult.error);
          final persistResult = await _persistSummaryIfChanged(
            createdWorkoutModel,
            sqlResult.value,
            txn,
          );
          if (persistResult.isErr()) return err(persistResult.error);
          return ok(WorkoutDto.fromModel(persistResult.value));
        }

        final cloneResult = await _duplicateStrengthSets(
          sourceWorkoutId: id,
          sourceVersion: source.version,
          targetWorkoutId: newWorkoutId,
          hydrateDetails: hydrateDetails,
          txn: txn,
        );
        if (cloneResult.isErr()) return err(cloneResult.error);

        final cloned = cloneResult.value;
        if (!hydrateDetails) {
          final summaryResult = await _applyStrengthSummaryFromModels(
            createdWorkoutModel,
            sets: cloned.sets,
            setExercises: cloned.setExercises,
            txn: txn,
          );
          if (summaryResult.isErr()) return err(summaryResult.error);
          final persistResult = await _persistSummaryIfChanged(
            createdWorkoutModel,
            summaryResult.value,
            txn,
          );
          if (persistResult.isErr()) return err(persistResult.error);
          return ok(WorkoutDto.fromModel(persistResult.value));
        }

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
        final persistResult = await _persistSummaryIfChanged(
          createdWorkoutModel,
          summarizedWorkout,
          txn,
        );
        if (persistResult.isErr()) return err(persistResult.error);

        return ok(WorkoutDto.fromModel(persistResult.value, sets: sets));
      });
    } catch (e, stackTrace) {
      _logger.severe('Failed to duplicate workout with id $id', e, stackTrace);
      return err(_duplicateWorkoutFailure);
    }
  }

  Future<Result<Workout, ServiceError<SingleErrorTypes>>>
  _persistSummaryIfChanged(
    Workout original,
    Workout summarized,
    Transaction txn,
  ) async {
    if (summarized == original) return ok(summarized);
    try {
      final updated = await _workoutDao.update(summarized, txn);
      return updated ? ok(summarized) : err(_duplicateWorkoutFailure);
    } catch (e, stackTrace) {
      _logger.severe(_duplicateWorkoutFailure.description, e, stackTrace);
      return err(_duplicateWorkoutFailure);
    }
  }

  Future<int> _queryCount(
    Transaction txn,
    String sql,
    List<Object?> args,
  ) async {
    final rows = await txn.rawQuery(sql, args);
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  Future<Result<Workout, ServiceError<SingleErrorTypes>>>
  _duplicateCardioSetsSql({
    required int sourceWorkoutId,
    required int sourceVersion,
    required int targetWorkoutId,
    required Workout workout,
    required Transaction txn,
  }) async {
    try {
      final now = DateUtilities.getNowUtcUnix();
      final byUser = CreatedBy.user.value;
      const s = WorkoutCardioSet.table;
      const e = WorkoutCardioSetExercise.table;
      const c = CardioExercise.table;
      final sId = WorkoutCardioSetColumns.id.value;
      final eId = WorkoutCardioSetExerciseColumns.id.value;

      await txn.rawInsert(
        'INSERT INTO $s ('
        '${WorkoutCardioSetColumns.position.value}, ${WorkoutCardioSetColumns.workoutId.value}, '
        '${WorkoutCardioSetColumns.workoutVersion.value}, ${WorkoutCardioSetColumns.setType.value}, '
        '${WorkoutCardioSetColumns.restSecs.value}, ${WorkoutCardioSetColumns.rounds.value}, '
        '${WorkoutCardioSetColumns.createdBy.value}, ${WorkoutCardioSetColumns.createdAt.value}, '
        '${WorkoutCardioSetColumns.updatedAt.value}) '
        'SELECT ${WorkoutCardioSetColumns.position.value}, ?, 1, '
        '${WorkoutCardioSetColumns.setType.value}, ${WorkoutCardioSetColumns.restSecs.value}, '
        '${WorkoutCardioSetColumns.rounds.value}, ?, ?, ? FROM $s '
        'WHERE ${WorkoutCardioSetColumns.workoutId.value} = ? '
        'AND ${WorkoutCardioSetColumns.workoutVersion.value} = ? ORDER BY $sId ASC',
        [targetWorkoutId, byUser, now, now, sourceWorkoutId, sourceVersion],
      );

      final srcExCount = await _queryCount(
        txn,
        'SELECT COUNT(*) AS c FROM $e '
        'WHERE ${WorkoutCardioSetExerciseColumns.workoutId.value} = ? '
        'AND ${WorkoutCardioSetExerciseColumns.workoutVersion.value} = ?',
        [sourceWorkoutId, sourceVersion],
      );

      if (srcExCount > 0) {
        final insertedEx = await txn.rawInsert(
          'WITH old_s AS (SELECT $sId, ROW_NUMBER() OVER (ORDER BY $sId ASC) AS rn FROM $s '
          'WHERE ${WorkoutCardioSetColumns.workoutId.value} = ? AND ${WorkoutCardioSetColumns.workoutVersion.value} = ?), '
          'new_s AS (SELECT $sId, ROW_NUMBER() OVER (ORDER BY $sId ASC) AS rn FROM $s '
          'WHERE ${WorkoutCardioSetColumns.workoutId.value} = ? AND ${WorkoutCardioSetColumns.workoutVersion.value} = 1) '
          'INSERT INTO $e ('
          '${WorkoutCardioSetExerciseColumns.position.value}, ${WorkoutCardioSetExerciseColumns.workoutId.value}, '
          '${WorkoutCardioSetExerciseColumns.workoutVersion.value}, ${WorkoutCardioSetExerciseColumns.workoutCardioSetId.value}, '
          '${WorkoutCardioSetExerciseColumns.exerciseId.value}, ${WorkoutCardioSetExerciseColumns.restSecs.value}, '
          '${WorkoutCardioSetExerciseColumns.mode.value}, ${WorkoutCardioSetExerciseColumns.quantity.value}, '
          '${WorkoutCardioSetExerciseColumns.createdBy.value}, ${WorkoutCardioSetExerciseColumns.createdAt.value}, '
          '${WorkoutCardioSetExerciseColumns.updatedAt.value}) '
          'SELECT e.${WorkoutCardioSetExerciseColumns.position.value}, ?, 1, new_s.$sId, '
          'e.${WorkoutCardioSetExerciseColumns.exerciseId.value}, e.${WorkoutCardioSetExerciseColumns.restSecs.value}, '
          'e.${WorkoutCardioSetExerciseColumns.mode.value}, e.${WorkoutCardioSetExerciseColumns.quantity.value}, ?, ?, ? '
          'FROM $e e JOIN old_s ON old_s.$sId = e.${WorkoutCardioSetExerciseColumns.workoutCardioSetId.value} '
          'JOIN new_s ON new_s.rn = old_s.rn '
          'WHERE e.${WorkoutCardioSetExerciseColumns.workoutId.value} = ? '
          'AND e.${WorkoutCardioSetExerciseColumns.workoutVersion.value} = ? ORDER BY e.$eId ASC',
          [
            sourceWorkoutId,
            sourceVersion,
            targetWorkoutId,
            targetWorkoutId,
            byUser,
            now,
            now,
            sourceWorkoutId,
            sourceVersion,
          ],
        );
        final dstExCount = await _queryCount(
          txn,
          'SELECT COUNT(*) AS c FROM $e '
          'WHERE ${WorkoutCardioSetExerciseColumns.workoutId.value} = ? '
          'AND ${WorkoutCardioSetExerciseColumns.workoutVersion.value} = 1',
          [targetWorkoutId],
        );
        if (dstExCount != srcExCount || insertedEx < 0) {
          return err(_duplicateWorkoutFailure);
        }

        // Verify all referenced cardio exercises have cardio detail rows.
        final missingSubtype = await _queryCount(
          txn,
          'SELECT COUNT(DISTINCT e.${WorkoutCardioSetExerciseColumns.exerciseId.value}) AS c '
          'FROM $e e LEFT JOIN $c ce ON ce.${CardioExerciseColumns.exerciseId.value} = e.${WorkoutCardioSetExerciseColumns.exerciseId.value} '
          'WHERE e.${WorkoutCardioSetExerciseColumns.workoutId.value} = ? '
          'AND e.${WorkoutCardioSetExerciseColumns.workoutVersion.value} = 1 '
          'AND ce.${CardioExerciseColumns.exerciseId.value} IS NULL',
          [targetWorkoutId],
        );
        if (missingSubtype > 0) return err(_duplicateWorkoutFailure);
      }

      final roundsRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(${WorkoutCardioSetColumns.rounds.value}), 0) AS total_rounds '
        'FROM $s WHERE ${WorkoutCardioSetColumns.workoutId.value} = ? '
        'AND ${WorkoutCardioSetColumns.workoutVersion.value} = 1',
        [targetWorkoutId],
      );
      final totalRounds =
          (roundsRows.first['total_rounds'] as num?)?.toInt() ?? 0;
      return ok(_applyCardioSummaryFromRounds(workout, totalRounds));
    } catch (e, stackTrace) {
      _logger.severe(_duplicateWorkoutFailure.description, e, stackTrace);
      return err(_duplicateWorkoutFailure);
    }
  }

  Future<Result<Workout, ServiceError<SingleErrorTypes>>>
  _duplicateStrengthSetsSql({
    required int sourceWorkoutId,
    required int sourceVersion,
    required int targetWorkoutId,
    required Workout workout,
    required Transaction txn,
  }) async {
    try {
      final now = DateUtilities.getNowUtcUnix();
      final byUser = CreatedBy.user.value;
      const s = WorkoutSet.table;
      const e = WorkoutSetExercise.table;
      const o = WorkoutSetExerciseOption.table;
      const t = WorkoutSetExerciseTarget.table;
      const st = StrengthExercise.table;
      final sId = WorkoutSetColumns.id.value;
      final eId = WorkoutSetExerciseColumns.id.value;
      final oId = WorkoutSetExerciseOptionColumns.id.value;
      final tId = WorkoutSetExerciseTargetColumns.id.value;

      await txn.rawInsert(
        'INSERT INTO $s ('
        '${WorkoutSetColumns.position.value}, ${WorkoutSetColumns.workoutId.value}, '
        '${WorkoutSetColumns.setType.value}, ${WorkoutSetColumns.minSets.value}, '
        '${WorkoutSetColumns.maxSets.value}, ${WorkoutSetColumns.recommendedRestSecs.value}, '
        '${WorkoutSetColumns.maxRestSecs.value}, ${WorkoutSetColumns.totalExercises.value}, '
        '${WorkoutSetColumns.totalReps.value}, ${WorkoutSetColumns.workoutVersion.value}, '
        '${WorkoutSetColumns.createdBy.value}, ${WorkoutSetColumns.createdAt.value}, '
        '${WorkoutSetColumns.updatedAt.value}) '
        'SELECT ${WorkoutSetColumns.position.value}, ?, ${WorkoutSetColumns.setType.value}, '
        '${WorkoutSetColumns.minSets.value}, ${WorkoutSetColumns.maxSets.value}, '
        '${WorkoutSetColumns.recommendedRestSecs.value}, ${WorkoutSetColumns.maxRestSecs.value}, '
        '${WorkoutSetColumns.totalExercises.value}, ${WorkoutSetColumns.totalReps.value}, 1, ?, ?, ? '
        'FROM $s WHERE ${WorkoutSetColumns.workoutId.value} = ? '
        'AND ${WorkoutSetColumns.workoutVersion.value} = ? ORDER BY $sId ASC',
        [targetWorkoutId, byUser, now, now, sourceWorkoutId, sourceVersion],
      );

      final srcExCount = await _queryCount(
        txn,
        'SELECT COUNT(*) AS c FROM $e '
        'WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? '
        'AND ${WorkoutSetExerciseColumns.workoutVersion.value} = ?',
        [sourceWorkoutId, sourceVersion],
      );

      if (srcExCount > 0) {
        await txn.rawInsert(
          'WITH old_s AS (SELECT $sId, ROW_NUMBER() OVER (ORDER BY $sId ASC) AS rn FROM $s '
          'WHERE ${WorkoutSetColumns.workoutId.value} = ? AND ${WorkoutSetColumns.workoutVersion.value} = ?), '
          'new_s AS (SELECT $sId, ROW_NUMBER() OVER (ORDER BY $sId ASC) AS rn FROM $s '
          'WHERE ${WorkoutSetColumns.workoutId.value} = ? AND ${WorkoutSetColumns.workoutVersion.value} = 1) '
          'INSERT INTO $e ('
          '${WorkoutSetExerciseColumns.workoutId.value}, ${WorkoutSetExerciseColumns.workoutVersion.value}, '
          '${WorkoutSetExerciseColumns.workoutSetId.value}, ${WorkoutSetExerciseColumns.exerciseId.value}, '
          '${WorkoutSetExerciseColumns.position.value}, ${WorkoutSetExerciseColumns.minReps.value}, '
          '${WorkoutSetExerciseColumns.maxReps.value}, ${WorkoutSetExerciseColumns.toMaxReps.value}, '
          '${WorkoutSetExerciseColumns.difficulty.value}, ${WorkoutSetExerciseColumns.createdBy.value}, '
          '${WorkoutSetExerciseColumns.createdAt.value}, ${WorkoutSetExerciseColumns.updatedAt.value}) '
          'SELECT ?, 1, new_s.$sId, e.${WorkoutSetExerciseColumns.exerciseId.value}, '
          'e.${WorkoutSetExerciseColumns.position.value}, e.${WorkoutSetExerciseColumns.minReps.value}, '
          'e.${WorkoutSetExerciseColumns.maxReps.value}, e.${WorkoutSetExerciseColumns.toMaxReps.value}, '
          'e.${WorkoutSetExerciseColumns.difficulty.value}, ?, ?, ? '
          'FROM $e e JOIN old_s ON old_s.$sId = e.${WorkoutSetExerciseColumns.workoutSetId.value} '
          'JOIN new_s ON new_s.rn = old_s.rn '
          'WHERE e.${WorkoutSetExerciseColumns.workoutId.value} = ? '
          'AND e.${WorkoutSetExerciseColumns.workoutVersion.value} = ? ORDER BY e.$eId ASC',
          [
            sourceWorkoutId,
            sourceVersion,
            targetWorkoutId,
            targetWorkoutId,
            byUser,
            now,
            now,
            sourceWorkoutId,
            sourceVersion,
          ],
        );
        final dstExCount = await _queryCount(
          txn,
          'SELECT COUNT(*) AS c FROM $e '
          'WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? '
          'AND ${WorkoutSetExerciseColumns.workoutVersion.value} = 1',
          [targetWorkoutId],
        );
        if (dstExCount != srcExCount) return err(_duplicateWorkoutFailure);

        final srcOptCount = await _queryCount(
          txn,
          'SELECT COUNT(*) AS c FROM $o '
          'WHERE ${WorkoutSetExerciseOptionColumns.workoutId.value} = ? '
          'AND ${WorkoutSetExerciseOptionColumns.workoutVersion.value} = ?',
          [sourceWorkoutId, sourceVersion],
        );
        if (srcOptCount > 0) {
          await txn.rawInsert(
            'WITH old_e AS (SELECT $eId, ROW_NUMBER() OVER (ORDER BY $eId ASC) AS rn FROM $e '
            'WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? AND ${WorkoutSetExerciseColumns.workoutVersion.value} = ?), '
            'new_e AS (SELECT $eId, ${WorkoutSetExerciseColumns.workoutSetId.value}, ROW_NUMBER() OVER (ORDER BY $eId ASC) AS rn FROM $e '
            'WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? AND ${WorkoutSetExerciseColumns.workoutVersion.value} = 1) '
            'INSERT INTO $o ('
            '${WorkoutSetExerciseOptionColumns.workoutId.value}, ${WorkoutSetExerciseOptionColumns.workoutSetId.value}, '
            '${WorkoutSetExerciseOptionColumns.workoutSetExerciseId.value}, ${WorkoutSetExerciseOptionColumns.workoutVersion.value}, '
            '${WorkoutSetExerciseOptionColumns.exerciseId.value}, ${WorkoutSetExerciseOptionColumns.position.value}, '
            '${WorkoutSetExerciseOptionColumns.createdBy.value}, ${WorkoutSetExerciseOptionColumns.createdAt.value}, '
            '${WorkoutSetExerciseOptionColumns.updatedAt.value}) '
            'SELECT ?, new_e.${WorkoutSetExerciseColumns.workoutSetId.value}, new_e.$eId, 1, '
            'o.${WorkoutSetExerciseOptionColumns.exerciseId.value}, o.${WorkoutSetExerciseOptionColumns.position.value}, ?, ?, ? '
            'FROM $o o JOIN old_e ON old_e.$eId = o.${WorkoutSetExerciseOptionColumns.workoutSetExerciseId.value} '
            'JOIN new_e ON new_e.rn = old_e.rn '
            'WHERE o.${WorkoutSetExerciseOptionColumns.workoutId.value} = ? '
            'AND o.${WorkoutSetExerciseOptionColumns.workoutVersion.value} = ? ORDER BY o.$oId ASC',
            [
              sourceWorkoutId,
              sourceVersion,
              targetWorkoutId,
              targetWorkoutId,
              byUser,
              now,
              now,
              sourceWorkoutId,
              sourceVersion,
            ],
          );
          final dstOptCount = await _queryCount(
            txn,
            'SELECT COUNT(*) AS c FROM $o '
            'WHERE ${WorkoutSetExerciseOptionColumns.workoutId.value} = ? '
            'AND ${WorkoutSetExerciseOptionColumns.workoutVersion.value} = 1',
            [targetWorkoutId],
          );
          if (dstOptCount != srcOptCount) return err(_duplicateWorkoutFailure);
        }

        final tSeId =
            WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value;
        final tExId = WorkoutSetExerciseTargetColumns.exerciseId.value;
        final tSetNum = WorkoutSetExerciseTargetColumns.setNumber.value;
        final tReps = WorkoutSetExerciseTargetColumns.targetReps.value;
        final tWeight = WorkoutSetExerciseTargetColumns.targetWeight.value;
        final tEff = WorkoutSetExerciseTargetColumns.effectiveFrom.value;
        final tWId = WorkoutSetExerciseTargetColumns.workoutId.value;
        final tVer = WorkoutSetExerciseTargetColumns.workoutVersion.value;

        final srcTargetCount = await _queryCount(
          txn,
          'WITH active_t AS (SELECT $tSeId, $tExId, $tSetNum, $tReps, '
          'ROW_NUMBER() OVER (PARTITION BY $tSeId, $tExId, $tSetNum ORDER BY $tEff DESC, $tId DESC) AS prn '
          'FROM $t WHERE $tWId = ? AND $tVer = ? AND $tEff <= ?) '
          'SELECT (SELECT COUNT(*) FROM active_t WHERE prn = 1 AND $tReps IS NOT NULL) + '
          '(SELECT COUNT(*) FROM $t WHERE $tWId = ? AND $tVer = ? AND $tEff > ?) AS c',
          [
            sourceWorkoutId,
            sourceVersion,
            now,
            sourceWorkoutId,
            sourceVersion,
            now,
          ],
        );
        if (srcTargetCount > 0) {
          await txn.rawInsert(
            'WITH old_e AS (SELECT $eId, ROW_NUMBER() OVER (ORDER BY $eId ASC) AS rn FROM $e '
            'WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? AND ${WorkoutSetExerciseColumns.workoutVersion.value} = ?), '
            'new_e AS (SELECT $eId, ${WorkoutSetExerciseColumns.workoutSetId.value}, ROW_NUMBER() OVER (ORDER BY $eId ASC) AS rn FROM $e '
            'WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? AND ${WorkoutSetExerciseColumns.workoutVersion.value} = 1), '
            'active_t AS (SELECT $tSeId, $tExId, $tSetNum, $tReps, $tWeight, $tEff, '
            'ROW_NUMBER() OVER (PARTITION BY $tSeId, $tExId, $tSetNum ORDER BY $tEff DESC, $tId DESC) AS prn '
            'FROM $t WHERE $tWId = ? AND $tVer = ? AND $tEff <= ?), '
            'src_t AS (SELECT $tSeId, $tExId, $tSetNum, $tReps, $tWeight, $tEff FROM active_t WHERE prn = 1 AND $tReps IS NOT NULL '
            'UNION ALL SELECT $tSeId, $tExId, $tSetNum, $tReps, $tWeight, $tEff FROM $t WHERE $tWId = ? AND $tVer = ? AND $tEff > ?) '
            'INSERT INTO $t ($tWId, $tVer, ${WorkoutSetExerciseTargetColumns.workoutSetId.value}, $tSeId, $tExId, $tSetNum, $tReps, $tWeight, $tEff, '
            '${WorkoutSetExerciseTargetColumns.createdBy.value}, ${WorkoutSetExerciseTargetColumns.createdAt.value}, '
            '${WorkoutSetExerciseTargetColumns.updatedAt.value}) '
            'SELECT ?, 1, new_e.${WorkoutSetExerciseColumns.workoutSetId.value}, new_e.$eId, t.$tExId, t.$tSetNum, t.$tReps, t.$tWeight, t.$tEff, ?, ?, ? '
            'FROM src_t t JOIN old_e ON old_e.$eId = t.$tSeId JOIN new_e ON new_e.rn = old_e.rn',
            [
              sourceWorkoutId,
              sourceVersion,
              targetWorkoutId,
              sourceWorkoutId,
              sourceVersion,
              now,
              sourceWorkoutId,
              sourceVersion,
              now,
              targetWorkoutId,
              byUser,
              now,
              now,
            ],
          );
          final dstTargetCount = await _queryCount(
            txn,
            'SELECT COUNT(*) AS c FROM $t WHERE $tWId = ? AND $tVer = 1',
            [targetWorkoutId],
          );
          if (dstTargetCount != srcTargetCount) {
            return err(_duplicateWorkoutFailure);
          }
        }

        // Verify all referenced exercises & options have strength detail rows.
        final missingSubtype = await _queryCount(
          txn,
          'SELECT COUNT(*) AS c FROM ('
          'SELECT ${WorkoutSetExerciseColumns.exerciseId.value} AS ex_id FROM $e '
          'WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? AND ${WorkoutSetExerciseColumns.workoutVersion.value} = 1 '
          'UNION '
          'SELECT ${WorkoutSetExerciseOptionColumns.exerciseId.value} AS ex_id FROM $o '
          'WHERE ${WorkoutSetExerciseOptionColumns.workoutId.value} = ? AND ${WorkoutSetExerciseOptionColumns.workoutVersion.value} = 1'
          ') refs LEFT JOIN $st se ON se.${StrengthExerciseColumns.exerciseId.value} = refs.ex_id '
          'WHERE se.${StrengthExerciseColumns.exerciseId.value} IS NULL',
          [targetWorkoutId, targetWorkoutId],
        );
        if (missingSubtype > 0) return err(_duplicateWorkoutFailure);
      }

      // Compute exact summary (matching hydrated _buildWorkoutSetDtos backfill when total_reps == 0).
      final totals = await txn.rawQuery(
        'SELECT '
        'COALESCE(SUM(COALESCE(s.${WorkoutSetColumns.maxSets.value}, s.${WorkoutSetColumns.minSets.value})), 0) AS total_sets, '
        'COALESCE(SUM(CASE WHEN s.${WorkoutSetColumns.totalReps.value} > 0 '
        'THEN s.${WorkoutSetColumns.totalReps.value} '
        'ELSE COALESCE(s.${WorkoutSetColumns.maxSets.value}, s.${WorkoutSetColumns.minSets.value}) * COALESCE(er.sum_reps, 0) END), 0) AS total_reps '
        'FROM $s s '
        'LEFT JOIN ('
        'SELECT ${WorkoutSetExerciseColumns.workoutSetId.value} AS set_id, '
        'SUM(COALESCE(${WorkoutSetExerciseColumns.maxReps.value}, ${WorkoutSetExerciseColumns.minReps.value})) AS sum_reps '
        'FROM $e WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? '
        'AND ${WorkoutSetExerciseColumns.workoutVersion.value} = 1 '
        'GROUP BY ${WorkoutSetExerciseColumns.workoutSetId.value}'
        ') er ON er.set_id = s.$sId '
        'WHERE s.${WorkoutSetColumns.workoutId.value} = ? '
        'AND s.${WorkoutSetColumns.workoutVersion.value} = 1',
        [targetWorkoutId, targetWorkoutId],
      );
      final totalSets = (totals.first['total_sets'] as num?)?.toInt() ?? 0;
      final totalReps = (totals.first['total_reps'] as num?)?.toInt() ?? 0;

      final exRows = await txn.rawQuery(
        'SELECT DISTINCT ${WorkoutSetExerciseColumns.exerciseId.value} AS ex_id '
        'FROM $e WHERE ${WorkoutSetExerciseColumns.workoutId.value} = ? '
        'AND ${WorkoutSetExerciseColumns.workoutVersion.value} = 1',
        [targetWorkoutId],
      );
      final exerciseIds = <int>{
        for (final row in exRows) (row['ex_id'] as num).toInt(),
      };
      return await _applyStrengthSummaryFromExerciseIds(
        workout,
        totalSets: totalSets,
        totalReps: totalReps,
        exerciseIds: exerciseIds,
        txn: txn,
      );
    } catch (e, stackTrace) {
      _logger.severe(_duplicateWorkoutFailure.description, e, stackTrace);
      return err(_duplicateWorkoutFailure);
    }
  }

  Future<Result<Workout, ServiceError<SingleErrorTypes>>>
  _applyStrengthSummaryFromExerciseIds(
    Workout workout, {
    required int totalSets,
    required int totalReps,
    required Set<int> exerciseIds,
    required Transaction txn,
  }) async {
    final details = <({MuscleGroup muscleGroup, TargetMuscles muscles})>[];
    if (exerciseIds.isNotEmpty) {
      final strengthResult = await selectManyInChunks(
        failureType: SingleErrorTypes.operationFailure,
        dao: _strengthExerciseDao,
        column: StrengthExerciseColumns.exerciseId,
        values: exerciseIds,
        trx: txn,
      );
      if (strengthResult.isErr()) return err(strengthResult.error);
      for (final row in strengthResult.value) {
        details.add((muscleGroup: row.muscleGroup, muscles: row.muscles));
      }
    }
    return ok(
      _summarizeStrength(
        workout,
        totalSets: totalSets,
        totalReps: totalReps,
        details: details,
      ),
    );
  }

  Future<Result<Workout, ServiceError<SingleErrorTypes>>>
  _applyStrengthSummaryFromModels(
    Workout workout, {
    required List<WorkoutSet> sets,
    required List<WorkoutSetExercise> setExercises,
    required Transaction txn,
  }) {
    final repsBySetId = <int, int>{};
    for (final se in setExercises) {
      repsBySetId[se.workoutSetId] =
          (repsBySetId[se.workoutSetId] ?? 0) + (se.maxReps ?? se.minReps);
    }
    var totalSets = 0;
    var totalReps = 0;
    for (final set in sets) {
      final rounds = set.maxSets ?? set.minSets;
      totalSets += rounds;
      totalReps += set.totalReps > 0
          ? set.totalReps
          : rounds * (repsBySetId[set.id] ?? 0);
    }
    return _applyStrengthSummaryFromExerciseIds(
      workout,
      totalSets: totalSets,
      totalReps: totalReps,
      exerciseIds: <int>{for (final se in setExercises) se.exerciseId},
      txn: txn,
    );
  }

  Workout _applyCardioSummaryFromRounds(
    Workout workout,
    int totalRounds, {
    int? version,
  }) {
    return workout.copyWith(
      version: version ?? workout.version,
      totalSets: totalRounds,
      totalReps: 0,
      muscleGroups: const <MuscleGroup>{},
      muscles: const TargetMuscles(primary: <Muscle>{}, secondary: <Muscle>{}),
    );
  }

  Workout _applyCardioSummary(
    Workout workout,
    List<WorkoutCardioSetDto> cardioSets, {
    int? version,
  }) {
    return _applyCardioSummaryFromRounds(
      workout,
      cardioSets.fold<int>(0, (total, set) => total + set.rounds),
      version: version,
    );
  }

  Workout _summarizeStrength(
    Workout workout, {
    required int totalSets,
    required int totalReps,
    required Iterable<({MuscleGroup muscleGroup, TargetMuscles muscles})>
    details,
    int? version,
  }) {
    final Set<MuscleGroup> muscleGroups = {};
    final muscles = TargetMuscles(primary: <Muscle>{}, secondary: <Muscle>{});
    for (final detail in details) {
      muscleGroups.add(detail.muscleGroup);
      muscles.primary.addAll(detail.muscles.primary);
      muscles.secondary.addAll(detail.muscles.secondary);
      muscles.secondary.removeAll(muscles.primary);
    }
    return workout.copyWith(
      version: version ?? workout.version,
      totalSets: totalSets,
      totalReps: totalReps,
      muscleGroups: muscleGroups,
      muscles: muscles,
    );
  }

  Workout _applyStrengthSummary(
    Workout workout,
    List<WorkoutSetDto> sets, {
    int? version,
  }) {
    final details = <({MuscleGroup muscleGroup, TargetMuscles muscles})>[];
    for (final set in sets) {
      for (final setExercise in set.exercises ?? const []) {
        final strengthDetails = setExercise.exercise
            ?.getDetails<StrengthExerciseDetails>();
        if (strengthDetails == null) continue;
        details.add((
          muscleGroup: strengthDetails.muscleGroup,
          muscles: strengthDetails.muscles,
        ));
      }
    }
    return _summarizeStrength(
      workout,
      totalSets: sets.fold<int>(
        0,
        (total, set) => total + (set.maxSets ?? set.minSets),
      ),
      totalReps: sets.fold<int>(0, (total, set) => total + set.totalReps),
      details: details,
      version: version,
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
    required bool hydrateDetails,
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
      if (!hydrateDetails) {
        await _cardioSetExerciseDao.insertMany(allClonedExercises, txn);
        return ok((sets: clonedSetsWithIds, exercises: const []));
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
    required bool hydrateDetails,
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
        if (!hydrateDetails) {
          await _setExerciseOptionDao.insertMany(allClonedOptions, txn);
        } else {
          final newOptionIds = await _setExerciseOptionDao
              .insertManyReturningIds(allClonedOptions, txn);
          clonedOptionsWithIds = <WorkoutSetExerciseOption>[
            for (int i = 0; i < allClonedOptions.length; i++)
              allClonedOptions[i].copyWith(id: Nullable(newOptionIds[i])),
          ];
        }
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
        if (!hydrateDetails) {
          await _setExerciseTargetDao.insertMany(allClonedTargets, txn);
        } else {
          final newTargetIds = await _setExerciseTargetDao
              .insertManyReturningIds(allClonedTargets, txn);
          clonedActiveTargetsWithIds = <WorkoutSetExerciseTarget>[
            for (int i = 0; i < clonedActiveTargets.length; i++)
              clonedActiveTargets[i].copyWith(id: Nullable(newTargetIds[i])),
          ];
        }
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
      PaginatedDto<WorkoutSetExerciseTargetDto>,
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

      return await _batchUpsertStore.loadWorkoutCardioSets(
        workoutId,
        resolvedVersion,
        OperationErrorTypes.operationFailure,
      );
    } catch (e) {
      _logger.severe('Error getting workout cardio sets', e);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Error getting workout cardio sets',
        ),
      );
    }
  }

  Future<Result<T, ServiceError<SingleErrorTypes>>>
  _runBatchUpsertWithPictureCleanup<T>({
    required WorkoutInput? creation,
    required int workoutId,
    required String failureDescription,
    required Future<Result<T, ServiceError<SingleErrorTypes>>> Function()
    action,
  }) async {
    Workout? existing;
    if (workoutId > 0) {
      try {
        existing = await _workoutDao.selectOne(workoutId);
      } catch (e, st) {
        _logger.severe(
          'Failed to read workout $workoutId before batch upsert',
          e,
          st,
        );
        return err(
          ServiceError(
            type: SingleErrorTypes.operationFailure,
            description: failureDescription,
          ),
        );
      }
    }
    final result = await action();
    if (result.isOk() && existing != null && creation != null) {
      await _pictureFileManager.cleanupReplacedOrDeleted(
        existing.picture,
        newPicture: creation.picture.value,
      );
    }
    return result;
  }

  Future<Result<int, ServiceError<SingleErrorTypes>>> batchUpsertWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<WorkoutSetUpsertInput> inputs,
  }) => _runBatchUpsertWithPictureCleanup(
    creation: creation,
    workoutId: workoutId,
    failureDescription: 'Failed to update workout',
    action: () => _batchUpsertStore.batchUpsertWorkoutSets(
      creation: creation,
      workoutId: workoutId,
      inputs: inputs,
    ),
  );

  Future<Result<WorkoutDto, ServiceError<SingleErrorTypes>>>
  batchUpsertCardioWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<WorkoutCardioSetUpsertInput> inputs,
  }) => _runBatchUpsertWithPictureCleanup(
    creation: creation,
    workoutId: workoutId,
    failureDescription: 'Failed to update cardio workout',
    action: () => _batchUpsertStore.batchUpsertCardioWorkoutSets(
      creation: creation,
      workoutId: workoutId,
      inputs: inputs,
    ),
  );
}
