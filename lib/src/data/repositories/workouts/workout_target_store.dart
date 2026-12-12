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
import '../../models/sqlite/workout_model.dart';
import '../../models/sqlite/workout_set_exercise_model.dart';
import '../../models/sqlite/workout_set_exercise_option_model.dart';
import '../../models/sqlite/workout_set_exercise_target_model.dart';
import '../../models/sqlite/workout_set_model.dart';
import '../../services/sqlite/dao.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/repository_helpers.dart';
import './dtos/workout_set_exercise_target_dto.dart';
import './inputs/workout_set_exercise_target_input.dart';
import './inputs/workout_set_exercise_target_upsert_input.dart';
import './inputs/workout_set_upsert_input.dart';

typedef _TargetScope = (int setExerciseId, int exerciseId, int? setNumber);

final class _ValidatedTargetUpsert {
  final WorkoutSetExercise setExercise;
  final int resolvedExerciseId;
  final int? setNumber;
  final int targetReps;
  final int targetWeight;
  final int resolvedEffectiveFrom;

  const _ValidatedTargetUpsert({
    required this.setExercise,
    required this.resolvedExerciseId,
    required this.setNumber,
    required this.targetReps,
    required this.targetWeight,
    required this.resolvedEffectiveFrom,
  });
}

final class _WorkoutTargetScope {
  final Map<int, WorkoutSet> setById;
  final Map<int, WorkoutSetExercise> setExerciseById;
  final Map<int, Set<int>> allowedExercisesBySetExerciseId;

  const _WorkoutTargetScope({
    required this.setById,
    required this.setExerciseById,
    required this.allowedExercisesBySetExerciseId,
  });
}

final class WorkoutTargetStore {
  final Dao<Workout> _workoutDao;
  final Dao<WorkoutSet> _setDao;
  final Dao<WorkoutSetExercise> _setExerciseDao;
  final Dao<WorkoutSetExerciseOption> _setExerciseOptionDao;
  final Dao<WorkoutSetExerciseTarget> _setExerciseTargetDao;
  final Logger _logger;

  const WorkoutTargetStore({
    required this._workoutDao,
    required this._setDao,
    required this._setExerciseDao,
    required this._setExerciseOptionDao,
    required this._setExerciseTargetDao,
    required this._logger,
  });

  static bool isNewerTarget(
    WorkoutSetExerciseTarget candidate,
    WorkoutSetExerciseTarget? current,
  ) {
    if (current == null) return true;
    if (candidate.effectiveFrom != current.effectiveFrom) {
      return candidate.effectiveFrom > current.effectiveFrom;
    }
    return (candidate.id ?? 0) > (current.id ?? 0);
  }

  static bool _isTargetCompatible(
    WorkoutSetExerciseTarget target, {
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
  }) {
    if (!allowedExerciseIds.contains(target.exerciseId)) return false;
    if (target.setNumber != null && target.setNumber! > maxAllowedSets) {
      return false;
    }
    return true;
  }

  static Result<void, ServiceError<E>>
  _validateTargetScalarFields<E extends ErrorTypes>({
    required int? setNumber,
    int? maxAllowedSets,
    required int targetReps,
    required int targetWeight,
    required int? effectiveFrom,
    required E invalidInputType,
  }) {
    if (setNumber != null) {
      if (maxAllowedSets != null) {
        if (setNumber < 1 || setNumber > maxAllowedSets) {
          return err(
            ServiceError(
              type: invalidInputType,
              description:
                  'Target set number must be between 1 and $maxAllowedSets',
            ),
          );
        }
      } else if (setNumber < 1) {
        return err(
          ServiceError(
            type: invalidInputType,
            description: 'Target set number must be at least 1',
          ),
        );
      }
    }
    if (targetReps <= 0) {
      return err(
        ServiceError(
          type: invalidInputType,
          description: 'Target reps must be greater than 0',
        ),
      );
    }
    if (targetWeight < 0) {
      return err(
        ServiceError(
          type: invalidInputType,
          description: 'Target weight cannot be negative',
        ),
      );
    }
    if (effectiveFrom != null && effectiveFrom < 0) {
      return err(
        ServiceError(
          type: invalidInputType,
          description: 'Target effectiveFrom cannot be negative',
        ),
      );
    }
    return ok(null);
  }

  Result<void, ServiceError<E>> validateInlineTargets<E extends ErrorTypes>({
    required List<WorkoutSetExerciseTargetInput> targets,
    required int primaryExerciseId,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
    required int fallbackEffectiveFrom,
    required E invalidInputType,
  }) {
    final Set<(int, int?, int)> seenKeys = {};
    for (final target in targets) {
      final scalarResult = _validateTargetScalarFields(
        setNumber: target.setNumber,
        maxAllowedSets: maxAllowedSets,
        targetReps: target.targetReps,
        targetWeight: target.targetWeight,
        effectiveFrom: target.effectiveFrom,
        invalidInputType: invalidInputType,
      );
      if (scalarResult.isErr()) return err(scalarResult.error);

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

  Future<List<WorkoutSetExerciseTarget>> loadActiveVersionTargets({
    required int workoutId,
    required int workoutVersion,
    required int effectiveAtOrBefore,
    Transaction? trx,
  }) {
    // SQLite guarantees bare columns in a GROUP BY with MAX(effective_from)
    // come from the row achieving the maximum; partial unique indexes keep
    // (workout_set_exercise_id, exercise_id, set_number, effective_from) unique.
    final query =
        '''
      SELECT ${WorkoutSetExerciseTargetColumns.id.value},
             ${WorkoutSetExerciseTargetColumns.workoutId.value},
             ${WorkoutSetExerciseTargetColumns.workoutVersion.value},
             ${WorkoutSetExerciseTargetColumns.workoutSetId.value},
             ${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value},
             ${WorkoutSetExerciseTargetColumns.exerciseId.value},
             ${WorkoutSetExerciseTargetColumns.setNumber.value},
             ${WorkoutSetExerciseTargetColumns.targetReps.value},
             ${WorkoutSetExerciseTargetColumns.targetWeight.value},
             MAX(${WorkoutSetExerciseTargetColumns.effectiveFrom.value}) AS ${WorkoutSetExerciseTargetColumns.effectiveFrom.value},
             ${WorkoutSetExerciseTargetColumns.createdBy.value},
             ${WorkoutSetExerciseTargetColumns.createdAt.value},
             ${WorkoutSetExerciseTargetColumns.updatedAt.value}
      FROM ${WorkoutSetExerciseTarget.table}
      WHERE ${WorkoutSetExerciseTargetColumns.workoutId.equal}
        AND ${WorkoutSetExerciseTargetColumns.workoutVersion.equal}
        AND ${WorkoutSetExerciseTargetColumns.effectiveFrom.lessThanOrEqual}
      GROUP BY ${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.value},
               ${WorkoutSetExerciseTargetColumns.exerciseId.value},
               ${WorkoutSetExerciseTargetColumns.setNumber.value}
    ''';
    return _setExerciseTargetDao.rawSelect(query, [
      workoutId,
      workoutVersion,
      effectiveAtOrBefore,
    ], trx);
  }

  Future<List<WorkoutSetExerciseTarget>> loadAllVersionTargets({
    required int workoutId,
    required int workoutVersion,
    Transaction? trx,
  }) {
    final query = WhereBuilder()
      ..and(WorkoutSetExerciseTargetColumns.workoutId.equal, workoutId)
      ..and(
        WorkoutSetExerciseTargetColumns.workoutVersion.equal,
        workoutVersion,
      );
    return _setExerciseTargetDao.selectMany(
      where: query.where,
      whereArgs: query.args,
      trx: trx,
    );
  }

  Map<int, List<WorkoutSetExerciseTarget>> resolveActiveTargetsBySetExercise(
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
      if (isNewerTarget(row, existing)) {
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
  }) async {
    try {
      final int resolvedVersion;
      if (version != null) {
        resolvedVersion = version;
      } else {
        final workout = await _workoutDao.selectOne(workoutId);
        if (workout == null) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout not found',
            ),
          );
        }
        resolvedVersion = workout.version;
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

      final results = await Future.wait([
        _setExerciseDao.selectMany(
          where: setExerciseQuery.where,
          whereArgs: setExerciseQuery.args,
        ),
        _setExerciseOptionDao.selectMany(
          where: optionQuery.where,
          whereArgs: optionQuery.args,
          orderBy: [
            WorkoutSetExerciseOptionColumns.workoutSetExerciseId.orderAsc,
            WorkoutSetExerciseOptionColumns.position.orderAsc,
          ],
        ),
        loadActiveVersionTargets(
          workoutId: workoutId,
          workoutVersion: resolvedVersion,
          effectiveAtOrBefore: resolvedAsOf,
        ),
      ]);

      final setExercises = results[0] as List<WorkoutSetExercise>;
      final options = results[1] as List<WorkoutSetExerciseOption>;
      final targets = results[2] as List<WorkoutSetExerciseTarget>;
      if (targets.isEmpty) {
        return ok(const {});
      }

      final Map<int, List<int>> optionExerciseIdsBySetExerciseId = {};
      for (final opt in options) {
        optionExerciseIdsBySetExerciseId
            .putIfAbsent(opt.workoutSetExerciseId, () => [])
            .add(opt.exerciseId);
      }

      final resolved = resolveActiveTargetsBySetExercise(
        targets,
        primaryExerciseIdBySetExerciseId: {
          for (final se in setExercises) se.id!: se.exerciseId,
        },
        optionExerciseIdsBySetExerciseId: optionExerciseIdsBySetExerciseId,
      );

      return ok({
        for (final entry in resolved.entries)
          entry.key: entry.value
              .map(WorkoutSetExerciseTargetDto.fromModel)
              .toList(),
      });
    } catch (e, st) {
      _logger.severe('Failed to load active workout targets', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to load active workout targets',
        ),
      );
    }
  }

  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  getHistory({
    required int workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
    int? limit,
    int? offset,
  }) async {
    if (limit != null && limit <= 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Target history limit must be greater than 0',
        ),
      );
    }
    if (offset != null && offset < 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Target history offset cannot be negative',
        ),
      );
    }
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
        limit: limit,
        offset: offset,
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

  Future<
    Result<
      ({
        Map<int, List<WorkoutSetExerciseTarget>>
        carriedForwardTargetsByOldSetExerciseId,
        Map<int, List<WorkoutSetExerciseTarget>> existingTargetsBySetExerciseId,
      }),
      ServiceError<SingleErrorTypes>
    >
  >
  prepareBatchTargetContext({
    required int workoutId,
    required int sourceVersion,
    required int targetVersion,
    required bool updateVersion,
    required List<WorkoutSetUpsertInput> setsToCreate,
    required List<WorkoutSetUpsertInput> setsToUpdate,
    required int now,
    required Transaction txn,
  }) async {
    try {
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
          final prevTargets = await loadActiveVersionTargets(
            workoutId: workoutId,
            workoutVersion: sourceVersion,
            effectiveAtOrBefore: now,
            trx: txn,
          );
          final resolvedPrevTargets = resolveActiveTargetsBySetExercise(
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
          final existingTargets = await loadAllVersionTargets(
            workoutId: workoutId,
            workoutVersion: targetVersion,
            trx: txn,
          );
          for (final target in existingTargets) {
            existingTargetsBySetExerciseId
                .putIfAbsent(target.workoutSetExerciseId, () => [])
                .add(target);
          }
        }
      }

      return ok((
        carriedForwardTargetsByOldSetExerciseId:
            carriedForwardTargetsByOldSetExerciseId,
        existingTargetsBySetExerciseId: existingTargetsBySetExerciseId,
      ));
    } catch (e, st) {
      _logger.severe('Failed to prepare batch target context', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to prepare workout targets',
        ),
      );
    }
  }

  Future<Result<List<WorkoutSetExerciseTargetDto>, ServiceError<E>>>
  insertTargetsForSetExercise<E extends ErrorTypes>({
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
    required E failureType,
    bool returnDtos = false,
  }) async {
    if (targets.isEmpty) return ok(const []);
    try {
      final Batch batch = txn.batch();
      final List<WorkoutSetExerciseTarget> built = [];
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
        built.add(target);
        batch.insert(WorkoutSetExerciseTarget.table, target.toMap());
      }

      if (!returnDtos) {
        await batch.commit(noResult: true);
        return ok(const []);
      }

      final List<Object?> insertedIds = await batch.commit(noResult: false);
      final List<WorkoutSetExerciseTargetDto> created = [];
      for (int i = 0; i < built.length; i++) {
        created.add(
          WorkoutSetExerciseTargetDto.fromModel(
            built[i].copyWith(id: Nullable(insertedIds[i] as int)),
          ),
        );
      }
      return ok(created);
    } catch (e, st) {
      _logger.severe('Failed to insert workout set exercise targets', e, st);
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to insert workout set exercise targets',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> carryForwardTargets({
    required List<WorkoutSetExerciseTarget> previousTargets,
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
    required int now,
    required Transaction txn,
  }) async {
    if (previousTargets.isEmpty) return ok(null);
    try {
      final Batch batch = txn.batch();
      int count = 0;
      for (final prev in previousTargets) {
        if (!_isTargetCompatible(
          prev,
          allowedExerciseIds: allowedExerciseIds,
          maxAllowedSets: maxAllowedSets,
        )) {
          continue;
        }
        final carried = WorkoutSetExerciseTarget(
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          workoutSetId: workoutSetId,
          workoutSetExerciseId: workoutSetExerciseId,
          exerciseId: prev.exerciseId,
          setNumber: prev.setNumber,
          targetReps: prev.targetReps,
          targetWeight: prev.targetWeight,
          effectiveFrom: prev.effectiveFrom,
          createdBy: prev.createdBy,
          createdAt: now,
          updatedAt: now,
        );
        batch.insert(WorkoutSetExerciseTarget.table, carried.toMap());
        count++;
      }
      if (count > 0) {
        await batch.commit(noResult: true);
      }
      return ok(null);
    } catch (e, st) {
      _logger.severe('Failed to carry forward workout targets', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to carry forward workout targets',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> pruneOrphanedTargets({
    required List<WorkoutSetExerciseTarget> existingTargets,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
    required Transaction txn,
  }) async {
    if (existingTargets.isEmpty) return ok(null);
    final List<int> idsToDelete = [
      for (final target in existingTargets)
        if (!_isTargetCompatible(
          target,
          allowedExerciseIds: allowedExerciseIds,
          maxAllowedSets: maxAllowedSets,
        ))
          target.id!,
    ];
    if (idsToDelete.isEmpty) return ok(null);
    return deleteManyInChunks(
      failureType: SingleErrorTypes.operationFailure,
      dao: _setExerciseTargetDao,
      column: WorkoutSetExerciseTargetColumns.id,
      values: idsToDelete,
      trx: txn,
    );
  }

  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  upsertWorkoutTargets({
    required int workoutId,
    required List<WorkoutSetExerciseTargetUpsertInput> targets,
  }) async {
    for (final target in targets) {
      final scalarResult = _validateTargetScalarFields(
        setNumber: target.setNumber,
        targetReps: target.targetReps,
        targetWeight: target.targetWeight,
        effectiveFrom: target.effectiveFrom,
        invalidInputType: SingleErrorTypes.invalidInput,
      );
      if (scalarResult.isErr()) return err(scalarResult.error);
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

        final scope = await _loadWorkoutTargetScope(
          workoutId: workoutId,
          workoutVersion: workout.version,
          txn: txn,
        );
        final validationResult = _validateUpsertTargets(
          targets: targets,
          scope: scope,
          now: now,
        );
        if (validationResult.isErr()) return err(validationResult.error);

        final validatedEntries = validationResult.value;
        final existingByScope = await _loadExistingTargetsForUpserts(
          workoutId: workoutId,
          workoutVersion: workout.version,
          validatedEntries: validatedEntries,
          txn: txn,
        );

        return await _applyTargetUpserts(
          workoutId: workoutId,
          workoutVersion: workout.version,
          validatedEntries: validatedEntries,
          existingByScope: existingByScope,
          now: now,
          txn: txn,
        );
      });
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

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutTarget({
    required int workoutId,
    required int targetId,
  }) async {
    try {
      return await _setExerciseTargetDao
          .startTransaction<Result<void, ServiceError<SingleErrorTypes>>>((
            txn,
          ) async {
            final target = await _setExerciseTargetDao.selectOne(targetId, txn);
            if (target == null) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Workout target not found',
                ),
              );
            }
            final workout = await _workoutDao.selectOne(workoutId, txn);
            if (workout == null) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Workout not found',
                ),
              );
            }
            if (target.workoutId != workoutId) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description: 'Workout target does not belong to this workout',
                ),
              );
            }
            if (target.workoutVersion != workout.version) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description:
                      'Cannot delete target from a historical workout version',
                ),
              );
            }

            final bool deleted = await _setExerciseTargetDao.deleteOne(
              targetId,
              txn,
            );
            if (!deleted) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Workout target not found',
                ),
              );
            }
            return ok(null);
          });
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

  Future<_WorkoutTargetScope> _loadWorkoutTargetScope({
    required int workoutId,
    required int workoutVersion,
    required Transaction txn,
  }) async {
    final setQuery = WhereBuilder()
      ..and(WorkoutSetColumns.workoutId.equal, workoutId)
      ..and(WorkoutSetColumns.workoutVersion.equal, workoutVersion);
    final setExerciseQuery = WhereBuilder()
      ..and(WorkoutSetExerciseColumns.workoutId.equal, workoutId)
      ..and(WorkoutSetExerciseColumns.workoutVersion.equal, workoutVersion);
    final optionQuery = WhereBuilder()
      ..and(WorkoutSetExerciseOptionColumns.workoutId.equal, workoutId)
      ..and(
        WorkoutSetExerciseOptionColumns.workoutVersion.equal,
        workoutVersion,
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

    final Map<int, Set<int>> allowedExercisesBySetExerciseId = {
      for (final se in currentSetExercises) se.id!: <int>{se.exerciseId},
    };
    for (final opt in currentOptions) {
      allowedExercisesBySetExerciseId[opt.workoutSetExerciseId]?.add(
        opt.exerciseId,
      );
    }

    return _WorkoutTargetScope(
      setById: {for (final s in currentSets) s.id!: s},
      setExerciseById: {for (final se in currentSetExercises) se.id!: se},
      allowedExercisesBySetExerciseId: allowedExercisesBySetExerciseId,
    );
  }

  Result<List<_ValidatedTargetUpsert>, ServiceError<SingleErrorTypes>>
  _validateUpsertTargets({
    required List<WorkoutSetExerciseTargetUpsertInput> targets,
    required _WorkoutTargetScope scope,
    required int now,
  }) {
    final Set<(int, int, int?, int)> seenKeys = {};
    final List<_ValidatedTargetUpsert> validatedEntries = [];

    for (final input in targets) {
      final setExercise = scope.setExerciseById[input.workoutSetExerciseId];
      if (setExercise == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Workout set exercise does not belong to the current workout version',
          ),
        );
      }
      final workoutSet = scope.setById[setExercise.workoutSetId];
      if (workoutSet == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.operationFailure,
            description: 'Parent workout set not found',
          ),
        );
      }
      final int maxAllowedSets = workoutSet.maxSets ?? workoutSet.minSets;
      if (input.setNumber != null && input.setNumber! > maxAllowedSets) {
        return err(
          ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Target set number ${input.setNumber} exceeds set count $maxAllowedSets',
          ),
        );
      }

      final int resolvedExerciseId = input.exerciseId ?? setExercise.exerciseId;
      final allowedExercises =
          scope.allowedExercisesBySetExerciseId[setExercise.id!]!;
      if (!allowedExercises.contains(resolvedExerciseId)) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Target exercise is not assigned to this workout set exercise',
          ),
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
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Duplicate target entry for the same exercise, set number, and effective timestamp',
          ),
        );
      }

      validatedEntries.add(
        _ValidatedTargetUpsert(
          setExercise: setExercise,
          resolvedExerciseId: resolvedExerciseId,
          setNumber: input.setNumber,
          targetReps: input.targetReps,
          targetWeight: input.targetWeight,
          resolvedEffectiveFrom: resolvedEffectiveFrom,
        ),
      );
    }

    return ok(validatedEntries);
  }

  Future<Map<_TargetScope, List<WorkoutSetExerciseTarget>>>
  _loadExistingTargetsForUpserts({
    required int workoutId,
    required int workoutVersion,
    required List<_ValidatedTargetUpsert> validatedEntries,
    required Transaction txn,
  }) async {
    final Map<_TargetScope, List<WorkoutSetExerciseTarget>> existingByScope =
        {};
    final Set<int> distinctTimestamps = {
      for (final e in validatedEntries) e.resolvedEffectiveFrom,
    };

    if (distinctTimestamps.length == 1 && validatedEntries.length > 5) {
      final rows = await loadActiveVersionTargets(
        workoutId: workoutId,
        workoutVersion: workoutVersion,
        effectiveAtOrBefore: distinctTimestamps.single,
        trx: txn,
      );
      for (final row in rows) {
        existingByScope
            .putIfAbsent((
              row.workoutSetExerciseId,
              row.exerciseId,
              row.setNumber,
            ), () => [])
            .add(row);
      }
      return existingByScope;
    }

    // Deduplicate identical (scope, effectiveFrom) queries while hitting
    // uidx_workout_set_exercise_targets_{default,set_number} in O(log H).
    final Set<(int, int, int?, int)> queriedPairs = {};
    final Map<_TargetScope, Set<int>> seenRowIdsByScope = {};
    for (final entry in validatedEntries) {
      final int setExId = entry.setExercise.id!;
      final queryKey = (
        setExId,
        entry.resolvedExerciseId,
        entry.setNumber,
        entry.resolvedEffectiveFrom,
      );
      if (!queriedPairs.add(queryKey)) continue;

      final query = WhereBuilder()
        ..and(
          WorkoutSetExerciseTargetColumns.workoutSetExerciseId.equal,
          setExId,
        )
        ..and(
          WorkoutSetExerciseTargetColumns.exerciseId.equal,
          entry.resolvedExerciseId,
        )
        ..and(
          WorkoutSetExerciseTargetColumns.effectiveFrom.lessThanOrEqual,
          entry.resolvedEffectiveFrom,
        );
      if (entry.setNumber == null) {
        query.and(WorkoutSetExerciseTargetColumns.setNumber.isNull);
      } else {
        query.and(
          WorkoutSetExerciseTargetColumns.setNumber.equal,
          entry.setNumber,
        );
      }

      final rows = await _setExerciseTargetDao.selectMany(
        where: query.where,
        whereArgs: query.args,
        orderBy: [WorkoutSetExerciseTargetColumns.effectiveFrom.orderDesc],
        limit: 1,
        trx: txn,
      );
      if (rows.isEmpty) continue;
      final row = rows.single;
      final scope = (setExId, entry.resolvedExerciseId, entry.setNumber);
      final seenIds = seenRowIdsByScope.putIfAbsent(scope, () => {});
      if (row.id == null || seenIds.add(row.id!)) {
        existingByScope.putIfAbsent(scope, () => []).add(row);
      }
    }
    return existingByScope;
  }

  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  _applyTargetUpserts({
    required int workoutId,
    required int workoutVersion,
    required List<_ValidatedTargetUpsert> validatedEntries,
    required Map<_TargetScope, List<WorkoutSetExerciseTarget>> existingByScope,
    required int now,
    required Transaction txn,
  }) async {
    final Batch batch = txn.batch();
    int batchOpCount = 0;

    // Track output slots as either an already-known DTO or a reference to a
    // planned insert op index (in case a later entry in the same batch is a
    // no-op against that pending insert).
    final List<
      ({
        WorkoutSetExerciseTargetDto? dto,
        int? insertOpIndex,
        WorkoutSetExerciseTarget? insertModel,
      })
    >
    outputSlots = [];

    // Track pending inserts per scope so later entries in the same batch
    // can resolve no-ops / same-ts updates deterministically.
    final Map<
      _TargetScope,
      List<({WorkoutSetExerciseTarget model, int insertOpIndex})>
    >
    pendingByScope = {};

    for (final entry in validatedEntries) {
      final scope = (
        entry.setExercise.id!,
        entry.resolvedExerciseId,
        entry.setNumber,
      );
      final scopeRows = existingByScope[scope];
      final pendingRows = pendingByScope[scope];

      WorkoutSetExerciseTarget? latest;
      int? latestPendingInsertOpIndex;

      if (scopeRows != null) {
        for (final row in scopeRows) {
          if (row.effectiveFrom > entry.resolvedEffectiveFrom) continue;
          if (isNewerTarget(row, latest)) {
            latest = row;
          }
        }
      }
      if (pendingRows != null) {
        for (final pending in pendingRows) {
          if (pending.model.effectiveFrom > entry.resolvedEffectiveFrom) {
            continue;
          }
          // Pending inserts in this batch have no DB id yet, so strictly prefer
          // a pending insert on equal effectiveFrom or higher effectiveFrom.
          if (latest == null ||
              pending.model.effectiveFrom >= latest.effectiveFrom) {
            latest = pending.model;
            latestPendingInsertOpIndex = pending.insertOpIndex;
          }
        }
      }

      if (latest != null &&
          latest.targetReps == entry.targetReps &&
          latest.targetWeight == entry.targetWeight) {
        if (latestPendingInsertOpIndex != null) {
          outputSlots.add((
            dto: null,
            insertOpIndex: latestPendingInsertOpIndex,
            insertModel: latest,
          ));
        } else {
          outputSlots.add((
            dto: WorkoutSetExerciseTargetDto.fromModel(latest),
            insertOpIndex: null,
            insertModel: null,
          ));
        }
        continue;
      }

      if (latest != null &&
          latest.effectiveFrom == entry.resolvedEffectiveFrom &&
          latestPendingInsertOpIndex == null) {
        final updated = latest.copyWith(
          targetReps: entry.targetReps,
          targetWeight: entry.targetWeight,
          updatedAt: now,
        );
        batch.update(
          WorkoutSetExerciseTarget.table,
          updated.toMap(),
          where: '${WorkoutSetExerciseTargetColumns.id.value} = ?',
          whereArgs: [updated.id],
        );
        batchOpCount++;
        if (scopeRows != null) {
          final int idx = scopeRows.indexOf(latest);
          if (idx >= 0) scopeRows[idx] = updated;
        }
        outputSlots.add((
          dto: WorkoutSetExerciseTargetDto.fromModel(updated),
          insertOpIndex: null,
          insertModel: null,
        ));
        continue;
      }

      final newTarget = WorkoutSetExerciseTarget(
        workoutId: workoutId,
        workoutVersion: workoutVersion,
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
      final int opIndex = batchOpCount++;
      batch.insert(WorkoutSetExerciseTarget.table, newTarget.toMap());
      pendingByScope.putIfAbsent(scope, () => []).add((
        model: newTarget,
        insertOpIndex: opIndex,
      ));
      outputSlots.add((
        dto: null,
        insertOpIndex: opIndex,
        insertModel: newTarget,
      ));
    }

    final List<Object?> batchResults = batchOpCount == 0
        ? const []
        : await batch.commit(noResult: false);

    final List<WorkoutSetExerciseTargetDto> results = [];
    for (final slot in outputSlots) {
      if (slot.dto != null) {
        results.add(slot.dto!);
      } else {
        final int insertedId = batchResults[slot.insertOpIndex!] as int;
        results.add(
          WorkoutSetExerciseTargetDto.fromModel(
            slot.insertModel!.copyWith(id: Nullable(insertedId)),
          ),
        );
      }
    }
    return ok(results);
  }
}
