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
import '../../models/sqlite/workout_plan_day_model.dart';
import '../../models/sqlite/workout_plan_day_record_model.dart';
import '../../models/sqlite/workout_plan_record_model.dart';
import '../../models/sqlite/workout_plan_week_model.dart';
import '../../models/sqlite/workout_plan_week_record_model.dart';
import '../../models/sqlite/workout_plan_workout_model.dart';
import '../../models/sqlite/workout_plan_workout_record_model.dart';
import '../../models/sqlite/workout_record_model.dart';
import '../../services/sqlite/dao.dart' show Dao;
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/repository_helpers.dart';
import './dtos/workout_plan_record_dto.dart';
import './dtos/workout_plan_workout_dto.dart';
import './dtos/workout_plan_workout_record_dto.dart';
import './inputs/undo_skip_plan_slot_input.dart';
import './inputs/workout_plan_workout_record_input.dart';
import './utils/workout_plan_schedule_utils.dart';

typedef PlanVersionTemplateTree = ({
  List<WorkoutPlanWeek> weeks,
  List<WorkoutPlanDay> days,
  List<WorkoutPlanWorkout> workouts,
});

typedef UpsertedPlanRecord = ({
  WorkoutPlanRecord record,
  WorkoutPlanWeekRecord weekRecord,
  WorkoutPlanDayRecord dayRecord,
});

final class WorkoutPlanSkipStore {
  final Dao<WorkoutPlanRecord> _workoutPlanRecordDao;
  final Dao<WorkoutPlanWeekRecord> _workoutPlanWeekRecordDao;
  final Dao<WorkoutPlanDayRecord> _workoutPlanDayRecordDao;
  final Dao<WorkoutPlanWorkoutRecord> _workoutPlanWorkoutRecordDao;
  final Dao<WorkoutPlanWorkout> _workoutPlanWorkoutDao;
  final Dao<Workout> _workoutDao;
  final Dao<WorkoutRecord> _workoutRecordDao;
  final Logger _logger;

  final Future<Result<PlanVersionTemplateTree, ServiceError<SingleErrorTypes>>>
  Function(
    int workoutPlanId,
    int planVersion, {
    required SingleErrorTypes failureType,
    required String failureDescription,
    Transaction? txn,
  })
  _loadVersionTemplateTree;

  final Future<Result<WorkoutPlanWeek?, ServiceError<SingleErrorTypes>>>
  Function(
    int workoutPlanId,
    int week, {
    required int planVersion,
    Transaction? txn,
  })
  _findTemplateWeek;

  final Future<Result<WorkoutPlanDay, ServiceError<SingleErrorTypes>>>
  Function({
    required int workoutPlanWeekId,
    required int week,
    required int weekDay,
    Transaction? txn,
  })
  _findTemplateDay;

  final Future<Result<UpsertedPlanRecord, ServiceError<SingleErrorTypes>>>
  Function(
    WorkoutPlanWorkoutRecordInput input,
    Transaction txn, {
    WorkoutPlanRecord? preloadedPlanRecord,
    WorkoutPlanWeek? preloadedTemplateWeek,
    WorkoutPlanDay? preloadedTemplateDay,
    WorkoutPlanWorkout? preloadedTemplateWorkout,
    bool syncHierarchy,
  })
  _upsertWorkoutPlanWorkoutRecordCore;

  final Future<Result<WorkoutPlanRecord, ServiceError<SingleErrorTypes>>>
  Function({
    required WorkoutPlanRecord currentRecord,
    required WorkoutPlanWeekRecord weekRecord,
    required List<WorkoutPlanDayRecord> dayRecords,
    required int now,
    PlanVersionTemplateTree? preloadedTree,
    TemplateTreeIndex? preloadedIndex,
    required Transaction txn,
  })
  _syncCompletionHierarchyInTransaction;

  final Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  Function(WorkoutPlanRecord record)
  _toRecordDtoWithTree;

  static const _noActivePlanRecordError = ServiceError(
    type: SingleErrorTypes.notFound,
    description: 'No active plan record found',
  );
  static const _inactivePlanRecordError = ServiceError(
    type: SingleErrorTypes.invalidInput,
    description: 'The selected workout plan is no longer active',
  );
  static const _optionalSkipError = ServiceError(
    type: SingleErrorTypes.invalidInput,
    description: 'Optional workouts cannot be skipped',
  );
  static const _restDaySkipError = ServiceError(
    type: SingleErrorTypes.invalidInput,
    description: 'Rest days cannot be skipped',
  );

  WorkoutPlanSkipStore({
    required this._workoutPlanRecordDao,
    required this._workoutPlanWeekRecordDao,
    required this._workoutPlanDayRecordDao,
    required this._workoutPlanWorkoutRecordDao,
    required this._workoutPlanWorkoutDao,
    required this._workoutDao,
    required this._workoutRecordDao,
    required this._logger,
    required this._loadVersionTemplateTree,
    required this._findTemplateWeek,
    required this._findTemplateDay,
    required this._upsertWorkoutPlanWorkoutRecordCore,
    required this._syncCompletionHierarchyInTransaction,
    required this._toRecordDtoWithTree,
  });

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  skipPlanWorkout({
    required int workoutPlanRecordId,
    required int week,
    required int day,
    required int workoutPosition,
    required int workoutId,
    int? existingWorkoutRecordId,
  }) async {
    _logger.info(
      'Skipping plan workout week=$week day=$day position=$workoutPosition',
    );
    try {
      final result = await _workoutPlanRecordDao
          .startTransaction<
            Result<WorkoutPlanRecord, ServiceError<SingleErrorTypes>>
          >((txn) async {
            final skipped = await _skipPlanWorkoutInTransaction(
              workoutPlanRecordId: workoutPlanRecordId,
              week: week,
              day: day,
              workoutPosition: workoutPosition,
              workoutId: workoutId,
              existingWorkoutRecordId: existingWorkoutRecordId,
              txn: txn,
            );
            if (skipped.isErr()) return err(skipped.error);
            return ok(skipped.value.record);
          });
      if (result.isErr()) return err(result.error);
      return await _toRecordDtoWithTree(result.value);
    } catch (e) {
      _logger.severe('Failed to skip plan workout', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to skip plan workout',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto?, ServiceError<SingleErrorTypes>>>
  skipPlanDay({
    required int workoutPlanRecordId,
    required int week,
    required int day,
    required List<WorkoutPlanWorkoutDto> planWorkouts,
    List<WorkoutPlanWorkoutRecordDto> existingRecords = const [],
  }) {
    _logger.info('Skipping plan day week=$week day=$day');
    return _skipDaysInTransaction(
      workoutPlanRecordId: workoutPlanRecordId,
      week: week,
      workoutsByDay: {day: planWorkouts},
      existingRecordsByDay: {day: existingRecords},
      failureDescription: 'Failed to skip plan day',
    );
  }

  Future<Result<WorkoutPlanRecordDto?, ServiceError<SingleErrorTypes>>>
  skipPlanWeek({
    required int workoutPlanRecordId,
    required int week,
    required Map<int, List<WorkoutPlanWorkoutDto>> workoutsByDay,
    Map<int, List<WorkoutPlanWorkoutRecordDto>> existingRecordsByDay = const {},
  }) {
    _logger.info('Skipping plan week=$week');
    return _skipDaysInTransaction(
      workoutPlanRecordId: workoutPlanRecordId,
      week: week,
      workoutsByDay: workoutsByDay,
      existingRecordsByDay: existingRecordsByDay,
      failureDescription: 'Failed to skip plan week',
    );
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  undoSkipPlanSlots({
    required int workoutPlanRecordId,
    required int week,
    required List<UndoSkipPlanSlotInput> slots,
  }) async {
    _logger.info(
      'Undoing ${slots.length} skipped plan slots for record $workoutPlanRecordId week=$week',
    );
    try {
      final result = await _workoutPlanRecordDao
          .startTransaction<
            Result<WorkoutPlanRecord, ServiceError<SingleErrorTypes>>
          >((txn) async {
            final planRecord = await _workoutPlanRecordDao.selectOne(
              workoutPlanRecordId,
              txn,
            );
            if (planRecord == null) {
              return err(_noActivePlanRecordError);
            }
            if (planRecord.status == ProgressStatus.abandoned) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.invalidInput,
                  description: 'Cannot undo skip on an abandoned workout plan.',
                ),
              );
            }
            if (slots.isEmpty) {
              return ok(planRecord);
            }

            final now = DateUtilities.getNowUtcUnix();
            final weekWhere = WhereBuilder()
              ..and(
                WorkoutPlanWeekRecordColumns.workoutPlanRecordId.equal,
                workoutPlanRecordId,
              )
              ..and(WorkoutPlanWeekRecordColumns.week.equal, week);
            final weekRecords = await _workoutPlanWeekRecordDao.selectMany(
              where: weekWhere.where,
              whereArgs: weekWhere.args,
              limit: 1,
              trx: txn,
            );
            final weekRecord = weekRecords.firstOrNull;

            final daysToSync = <int, WorkoutPlanDayRecord>{};
            if (weekRecord != null && weekRecord.id != null) {
              final dayNumbers = slots
                  .where((s) => s.week == week)
                  .map((s) => s.day)
                  .toSet();
              if (dayNumbers.isNotEmpty) {
                final placeholders = List.filled(
                  dayNumbers.length,
                  '?',
                ).join(', ');
                final dayWhere =
                    '${WorkoutPlanDayRecordColumns.workoutPlanWeekRecordId.equal} '
                    'AND ${WorkoutPlanDayRecordColumns.day.value} IN ($placeholders)';
                final dayRecords = await _workoutPlanDayRecordDao.selectMany(
                  where: dayWhere,
                  whereArgs: [weekRecord.id!, ...dayNumbers],
                  trx: txn,
                );
                for (final dayRecord in dayRecords) {
                  if (dayRecord.id != null) {
                    daysToSync[dayRecord.id!] = dayRecord;
                  }
                }
              }
            }

            final matchingSlots = slots.where((s) => s.week == week).toList();
            if (matchingSlots.isNotEmpty) {
              final planWorkoutIds = matchingSlots
                  .map((s) => s.planWorkoutRecordId)
                  .toSet();
              final workoutRecordIds = matchingSlots
                  .map((s) => s.workoutRecordId)
                  .toSet();

              final planWorkoutRowsRes = await selectManyInChunks(
                failureType: SingleErrorTypes.operationFailure,
                dao: _workoutPlanWorkoutRecordDao,
                column: WorkoutPlanWorkoutRecordColumns.id,
                values: planWorkoutIds,
                trx: txn,
              );
              if (planWorkoutRowsRes.isErr()) {
                return err(planWorkoutRowsRes.error);
              }
              final planWorkoutById = {
                for (final row in planWorkoutRowsRes.value)
                  if (row.id != null) row.id!: row,
              };

              final workoutRowsRes = await selectManyInChunks(
                failureType: SingleErrorTypes.operationFailure,
                dao: _workoutRecordDao,
                column: WorkoutRecordColumns.id,
                values: workoutRecordIds,
                trx: txn,
              );
              if (workoutRowsRes.isErr()) return err(workoutRowsRes.error);
              final workoutById = {
                for (final row in workoutRowsRes.value)
                  if (row.id != null) row.id!: row,
              };

              final batch = txn.batch();
              var hasBatchOps = false;
              for (final slot in matchingSlots) {
                final planWorkoutRecord =
                    planWorkoutById[slot.planWorkoutRecordId];
                if (planWorkoutRecord == null ||
                    planWorkoutRecord.status != ProgressStatus.skipped ||
                    planWorkoutRecord.workoutPlanRecordId !=
                        workoutPlanRecordId ||
                    planWorkoutRecord.workoutRecordId != slot.workoutRecordId ||
                    (weekRecord != null &&
                        planWorkoutRecord.workoutPlanWeekRecordId !=
                            weekRecord.id)) {
                  continue;
                }

                final workoutRecord = workoutById[slot.workoutRecordId];
                if (slot.wasNewlyCreated) {
                  batch.delete(
                    WorkoutPlanWorkoutRecord.table,
                    where: WorkoutPlanWorkoutRecordColumns.id.equal,
                    whereArgs: [slot.planWorkoutRecordId],
                  );
                  if (workoutRecord != null &&
                      workoutRecord.status == ProgressStatus.skipped) {
                    batch.delete(
                      WorkoutRecord.table,
                      where: WorkoutRecordColumns.id.equal,
                      whereArgs: [slot.workoutRecordId],
                    );
                  }
                  hasBatchOps = true;
                } else {
                  final restoredStatus =
                      slot.previousStatus ?? ProgressStatus.inProgress;
                  batch.update(
                    WorkoutPlanWorkoutRecord.table,
                    planWorkoutRecord
                        .copyWith(status: restoredStatus, updatedAt: now)
                        .toMap(),
                    where: WorkoutPlanWorkoutRecordColumns.id.equal,
                    whereArgs: [planWorkoutRecord.id],
                  );
                  if (workoutRecord != null &&
                      workoutRecord.status == ProgressStatus.skipped) {
                    batch.update(
                      WorkoutRecord.table,
                      workoutRecord
                          .copyWith(
                            status: restoredStatus,
                            droppedAt:
                                restoredStatus == ProgressStatus.abandoned
                                ? null
                                : const Nullable(null),
                            updatedAt: now,
                          )
                          .toMap(),
                      where: WorkoutRecordColumns.id.equal,
                      whereArgs: [workoutRecord.id],
                    );
                  }
                  hasBatchOps = true;
                }
              }
              if (hasBatchOps) {
                await batch.commit(noResult: true);
              }
            }

            if (weekRecord != null && daysToSync.isNotEmpty) {
              return _syncCompletionHierarchyInTransaction(
                currentRecord: planRecord,
                weekRecord: weekRecord,
                dayRecords: daysToSync.values.toList(),
                now: now,
                txn: txn,
              );
            }
            return ok(planRecord);
          });
      if (result.isErr()) return err(result.error);
      return await _toRecordDtoWithTree(result.value);
    } catch (e) {
      _logger.severe('Failed to undo skip plan slots', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to undo skip',
        ),
      );
    }
  }

  Result<WorkoutPlanRecord, ServiceError<SingleErrorTypes>>
  _validateSkippablePlanRecord(WorkoutPlanRecord? planRecord) {
    if (planRecord == null ||
        (planRecord.status != ProgressStatus.inProgress &&
            planRecord.status != ProgressStatus.skipped)) {
      return err(_inactivePlanRecordError);
    }
    return ok(planRecord);
  }

  Result<void, ServiceError<SingleErrorTypes>> _validateSkippableTemplate(
    WorkoutPlanDay templateDay, [
    WorkoutPlanWorkout? templateWorkout,
  ]) {
    if (templateDay.isRestDay) {
      return err(_restDaySkipError);
    }
    if (WorkoutPlanScheduleUtils.effectiveOptional(
      isDayOptional: templateDay.isOptional,
      isWorkoutOptional: templateWorkout?.isOptional ?? false,
    )) {
      return err(_optionalSkipError);
    }
    return ok(null);
  }

  Future<Result<WorkoutPlanRecordDto?, ServiceError<SingleErrorTypes>>>
  _skipDaysInTransaction({
    required int workoutPlanRecordId,
    required int week,
    required Map<int, List<WorkoutPlanWorkoutDto>> workoutsByDay,
    required Map<int, List<WorkoutPlanWorkoutRecordDto>> existingRecordsByDay,
    required String failureDescription,
  }) async {
    try {
      final result = await _workoutPlanRecordDao
          .startTransaction<
            Result<WorkoutPlanRecord?, ServiceError<SingleErrorTypes>>
          >((txn) async {
            final planRecordResult = _validateSkippablePlanRecord(
              await _workoutPlanRecordDao.selectOne(workoutPlanRecordId, txn),
            );
            if (planRecordResult.isErr()) return err(planRecordResult.error);
            final planRecord = planRecordResult.value;

            final pendingByDay =
                <
                  (
                    int day,
                    List<WorkoutPlanWorkoutDto> workouts,
                    Map<int, WorkoutPlanWorkoutRecordDto> byPosition,
                  )
                >[];
            for (final entry in workoutsByDay.entries) {
              final byPosition = {
                for (final record
                    in existingRecordsByDay[entry.key] ??
                        const <WorkoutPlanWorkoutRecordDto>[])
                  record.position: record,
              };
              final workoutsToSkip =
                  WorkoutPlanScheduleUtils.pendingRequiredWorkouts(
                    entry.value,
                    byPosition,
                  );
              if (workoutsToSkip.isNotEmpty) {
                pendingByDay.add((entry.key, workoutsToSkip, byPosition));
              }
            }
            if (pendingByDay.isEmpty) {
              return ok(null);
            }

            final treeResult = await _loadVersionTemplateTree(
              planRecord.workoutPlanId,
              planRecord.workoutPlanVersion,
              failureType: SingleErrorTypes.operationFailure,
              failureDescription: 'Failed to load workout plan template tree',
              txn: txn,
            );
            if (treeResult.isErr()) return err(treeResult.error);
            final tree = treeResult.value;
            final treeIndex = WorkoutPlanScheduleUtils.indexTemplateTree(
              days: tree.days,
              workouts: tree.workouts,
            );
            final templateWeek = tree.weeks
                .where((w) => w.startWeek <= week && w.endWeek >= week)
                .firstOrNull;

            WorkoutPlanRecord currentRecord = planRecord;
            WorkoutPlanWeekRecord? lastWeekRecord;
            final modifiedDaysById = <int, WorkoutPlanDayRecord>{};

            for (final (dayNum, workoutsToSkip, byPosition) in pendingByDay) {
              WorkoutPlanDay? templateDay;
              List<WorkoutPlanWorkout> dayTemplateWorkouts = const [];
              if (templateWeek case WorkoutPlanWeek(id: final int weekId)) {
                final blockDays = treeIndex.daysByWeekId[weekId] ?? const [];
                templateDay = WorkoutPlanScheduleUtils.resolveTemplateDay(
                  scheduleMode: templateWeek.scheduleMode,
                  days: blockDays,
                  weekDay: dayNum,
                  weekNum: week,
                  startWeek: templateWeek.startWeek,
                );
                if (templateDay == null) {
                  return err(
                    const ServiceError(
                      type: SingleErrorTypes.notFound,
                      description: 'No workout plan day found for workout plan week and day',
                    ),
                  );
                }
                final dayValidation = _validateSkippableTemplate(templateDay);
                if (dayValidation.isErr()) return err(dayValidation.error);
                dayTemplateWorkouts =
                    treeIndex.workoutsByDayId[templateDay.id] ?? const [];
              }

              for (final planWorkout in workoutsToSkip) {
                final templateWorkout = dayTemplateWorkouts
                    .where((tw) => tw.position == planWorkout.position)
                    .firstOrNull;
                if (templateDay != null) {
                  final workoutValidation = _validateSkippableTemplate(
                    templateDay,
                    templateWorkout,
                  );
                  if (workoutValidation.isErr()) {
                    return err(workoutValidation.error);
                  }
                }
                final existing = byPosition[planWorkout.position];
                final skipped = await _skipPlanWorkoutInTransaction(
                  workoutPlanRecordId: workoutPlanRecordId,
                  week: week,
                  day: dayNum,
                  workoutPosition: planWorkout.position,
                  workoutId: planWorkout.workoutId,
                  existingWorkoutRecordId: existing?.workoutRecordId,
                  preloadedPlanRecord: currentRecord,
                  preloadedTemplateWeek: templateWeek,
                  preloadedTemplateDay: templateDay,
                  preloadedTemplateWorkout: templateWorkout,
                  syncHierarchy: false,
                  txn: txn,
                );
                if (skipped.isErr()) return err(skipped.error);
                currentRecord = skipped.value.record;
                lastWeekRecord = skipped.value.weekRecord;
                final dayRecord = skipped.value.dayRecord;
                if (dayRecord.id != null) {
                  modifiedDaysById[dayRecord.id!] = dayRecord;
                }
              }
            }

            if (lastWeekRecord != null && modifiedDaysById.isNotEmpty) {
              return _syncCompletionHierarchyInTransaction(
                currentRecord: currentRecord,
                weekRecord: lastWeekRecord,
                dayRecords: modifiedDaysById.values.toList(),
                now: DateUtilities.getNowUtcUnix(),
                preloadedTree: tree,
                preloadedIndex: treeIndex,
                txn: txn,
              );
            }
            return ok(null);
          });
      if (result.isErr()) return err(result.error);
      final latestRecord = result.value;
      if (latestRecord == null) return ok(null);
      final dtoResult = await _toRecordDtoWithTree(latestRecord);
      return dtoResult.isOk() ? ok(dtoResult.value) : err(dtoResult.error);
    } catch (e) {
      _logger.severe(failureDescription, e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: failureDescription,
        ),
      );
    }
  }

  Future<Result<UpsertedPlanRecord, ServiceError<SingleErrorTypes>>>
  _skipPlanWorkoutInTransaction({
    required int workoutPlanRecordId,
    required int week,
    required int day,
    required int workoutPosition,
    required int workoutId,
    int? existingWorkoutRecordId,
    WorkoutPlanRecord? preloadedPlanRecord,
    WorkoutPlanWeek? preloadedTemplateWeek,
    WorkoutPlanDay? preloadedTemplateDay,
    WorkoutPlanWorkout? preloadedTemplateWorkout,
    bool syncHierarchy = true,
    required Transaction txn,
  }) async {
    final planRecordResult = _validateSkippablePlanRecord(
      preloadedPlanRecord ??
          await _workoutPlanRecordDao.selectOne(workoutPlanRecordId, txn),
    );
    if (planRecordResult.isErr()) return err(planRecordResult.error);
    final planRecord = planRecordResult.value;

    var templateWeek = preloadedTemplateWeek;
    var templateDay = preloadedTemplateDay;
    var templateWorkout = preloadedTemplateWorkout;

    if (templateDay == null && templateWeek == null) {
      final templateWeekResult = await _findTemplateWeek(
        planRecord.workoutPlanId,
        week,
        planVersion: planRecord.workoutPlanVersion,
        txn: txn,
      );
      if (templateWeekResult.isErr()) return err(templateWeekResult.error);
      templateWeek = templateWeekResult.value;
      if (templateWeek case WorkoutPlanWeek(id: final int weekId)) {
        final templateDayResult = await _findTemplateDay(
          workoutPlanWeekId: weekId,
          week: week,
          weekDay: day,
          txn: txn,
        );
        if (templateDayResult.isErr()) return err(templateDayResult.error);
        templateDay = templateDayResult.value;
        if (templateDay.id case final int dayId) {
          final workoutTemplateWhere = WhereBuilder()
            ..and(WorkoutPlanWorkoutColumns.workoutPlanDayId.equal, dayId)
            ..and(WorkoutPlanWorkoutColumns.position.equal, workoutPosition);
          final templateWorkouts = await _workoutPlanWorkoutDao.selectMany(
            where: workoutTemplateWhere.where,
            whereArgs: workoutTemplateWhere.args,
            limit: 1,
            trx: txn,
          );
          templateWorkout = templateWorkouts.firstOrNull;
        }
        final validation = _validateSkippableTemplate(
          templateDay,
          templateWorkout,
        );
        if (validation.isErr()) return err(validation.error);
      }
    }

    final now = DateUtilities.getNowUtcUnix();
    late final int workoutRecordId;
    if (existingWorkoutRecordId != null) {
      workoutRecordId = existingWorkoutRecordId;
      final existingRecord = await _workoutRecordDao.selectOne(
        workoutRecordId,
        txn,
      );
      if (existingRecord == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout record with id: $workoutRecordId not found',
          ),
        );
      }
      if (existingRecord.status == ProgressStatus.completed) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Completed workouts cannot be skipped',
          ),
        );
      }
      final updatedWorkoutRecord = existingRecord.copyWith(
        status: ProgressStatus.skipped,
        droppedAt: Nullable(existingRecord.droppedAt ?? now),
        updatedAt: now,
      );
      await _workoutRecordDao.update(updatedWorkoutRecord, txn);
    } else {
      final workout = await _workoutDao.selectOne(workoutId, txn);
      if (workout == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout with id: $workoutId not found',
          ),
        );
      }
      final newWorkoutRecord = WorkoutRecord.create(
        version: workout.version,
        workoutId: workoutId,
        startedAt: now,
        droppedAt: now,
        status: ProgressStatus.skipped,
      );
      workoutRecordId = await _workoutRecordDao.insert(newWorkoutRecord, txn);
    }

    return _upsertWorkoutPlanWorkoutRecordCore(
      WorkoutPlanWorkoutRecordInput(
        workoutPlanRecordId: planRecord.id!,
        workoutRecordId: workoutRecordId,
        week: week,
        weekDay: day,
        workoutPosition: workoutPosition,
        status: ProgressStatus.skipped,
      ),
      txn,
      preloadedPlanRecord: planRecord,
      preloadedTemplateWeek: templateWeek,
      preloadedTemplateDay: templateDay,
      preloadedTemplateWorkout: templateWorkout,
      syncHierarchy: syncHierarchy,
    );
  }
}
