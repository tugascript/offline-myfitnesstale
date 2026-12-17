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
import '../../services/common.dart';
import '../../services/sqlite/dao.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/repository_helpers.dart';
import './dtos/workout_set_exercise_target_dto.dart';
import './inputs/workout_set_exercise_target_input.dart';
import './inputs/workout_set_exercise_target_upsert_input.dart';
import './inputs/workout_set_upsert_input.dart';

typedef _TargetScope = (int setExerciseId, int exerciseId, int? setNumber);

typedef InlineTargetValidationEntry = ({
  List<WorkoutSetExerciseTargetInput> targets,
  int primaryExerciseId,
  Set<int> allowedExerciseIds,
  int maxAllowedSets,
});

final class _ValidatedTargetUpsert {
  final WorkoutSetExercise setExercise;
  final int resolvedExerciseId;
  final int? setNumber;
  final int? targetReps;
  final int? targetWeight;
  final int resolvedEffectiveFrom;

  const _ValidatedTargetUpsert({
    required this.setExercise,
    required this.resolvedExerciseId,
    required this.setNumber,
    required this.targetReps,
    required this.targetWeight,
    required this.resolvedEffectiveFrom,
  });

  bool get isClear => targetReps == null && targetWeight == null;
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
  static const int _unmappedExerciseSortOrder = 1 << 20;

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
    required int? targetReps,
    required int? targetWeight,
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
    if ((targetReps == null) != (targetWeight == null)) {
      return err(
        ServiceError(
          type: invalidInputType,
          description:
              'Target reps and weight must both be provided or both be null',
        ),
      );
    }
    if (targetReps != null && targetReps <= 0) {
      return err(
        ServiceError(
          type: invalidInputType,
          description: 'Target reps must be greater than 0',
        ),
      );
    }
    if (targetWeight != null && targetWeight < 0) {
      return err(
        ServiceError(
          type: invalidInputType,
          description: 'Target weight cannot be negative',
        ),
      );
    }
    if (effectiveFrom != null &&
        (effectiveFrom < 0 || effectiveFrom > DateUtilities.maxUnixSeconds)) {
      return err(
        ServiceError(
          type: invalidInputType,
          description:
              'Target effectiveFrom must be between 0 and ${DateUtilities.maxUnixSeconds}',
        ),
      );
    }
    return ok(null);
  }

  Result<void, ServiceError<E>>
  validateInlineTargetEntries<E extends ErrorTypes>({
    required Iterable<InlineTargetValidationEntry> entries,
    required int now,
    required E invalidInputType,
  }) {
    for (final entry in entries) {
      final result = validateInlineTargets(
        targets: entry.targets,
        primaryExerciseId: entry.primaryExerciseId,
        allowedExerciseIds: entry.allowedExerciseIds,
        maxAllowedSets: entry.maxAllowedSets,
        now: now,
        invalidInputType: invalidInputType,
      );
      if (result.isErr()) return err(result.error);
    }
    return ok(null);
  }

  Result<void, ServiceError<E>> validateInlineTargets<E extends ErrorTypes>({
    required List<WorkoutSetExerciseTargetInput> targets,
    required int primaryExerciseId,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
    required int now,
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

      final int resolvedEffectiveFrom = target.effectiveFrom ?? now;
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

  Future<Result<List<WorkoutSetExerciseTarget>, ServiceError<E>>>
  loadActiveVersionTargets<E extends ErrorTypes>({
    required int workoutId,
    required int workoutVersion,
    required int effectiveAtOrBefore,
    required E failureType,
    Transaction? trx,
  }) async {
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
    try {
      final rows = await _setExerciseTargetDao.rawSelect(
        query,
        arguments: [workoutId, workoutVersion, effectiveAtOrBefore],
        trx: trx,
      );
      return ok(rows);
    } catch (e, st) {
      _logger.severe('Failed to load active workout targets', e, st);
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load active workout targets',
        ),
      );
    }
  }

  Future<Result<List<WorkoutSetExerciseTarget>, ServiceError<E>>>
  loadFutureVersionTargets<E extends ErrorTypes>({
    required int workoutId,
    required int workoutVersion,
    required int effectiveAfter,
    required E failureType,
    Transaction? trx,
  }) async {
    final query = WhereBuilder()
      ..and(WorkoutSetExerciseTargetColumns.workoutId.equal, workoutId)
      ..and(
        WorkoutSetExerciseTargetColumns.workoutVersion.equal,
        workoutVersion,
      )
      ..and(
        WorkoutSetExerciseTargetColumns.effectiveFrom.greaterThan,
        effectiveAfter,
      );
    try {
      final rows = await _setExerciseTargetDao.selectMany(
        where: query.where,
        whereArgs: query.args,
        orderBy: [
          WorkoutSetExerciseTargetColumns.effectiveFrom.orderAsc,
          WorkoutSetExerciseTargetColumns.id.orderAsc,
        ],
        trx: trx,
      );
      return ok(rows);
    } catch (e, st) {
      _logger.severe('Failed to load future workout targets', e, st);
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load future workout targets',
        ),
      );
    }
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
          entry.value.values.where((target) => !target.isCleared).toList()
            ..sort((a, b) {
              final int aOrder =
                  exerciseOrder[a.exerciseId] ?? _unmappedExerciseSortOrder;
              final int bOrder =
                  exerciseOrder[b.exerciseId] ?? _unmappedExerciseSortOrder;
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
      if (resolved.isNotEmpty) {
        result[setExerciseId] = resolved;
      }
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
      final targetsResult = await loadActiveVersionTargets(
        workoutId: workoutId,
        workoutVersion: resolvedVersion,
        effectiveAtOrBefore: resolvedAsOf,
        failureType: SingleErrorTypes.operationFailure,
      );
      if (targetsResult.isErr()) return err(targetsResult.error);
      final targets = targetsResult.value;
      if (targets.isEmpty) {
        return ok(const {});
      }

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
      ]);

      final setExercises = results[0] as List<WorkoutSetExercise>;
      final options = results[1] as List<WorkoutSetExerciseOption>;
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
    Result<
      PaginatedDto<WorkoutSetExerciseTargetDto, WorkoutSetExerciseTarget>,
      ServiceError<SingleErrorTypes>
    >
  >
  getHistory({
    required int workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    if (limit <= 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Target history limit must be greater than 0',
        ),
      );
    }
    if (offset < 0) {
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

      final pageResult = await fetchPaginatedWithTotal(
        failureType: SingleErrorTypes.operationFailure,
        dao: _setExerciseTargetDao,
        limit: limit,
        offset: offset,
        where: query.where,
        whereArgs: query.args,
        orderBy: [
          WorkoutSetExerciseTargetColumns.effectiveFrom.orderDesc,
          WorkoutSetExerciseTargetColumns.id.orderDesc,
        ],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (rows, total) = pageResult.value;
      return ok(
        PaginatedDto.mapData(
          data: rows,
          mapper: WorkoutSetExerciseTargetDto.fromModel,
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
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
      Map<int, List<WorkoutSetExerciseTarget>>,
      ServiceError<SingleErrorTypes>
    >
  >
  loadCarryForwardTargets({
    required int workoutId,
    required int sourceVersion,
    required List<WorkoutSetUpsertInput> setsToCreate,
    required int now,
    required Transaction txn,
  }) async {
    try {
      final Set<int> carryForwardIds = {
        for (final setInput in setsToCreate)
          for (final ex in setInput.exercises)
            if (ex.id != null &&
                (ex.targets == null || ex.replacePrimaryTargetsOnly))
              ex.id!,
      };
      if (carryForwardIds.isEmpty) return ok(const {});

      // Carry forward {latest <= now} ∪ {all > now} per scope so scheduled
      // future target progressions survive workout template version bumps.
      final activeTargetsResult = await loadActiveVersionTargets(
        workoutId: workoutId,
        workoutVersion: sourceVersion,
        effectiveAtOrBefore: now,
        failureType: SingleErrorTypes.operationFailure,
        trx: txn,
      );
      if (activeTargetsResult.isErr()) return err(activeTargetsResult.error);
      final futureTargetsResult = await loadFutureVersionTargets(
        workoutId: workoutId,
        workoutVersion: sourceVersion,
        effectiveAfter: now,
        failureType: SingleErrorTypes.operationFailure,
        trx: txn,
      );
      if (futureTargetsResult.isErr()) return err(futureTargetsResult.error);
      final resolvedActive = resolveActiveTargetsBySetExercise(
        activeTargetsResult.value,
      );

      final Map<int, List<WorkoutSetExerciseTarget>> byOldSetExerciseId = {};
      for (final id in carryForwardIds) {
        final active = resolvedActive[id];
        if (active != null && active.isNotEmpty) {
          byOldSetExerciseId[id] = [...active];
        }
      }
      for (final future in futureTargetsResult.value) {
        if (!carryForwardIds.contains(future.workoutSetExerciseId)) continue;
        byOldSetExerciseId
            .putIfAbsent(future.workoutSetExerciseId, () => [])
            .add(future);
      }

      return ok(byOldSetExerciseId);
    } catch (e, st) {
      _logger.severe('Failed to load carry-forward workout targets', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to prepare workout targets',
        ),
      );
    }
  }

  void _enqueueTargets(
    Batch batch,
    Iterable<WorkoutSetExerciseTarget> targets,
  ) {
    final rows = [for (final target in targets) target.toMap()];
    Dao.enqueueMultiRowInsert(
      batch,
      tableName: WorkoutSetExerciseTarget.table,
      rows: rows,
      ignoreConflicts: false,
    );
  }

  List<WorkoutSetExerciseTarget> _buildInlineTargetModels({
    required List<WorkoutSetExerciseTargetInput> targets,
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required int primaryExerciseId,
    required CreatedBy createdBy,
    required int now,
  }) {
    return [
      for (final input in targets)
        WorkoutSetExerciseTarget(
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          workoutSetId: workoutSetId,
          workoutSetExerciseId: workoutSetExerciseId,
          exerciseId: input.exerciseId ?? primaryExerciseId,
          setNumber: input.setNumber,
          targetReps: input.targetReps,
          targetWeight: input.targetWeight,
          effectiveFrom: input.effectiveFrom ?? now,
          createdBy: createdBy,
          createdAt: now,
          updatedAt: now,
        ),
    ];
  }

  Future<Result<List<WorkoutSetExerciseTarget>, ServiceError<E>>>
  insertTargetsForSetExercise<E extends ErrorTypes>({
    required List<WorkoutSetExerciseTargetInput> targets,
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required int primaryExerciseId,
    required CreatedBy createdBy,
    required int now,
    required Transaction txn,
    required E failureType,
  }) async {
    if (targets.isEmpty) return ok(const []);
    try {
      final built = _buildInlineTargetModels(
        targets: targets,
        workoutId: workoutId,
        workoutVersion: workoutVersion,
        workoutSetId: workoutSetId,
        workoutSetExerciseId: workoutSetExerciseId,
        primaryExerciseId: primaryExerciseId,
        createdBy: createdBy,
        now: now,
      );
      final Batch batch = txn.batch();
      for (final target in built) {
        batch.insert(WorkoutSetExerciseTarget.table, target.toMap());
      }
      final List<Object?> insertedIds = await batch.commit(noResult: false);
      return ok([
        for (int i = 0; i < built.length; i++)
          built[i].copyWith(id: Nullable(insertedIds[i] as int)),
      ]);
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

  void enqueueInlineTargets({
    required Batch batch,
    required List<WorkoutSetExerciseTargetInput> targets,
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required int primaryExerciseId,
    required CreatedBy createdBy,
    required int now,
  }) {
    final built = _buildInlineTargetModels(
      targets: targets,
      workoutId: workoutId,
      workoutVersion: workoutVersion,
      workoutSetId: workoutSetId,
      workoutSetExerciseId: workoutSetExerciseId,
      primaryExerciseId: primaryExerciseId,
      createdBy: createdBy,
      now: now,
    );
    _enqueueTargets(batch, built);
  }

  void enqueueCarryForwardTargets({
    required Batch batch,
    required List<WorkoutSetExerciseTarget> previousTargets,
    required int workoutId,
    required int workoutVersion,
    required int workoutSetId,
    required int workoutSetExerciseId,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
    required int now,
  }) {
    final List<WorkoutSetExerciseTarget> carried = [
      for (final prev in previousTargets)
        if (_isTargetCompatible(
          prev,
          allowedExerciseIds: allowedExerciseIds,
          maxAllowedSets: maxAllowedSets,
        ))
          WorkoutSetExerciseTarget(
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
          ),
    ];
    _enqueueTargets(batch, carried);
  }

  void enqueuePruneOrphanedTargets({
    required Batch batch,
    required int workoutSetExerciseId,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
  }) {
    if (allowedExerciseIds.isEmpty) {
      batch.delete(
        WorkoutSetExerciseTarget.table,
        where: WorkoutSetExerciseTargetColumns.workoutSetExerciseId.equal,
        whereArgs: [workoutSetExerciseId],
      );
      return;
    }

    final allowedIds = allowedExerciseIds.toList();
    final placeholders = List.filled(allowedIds.length, '?').join(', ');
    batch.delete(
      WorkoutSetExerciseTarget.table,
      where:
          '${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.equal} '
          'AND (${WorkoutSetExerciseTargetColumns.exerciseId.value} NOT IN ($placeholders) '
          'OR ${WorkoutSetExerciseTargetColumns.setNumber.greaterThan})',
      whereArgs: [workoutSetExerciseId, ...allowedIds, maxAllowedSets],
    );
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> pruneOrphanedTargets({
    required int workoutSetExerciseId,
    required Set<int> allowedExerciseIds,
    required int maxAllowedSets,
    required Transaction txn,
  }) async {
    try {
      if (allowedExerciseIds.isEmpty) {
        await _setExerciseTargetDao.deleteMany(
          where: WorkoutSetExerciseTargetColumns.workoutSetExerciseId.equal,
          whereArgs: [workoutSetExerciseId],
          trx: txn,
        );
        return ok(null);
      }

      final allowedIds = allowedExerciseIds.toList();
      final placeholders = List.filled(allowedIds.length, '?').join(', ');
      await _setExerciseTargetDao.deleteMany(
        where:
            '${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.equal} '
            'AND (${WorkoutSetExerciseTargetColumns.exerciseId.value} NOT IN ($placeholders) '
            'OR ${WorkoutSetExerciseTargetColumns.setNumber.greaterThan})',
        whereArgs: [workoutSetExerciseId, ...allowedIds, maxAllowedSets],
        trx: txn,
      );
      return ok(null);
    } catch (e, st) {
      _logger.severe('Failed to prune orphaned workout targets', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to prune orphaned workout targets',
        ),
      );
    }
  }

  /// Appends or updates target timeline entries on the current `workout.version`.
  ///
  /// Retroactive `effectiveFrom` timestamps are intentionally allowed on the
  /// current version (which also affects `targetsAsOf: startedAt` resolution for
  /// sessions recorded on this version), while historical frozen versions
  /// (`v1..v(n-1)`) remain immutable.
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

        final scopeResult = await _loadWorkoutTargetScope(
          workoutId: workoutId,
          workoutVersion: workout.version,
          txn: txn,
        );
        if (scopeResult.isErr()) return err(scopeResult.error);
        final validationResult = _validateUpsertTargets(
          targets: targets,
          scope: scopeResult.value,
          now: now,
        );
        if (validationResult.isErr()) return err(validationResult.error);

        final validatedEntries = validationResult.value;
        final rowsResult = await _loadExistingTargetsForUpserts(
          validatedEntries: validatedEntries,
          txn: txn,
        );
        if (rowsResult.isErr()) return err(rowsResult.error);

        return await _applyTargetUpserts(
          workoutId: workoutId,
          workoutVersion: workout.version,
          validatedEntries: validatedEntries,
          rowsByScope: rowsResult.value,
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

  /// Deletes a single target row belonging to [workoutId] and its current
  /// `workout.version`.
  ///
  /// Deleting an observed target on the current version is intentionally
  /// allowed (falling back to the next earlier target for `targetsAsOf`
  /// resolution), while historical frozen versions (`v1..v(n-1)`) are rejected.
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
            if (target.workoutId != workoutId) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description: 'Workout target does not belong to this workout',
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
            if (target.workoutVersion != workout.version) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description:
                      'Cannot delete target from a historical workout version',
                ),
              );
            }

            await _setExerciseTargetDao.deleteOne(targetId, txn);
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

  Future<Result<_WorkoutTargetScope, ServiceError<SingleErrorTypes>>>
  _loadWorkoutTargetScope({
    required int workoutId,
    required int workoutVersion,
    required Transaction txn,
  }) async {
    try {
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

      return ok(
        _WorkoutTargetScope(
          setById: {for (final s in currentSets) s.id!: s},
          setExerciseById: {for (final se in currentSetExercises) se.id!: se},
          allowedExercisesBySetExerciseId: allowedExercisesBySetExerciseId,
        ),
      );
    } catch (e, st) {
      _logger.severe('Failed to load workout target scope', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to load workout target scope',
        ),
      );
    }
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

  Future<
    Result<
      Map<
        _TargetScope,
        List<({WorkoutSetExerciseTarget model, int? insertOpIndex})>
      >,
      ServiceError<SingleErrorTypes>
    >
  >
  _loadExistingTargetsForUpserts({
    required List<_ValidatedTargetUpsert> validatedEntries,
    required Transaction txn,
  }) async {
    final List<int> touchedSetExerciseIds = {
      for (final entry in validatedEntries) entry.setExercise.id!,
    }.toList();
    int maxEffectiveFrom = validatedEntries.first.resolvedEffectiveFrom;
    for (final entry in validatedEntries.skip(1)) {
      if (entry.resolvedEffectiveFrom > maxEffectiveFrom) {
        maxEffectiveFrom = entry.resolvedEffectiveFrom;
      }
    }

    const int chunkSize = kMaxSqlVariables - 1;
    final Map<
      _TargetScope,
      List<({WorkoutSetExerciseTarget model, int? insertOpIndex})>
    >
    rowsByScope = {};

    try {
      for (int i = 0; i < touchedSetExerciseIds.length; i += chunkSize) {
        final int end = i + chunkSize < touchedSetExerciseIds.length
            ? i + chunkSize
            : touchedSetExerciseIds.length;
        final chunk = touchedSetExerciseIds.sublist(i, end);
        final rows = await _setExerciseTargetDao.selectMany(
          where:
              '${WorkoutSetExerciseTargetColumns.workoutSetExerciseId.inList(chunk.length)} '
              'AND ${WorkoutSetExerciseTargetColumns.effectiveFrom.lessThanOrEqual}',
          whereArgs: [...chunk, maxEffectiveFrom],
          trx: txn,
        );
        for (final row in rows) {
          rowsByScope
              .putIfAbsent((
                row.workoutSetExerciseId,
                row.exerciseId,
                row.setNumber,
              ), () => [])
              .add((model: row, insertOpIndex: null));
        }
      }
      return ok(rowsByScope);
    } catch (e, st) {
      _logger.severe('Failed to load existing workout targets', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to load existing workout targets',
        ),
      );
    }
  }

  Future<
    Result<List<WorkoutSetExerciseTargetDto>, ServiceError<SingleErrorTypes>>
  >
  _applyTargetUpserts({
    required int workoutId,
    required int workoutVersion,
    required List<_ValidatedTargetUpsert> validatedEntries,
    required Map<
      _TargetScope,
      List<({WorkoutSetExerciseTarget model, int? insertOpIndex})>
    >
    rowsByScope,
    required int now,
    required Transaction txn,
  }) async {
    final Batch batch = txn.batch();
    final List<({WorkoutSetExerciseTarget model, int? insertOpIndex})?>
    outputSlots = List.filled(validatedEntries.length, null);

    // Process chronologically so out-of-order timestamps within a scope
    // resolve against the true prior revision, then map back to input order.
    final indexed =
        [
          for (int i = 0; i < validatedEntries.length; i++)
            (index: i, entry: validatedEntries[i]),
        ]..sort((a, b) {
          final cmp = a.entry.resolvedEffectiveFrom.compareTo(
            b.entry.resolvedEffectiveFrom,
          );
          return cmp != 0 ? cmp : a.index.compareTo(b.index);
        });

    for (final (:index, :entry) in indexed) {
      final scope = (
        entry.setExercise.id!,
        entry.resolvedExerciseId,
        entry.setNumber,
      );
      final scopeRows = rowsByScope.putIfAbsent(scope, () => []);

      ({WorkoutSetExerciseTarget model, int? insertOpIndex})? latest;
      for (final row in scopeRows) {
        if (row.model.effectiveFrom > entry.resolvedEffectiveFrom) continue;
        if (isNewerTarget(row.model, latest?.model)) {
          latest = row;
        }
      }

      if (entry.isClear) {
        if (latest == null || latest.model.isCleared) {
          outputSlots[index] = latest;
          continue;
        }

        if (latest.model.effectiveFrom == entry.resolvedEffectiveFrom) {
          final updated = latest.model.copyWith(
            targetReps: const Nullable(null),
            targetWeight: const Nullable(null),
            updatedAt: now,
          );
          batch.update(
            WorkoutSetExerciseTarget.table,
            updated.toMap(),
            where: '${WorkoutSetExerciseTargetColumns.id.value} = ?',
            whereArgs: [updated.id],
          );
          final slot = (model: updated, insertOpIndex: null);
          scopeRows[scopeRows.indexOf(latest)] = slot;
          outputSlots[index] = slot;
          continue;
        }

        final clearedTarget = WorkoutSetExerciseTarget(
          workoutId: workoutId,
          workoutVersion: workoutVersion,
          workoutSetId: entry.setExercise.workoutSetId,
          workoutSetExerciseId: entry.setExercise.id!,
          exerciseId: entry.resolvedExerciseId,
          setNumber: entry.setNumber,
          targetReps: null,
          targetWeight: null,
          effectiveFrom: entry.resolvedEffectiveFrom,
          createdBy: CreatedBy.user,
          createdAt: now,
          updatedAt: now,
        );
        final int opIndex = batch.length;
        batch.insert(WorkoutSetExerciseTarget.table, clearedTarget.toMap());
        final slot = (model: clearedTarget, insertOpIndex: opIndex);
        scopeRows.add(slot);
        outputSlots[index] = slot;
        continue;
      }

      if (latest != null &&
          !latest.model.isCleared &&
          latest.model.targetReps == entry.targetReps &&
          latest.model.targetWeight == entry.targetWeight) {
        outputSlots[index] = latest;
        continue;
      }

      if (latest != null &&
          latest.model.effectiveFrom == entry.resolvedEffectiveFrom) {
        final updated = latest.model.copyWith(
          targetReps: Nullable(entry.targetReps),
          targetWeight: Nullable(entry.targetWeight),
          updatedAt: now,
        );
        batch.update(
          WorkoutSetExerciseTarget.table,
          updated.toMap(),
          where: '${WorkoutSetExerciseTargetColumns.id.value} = ?',
          whereArgs: [updated.id],
        );
        final slot = (model: updated, insertOpIndex: null);
        scopeRows[scopeRows.indexOf(latest)] = slot;
        outputSlots[index] = slot;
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
      final int opIndex = batch.length;
      batch.insert(WorkoutSetExerciseTarget.table, newTarget.toMap());
      final slot = (model: newTarget, insertOpIndex: opIndex);
      scopeRows.add(slot);
      outputSlots[index] = slot;
    }

    try {
      final List<Object?> batchResults = batch.length == 0
          ? const []
          : await batch.commit(noResult: false);

      return ok([
        for (final slot in outputSlots)
          if (slot != null)
            if (slot.insertOpIndex == null)
              WorkoutSetExerciseTargetDto.fromModel(slot.model)
            else
              WorkoutSetExerciseTargetDto.fromModel(
                slot.model.copyWith(
                  id: Nullable(batchResults[slot.insertOpIndex!] as int),
                ),
              ),
      ]);
    } catch (e, st) {
      _logger.severe('Failed to apply workout target changes', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to apply workout target changes',
        ),
      );
    }
  }
}
