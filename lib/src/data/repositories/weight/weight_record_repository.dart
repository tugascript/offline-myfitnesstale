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

import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../models/sqlite/weight_goal_model.dart';
import '../../models/sqlite/weight_record_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/inputs/page_request.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import './dtos/weight_goal_dto.dart';
import './dtos/weight_record_dto.dart';
import './inputs/weight_goal_input.dart';
import './inputs/weight_record_input.dart';

final class WeightRecordRepository implements Repository {
  final Dao<WeightRecord> _weightRecordDao;
  final Dao<WeightGoal> _weightGoalDao;

  final Logger _logger = Logger('Weight Record Repository');

  WeightRecordRepository({
    required this._weightRecordDao,
    required this._weightGoalDao,
  });

  factory WeightRecordRepository.create([DatabaseHelper? databaseHelper]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return WeightRecordRepository(
      weightRecordDao: Dao<WeightRecord>(
        databaseHelper: helper,
        tableName: WeightRecord.table,
        fromMap: (map) => WeightRecord.fromMap(map),
      ),
      weightGoalDao: Dao<WeightGoal>(
        databaseHelper: helper,
        tableName: WeightGoal.table,
        fromMap: (map) => WeightGoal.fromMap(map),
      ),
    );
  }

  Future<Result<WeightGoalDto, ServiceError<OperationErrorTypes>>>
  createWeightGoal(WeightGoalInput input) async {
    _logger.info('Creating weight goal');
    try {
      final WeightGoal weightGoal = WeightGoal.create(
        targetWeight: input.targetWeight,
        startDate: DateUtilities.getDateUnix(input.startDate),
        phase: input.phase,
        status: input.status,
        targetFatPercentage: input.targetFatPercentage.value,
        completedAt: input.completedAt.value != null
            ? DateUtilities.getDateUnix(input.completedAt.value!)
            : null,
      );

      if (input.status != ProgressStatus.inProgress) {
        final int id = await _weightGoalDao.insert(weightGoal);
        _logger.info('Created weight goal with id $id');
        return ok(
          WeightGoalDto.fromModel(weightGoal.copyWith(id: Nullable(id))),
        );
      }

      final int id = input.status == ProgressStatus.inProgress
          ? await _weightGoalDao.startTransaction((txn) async {
              final now = DateUtilities.getNowUtcUnix();
              await txn.update(
                WeightGoal.table,
                {
                  WeightGoalColumns.status.value:
                      ProgressStatus.abandoned.value,
                  WeightGoalColumns.completedAt.value: now,
                  WeightGoalColumns.updatedAt.value: now,
                },
                where: WeightGoalColumns.status.equal,
                whereArgs: [ProgressStatus.inProgress.value],
              );
              return await _weightGoalDao.insert(weightGoal, txn);
            })
          : await _weightGoalDao.insert(weightGoal);
      _logger.info('Created weight goal with id $id');
      return ok(WeightGoalDto.fromModel(weightGoal.copyWith(id: Nullable(id))));
    } catch (e) {
      _logger.severe('Failed to create weight goal', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create weight goal',
        ),
      );
    }
  }

  Future<Result<PaginatedDto<WeightGoalDto>, ServiceError<OperationErrorTypes>>>
  getWeightGoals({
    bool skipInProgress = false,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting weight goals');
    if (limit <= 0 || offset < 0) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Invalid pagination parameters',
        ),
      );
    }
    try {
      final where = WhereBuilder();
      if (skipInProgress) {
        where.and(
          WeightGoalColumns.status.notEqual,
          ProgressStatus.inProgress.value,
        );
      }

      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _weightGoalDao,
        where: where.where,
        whereArgs: where.args,
        pagination: PageRequest(limit: limit, offset: offset),
        orderBy: [WeightGoalColumns.startDate.orderDesc],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (goals, total) = pageResult.value;
      _logger.info('Got ${goals.length} weight goals');
      return ok(
        PaginatedDto.mapData<WeightGoalDto, WeightGoal>(
          data: goals,
          mapper: (goal) => WeightGoalDto.fromModel(goal),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get weight goals', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get weight goals',
        ),
      );
    }
  }

  Future<Result<WeightGoalDto, ServiceError<SingleErrorTypes>>> getWeightGoal(
    int id,
  ) async {
    _logger.info('Getting weight goal with id $id');
    try {
      final WeightGoal? weightGoal = await _weightGoalDao.selectOne(id);
      if (weightGoal == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Weight goal not found',
          ),
        );
      }
      _logger.info('Got weight goal with id $id');
      return ok(WeightGoalDto.fromModel(weightGoal));
    } catch (e) {
      _logger.severe('Failed to get weight goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get weight goal',
        ),
      );
    }
  }

  Future<Result<WeightGoalDto, ServiceError<SingleErrorTypes>>>
  getActiveWeightGoal() async {
    _logger.info('Getting active weight goal');
    try {
      final List<WeightGoal> goals = await _weightGoalDao.selectMany(
        where: WeightGoalColumns.status.equal,
        whereArgs: [ProgressStatus.inProgress.value],
        orderBy: [WeightGoalColumns.startDate.orderDesc],
        limit: 1,
      );
      if (goals.isEmpty) {
        _logger.info('No active weight goal found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'No active weight goal found',
          ),
        );
      }
      _logger.info('Got active weight goal ${goals.first.id}');
      return ok(WeightGoalDto.fromModel(goals.first));
    } catch (e) {
      _logger.severe('Failed to get active weight goal', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get active weight goal',
        ),
      );
    }
  }

  Future<Result<WeightGoalDto, ServiceError<SingleErrorTypes>>>
  updateWeightGoal(int id, WeightGoalInput input) async {
    _logger.info('Updating weight goal with id $id');
    try {
      final WeightGoal? weightGoal = await _weightGoalDao.selectOne(id);

      if (weightGoal == null) {
        _logger.info('Weight goal with id $id not found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Weight goal not found',
          ),
        );
      }

      final WeightGoal updatedWeightGoal = weightGoal.copyWith(
        targetWeight: input.targetWeight,
        targetFatPercentage: input.targetFatPercentage,
        startDate: DateUtilities.getDateUnix(input.startDate),
        completedAt: Nullable(
          input.completedAt.value != null
              ? DateUtilities.getDateUnix(input.completedAt.value!)
              : null,
        ),
        status: input.status,
        phase: input.phase,
        updatedAt: DateUtilities.getNowUtcUnix(),
      );

      if (input.status == ProgressStatus.inProgress) {
        final now = DateUtilities.getNowUtcUnix();
        await _weightGoalDao.startTransaction((txn) async {
          await txn.update(
            WeightGoal.table,
            {
              WeightGoalColumns.status.value: ProgressStatus.abandoned.value,
              WeightGoalColumns.completedAt.value: now,
              WeightGoalColumns.updatedAt.value: now,
            },
            where:
                '${WeightGoalColumns.status.equal} AND ${WeightGoalColumns.id.notEqual}',
            whereArgs: [ProgressStatus.inProgress.value, id],
          );
          await _weightGoalDao.update(updatedWeightGoal, txn);
        });
      } else {
        await _weightGoalDao.update(updatedWeightGoal);
      }

      _logger.info('Updated weight goal with id $id');
      return ok(WeightGoalDto.fromModel(updatedWeightGoal));
    } catch (e) {
      _logger.severe('Failed to update weight goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update weight goal',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWeightGoal(
    int id,
  ) async {
    _logger.info('Deleting weight goal with id $id');
    try {
      final bool deleted = await _weightGoalDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Weight goal not found',
          ),
        );
      }
      _logger.info('Deleted weight goal with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete weight goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete weight goal',
        ),
      );
    }
  }

  Future<Result<WeightGoalDto, ServiceError<SingleErrorTypes>>>
  completeWeightGoal(int id, [DateTime? completedAt]) async {
    _logger.info('Completing weight goal with id $id');
    try {
      final WeightGoal? weightGoal = await _weightGoalDao.selectOne(id);
      if (weightGoal == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Weight goal not found',
          ),
        );
      }

      final int now = DateUtilities.getNowUtcUnix();
      final WeightGoal updated = weightGoal.copyWith(
        status: ProgressStatus.completed,
        completedAt: Nullable(
          completedAt != null ? DateUtilities.getDateUnix(completedAt) : now,
        ),
        updatedAt: now,
      );
      await _weightGoalDao.update(updated);
      _logger.info('Completed weight goal with id $id');
      return ok(WeightGoalDto.fromModel(updated));
    } catch (e) {
      _logger.severe('Failed to complete weight goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to complete weight goal',
        ),
      );
    }
  }

  Future<Result<List<WeightGoalDto>, ServiceError<OperationErrorTypes>>>
  getWeightGoalsByStatus(ProgressStatus status) async {
    _logger.info('Getting weight goals by status $status');
    try {
      final List<WeightGoal> goals = await _weightGoalDao.selectMany(
        where: WeightGoalColumns.status.equal,
        whereArgs: [status.value],
        orderBy: [WeightGoalColumns.id.orderDesc],
      );
      _logger.info('Got ${goals.length} weight goals with status $status');
      return ok(goals.map((g) => WeightGoalDto.fromModel(g)).toList());
    } catch (e) {
      _logger.severe('Failed to get weight goals by status', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get weight goals by status',
        ),
      );
    }
  }

  Future<Result<WeightRecordDto, ServiceError<OperationErrorTypes>>>
  createWeightRecord(WeightRecordInput input) async {
    _logger.info('Creating weight record');
    try {
      final weightGoalIdResult = await _getCurrentWeightGoalId();
      if (weightGoalIdResult.isErr()) {
        _logger.severe(
          'Failed to get current weight goal id',
          weightGoalIdResult.error,
        );
        return err(weightGoalIdResult.error);
      }

      final WeightRecord weightRecord = WeightRecord.create(
        weight: input.weight,
        recordDate: DateUtilities.getDateUnix(input.recordDate),
        fatPercentage: input.fatPercentage.value,
        pictureUri: input.pictureUri.value,
        weightGoalId: weightGoalIdResult.value,
      );
      final int id = await _weightRecordDao.insert(weightRecord);
      _logger.info('Created weight record with id $id');
      return ok(
        WeightRecordDto.fromModel(weightRecord.copyWith(id: Nullable(id))),
      );
    } catch (e) {
      _logger.severe('Failed to create weight record', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create weight record',
        ),
      );
    }
  }

  Future<Result<int?, ServiceError<OperationErrorTypes>>>
  _getCurrentWeightGoalId() async {
    final result = await getActiveWeightGoal();
    if (result.isOk()) {
      return ok(result.value.id);
    }
    if (result.error.type == SingleErrorTypes.notFound) {
      return ok(null);
    }
    return err(
      const ServiceError(
        type: OperationErrorTypes.operationFailure,
        description: 'Failed to get current weight goal id',
      ),
    );
  }

  Future<
    Result<PaginatedDto<WeightRecordDto>, ServiceError<OperationErrorTypes>>
  >
  getWeightRecords({
    (DateTime start, DateTime end)? dateRange,
    PageRequest? pagination = const PageRequest(),
  }) async {
    _logger.info('Getting weight records');

    final WhereBuilder query = WhereBuilder();
    if (dateRange != null) {
      // Start of day for the start date
      final startOfDay = DateTime(
        dateRange.$1.year,
        dateRange.$1.month,
        dateRange.$1.day,
        0,
        0,
        0,
      );

      // End of day for the end date (1 millisecond before the next day)
      final endOfDay = DateTime(
        dateRange.$2.year,
        dateRange.$2.month,
        dateRange.$2.day,
        23,
        59,
        59,
      );

      query.and(
        WeightRecordColumns.recordDate.greaterThanOrEqual,
        DateUtilities.getDateUnix(startOfDay),
      );
      query.and(
        WeightRecordColumns.recordDate.lessThanOrEqual,
        DateUtilities.getDateUnix(endOfDay),
      );
    }

    try {
      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _weightRecordDao,
        pagination: pagination,
        where: query.where,
        whereArgs: query.args,
        orderBy: [
          WeightRecordColumns.recordDate.orderDesc,
          WeightRecordColumns.id.orderDesc,
        ],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (records, total) = pageResult.value;
      _logger.info('Got ${records.length} weight records');
      return ok(
        PaginatedDto.mapData<WeightRecordDto, WeightRecord>(
          data: records,
          mapper: (record) => WeightRecordDto.fromModel(record),
          total: total,
          limit: pagination?.limit ?? records.length,
          offset: pagination?.offset ?? 0,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get weight records', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get weight records',
        ),
      );
    }
  }

  Future<Result<WeightRecordDto, ServiceError<SingleErrorTypes>>>
  getLatestRecorded() async {
    _logger.info('Getting latest weight record');
    try {
      final List<WeightRecord> records = await _weightRecordDao.selectMany(
        orderBy: [
          WeightRecordColumns.recordDate.orderDesc,
          WeightRecordColumns.id.orderDesc,
        ],
        limit: 1,
      );
      if (records.isEmpty) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Latest weight record not found',
          ),
        );
      }

      _logger.info('Got latest weight record');
      return ok(WeightRecordDto.fromModel(records.first));
    } catch (e) {
      _logger.severe('Failed to get latest weight record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get latest weight record',
        ),
      );
    }
  }

  Future<Result<int, ServiceError<OperationErrorTypes>>>
  getWeightRecordTotalCount() async {
    _logger.info('Getting weight record total count');
    try {
      final int count = await _weightRecordDao.count();
      return ok(count);
    } catch (e) {
      _logger.severe('Failed to get weight record total count', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get weight record total count',
        ),
      );
    }
  }

  Future<Result<WeightRecordDto, ServiceError<SingleErrorTypes>>>
  getWeightRecord(int id) async {
    _logger.info('Getting weight record with id $id');
    try {
      final WeightRecord? weightRecord = await _weightRecordDao.selectOne(id);
      if (weightRecord == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Weight record not found',
          ),
        );
      }
      _logger.info('Got weight record with id $id');
      return ok(WeightRecordDto.fromModel(weightRecord));
    } catch (e) {
      _logger.severe('Failed to get weight record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get weight record',
        ),
      );
    }
  }

  Future<Result<WeightRecordDto, ServiceError<SingleErrorTypes>>>
  updateWeightRecord(int id, WeightRecordInput input) async {
    _logger.info('Updating weight record with id $id');
    try {
      final WeightRecord? weightRecord = await _weightRecordDao.selectOne(id);

      if (weightRecord == null) {
        _logger.info('Weight record with id $id not found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Weight record not found',
          ),
        );
      }

      final WeightRecord updatedWeightRecord = weightRecord.copyWith(
        weight: input.weight,
        recordDate: DateUtilities.getDateUnix(input.recordDate),
        fatPercentage: input.fatPercentage,
        pictureUri: input.pictureUri,
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      await _weightRecordDao.update(updatedWeightRecord);
      _logger.info('Updated weight record with id $id');
      return ok(WeightRecordDto.fromModel(updatedWeightRecord));
    } catch (e) {
      _logger.severe('Failed to update weight record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update weight record',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWeightRecord(
    int id,
  ) async {
    _logger.info('Deleting weight record with id $id');
    try {
      final bool deleted = await _weightRecordDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Weight record not found',
          ),
        );
      }
      _logger.info('Deleted weight record with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete weight record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete weight record',
        ),
      );
    }
  }
}
