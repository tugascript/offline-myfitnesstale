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
import '../../services/sqlite/dao.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../../utils/json_data.dart';
import '../../utils/where_builder.dart';
import '../core/repository_helpers.dart';
import '../exercises/dtos/exercise_dto.dart';
import '../exercises/exercise_details_loader.dart';
import './dtos/workout_cardio_set_dto.dart';
import './dtos/workout_cardio_set_exercise_dto.dart';
import './dtos/workout_dto.dart';
import './inputs/workout_cardio_set_upsert_input.dart';
import './inputs/workout_input.dart';
import './inputs/workout_set_exercise_upsert_input.dart';
import './inputs/workout_set_upsert_input.dart';
import './workout_target_store.dart';

final class WorkoutBatchUpsertStore {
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
  final WorkoutTargetStore _targetStore;
  final Logger _logger;

  WorkoutBatchUpsertStore({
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
    required this._targetStore,
    required this._logger,
  });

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

  Future<ServiceError<SingleErrorTypes>?> _ensureUniqueWorkoutNameIfNeeded(
    Transaction txn, {
    required bool isNew,
    required bool updateVersion,
    required Workout workout,
    required WorkoutInput? creation,
    required int workoutVersion,
    required int workoutId,
  }) async {
    if (isNew ||
        (!updateVersion &&
            (creation == null || creation.name == workout.name))) {
      return null;
    }
    return _ensureUniqueWorkoutName(
      txn,
      name: creation?.name ?? workout.name,
      version: workoutVersion,
      excludeId: workoutId,
    );
  }

  Workout _queueWorkoutUpdate(
    Batch writeBatch, {
    required Workout workout,
    required WorkoutInput? creation,
    required int workoutVersion,
    required int now,
    required int totalSets,
    int totalReps = 0,
    Set<MuscleGroup> muscleGroups = const {},
    TargetMuscles muscles = const TargetMuscles(primary: {}, secondary: {}),
  }) {
    final updatedWorkout = workout.copyWith(
      name: creation?.name,
      difficulty: creation?.difficulty,
      isFavorite: creation?.isFavorite,
      description: creation?.description,
      picture: creation?.picture,
      video: creation?.video,
      phase: creation?.phase,
      editorType: creation?.editorType,
      muscleGroups: muscleGroups,
      muscles: muscles,
      totalSets: totalSets,
      totalReps: totalReps,
      version: workoutVersion,
      updatedAt: now,
    );
    writeBatch.update(
      Workout.table,
      updatedWorkout.toMap(),
      where: WorkoutColumns.id.equal,
      whereArgs: [updatedWorkout.id],
    );
    return updatedWorkout;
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
    required int primaryExerciseId,
    required int workoutVersion,
    required int workoutId,
    required int workoutSetId,
    required int workoutSetExerciseId,
  }) {
    if (alternativeExerciseIds == null || alternativeExerciseIds.isEmpty) {
      return;
    }
    final seen = <int>{primaryExerciseId};
    var position = 1;
    for (final altId in alternativeExerciseIds) {
      if (!seen.add(altId)) continue;
      optionModels.add(
        WorkoutSetExerciseOption.create(
          workoutVersion: workoutVersion,
          workoutId: workoutId,
          workoutSetId: workoutSetId,
          workoutSetExerciseId: workoutSetExerciseId,
          exerciseId: altId,
          position: position++,
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _deleteStrengthSetsBatch(
    Transaction txn,
    Set<int> setIds,
  ) async {
    if (setIds.isEmpty) return ok(null);

    final targetsDeleted = await deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setExerciseTargetDao,
      column: WorkoutSetExerciseTargetColumns.workoutSetId,
      values: setIds,
      trx: txn,
    );
    if (targetsDeleted.isErr()) return err(targetsDeleted.error);

    final optionsDeleted = await deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setExerciseOptionDao,
      column: WorkoutSetExerciseOptionColumns.workoutSetId,
      values: setIds,
      trx: txn,
    );
    if (optionsDeleted.isErr()) return err(optionsDeleted.error);

    final exercisesDeleted = await deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setExerciseDao,
      column: WorkoutSetExerciseColumns.workoutSetId,
      values: setIds,
      trx: txn,
    );
    if (exercisesDeleted.isErr()) return err(exercisesDeleted.error);

    final setsDeleted = await deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setDao,
      column: WorkoutSetColumns.id,
      values: setIds,
      trx: txn,
    );
    if (setsDeleted.isErr()) return err(setsDeleted.error);
    return ok(null);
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

    final setExerciseIds = await _setExerciseDao.insertManyReturningIds(
      exerciseModels,
      txn,
    );

    for (int idx = 0; idx < exerciseInputs.length; idx++) {
      final exInput = exerciseInputs[idx];
      final setId = exerciseParentSetIds[idx];
      final setExerciseId = setExerciseIds[idx];

      _collectAlternativeExerciseOptions(
        optionModels: optionModels,
        alternativeExerciseIds: exInput.alternativeExerciseIds,
        primaryExerciseId: exInput.exerciseId,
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

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _updateStrengthSetsBatch({
    required Transaction txn,
    required Batch writeBatch,
    required List<WorkoutSetExerciseOption> optionModels,
    required List<WorkoutSetUpsertInput> setsToUpdate,
    required Map<int, WorkoutSet> existingSetMap,
    required int workoutId,
    required int workoutVersion,
    required int now,
  }) async {
    if (setsToUpdate.isEmpty) return ok(null);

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
            return err(
              const ServiceError(
                type: SingleErrorTypes.operationFailure,
                description: 'Set exercise not found',
              ),
            );
          }
          if (existingEx.workoutSetId != workoutSet.id) {
            return err(
              const ServiceError(
                type: SingleErrorTypes.operationFailure,
                description: 'Set exercise does not belong to workout set',
              ),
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
      if (targetsDeleted.isErr()) return err(targetsDeleted.error);

      final optionsDeleted = await deleteManyInChunks(
        failureType: SingleErrorTypes.operationFailure,
        dao: _setExerciseOptionDao,
        column: WorkoutSetExerciseOptionColumns.workoutSetExerciseId,
        values: setExerciseIdsToDelete,
        trx: txn,
      );
      if (optionsDeleted.isErr()) return err(optionsDeleted.error);

      final exercisesDeleted = await deleteManyInChunks(
        failureType: SingleErrorTypes.operationFailure,
        dao: _setExerciseDao,
        column: WorkoutSetExerciseColumns.id,
        values: setExerciseIdsToDelete,
        trx: txn,
      );
      if (exercisesDeleted.isErr()) return err(exercisesDeleted.error);
    }

    if (exerciseIdsNeedingOptionClear.isNotEmpty) {
      Dao.enqueueDeleteManyInChunks(
        writeBatch,
        tableName: WorkoutSetExerciseOption.table,
        column: WorkoutSetExerciseOptionColumns.workoutSetExerciseId,
        values: exerciseIdsNeedingOptionClear,
      );
    }

    if (exerciseIdsNeedingFullTargetClear.isNotEmpty) {
      Dao.enqueueDeleteManyInChunks(
        writeBatch,
        tableName: WorkoutSetExerciseTarget.table,
        column: WorkoutSetExerciseTargetColumns.workoutSetExerciseId,
        values: exerciseIdsNeedingFullTargetClear,
      );
    }

    final createdExerciseIds = await _setExerciseDao.insertManyReturningIds(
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
        primaryExerciseId: exInput.exerciseId,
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
        primaryExerciseId: exInput.exerciseId,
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
    return ok(null);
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
          updateVersion = await _hasWorkoutRecords(workoutId, txn);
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
        final nameError = await _ensureUniqueWorkoutNameIfNeeded(
          txn,
          isNew: isNew,
          updateVersion: updateVersion,
          workout: workout,
          creation: creation,
          workoutVersion: workoutVersion,
          workoutId: workoutId,
        );
        if (nameError != null) return err(nameError);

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
          if (input.id != null && !existingSetMap.containsKey(input.id)) {
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description: 'Workout set does not belong to this workout',
              ),
            );
          }
          if (input.id == null || updateVersion) {
            setsToCreate.add(input);
            survivingInputs.add(input);
          } else {
            setsToUpdate.add(input);
            survivingInputs.add(input);
            updatedSetIds.add(input.id!);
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
        final deletedResult = await _deleteStrengthSetsBatch(txn, idsToDelete);
        if (deletedResult.isErr()) return err(deletedResult.error);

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

        final updatedResult = await _updateStrengthSetsBatch(
          txn: txn,
          writeBatch: writeBatch,
          optionModels: optionModels,
          setsToUpdate: setsToUpdate,
          existingSetMap: existingSetMap,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          now: now,
        );
        if (updatedResult.isErr()) return err(updatedResult.error);

        if (!isNew) {
          final totals = _computeStrengthWorkoutTotals(
            survivingInputs,
            exerciseMap,
          );
          _queueWorkoutUpdate(
            writeBatch,
            workout: workout,
            creation: creation,
            workoutVersion: workoutVersion,
            now: now,
            totalSets: totals.totalSets,
            totalReps: totals.totalReps,
            muscleGroups: totals.muscleGroups,
            muscles: totals.muscles,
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

  Future<Result<List<WorkoutCardioSetDto>, ServiceError<E>>>
  loadWorkoutCardioSets<E extends ErrorTypes>(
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
      return await buildWorkoutCardioSetDtos(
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
  buildWorkoutCardioSetDtos<E extends ErrorTypes>({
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

    final exerciseIds = await _cardioSetExerciseDao.insertManyReturningIds(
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

  Future<Result<List<WorkoutCardioSetDto>, ServiceError<SingleErrorTypes>>>
  _updateCardioSetsBatch({
    required Transaction txn,
    required Batch writeBatch,
    required List<WorkoutCardioSetUpsertInput> setsToUpdate,
    required Map<int, WorkoutCardioSet> existingSetMap,
    required int workoutId,
    required int workoutVersion,
    required Map<int, ExerciseDto> exerciseMap,
    required int now,
  }) async {
    if (setsToUpdate.isEmpty) return ok(const []);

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
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description:
                    'Cardio set exercise does not belong to this cardio set',
              ),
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
      if (deletedExercises.isErr()) return err(deletedExercises.error);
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

    return ok([
      for (int sIdx = 0; sIdx < updatedSets.length; sIdx++)
        WorkoutCardioSetDto.fromModel(
          updatedSets[sIdx],
          exercises: (exercisesBySetIdx[sIdx] ?? [])
            ..sort((a, b) => a.position.compareTo(b.position)),
        ),
    ]);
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
          updateVersion = await _hasWorkoutRecords(workoutId, txn);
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
        final nameError = await _ensureUniqueWorkoutNameIfNeeded(
          txn,
          isNew: isNew,
          updateVersion: updateVersion,
          workout: workout,
          creation: creation,
          workoutVersion: workoutVersion,
          workoutId: workoutId,
        );
        if (nameError != null) return err(nameError);

        final Map<int, WorkoutCardioSet> existingSetMap = {
          for (final set in existingSets) set.id!: set,
        };
        final setsToCreate = <WorkoutCardioSetUpsertInput>[];
        final setsToUpdate = <WorkoutCardioSetUpsertInput>[];
        final updatedSetIds = <int>{};
        final seenSetIds = <int>{};
        final seenExerciseIds = <int>{};
        for (final input in inputs) {
          if (input.id != null && !seenSetIds.add(input.id!)) {
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description: 'Duplicate cardio set IDs are not allowed',
              ),
            );
          }
          for (final ex in input.exercises) {
            if (ex.id != null && !seenExerciseIds.add(ex.id!)) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description:
                      'Duplicate cardio set exercise IDs are not allowed',
                ),
              );
            }
          }
          if (input.id != null && !existingSetMap.containsKey(input.id)) {
            return err(
              const ServiceError(
                type: SingleErrorTypes.invalidInput,
                description: 'Cardio set does not belong to this workout',
              ),
            );
          }
          if (input.id == null || updateVersion) {
            setsToCreate.add(input);
          } else {
            setsToUpdate.add(input);
            updatedSetIds.add(input.id!);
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
          if (exercisesDeleted.isErr()) return err(exercisesDeleted.error);

          final setsDeleted = await deleteManyInChunks(
            failureType: SingleErrorTypes.operationFailure,
            dao: _cardioSetDao,
            column: WorkoutCardioSetColumns.id,
            values: idsToDelete,
            trx: txn,
          );
          if (setsDeleted.isErr()) return err(setsDeleted.error);
        }

        final int now = DateUtilities.getNowUtcUnix();
        final writeBatch = txn.batch();
        final updatedDtosResult = await _updateCardioSetsBatch(
          txn: txn,
          writeBatch: writeBatch,
          setsToUpdate: setsToUpdate,
          existingSetMap: existingSetMap,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          exerciseMap: exerciseMap,
          now: now,
        );
        if (updatedDtosResult.isErr()) return err(updatedDtosResult.error);
        final updatedDtos = updatedDtosResult.value;

        final createdDtos = await _createCardioSetsBatch(
          txn: txn,
          setsToCreate: setsToCreate,
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          exerciseMap: exerciseMap,
        );

        final allCardioSetDtos = [...updatedDtos, ...createdDtos]
          ..sort((a, b) => a.position.compareTo(b.position));

        final Workout updatedWorkout = isNew
            ? workout
            : _queueWorkoutUpdate(
                writeBatch,
                workout: workout,
                creation: creation,
                workoutVersion: workoutVersion,
                now: now,
                totalSets: updatedTotalSets,
              );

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

  Future<bool> _hasWorkoutRecords(int workoutId, Transaction txn) async {
    final count = await _workoutRecordDao.rawCount(
      'SELECT EXISTS(SELECT 1 FROM ${WorkoutRecord.table} '
      'WHERE ${WorkoutRecordColumns.workoutId.equal})',
      [workoutId],
      txn,
    );
    return count > 0;
  }
}
