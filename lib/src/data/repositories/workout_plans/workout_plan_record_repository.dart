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
import '../../models/sqlite/workout_plan_model.dart';
import '../../models/sqlite/workout_plan_record_model.dart';
import '../../models/sqlite/workout_plan_week_model.dart';
import '../../models/sqlite/workout_plan_week_record_model.dart';
import '../../models/sqlite/workout_plan_workout_model.dart';
import '../../models/sqlite/workout_plan_workout_record_model.dart';
import '../../models/sqlite/workout_record_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart' show Dao;
import '../../services/sqlite/database_helper.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import './dtos/workout_plan_day_record_dto.dart';
import './dtos/workout_plan_dto.dart';
import './dtos/workout_plan_record_dto.dart';
import './dtos/workout_plan_week_record_dto.dart';
import './dtos/workout_plan_workout_dto.dart';
import './dtos/workout_plan_workout_record_dto.dart';
import './inputs/undo_skip_plan_slot_input.dart';
import './inputs/workout_plan_day_record_input.dart';
import './inputs/workout_plan_record_input.dart';
import './inputs/workout_plan_workout_record_input.dart';
import './utils/workout_plan_schedule_utils.dart';

typedef _VersionTemplateTree = ({
  List<WorkoutPlanWeek> weeks,
  List<WorkoutPlanDay> days,
  List<WorkoutPlanWorkout> workouts,
});

typedef _UpsertedPlanRecord = ({
  WorkoutPlanRecord record,
  WorkoutPlanWeekRecord weekRecord,
  WorkoutPlanDayRecord dayRecord,
});

final class WorkoutPlanRecordRepository implements Repository {
  final Dao<WorkoutPlanRecord> _workoutPlanRecordDao;
  final Dao<WorkoutPlanWeekRecord> _workoutPlanWeekRecordDao;
  final Dao<WorkoutPlanDayRecord> _workoutPlanDayRecordDao;
  final Dao<WorkoutPlanWorkoutRecord> _workoutPlanWorkoutRecordDao;
  final Dao<WorkoutPlan> _workoutPlanDao;
  final Dao<WorkoutPlanWeek> _workoutPlanWeekDao;
  final Dao<WorkoutPlanDay> _workoutPlanDayDao;
  final Dao<WorkoutPlanWorkout> _workoutPlanWorkoutDao;
  final Dao<Workout> _workoutDao;
  final Dao<WorkoutRecord> _workoutRecordDao;

  final Logger _logger = Logger('Workout Plan Record Repository');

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

  WorkoutPlanRecordRepository({
    required this._workoutPlanRecordDao,
    required this._workoutPlanWeekRecordDao,
    required this._workoutPlanDayRecordDao,
    required this._workoutPlanWorkoutRecordDao,
    required this._workoutPlanDao,
    required this._workoutPlanWeekDao,
    required this._workoutPlanDayDao,
    required this._workoutPlanWorkoutDao,
    required this._workoutDao,
    required this._workoutRecordDao,
  });

  factory WorkoutPlanRecordRepository.create([DatabaseHelper? databaseHelper]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return WorkoutPlanRecordRepository(
      workoutPlanRecordDao: Dao<WorkoutPlanRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanRecord.table,
        fromMap: (map) => WorkoutPlanRecord.fromMap(map),
      ),
      workoutPlanWeekRecordDao: Dao<WorkoutPlanWeekRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeekRecord.table,
        fromMap: (map) => WorkoutPlanWeekRecord.fromMap(map),
      ),
      workoutPlanDayRecordDao: Dao<WorkoutPlanDayRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanDayRecord.table,
        fromMap: (map) => WorkoutPlanDayRecord.fromMap(map),
      ),
      workoutPlanWorkoutRecordDao: Dao<WorkoutPlanWorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkoutRecord.table,
        fromMap: (map) => WorkoutPlanWorkoutRecord.fromMap(map),
      ),
      workoutPlanDao: Dao<WorkoutPlan>(
        databaseHelper: helper,
        tableName: WorkoutPlan.table,
        fromMap: (map) => WorkoutPlan.fromMap(map),
      ),
      workoutPlanWeekDao: Dao<WorkoutPlanWeek>(
        databaseHelper: helper,
        tableName: WorkoutPlanWeek.table,
        fromMap: (map) => WorkoutPlanWeek.fromMap(map),
      ),
      workoutPlanDayDao: Dao<WorkoutPlanDay>(
        databaseHelper: helper,
        tableName: WorkoutPlanDay.table,
        fromMap: (map) => WorkoutPlanDay.fromMap(map),
      ),
      workoutPlanWorkoutDao: Dao<WorkoutPlanWorkout>(
        databaseHelper: helper,
        tableName: WorkoutPlanWorkout.table,
        fromMap: (map) => WorkoutPlanWorkout.fromMap(map),
      ),
      workoutDao: Dao<Workout>(
        databaseHelper: helper,
        tableName: Workout.table,
        fromMap: (map) => Workout.fromMap(map),
      ),
      workoutRecordDao: Dao<WorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutRecord.table,
        fromMap: (map) => WorkoutRecord.fromMap(map),
      ),
    );
  }

  WhereBuilder _buildHistoryWhere({
    int? workoutPlanId,
    ProgressStatus? status,
    (DateTime start, DateTime end)? dateRange,
  }) {
    final WhereBuilder query = WhereBuilder();

    if (workoutPlanId != null) {
      query.and(WorkoutPlanRecordColumns.workoutPlanId.equal, workoutPlanId);
    }

    if (status != null) {
      query.and(WorkoutPlanRecordColumns.status.equal, status.value);
    }

    if (dateRange != null) {
      final startOfDay = DateTime(
        dateRange.$1.year,
        dateRange.$1.month,
        dateRange.$1.day,
        0,
        0,
        0,
      );
      query.and(
        WorkoutPlanRecordColumns.startedAt.greaterThanOrEqual,
        DateUtilities.getDateUnix(startOfDay),
      );

      final endOfDay = DateTime(
        dateRange.$2.year,
        dateRange.$2.month,
        dateRange.$2.day,
        23,
        59,
        59,
      );
      query.and(
        WorkoutPlanRecordColumns.startedAt.lessThanOrEqual,
        DateUtilities.getDateUnix(endOfDay),
      );
    }

    return query;
  }

  Future<Result<int, ServiceError<OperationErrorTypes>>>
  countWorkoutPlanRecords({
    int? workoutPlanId,
    ProgressStatus? status,
    (DateTime start, DateTime end)? dateRange,
  }) async {
    _logger.info('Counting workout plan records');
    final query = _buildHistoryWhere(
      workoutPlanId: workoutPlanId,
      status: status,
      dateRange: dateRange,
    );
    try {
      final total = await _workoutPlanRecordDao.count(
        where: query.where,
        whereArgs: query.args,
      );
      return ok(total);
    } catch (e) {
      _logger.severe('Failed to count workout plan records', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to count workout plan records',
        ),
      );
    }
  }

  Future<
    Result<
      PaginatedDto<WorkoutPlanRecordDto, WorkoutPlanRecord>,
      ServiceError<OperationErrorTypes>
    >
  >
  getWorkoutPlanRecords({
    int? workoutPlanId,
    ProgressStatus? status,
    (DateTime start, DateTime end)? dateRange,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting workout plan records');
    final query = _buildHistoryWhere(
      workoutPlanId: workoutPlanId,
      status: status,
      dateRange: dateRange,
    );

    try {
      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _workoutPlanRecordDao,
        limit: limit,
        offset: offset,
        where: query.where,
        whereArgs: query.args,
        orderBy: [WorkoutPlanRecordColumns.createdAt.orderDesc],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (List<WorkoutPlanRecord> records, int total) = pageResult.value;
      _logger.info('Got ${records.length} workout plan records');
      if (workoutPlanId != null || records.isEmpty) {
        return ok(
          PaginatedDto<WorkoutPlanRecordDto, WorkoutPlanRecord>.mapData(
            data: records,
            mapper: (record) => WorkoutPlanRecordDto.fromModel(record),
            total: total,
            limit: limit,
            offset: offset,
          ),
        );
      }

      final Set<int> planIds = records.map((r) => r.workoutPlanId).toSet();
      final plansResult = await selectManyInChunks(
        failureType: OperationErrorTypes.operationFailure,
        dao: _workoutPlanDao,
        column: WorkoutPlanColumns.id,
        values: planIds,
      );
      if (plansResult.isErr()) return err(plansResult.error);
      final List<WorkoutPlan> plans = plansResult.value;
      final Map<int, WorkoutPlanDto> planMap = {
        for (final plan in plans) plan.id!: WorkoutPlanDto.fromModel(plan),
      };

      return ok(
        PaginatedDto<WorkoutPlanRecordDto, WorkoutPlanRecord>.mapData(
          data: records,
          mapper: (record) => WorkoutPlanRecordDto.fromModel(
            record,
            workoutPlan: planMap[record.workoutPlanId],
          ),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get workout plan records', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get workout plan records',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  getWorkoutPlanRecord(int id) async {
    _logger.info('Getting workout plan record with id $id');
    try {
      final WorkoutPlanRecord? record = await _workoutPlanRecordDao.selectOne(
        id,
      );
      if (record == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan record not found',
          ),
        );
      }
      _logger.info('Got workout plan record with id $id');
      return await _toRecordDtoWithTree(record);
    } catch (e) {
      _logger.severe('Failed to get workout plan record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout plan record',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  createWorkoutPlanRecord(WorkoutPlanRecordInput input) async {
    _logger.info('Creating workout plan record');
    try {
      return await _workoutPlanRecordDao.startTransaction<
        Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>
      >((txn) async {
        final workoutPlan = await _workoutPlanDao.selectOne(
          input.workoutPlanId,
          txn,
        );
        if (workoutPlan == null) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout plan not found',
            ),
          );
        }

        final weekWhere = WhereBuilder();
        weekWhere.and(
          WorkoutPlanWeekColumns.workoutPlanId.equal,
          input.workoutPlanId,
        );
        weekWhere.and(
          WorkoutPlanWeekColumns.planVersion.equal,
          workoutPlan.version,
        );
        final List<WorkoutPlanWeek> weeks = await _workoutPlanWeekDao
            .selectMany(
              where: weekWhere.where,
              whereArgs: weekWhere.args,
              orderBy: [WorkoutPlanWeekColumns.startWeek.orderAsc],
              limit: 1,
              trx: txn,
            );
        if (weeks.isEmpty) {
          _logger.info(
            'No weeks found for workout plan ${input.workoutPlanId}',
          );
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'No weeks found for workout plan',
            ),
          );
        }

        final WorkoutPlanRecord record = WorkoutPlanRecord.create(
          input.workoutPlanId,
          workoutPlanVersion: workoutPlan.version,
          status: input.status,
          startedAt: input.startedAt != null
              ? DateUtilities.getDateUnix(input.startedAt!)
              : DateUtilities.getNowUtcUnix(),
          completedAt: input.completedAt.value != null
              ? DateUtilities.getDateUnix(input.completedAt.value!)
              : null,
          currentWeek: 1,
          currentDay: 1,
          currentWorkoutPosition: 1,
        );
        if (input.status == ProgressStatus.inProgress) {
          final abandoned = await _abandonOtherActiveRecords(
            txn,
            DateUtilities.getNowUtcUnix(),
          );
          if (abandoned.isErr()) return err(abandoned.error);
        }
        final id = await _workoutPlanRecordDao.insert(record, txn);
        _logger.info('Created workout plan record with id $id');
        return ok(
          WorkoutPlanRecordDto.fromModel(record.copyWith(id: Nullable(id))),
        );
      });
    } catch (e) {
      _logger.severe('Failed to create workout plan record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create workout plan record',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutPlanRecord(int id, WorkoutPlanRecordInput input) async {
    _logger.info('Updating workout plan record with id $id');
    try {
      final WorkoutPlanRecord? record = await _workoutPlanRecordDao.selectOne(
        id,
      );
      if (record == null) {
        _logger.info('Workout plan record with id $id not found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan record not found',
          ),
        );
      }
      if (input.workoutPlanId != record.workoutPlanId) {
        _logger.info(
          'Workout plan record $id belongs to workout plan ${record.workoutPlanId}, not ${input.workoutPlanId}',
        );
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Workout plan record cannot be moved to another workout plan',
          ),
        );
      }

      final WorkoutPlanRecord updatedRecord = record.copyWith(
        status: input.status,
        startedAt: input.startedAt != null
            ? DateUtilities.getDateUnix(input.startedAt!)
            : record.startedAt,
        completedAt: Nullable(
          input.completedAt.value != null
              ? DateUtilities.getDateUnix(input.completedAt.value!)
              : null,
        ),
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      if (updatedRecord.status == ProgressStatus.inProgress) {
        final updateResult = await _workoutPlanRecordDao
            .startTransaction<Result<void, ServiceError<SingleErrorTypes>>>((
              txn,
            ) async {
              await _workoutPlanRecordDao.update(updatedRecord, txn);
              final abandoned = await _abandonOtherActiveRecords(
                txn,
                updatedRecord.updatedAt,
                exceptId: id,
              );
              if (abandoned.isErr()) return err(abandoned.error);
              return ok(null);
            });
        if (updateResult.isErr()) return err(updateResult.error);
      } else {
        await _workoutPlanRecordDao.update(updatedRecord);
      }
      _logger.info('Updated workout plan record with id $id');
      return ok(WorkoutPlanRecordDto.fromModel(updatedRecord));
    } catch (e) {
      _logger.severe('Failed to update workout plan record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout plan record',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _abandonOtherActiveRecords(Transaction txn, int now, {int? exceptId}) async {
    const failure = ServiceError(
      type: SingleErrorTypes.operationFailure,
      description: 'Failed to abandon active workout plan records',
    );
    try {
      final where = WhereBuilder()
        ..and(
          WorkoutPlanRecordColumns.status.equal,
          ProgressStatus.inProgress.value,
        );
      if (exceptId != null) {
        where.and(WorkoutPlanRecordColumns.id.notEqual, exceptId);
      }
      await txn.update(
        WorkoutPlanRecord.table,
        {
          WorkoutPlanRecordColumns.status.value: ProgressStatus.abandoned.value,
          WorkoutPlanRecordColumns.completedAt.value: now,
          WorkoutPlanRecordColumns.updatedAt.value: now,
        },
        where: where.where!,
        whereArgs: where.args!,
      );
      return ok(null);
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutPlanRecord(
    int id,
  ) async {
    _logger.info('Deleting workout plan record with id $id');
    try {
      final bool deleted = await _workoutPlanRecordDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan record not found',
          ),
        );
      }
      _logger.info('Deleted workout plan record with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete workout plan record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete workout plan record',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto?, ServiceError<SingleErrorTypes>>>
  getActivePlanRecord(int workoutPlanId) async {
    _logger.info('Getting active plan record for workout plan $workoutPlanId');
    try {
      final where = WhereBuilder()
        ..and(WorkoutPlanRecordColumns.workoutPlanId.equal, workoutPlanId)
        ..and(
          WorkoutPlanRecordColumns.status.equal,
          ProgressStatus.inProgress.value,
        );
      final List<WorkoutPlanRecord> records = await _workoutPlanRecordDao
          .selectMany(
            where: where.where!,
            whereArgs: where.args!,
            orderBy: [WorkoutPlanRecordColumns.createdAt.orderDesc],
            limit: 1,
          );

      final WorkoutPlanRecordDto? dto = records.isNotEmpty
          ? WorkoutPlanRecordDto.fromModel(records.first)
          : null;
      _logger.info('Got active plan record');
      return ok(dto);
    } catch (e) {
      _logger.severe('Failed to get active plan record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get active plan record',
        ),
      );
    }
  }

  Future<Result<int, ServiceError<OperationErrorTypes>>>
  getCompletedWorkoutsCount(int workoutPlanRecordId) async {
    try {
      final count = await _workoutPlanWorkoutRecordDao.rawCount(
        '''
        SELECT COUNT(*) AS count
        FROM ${WorkoutPlanWorkoutRecord.table} r
        INNER JOIN ${WorkoutPlanWorkout.table} w
          ON w.${WorkoutPlanWorkoutColumns.id.value} = r.${WorkoutPlanWorkoutRecordColumns.workoutPlanWorkoutId.value}
        INNER JOIN ${WorkoutPlanDay.table} d
          ON d.${WorkoutPlanDayColumns.id.value} = w.${WorkoutPlanWorkoutColumns.workoutPlanDayId.value}
        WHERE r.${WorkoutPlanWorkoutRecordColumns.workoutPlanRecordId.value} = ?
          AND r.${WorkoutPlanWorkoutRecordColumns.completedAt.value} IS NOT NULL
          AND w.${WorkoutPlanWorkoutColumns.isOptional.value} = 0
          AND d.${WorkoutPlanDayColumns.isOptional.value} = 0
          AND d.${WorkoutPlanDayColumns.isRestDay.value} = 0
        ''',
        [workoutPlanRecordId],
      );
      return ok(count);
    } catch (e) {
      _logger.severe('Failed to get completed workouts count', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get completed workouts count',
        ),
      );
    }
  }

  Future<Result<int, ServiceError<OperationErrorTypes>>> getTotalWorkoutsCount(
    int workoutPlanId, {
    int? workoutPlanVersion,
  }) async {
    final totalsResult = await _computeVersionTotals(
      workoutPlanId,
      workoutPlanVersion,
      OperationErrorTypes.operationFailure,
      'Failed to get total workouts count',
    );
    if (totalsResult.isErr()) return err(totalsResult.error);
    return ok(totalsResult.value.totalWorkouts);
  }

  Future<Result<List<WorkoutPlanWeek>, ServiceError<E>>>
  _loadVersionWeeks<E extends ErrorTypes>(
    int workoutPlanId,
    int? workoutPlanVersion, {
    required E failureType,
    required String failureDescription,
    Transaction? txn,
  }) async {
    final failure = ServiceError(
      type: failureType,
      description: failureDescription,
    );
    final weekWhere = WhereBuilder()
      ..and(WorkoutPlanWeekColumns.workoutPlanId.equal, workoutPlanId);
    if (workoutPlanVersion != null) {
      weekWhere.and(
        WorkoutPlanWeekColumns.planVersion.equal,
        workoutPlanVersion,
      );
    }
    try {
      final weeks = await _workoutPlanWeekDao.selectMany(
        where: weekWhere.where,
        whereArgs: weekWhere.args,
        orderBy: [WorkoutPlanWeekColumns.startWeek.orderAsc],
        trx: txn,
      );
      return ok(weeks);
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<Result<_VersionTemplateTree, ServiceError<E>>>
  _loadVersionTemplateTree<E extends ErrorTypes>(
    int workoutPlanId,
    int? workoutPlanVersion, {
    required E failureType,
    required String failureDescription,
    List<WorkoutPlanWeek>? preloadedWeeks,
    Transaction? txn,
  }) async {
    final failure = ServiceError(
      type: failureType,
      description: failureDescription,
    );
    final List<WorkoutPlanWeek> weeks;
    if (preloadedWeeks != null) {
      weeks = preloadedWeeks;
    } else {
      final weeksResult = await _loadVersionWeeks(
        workoutPlanId,
        workoutPlanVersion,
        failureType: failureType,
        failureDescription: failureDescription,
        txn: txn,
      );
      if (weeksResult.isErr()) return err(weeksResult.error);
      weeks = weeksResult.value;
    }
    if (weeks.isEmpty) {
      return ok((
        weeks: const <WorkoutPlanWeek>[],
        days: const <WorkoutPlanDay>[],
        workouts: const <WorkoutPlanWorkout>[],
      ));
    }

    final dayWhere = WhereBuilder()
      ..and(WorkoutPlanDayColumns.workoutPlanId.equal, workoutPlanId);
    final workoutWhere = WhereBuilder()
      ..and(WorkoutPlanWorkoutColumns.workoutPlanId.equal, workoutPlanId);
    if (workoutPlanVersion != null) {
      dayWhere.and(WorkoutPlanDayColumns.planVersion.equal, workoutPlanVersion);
      workoutWhere.and(
        WorkoutPlanWorkoutColumns.planVersion.equal,
        workoutPlanVersion,
      );
    }

    try {
      final days = await _workoutPlanDayDao.selectMany(
        where: dayWhere.where,
        whereArgs: dayWhere.args,
        orderBy: [
          WorkoutPlanDayColumns.workoutPlanWeekId.orderAsc,
          WorkoutPlanDayColumns.day.orderAsc,
        ],
        trx: txn,
      );
      final workouts = await _workoutPlanWorkoutDao.selectMany(
        where: workoutWhere.where,
        whereArgs: workoutWhere.args,
        orderBy: [
          WorkoutPlanWorkoutColumns.workoutPlanDayId.orderAsc,
          WorkoutPlanWorkoutColumns.position.orderAsc,
        ],
        trx: txn,
      );
      return ok((weeks: weeks, days: days, workouts: workouts));
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<
    Result<
      ({int totalWeeks, int totalDays, int totalWorkouts}),
      ServiceError<E>
    >
  >
  _computeVersionTotals<E extends ErrorTypes>(
    int workoutPlanId,
    int? workoutPlanVersion,
    E failureType,
    String failureDescription, [
    Transaction? txn,
  ]) async {
    final weeksResult = await _loadVersionWeeks(
      workoutPlanId,
      workoutPlanVersion,
      failureType: failureType,
      failureDescription: failureDescription,
      txn: txn,
    );
    if (weeksResult.isErr()) return err(weeksResult.error);
    final weeks = weeksResult.value;

    if (weeks.isEmpty) {
      return ok((totalWeeks: 0, totalDays: 0, totalWorkouts: 0));
    }
    if (!weeks.any((w) => w.scheduleMode.isMoving)) {
      return ok(
        WorkoutPlanScheduleUtils.computeVersionRequiredTotals(
          weeks: weeks,
          days: const [],
          planWorkouts: const [],
        ),
      );
    }

    final treeResult = await _loadVersionTemplateTree(
      workoutPlanId,
      workoutPlanVersion,
      failureType: failureType,
      failureDescription: failureDescription,
      preloadedWeeks: weeks,
      txn: txn,
    );
    if (treeResult.isErr()) return err(treeResult.error);
    final tree = treeResult.value;
    return ok(
      WorkoutPlanScheduleUtils.computeVersionRequiredTotals(
        weeks: tree.weeks,
        days: tree.days,
        planWorkouts: tree.workouts,
      ),
    );
  }

  Future<Result<double, ServiceError<OperationErrorTypes>>>
  getPlanProgressPercentage(
    int workoutPlanRecordId,
    int workoutPlanId,
    int workoutPlanVersion,
  ) async {
    final results = await Future.wait([
      getCompletedWorkoutsCount(workoutPlanRecordId),
      getTotalWorkoutsCount(
        workoutPlanId,
        workoutPlanVersion: workoutPlanVersion,
      ),
    ]);
    final completedResult = results[0];
    if (completedResult.isErr()) {
      return err(completedResult.error);
    }
    final totalResult = results[1];
    if (totalResult.isErr()) {
      return err(totalResult.error);
    }

    final int total = totalResult.value;
    if (total == 0) {
      return ok(0.0);
    }

    return ok(((completedResult.value / total) * 100.0).clamp(0.0, 100.0));
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  getOrCreateCurrentWorkoutPlanRecord(int workoutPlanId) async {
    _logger.info(
      'Getting or creating current workout plan record for workout plan $workoutPlanId',
    );
    final WhereBuilder query = WhereBuilder();
    query.and(WorkoutPlanRecordColumns.workoutPlanId.equal, workoutPlanId);
    query.and(
      WorkoutPlanRecordColumns.status.equal,
      ProgressStatus.inProgress.value,
    );
    try {
      final List<WorkoutPlanRecord> records = await _workoutPlanRecordDao
          .selectMany(
            where: query.where,
            whereArgs: query.args,
            orderBy: [WorkoutPlanRecordColumns.id.orderDesc],
            limit: 1,
          );
      if (records.isNotEmpty) {
        _logger.info(
          'Found existing workout plan record for workout plan $workoutPlanId',
        );
        return await _toRecordDtoWithTree(records.first);
      }

      return await createWorkoutPlanRecord(
        WorkoutPlanRecordInput(workoutPlanId: workoutPlanId),
      );
    } catch (e) {
      _logger.severe('Failed to get or create current workout plan record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get or create current workout plan record',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  getLatestActivePlanRecord() async {
    _logger.info('Getting latest active plan record');
    try {
      final records = await _workoutPlanRecordDao.selectMany(
        where:
            '${WorkoutPlanRecordColumns.id.value} = COALESCE('
            '(SELECT ${WorkoutPlanRecordColumns.id.value} FROM ${WorkoutPlanRecord.table} '
            'WHERE ${WorkoutPlanRecordColumns.status.equal} '
            'ORDER BY ${WorkoutPlanRecordColumns.id.orderDesc} LIMIT 1), '
            '(SELECT r.${WorkoutPlanRecordColumns.id.value} FROM ${WorkoutPlanRecord.table} r '
            'WHERE r.${WorkoutPlanRecordColumns.id.value} = (SELECT MAX(${WorkoutPlanRecordColumns.id.value}) FROM ${WorkoutPlanRecord.table}) '
            'AND (r.${WorkoutPlanRecordColumns.status.equal} OR r.${WorkoutPlanRecordColumns.status.equal}) '
            'AND EXISTS ('
            'SELECT 1 FROM ${WorkoutPlanWorkout.table} w '
            'INNER JOIN ${WorkoutPlanDay.table} d '
            'ON d.${WorkoutPlanDayColumns.id.value} = w.${WorkoutPlanWorkoutColumns.workoutPlanDayId.value} '
            'WHERE w.${WorkoutPlanWorkoutColumns.workoutPlanId.value} = r.${WorkoutPlanRecordColumns.workoutPlanId.value} '
            'AND w.${WorkoutPlanWorkoutColumns.planVersion.value} = r.${WorkoutPlanRecordColumns.workoutPlanVersion.value} '
            'AND d.${WorkoutPlanDayColumns.isRestDay.value} = 0 '
            'AND (w.${WorkoutPlanWorkoutColumns.isOptional.value} = 1 OR d.${WorkoutPlanDayColumns.isOptional.value} = 1)'
            '))'
            ')',
        whereArgs: [
          ProgressStatus.inProgress.value,
          ProgressStatus.completed.value,
          ProgressStatus.skipped.value,
        ],
        limit: 1,
      );
      if (records.isEmpty) {
        _logger.info('No active plan record found');
        return err(_noActivePlanRecordError);
      }

      final candidate = records.first;
      if (candidate.status == ProgressStatus.inProgress) {
        _logger.info('Got latest active plan record');
        return await _toRecordDtoWithTree(candidate);
      }

      final treeResult = await _loadVersionTemplateTree(
        candidate.workoutPlanId,
        candidate.workoutPlanVersion,
        failureType: SingleErrorTypes.operationFailure,
        failureDescription: 'Failed to load workout plan template tree',
      );
      if (treeResult.isErr()) return err(treeResult.error);
      final tree = treeResult.value;
      if (tree.weeks.isEmpty) {
        _logger.info('No active plan record found');
        return err(_noActivePlanRecordError);
      }

      final recordDtoResult = await _toRecordDtoWithTree(candidate);
      if (recordDtoResult.isErr()) return err(recordDtoResult.error);
      if (!WorkoutPlanScheduleUtils.hasUnfinishedOptionalTemplateSlots(
        weeks: tree.weeks,
        days: tree.days,
        workouts: tree.workouts,
        recordDto: recordDtoResult.value,
      )) {
        _logger.info('No active plan record found');
        return err(_noActivePlanRecordError);
      }

      _logger.info('Got latest active plan record');
      return ok(recordDtoResult.value);
    } catch (e) {
      _logger.severe('Failed to get latest active plan record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get latest active plan record',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  getLatestWorkoutPlanRecord([int? workoutPlanId]) async {
    _logger.info('Getting latest workout plan record for plan $workoutPlanId');
    try {
      final List<WorkoutPlanRecord> records = await _workoutPlanRecordDao
          .selectMany(
            where: workoutPlanId != null
                ? WorkoutPlanRecordColumns.workoutPlanId.equal
                : null,
            whereArgs: workoutPlanId != null ? [workoutPlanId] : null,
            orderBy: [WorkoutPlanRecordColumns.startedAt.orderDesc],
            limit: 1,
          );
      if (records.isEmpty) {
        _logger.info('No latest workout plan record found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Latest workout plan record not found',
          ),
        );
      }

      final record = records.first;
      WorkoutPlanDto? workoutPlanDto;
      final WorkoutPlan? plan = await _workoutPlanDao.selectOne(
        record.workoutPlanId,
      );
      if (plan != null) {
        if (record.workoutPlanVersion == plan.version) {
          workoutPlanDto = WorkoutPlanDto.fromModel(plan);
        } else {
          final totalsResult = await _computeVersionTotals(
            record.workoutPlanId,
            record.workoutPlanVersion,
            SingleErrorTypes.operationFailure,
            'Failed to get latest workout plan record',
          );
          if (totalsResult.isErr()) return err(totalsResult.error);
          final totals = totalsResult.value;
          workoutPlanDto = WorkoutPlanDto.fromModel(plan).copyWith(
            currentVersion: record.workoutPlanVersion,
            totalWeeks: totals.totalWeeks,
            totalDays: totals.totalDays,
            totalWorkouts: totals.totalWorkouts,
          );
        }
      }

      final weeks = await _loadWeeksTree(record.id!);
      if (weeks.isErr()) return err(weeks.error);
      return ok(
        WorkoutPlanRecordDto.fromModel(
          record,
          workoutPlan: workoutPlanDto,
          weeks: weeks.value,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get latest workout plan record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get latest workout plan record',
        ),
      );
    }
  }

  Future<Result<List<WorkoutPlanWeekRecordDto>, ServiceError<SingleErrorTypes>>>
  getWorkoutPlanRecordWeeksDaysAndWorkouts(int workoutPlanRecordId) async {
    _logger.info(
      'Getting workout plan record weeks and days for workout plan record $workoutPlanRecordId',
    );
    try {
      final WorkoutPlanRecord? record = await _workoutPlanRecordDao.selectOne(
        workoutPlanRecordId,
      );
      if (record == null) {
        _logger.info(
          'Workout plan record with id $workoutPlanRecordId not found',
        );
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan record not found',
          ),
        );
      }

      return await _loadWeeksTree(workoutPlanRecordId);
    } catch (e) {
      _logger.severe(
        'Failed to get workout plan record weeks and days for workout plan record $workoutPlanRecordId',
        e,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout plan record weeks and days',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  upsertWorkoutPlanDayRecord(WorkoutPlanDayRecordInput input) async {
    final workoutPlanRecordId = input.workoutPlanRecordId;
    _logger.info(
      'Getting or creating workout plan day record for workout plan record $workoutPlanRecordId',
    );
    try {
      final WorkoutPlanRecord? record = await _workoutPlanRecordDao.selectOne(
        workoutPlanRecordId,
      );
      if (record == null) {
        _logger.info(
          'Workout plan record with id $workoutPlanRecordId not found',
        );
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan record not found',
          ),
        );
      }

      final currentWeek = input.week ?? record.currentWeek;
      final currentWeekDay = input.weekDay ?? record.currentDay;
      final weekWhere = WhereBuilder();
      weekWhere.and(
        WorkoutPlanWeekRecordColumns.workoutPlanRecordId.equal,
        workoutPlanRecordId,
      );
      weekWhere.and(WorkoutPlanWeekRecordColumns.week.equal, currentWeek);
      final List<WorkoutPlanWeekRecord> weekRecord =
          await _workoutPlanWeekRecordDao.selectMany(
            where: weekWhere.where,
            whereArgs: weekWhere.args,
            limit: 1,
          );
      if (weekRecord.isEmpty) {
        _logger.info(
          'No workout plan week record found for workout plan record $workoutPlanRecordId',
        );
        final createResult = await _createWorkoutPlanWeekAndDayRecords(
          workoutPlanRecord: record,
          week: currentWeek,
          weekDay: currentWeekDay,
          status: input.status,
        );
        if (createResult.isErr()) {
          return err(createResult.error);
        }
      } else {
        final WorkoutPlanWeekRecord weekRecordData = weekRecord.first;
        final WhereBuilder dayWhere = WhereBuilder();
        dayWhere.and(
          WorkoutPlanDayRecordColumns.workoutPlanWeekRecordId.equal,
          weekRecordData.id!,
        );
        dayWhere.and(WorkoutPlanDayRecordColumns.day.equal, currentWeekDay);
        final List<WorkoutPlanDayRecord> dayRecords =
            await _workoutPlanDayRecordDao.selectMany(
              where: dayWhere.where,
              whereArgs: dayWhere.args,
              limit: 1,
            );
        if (dayRecords.isEmpty) {
          _logger.info(
            'No workout plan day record found for workout plan week record ${weekRecordData.id} and day $currentWeekDay',
          );
          final createResult = await _createWorkoutPlanDayRecord(
            workoutPlanRecord: record,
            weekRecord: weekRecordData,
            weekDay: currentWeekDay,
            status: input.status,
          );
          if (createResult.isErr()) {
            return err(createResult.error);
          }
        } else {
          _logger.info(
            'Found existing workout plan day record for workout plan record $workoutPlanRecordId, week record ${weekRecordData.id} and day $currentWeekDay',
          );
          final existingDayRecord = dayRecords.first;
          if (input.status == ProgressStatus.completed &&
              existingDayRecord.status != ProgressStatus.completed) {
            final now = DateUtilities.getNowUtcUnix();
            final updatedDayRecord = existingDayRecord.copyWith(
              status: ProgressStatus.completed,
              completedAt: Nullable(now),
              updatedAt: now,
            );
            await _workoutPlanDayRecordDao.update(updatedDayRecord);
          }
        }
      }

      final updatedRecord = await _workoutPlanRecordDao.selectOne(
        workoutPlanRecordId,
      );
      if (updatedRecord == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan record not found',
          ),
        );
      }
      return await _toRecordDtoWithTree(updatedRecord);
    } catch (e) {
      _logger.severe(
        'Failed to get current workout plan day record for workout plan record $workoutPlanRecordId',
        e,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get current workout plan day record',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  upsertWorkoutPlanWorkoutRecord(WorkoutPlanWorkoutRecordInput input) async {
    _logger.info(
      'Updating workout plan workout record status to ${input.status}',
    );
    try {
      final updatedRecordResult = await _workoutPlanRecordDao
          .startTransaction<
            Result<WorkoutPlanRecord, ServiceError<SingleErrorTypes>>
          >((txn) => _upsertWorkoutPlanWorkoutRecordInTransaction(input, txn));

      if (updatedRecordResult.isErr()) return err(updatedRecordResult.error);
      return await _toRecordDtoWithTree(updatedRecordResult.value);
    } catch (e) {
      _logger.severe('Failed to complete workout plan workout record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to complete workout plan workout record',
        ),
      );
    }
  }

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

  Future<Result<_UpsertedPlanRecord, ServiceError<SingleErrorTypes>>>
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
      if (existingRecord != null) {
        final updatedWorkoutRecord = existingRecord.copyWith(
          status: ProgressStatus.skipped,
          droppedAt: Nullable(existingRecord.droppedAt ?? now),
          updatedAt: now,
        );
        await _workoutRecordDao.update(updatedWorkoutRecord, txn);
      }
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

  Future<Result<WorkoutPlanRecord, ServiceError<SingleErrorTypes>>>
  _upsertWorkoutPlanWorkoutRecordInTransaction(
    WorkoutPlanWorkoutRecordInput input,
    Transaction txn, {
    bool syncHierarchy = true,
  }) async {
    final result = await _upsertWorkoutPlanWorkoutRecordCore(
      input,
      txn,
      syncHierarchy: syncHierarchy,
    );
    if (result.isErr()) return err(result.error);
    return ok(result.value.record);
  }

  Future<Result<_UpsertedPlanRecord, ServiceError<SingleErrorTypes>>>
  _upsertWorkoutPlanWorkoutRecordCore(
    WorkoutPlanWorkoutRecordInput input,
    Transaction txn, {
    WorkoutPlanRecord? preloadedPlanRecord,
    WorkoutPlanWeek? preloadedTemplateWeek,
    WorkoutPlanDay? preloadedTemplateDay,
    WorkoutPlanWorkout? preloadedTemplateWorkout,
    bool syncHierarchy = true,
  }) async {
    final workoutPlanRecordId = input.workoutPlanRecordId;
    final status = input.status;
    final WorkoutPlanRecord? record =
        preloadedPlanRecord ??
        await _workoutPlanRecordDao.selectOne(workoutPlanRecordId, txn);
    if (record == null) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.notFound,
          description: 'Workout plan record not found',
        ),
      );
    }

    final week = input.week ?? record.currentWeek;
    final weekDay = input.weekDay ?? record.currentDay;
    final workoutPosition =
        input.workoutPosition ?? record.currentWorkoutPosition;

    final weekWhere = WhereBuilder();
    weekWhere.and(
      WorkoutPlanWeekRecordColumns.workoutPlanRecordId.equal,
      workoutPlanRecordId,
    );
    weekWhere.and(WorkoutPlanWeekRecordColumns.week.equal, week);
    final List<WorkoutPlanWeekRecord> weekRecords =
        await _workoutPlanWeekRecordDao.selectMany(
          where: weekWhere.where,
          whereArgs: weekWhere.args,
          limit: 1,
          trx: txn,
        );
    final WorkoutPlanWeekRecord? existingWeekRecord = weekRecords.isNotEmpty
        ? weekRecords.first
        : null;

    WorkoutPlanWeek? templateWeek = preloadedTemplateWeek;
    if (existingWeekRecord == null && templateWeek == null) {
      final weekResult = await _findTemplateWeek(
        record.workoutPlanId,
        week,
        planVersion: record.workoutPlanVersion,
        txn: txn,
      );
      if (weekResult.isErr()) return err(weekResult.error);
      templateWeek = weekResult.value;
      if (templateWeek == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'No workout plan week found for workout plan and week',
          ),
        );
      }
    }
    final int workoutPlanWeekId =
        existingWeekRecord?.workoutPlanWeekId ?? templateWeek!.id!;

    WorkoutPlanDayRecord? existingDayRecord;
    if (existingWeekRecord != null) {
      final dayWhere = WhereBuilder();
      dayWhere.and(
        WorkoutPlanDayRecordColumns.workoutPlanWeekRecordId.equal,
        existingWeekRecord.id!,
      );
      dayWhere.and(WorkoutPlanDayRecordColumns.day.equal, weekDay);
      final List<WorkoutPlanDayRecord> dayRecords =
          await _workoutPlanDayRecordDao.selectMany(
            where: dayWhere.where,
            whereArgs: dayWhere.args,
            limit: 1,
            trx: txn,
          );
      if (dayRecords.isNotEmpty) {
        existingDayRecord = dayRecords.first;
      }
    }

    WorkoutPlanDay? templateDay = preloadedTemplateDay;
    if (existingDayRecord == null && templateDay == null) {
      final templateDayResult = await _findTemplateDay(
        workoutPlanWeekId: workoutPlanWeekId,
        week: week,
        weekDay: weekDay,
        txn: txn,
      );
      if (templateDayResult.isErr()) {
        return err(templateDayResult.error);
      }
      templateDay = templateDayResult.value;
    }
    final int workoutPlanDayId =
        existingDayRecord?.workoutPlanDayId ?? templateDay!.id!;

    WorkoutPlanWorkoutRecord? existingWorkoutRecord;
    if (existingDayRecord != null) {
      final workoutWhere = WhereBuilder();
      workoutWhere.and(
        WorkoutPlanWorkoutRecordColumns.workoutPlanDayRecordId.equal,
        existingDayRecord.id!,
      );
      workoutWhere.and(
        WorkoutPlanWorkoutRecordColumns.position.equal,
        workoutPosition,
      );
      final List<WorkoutPlanWorkoutRecord> workoutRecords =
          await _workoutPlanWorkoutRecordDao.selectMany(
            where: workoutWhere.where,
            whereArgs: workoutWhere.args,
            limit: 1,
            trx: txn,
          );
      if (workoutRecords.isNotEmpty) {
        existingWorkoutRecord = workoutRecords.first;
      }
    }

    WorkoutPlanWorkout? templateWorkout = preloadedTemplateWorkout;
    if (existingWorkoutRecord == null && templateWorkout == null) {
      final workoutTemplateWhere = WhereBuilder();
      workoutTemplateWhere.and(
        WorkoutPlanWorkoutColumns.workoutPlanDayId.equal,
        workoutPlanDayId,
      );
      workoutTemplateWhere.and(
        WorkoutPlanWorkoutColumns.position.equal,
        workoutPosition,
      );
      final workoutPlansWorkouts = await _workoutPlanWorkoutDao.selectMany(
        where: workoutTemplateWhere.where,
        whereArgs: workoutTemplateWhere.args,
        limit: 1,
        trx: txn,
      );
      if (workoutPlansWorkouts.isEmpty) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan workout not found',
          ),
        );
      }
      templateWorkout = workoutPlansWorkouts.first;
    }

    final now = DateUtilities.getNowUtcUnix();
    WorkoutPlanRecord currentRecord = record;
    late WorkoutPlanWeekRecord weekRecord;
    if (existingWeekRecord == null) {
      final newWeekRecord = WorkoutPlanWeekRecord.create(
        workoutPlanRecordId: workoutPlanRecordId,
        workoutPlanWeekId: workoutPlanWeekId,
        week: week,
        status: ProgressStatus.inProgress,
        currentDay: weekDay,
      );
      final weekRecordId = await _workoutPlanWeekRecordDao.insert(
        newWeekRecord,
        txn,
      );
      weekRecord = newWeekRecord.copyWith(id: Nullable(weekRecordId));
    } else {
      weekRecord = existingWeekRecord;
      if (existingDayRecord == null) {
        weekRecord = weekRecord.copyWith(currentDay: weekDay, updatedAt: now);
        await _workoutPlanWeekRecordDao.update(weekRecord, txn);
      }
    }

    late WorkoutPlanDayRecord dayRecord;
    if (existingDayRecord == null) {
      final newDayRecord = WorkoutPlanDayRecord.create(
        workoutPlanRecordId: workoutPlanRecordId,
        workoutPlanWeekRecordId: weekRecord.id!,
        workoutPlanDayId: workoutPlanDayId,
        day: weekDay,
        week: week,
        status: ProgressStatus.inProgress,
      );
      final dayRecordId = await _workoutPlanDayRecordDao.insert(
        newDayRecord,
        txn,
      );
      dayRecord = newDayRecord.copyWith(id: Nullable(dayRecordId));

      currentRecord = currentRecord.copyWith(
        currentWeek: week,
        currentDay: weekDay,
        updatedAt: now,
      );
      await _workoutPlanRecordDao.update(currentRecord, txn);
    } else {
      dayRecord = existingDayRecord;
    }

    late WorkoutPlanWorkoutRecord updatedWorkoutRecord;
    if (existingWorkoutRecord == null) {
      final newWorkoutRecord =
          WorkoutPlanWorkoutRecord.create(
            workoutPlanRecordId: workoutPlanRecordId,
            workoutPlanWeekRecordId: weekRecord.id!,
            workoutPlanDayRecordId: dayRecord.id!,
            workoutPlanWorkoutId: templateWorkout!.id!,
            workoutRecordId: input.workoutRecordId,
            position: workoutPosition,
            startedAt: input.startedAt != null
                ? DateUtilities.getDateUnix(input.startedAt!)
                : null,
            status: status,
          ).copyWith(
            completedAt: Nullable(
              status == ProgressStatus.completed ? now : null,
            ),
            updatedAt: now,
          );
      final workoutRecordId = await _workoutPlanWorkoutRecordDao.insert(
        newWorkoutRecord,
        txn,
      );
      updatedWorkoutRecord = newWorkoutRecord.copyWith(
        id: Nullable(workoutRecordId),
      );
    } else {
      updatedWorkoutRecord = existingWorkoutRecord.copyWith(
        workoutRecordId: input.workoutRecordId,
        startedAt: input.startedAt != null
            ? DateUtilities.getDateUnix(input.startedAt!)
            : existingWorkoutRecord.startedAt,
        status: status,
        completedAt: Nullable(status == ProgressStatus.completed ? now : null),
        updatedAt: now,
      );
      await _workoutPlanWorkoutRecordDao.update(updatedWorkoutRecord, txn);
    }

    if (!syncHierarchy) {
      return ok((
        record: currentRecord,
        weekRecord: weekRecord,
        dayRecord: dayRecord,
      ));
    }

    final syncedResult = await _syncCompletionHierarchyInTransaction(
      currentRecord: currentRecord,
      weekRecord: weekRecord,
      dayRecords: [dayRecord],
      now: now,
      txn: txn,
    );
    if (syncedResult.isErr()) return err(syncedResult.error);
    return ok((
      record: syncedResult.value,
      weekRecord: weekRecord,
      dayRecord: dayRecord,
    ));
  }

  Future<
    Result<Map<(int, int, int), ProgressStatus>, ServiceError<SingleErrorTypes>>
  >
  _loadStatusBySlot(int workoutPlanRecordId, {Transaction? txn}) async {
    try {
      final planWorkouts = await _workoutPlanWorkoutRecordDao.selectMany(
        where: WorkoutPlanWorkoutRecordColumns.workoutPlanRecordId.equal,
        whereArgs: [workoutPlanRecordId],
        trx: txn,
      );
      final planDayRecords = await _workoutPlanDayRecordDao.selectMany(
        where: WorkoutPlanDayRecordColumns.workoutPlanRecordId.equal,
        whereArgs: [workoutPlanRecordId],
        trx: txn,
      );
      final dayRecordById = <int, WorkoutPlanDayRecord>{
        for (final dr in planDayRecords)
          if (dr.id != null) dr.id!: dr,
      };
      final statusBySlot = <(int, int, int), ProgressStatus>{};
      for (final wr in planWorkouts) {
        final dr = dayRecordById[wr.workoutPlanDayRecordId];
        if (dr != null) {
          statusBySlot[(dr.week, dr.day, wr.position)] = wr.status;
        }
      }
      return ok(statusBySlot);
    } catch (error, stackTrace) {
      _logger.severe(
        'Failed to load workout plan slot statuses for record $workoutPlanRecordId',
        error,
        stackTrace,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to load workout plan record progress',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanRecord, ServiceError<SingleErrorTypes>>>
  _syncCompletionHierarchyInTransaction({
    required WorkoutPlanRecord currentRecord,
    required WorkoutPlanWeekRecord weekRecord,
    required List<WorkoutPlanDayRecord> dayRecords,
    required int now,
    _VersionTemplateTree? preloadedTree,
    TemplateTreeIndex? preloadedIndex,
    required Transaction txn,
  }) async {
    final workoutPlanRecordId = currentRecord.id!;
    final statusBySlotResult = await _loadStatusBySlot(
      workoutPlanRecordId,
      txn: txn,
    );
    if (statusBySlotResult.isErr()) return err(statusBySlotResult.error);
    final statusBySlot = statusBySlotResult.value;

    // Load the version template tree once to evaluate day, week, and plan
    // completion accurately across moving-days projections and optionality.
    late final _VersionTemplateTree tree;
    if (preloadedTree != null) {
      tree = preloadedTree;
    } else {
      final treeResult = await _loadVersionTemplateTree(
        currentRecord.workoutPlanId,
        currentRecord.workoutPlanVersion,
        failureType: SingleErrorTypes.operationFailure,
        failureDescription: 'Failed to load workout plan template tree',
        txn: txn,
      );
      if (treeResult.isErr()) return err(treeResult.error);
      tree = treeResult.value;
    }

    final index =
        preloadedIndex ??
        WorkoutPlanScheduleUtils.indexTemplateTree(
          days: tree.days,
          workouts: tree.workouts,
        );

    for (final dayRecord in dayRecords) {
      final scheduledDay = index.dayById[dayRecord.workoutPlanDayId];
      final templateDayWorkouts =
          index.workoutsByDayId[dayRecord.workoutPlanDayId] ??
          const <WorkoutPlanWorkout>[];
      final requiredDaySlots =
          (scheduledDay == null ||
              scheduledDay.isRestDay ||
              scheduledDay.isOptional)
          ? const <(int, int, int)>[]
          : templateDayWorkouts
                .where((w) => !w.isOptional)
                .map((w) => (dayRecord.week, dayRecord.day, w.position))
                .toList();
      final dayTargetSlots = WorkoutPlanScheduleUtils.requiredOrAll(
        requiredDaySlots,
        templateDayWorkouts
            .map((w) => (dayRecord.week, dayRecord.day, w.position))
            .toList(),
      );
      final dayTerminalStatus = WorkoutPlanScheduleUtils.resolveTerminalStatus(
        dayTargetSlots,
        statusBySlot,
      );
      final nextDayState = WorkoutPlanScheduleUtils.nextCompletionState(
        terminalStatus: dayTerminalStatus,
        currentStatus: dayRecord.status,
        completedAt: dayRecord.completedAt,
        now: now,
      );
      if (nextDayState != null) {
        final updatedDayRecord = dayRecord.copyWith(
          status: nextDayState.status,
          completedAt: Nullable(nextDayState.completedAt),
          updatedAt: now,
        );
        await _workoutPlanDayRecordDao.update(updatedDayRecord, txn);
      }
    }

    final requiredPlanSlots = <(int, int, int)>[];
    final optionalPlanSlots = <(int, int, int)>[];
    ({List<(int, int, int)> required, List<(int, int, int)> optional})?
    currentWeekSlots;
    for (final block in tree.weeks) {
      for (int w = block.startWeek; w <= block.endWeek; w++) {
        final weekSlots = WorkoutPlanScheduleUtils.scheduledSlotsForWeek(
          block: block,
          calendarWeek: w,
          templateDaysByWeekId: index.daysByWeekId,
          templateWorkoutsByDayId: index.workoutsByDayId,
        );
        if (block.id == weekRecord.workoutPlanWeekId && w == weekRecord.week) {
          currentWeekSlots = weekSlots;
        }
        requiredPlanSlots.addAll(weekSlots.required);
        if (requiredPlanSlots.isEmpty) {
          optionalPlanSlots.addAll(weekSlots.optional);
        }
      }
    }

    final weekTargetSlots = currentWeekSlots == null
        ? const <(int, int, int)>[]
        : WorkoutPlanScheduleUtils.requiredOrAll(
            currentWeekSlots.required,
            currentWeekSlots.optional,
          );
    final weekTerminalStatus = WorkoutPlanScheduleUtils.resolveTerminalStatus(
      weekTargetSlots,
      statusBySlot,
    );
    final nextWeekState = WorkoutPlanScheduleUtils.nextCompletionState(
      terminalStatus: weekTerminalStatus,
      currentStatus: weekRecord.status,
      completedAt: weekRecord.completedAt,
      now: now,
    );
    if (nextWeekState != null) {
      weekRecord = weekRecord.copyWith(
        status: nextWeekState.status,
        completedAt: Nullable(nextWeekState.completedAt),
        updatedAt: now,
      );
      await _workoutPlanWeekRecordDao.update(weekRecord, txn);
    }

    final planTargetSlots = WorkoutPlanScheduleUtils.requiredOrAll(
      requiredPlanSlots,
      optionalPlanSlots,
    );
    final planTerminalStatus = WorkoutPlanScheduleUtils.resolveTerminalStatus(
      planTargetSlots,
      statusBySlot,
    );
    final nextPlanState = WorkoutPlanScheduleUtils.nextCompletionState(
      terminalStatus: planTerminalStatus,
      currentStatus: currentRecord.status,
      completedAt: currentRecord.completedAt,
      now: now,
    );
    if (nextPlanState != null) {
      currentRecord = currentRecord.copyWith(
        status: nextPlanState.status,
        completedAt: Nullable(nextPlanState.completedAt),
        updatedAt: now,
      );
      await _workoutPlanRecordDao.update(currentRecord, txn);
    }

    if (currentRecord.status == ProgressStatus.inProgress) {
      final abandoned = await _abandonOtherActiveRecords(
        txn,
        now,
        exceptId: workoutPlanRecordId,
      );
      if (abandoned.isErr()) return err(abandoned.error);
    }
    return ok(currentRecord);
  }

  Future<Result<WorkoutPlanWeek?, ServiceError<SingleErrorTypes>>>
  _findTemplateWeek(
    int workoutPlanId,
    int week, {
    required int planVersion,
    Transaction? txn,
  }) async {
    const failure = ServiceError(
      type: SingleErrorTypes.operationFailure,
      description: 'Failed to load workout plan template week',
    );
    try {
      final WhereBuilder mainWhere = WhereBuilder();
      mainWhere.and(WorkoutPlanWeekColumns.workoutPlanId.equal, workoutPlanId);
      mainWhere.and(WorkoutPlanWeekColumns.planVersion.equal, planVersion);

      final WhereBuilder onlyStartWeekWhere = WhereBuilder();
      onlyStartWeekWhere.and(WorkoutPlanWeekColumns.startWeek.equal, week);
      onlyStartWeekWhere.and(WorkoutPlanWeekColumns.endWeek.isNull);

      final WhereBuilder betweenWeekWhere = WhereBuilder();
      betweenWeekWhere.and(
        WorkoutPlanWeekColumns.startWeek.lessThanOrEqual,
        week,
      );
      betweenWeekWhere.and(WorkoutPlanWeekColumns.endWeek.notNull);
      betweenWeekWhere.and(
        WorkoutPlanWeekColumns.endWeek.greaterThanOrEqual,
        week,
      );

      final WhereBuilder weekWhere = WhereBuilder();
      weekWhere.or(onlyStartWeekWhere.where!);
      weekWhere.or(betweenWeekWhere.where!);
      mainWhere.and(weekWhere.where!);

      final List<Object?> args = [
        ...mainWhere.args!,
        ...onlyStartWeekWhere.args!,
        ...betweenWeekWhere.args!,
      ];

      final List<WorkoutPlanWeek> weeks = await _workoutPlanWeekDao.selectMany(
        where: mainWhere.where,
        whereArgs: args,
        orderBy: [WorkoutPlanWeekColumns.startWeek.orderAsc],
        limit: 1,
        trx: txn,
      );
      return ok(weeks.firstOrNull);
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<Result<WorkoutPlanDay, ServiceError<SingleErrorTypes>>>
  _findTemplateDay({
    required int workoutPlanWeekId,
    required int week,
    required int weekDay,
    Transaction? txn,
  }) async {
    try {
      final templateWeek = await _workoutPlanWeekDao.selectOne(
        workoutPlanWeekId,
        txn,
      );
      if (templateWeek == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout plan week not found',
          ),
        );
      }

      final dayTemplateWhere = WhereBuilder();
      dayTemplateWhere.and(
        WorkoutPlanDayColumns.workoutPlanWeekId.equal,
        workoutPlanWeekId,
      );
      final List<WorkoutPlanDay> dayData = await _workoutPlanDayDao.selectMany(
        where: dayTemplateWhere.where,
        whereArgs: dayTemplateWhere.args,
        orderBy: [WorkoutPlanDayColumns.day.orderAsc],
        trx: txn,
      );

      final templateDay = WorkoutPlanScheduleUtils.resolveTemplateDay(
        scheduleMode: templateWeek.scheduleMode,
        days: dayData,
        weekDay: weekDay,
        weekNum: week,
        startWeek: templateWeek.startWeek,
      );

      if (templateDay == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description:
                'No workout plan day found for workout plan week and day',
          ),
        );
      }
      return ok(templateDay);
    } catch (e, stackTrace) {
      _logger.severe('Failed to find template day', e, stackTrace);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to find template day',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanDayRecordDto, ServiceError<SingleErrorTypes>>>
  _createWorkoutPlanWeekAndDayRecords({
    required WorkoutPlanRecord workoutPlanRecord,
    required int week,
    required int weekDay,
    required ProgressStatus status,
  }) async {
    final int workoutPlanRecordId = workoutPlanRecord.id!;
    final int workoutPlanId = workoutPlanRecord.workoutPlanId;
    _logger.info(
      'Creating workout plan week and day records for workout plan record $workoutPlanRecordId and workout plan $workoutPlanId for week $week and day $weekDay',
    );

    try {
      final weekResult = await _findTemplateWeek(
        workoutPlanId,
        week,
        planVersion: workoutPlanRecord.workoutPlanVersion,
      );
      if (weekResult.isErr()) return err(weekResult.error);
      final templateWeek = weekResult.value;
      if (templateWeek == null) {
        _logger.info(
          'No workout plan week found for workout plan $workoutPlanId and week $week',
        );
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'No workout plan week found for workout plan and week',
          ),
        );
      }

      final WorkoutPlanWeekRecord weekRecord = WorkoutPlanWeekRecord.create(
        workoutPlanRecordId: workoutPlanRecordId,
        workoutPlanWeekId: templateWeek.id!,
        week: week,
        status: status,
        currentDay: weekDay,
      );

      final templateDayResult = await _findTemplateDay(
        workoutPlanWeekId: templateWeek.id!,
        week: week,
        weekDay: weekDay,
      );
      if (templateDayResult.isErr()) {
        _logger.info(
          'No workout plan day found for workout plan week ${templateWeek.id} and day $weekDay',
        );
        return err(templateDayResult.error);
      }
      final int workoutPlanDayId = templateDayResult.value.id!;

      final (
        int weekRecordId,
        WorkoutPlanDayRecord dayRecord,
      ) = await _workoutPlanRecordDao.startTransaction((txn) async {
        final int weekRecordId = await _workoutPlanWeekRecordDao.insert(
          weekRecord,
          txn,
        );

        final WorkoutPlanDayRecord dayRecord = WorkoutPlanDayRecord.create(
          workoutPlanRecordId: workoutPlanRecordId,
          workoutPlanWeekRecordId: weekRecordId,
          workoutPlanDayId: workoutPlanDayId,
          day: weekDay,
          status: status,
          week: week,
        );
        final int dayRecordId = await _workoutPlanDayRecordDao.insert(
          dayRecord,
          txn,
        );

        final WorkoutPlanRecord updatedRecord = workoutPlanRecord.copyWith(
          currentWeek: week,
          currentDay: weekDay,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutPlanRecordDao.update(updatedRecord, txn);
        return (weekRecordId, dayRecord.copyWith(id: Nullable(dayRecordId)));
      });
      _logger.info(
        'Created workout plan week record with id $weekRecordId and day record with id ${dayRecord.id} for workout plan record $workoutPlanRecordId',
      );
      return ok(WorkoutPlanDayRecordDto.fromModel(dayRecord));
    } catch (e) {
      _logger.severe(
        'Failed to create workout plan week record for workout plan record $workoutPlanRecordId',
        e,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create workout plan week record',
        ),
      );
    }
  }

  Future<Result<WorkoutPlanDayRecordDto, ServiceError<SingleErrorTypes>>>
  _createWorkoutPlanDayRecord({
    required WorkoutPlanRecord workoutPlanRecord,
    required WorkoutPlanWeekRecord weekRecord,
    required int weekDay,
    required ProgressStatus status,
  }) async {
    final int workoutPlanRecordId = workoutPlanRecord.id!;
    final int workoutPlanWeekRecordId = weekRecord.id!;
    _logger.info(
      'Creating workout plan day record for workout plan record $workoutPlanRecordId, week record $workoutPlanWeekRecordId and week day $weekDay',
    );

    try {
      final templateDayResult = await _findTemplateDay(
        workoutPlanWeekId: weekRecord.workoutPlanWeekId,
        week: weekRecord.week,
        weekDay: weekDay,
      );
      if (templateDayResult.isErr()) {
        _logger.info(
          'No workout plan day found for workout plan week ${weekRecord.workoutPlanWeekId} and day $weekDay',
        );
        return err(templateDayResult.error);
      }

      final int workoutPlanDayId = templateDayResult.value.id!;
      final WorkoutPlanDayRecord dayRecord = WorkoutPlanDayRecord.create(
        workoutPlanRecordId: workoutPlanRecordId,
        workoutPlanWeekRecordId: workoutPlanWeekRecordId,
        workoutPlanDayId: workoutPlanDayId,
        day: weekDay,
        week: weekRecord.week,
        status: status,
      );

      final int dayRecordId = await _workoutPlanDayRecordDao.startTransaction((
        txn,
      ) async {
        final int dayRecordId = await _workoutPlanDayRecordDao.insert(
          dayRecord,
          txn,
        );

        final WorkoutPlanRecord updatedRecord = workoutPlanRecord.copyWith(
          currentWeek: weekRecord.week,
          currentDay: weekDay,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutPlanRecordDao.update(updatedRecord, txn);

        final WorkoutPlanWeekRecord updatedWeekRecord = weekRecord.copyWith(
          currentDay: weekDay,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutPlanWeekRecordDao.update(updatedWeekRecord, txn);

        return dayRecordId;
      });

      _logger.info(
        'Created workout plan day record with id $dayRecordId for workout plan record $workoutPlanRecordId',
      );
      return ok(
        WorkoutPlanDayRecordDto.fromModel(
          dayRecord.copyWith(id: Nullable(dayRecordId)),
        ),
      );
    } catch (e) {
      _logger.severe(
        'Failed to create workout plan day record for workout plan record $workoutPlanRecordId',
        e,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create workout plan day record',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  removeWorkoutPlanWorkoutRecord({
    required int workoutPlanRecordId,
    required int workoutRecordId,
  }) async {
    try {
      final where = WhereBuilder()
        ..and(
          WorkoutPlanWorkoutRecordColumns.workoutPlanRecordId.equal,
          workoutPlanRecordId,
        )
        ..and(
          WorkoutPlanWorkoutRecordColumns.workoutRecordId.equal,
          workoutRecordId,
        );
      await _workoutPlanWorkoutRecordDao.deleteMany(
        where: where.where!,
        whereArgs: where.args!,
      );
      return ok(null);
    } catch (error) {
      _logger.severe(
        'Failed to remove workout from workout plan record',
        error,
      );
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to remove workout from workout plan',
        ),
      );
    }
  }

  Future<Result<List<WorkoutPlanWeekRecordDto>, ServiceError<SingleErrorTypes>>>
  _loadWeeksTree(int workoutPlanRecordId) async {
    const failure = ServiceError(
      type: SingleErrorTypes.operationFailure,
      description: 'Failed to load workout plan record schedule',
    );
    try {
      final results = await Future.wait([
        _workoutPlanWeekRecordDao.selectMany(
          where: WorkoutPlanWeekRecordColumns.workoutPlanRecordId.equal,
          whereArgs: [workoutPlanRecordId],
          orderBy: [WorkoutPlanWeekRecordColumns.week.orderAsc],
        ),
        _workoutPlanDayRecordDao.selectMany(
          where: WorkoutPlanDayRecordColumns.workoutPlanRecordId.equal,
          whereArgs: [workoutPlanRecordId],
          orderBy: [
            WorkoutPlanDayRecordColumns.week.orderAsc,
            WorkoutPlanDayRecordColumns.day.orderAsc,
          ],
        ),
        _workoutPlanWorkoutRecordDao.selectMany(
          where: WorkoutPlanWorkoutRecordColumns.workoutPlanRecordId.equal,
          whereArgs: [workoutPlanRecordId],
          orderBy: [WorkoutPlanWorkoutRecordColumns.position.orderAsc],
        ),
      ]);
      final List<WorkoutPlanWeekRecord> weeks =
          results[0] as List<WorkoutPlanWeekRecord>;
      final List<WorkoutPlanDayRecord> days =
          results[1] as List<WorkoutPlanDayRecord>;
      final List<WorkoutPlanWorkoutRecord> workouts =
          results[2] as List<WorkoutPlanWorkoutRecord>;
      final Map<int, List<WorkoutPlanWorkoutRecordDto>> workoutsMap = workouts
          .fold({}, (map, workout) {
            map.update(
              workout.workoutPlanDayRecordId,
              (list) =>
                  list..add(WorkoutPlanWorkoutRecordDto.fromModel(workout)),
              ifAbsent: () => [WorkoutPlanWorkoutRecordDto.fromModel(workout)],
            );
            return map;
          });

      final Map<int, List<WorkoutPlanDayRecordDto>> daysMap = days.fold({}, (
        map,
        day,
      ) {
        map.update(
          day.workoutPlanWeekRecordId,
          (list) => list
            ..add(
              WorkoutPlanDayRecordDto.fromModel(
                day,
                workouts: workoutsMap[day.id],
              ),
            ),
          ifAbsent: () => [
            WorkoutPlanDayRecordDto.fromModel(
              day,
              workouts: workoutsMap[day.id],
            ),
          ],
        );
        return map;
      });

      return ok(
        weeks
            .map(
              (week) => WorkoutPlanWeekRecordDto.fromModel(
                week,
                days: daysMap[week.id],
              ),
            )
            .toList(),
      );
    } catch (error, stackTrace) {
      _logger.severe(failure.description, error, stackTrace);
      return err(failure);
    }
  }

  Future<Result<WorkoutPlanRecordDto, ServiceError<SingleErrorTypes>>>
  _toRecordDtoWithTree(WorkoutPlanRecord record) async {
    final weeks = await _loadWeeksTree(record.id!);
    if (weeks.isErr()) return err(weeks.error);
    return ok(WorkoutPlanRecordDto.fromModel(record, weeks: weeks.value));
  }
}
