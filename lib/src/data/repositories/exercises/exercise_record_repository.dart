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
import '../../models/sqlite/exercise_record_model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../models/sqlite/strength_goal_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import './dtos/exercise_dto.dart';
import './dtos/exercise_record_dto.dart';
import './dtos/strength_goal_dto.dart';
import './exercise_details_loader.dart';
import './inputs/exercise_record_input.dart';
import './inputs/strength_goal_input.dart';

final class ExerciseRecordRepository implements Repository {
  final Dao<ExerciseRecord> _exerciseRecordDao;
  final Dao<Exercise> _exerciseDao;
  final Dao<StrengthExercise> _strengthExerciseDao;
  final Dao<CardioExercise> _cardioExerciseDao;
  final Dao<StrengthGoal> _strengthGoalDao;

  final Logger _logger = Logger('Exercise Record Repository');

  ExerciseRecordRepository({
    required this._exerciseRecordDao,
    required this._exerciseDao,
    required this._strengthExerciseDao,
    required this._cardioExerciseDao,
    required this._strengthGoalDao,
  });

  factory ExerciseRecordRepository.create([DatabaseHelper? databaseHelper]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return ExerciseRecordRepository(
      exerciseRecordDao: Dao(
        databaseHelper: helper,
        tableName: ExerciseRecord.table,
        fromMap: ExerciseRecord.fromMap,
      ),
      exerciseDao: Dao(
        databaseHelper: helper,
        tableName: Exercise.table,
        fromMap: Exercise.fromMap,
      ),
      strengthExerciseDao: Dao(
        databaseHelper: helper,
        tableName: StrengthExercise.table,
        fromMap: StrengthExercise.fromMap,
      ),
      cardioExerciseDao: Dao(
        databaseHelper: helper,
        tableName: CardioExercise.table,
        fromMap: CardioExercise.fromMap,
      ),
      strengthGoalDao: Dao(
        databaseHelper: helper,
        tableName: StrengthGoal.table,
        fromMap: StrengthGoal.fromMap,
      ),
    );
  }

  Future<Result<ExerciseRecordDto, ServiceError<SingleErrorTypes>>>
  createExerciseRecord(ExerciseRecordInput input) async {
    _logger.info('Creating exercise record for exercise ${input.exerciseId}');
    try {
      final Exercise? exercise = await _exerciseDao.selectOne(input.exerciseId);
      if (exercise == null) {
        _logger.warning("Exercise with id: ${input.exerciseId} not found");
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: "Exercise with id ${input.exerciseId} not found",
          ),
        );
      }

      final detailsResult = await loadExerciseDetails(
        failureType: SingleErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);
      final ExerciseDetails details = detailsResult.value;

      final ExerciseRecord exerciseRecord = ExerciseRecord.create(
        exerciseId: input.exerciseId,
        weight: input.weight,
        reps: input.reps,
        picture: input.picture.value,
        video: input.video.value,
        recordDate: DateUtilities.getDateUnix(input.recordDate),
      );
      final int id = await _exerciseRecordDao.startTransaction((txn) async {
        final int recordId = await _exerciseRecordDao.insert(
          exerciseRecord,
          txn,
        );
        if (details case final StrengthExerciseDetails strengthDetails) {
          final completionResult = await _completeMatchingStrengthGoals(
            txn,
            input,
            strengthDetails.weightProgress,
          );
          if (completionResult.isErr()) {
            throw completionResult.error;
          }
        }

        return recordId;
      });
      _logger.info('Created exercise record with id $id');
      return ok(
        ExerciseRecordDto.fromModel(
          exerciseRecord.copyWith(id: Nullable(id)),
          exercise: ExerciseDto.fromModel(exercise, details: details),
        ),
      );
    } catch (e) {
      if (e is ServiceError<SingleErrorTypes>) {
        return err(e);
      }
      _logger.severe('Failed to create exercise record', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to create exercise record with error ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<ExerciseRecordDto, ServiceError<SingleErrorTypes>>>
  getExerciseRecord(int id) async {
    _logger.info('Getting exercise record with id $id');
    try {
      final ExerciseRecord? exerciseRecord = await _exerciseRecordDao.selectOne(
        id,
      );
      if (exerciseRecord == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Exercise record with id $id not found',
          ),
        );
      }

      final Exercise? exercise = await _exerciseDao.selectOne(
        exerciseRecord.exerciseId,
      );
      if (exercise == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description:
                'Exercise with id ${exerciseRecord.exerciseId} not found',
          ),
        );
      }

      final detailsResult = await loadExerciseDetails(
        failureType: SingleErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);

      _logger.info('Got exercise record with id $id');
      return ok(
        ExerciseRecordDto.fromModel(
          exerciseRecord,
          exercise: ExerciseDto.fromModel(
            exercise,
            details: detailsResult.value,
          ),
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get exercise record with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to get exercise record with error ${e.toString()}',
        ),
      );
    }
  }

  Future<
    Result<
      PaginatedDto<ExerciseRecordDto, ExerciseRecord>,
      ServiceError<SingleErrorTypes>
    >
  >
  getExerciseRecords({
    (DateTime start, DateTime end)? dateRange,
    int? exerciseId,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting exercise records');
    final WhereBuilder query = WhereBuilder();

    if (dateRange != null) {
      final startOfDay = DateTime(
        dateRange.$1.year,
        dateRange.$1.month,
        dateRange.$1.day,
        0,
        0,
        0,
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
        ExerciseRecordColumns.recordDate.greaterThanOrEqual,
        DateUtilities.getDateUnix(startOfDay),
      );
      query.and(
        ExerciseRecordColumns.recordDate.lessThanOrEqual,
        DateUtilities.getDateUnix(endOfDay),
      );
    }

    try {
      if (exerciseId != null) {
        final Exercise? exercise = await _exerciseDao.selectOne(exerciseId);
        if (exercise == null) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Exercise with id $exerciseId not found',
            ),
          );
        }

        query.and(ExerciseRecordColumns.exerciseId.equal, exerciseId);
      }

      final pageResult = await fetchPaginatedWithTotal(
        failureType: SingleErrorTypes.operationFailure,
        dao: _exerciseRecordDao,
        limit: limit,
        offset: offset,
        where: query.where,
        whereArgs: query.args,
        orderBy: [
          ExerciseRecordColumns.recordDate.orderDesc,
          ExerciseRecordColumns.id.orderDesc,
        ],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (records, total) = pageResult.value;
      _logger.info('Got ${records.length} exercise records');

      if (exerciseId != null || records.isEmpty) {
        return ok(
          PaginatedDto<ExerciseRecordDto, ExerciseRecord>.mapData(
            data: records,
            mapper: ExerciseRecordDto.fromModel,
            total: total,
            limit: limit,
            offset: offset,
          ),
        );
      }

      final Set<int> exerciseIds = records
          .map((record) => record.exerciseId)
          .toSet();
      final exercisesResult = await selectManyInChunks(
        failureType: SingleErrorTypes.operationFailure,
        dao: _exerciseDao,
        column: ExerciseColumns.id,
        values: exerciseIds,
      );
      if (exercisesResult.isErr()) return err(exercisesResult.error);
      final List<Exercise> exercises = exercisesResult.value;
      if (exerciseIds.length != exercises.length) {
        _logger.warning("Not all exercises were found");
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Some exercises were not found',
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
      final Map<int, ExerciseDto> exerciseMap = exerciseMapResult.value;
      return ok(
        PaginatedDto<ExerciseRecordDto, ExerciseRecord>.mapData(
          data: records,
          mapper: (record) => ExerciseRecordDto.fromModel(
            record,
            exercise: exerciseMap[record.exerciseId],
          ),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get exercise records', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to get exercise records with error ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<ExerciseRecordDto, ServiceError<SingleErrorTypes>>>
  getLatestRecord([int? exerciseId]) async {
    _logger.info(
      exerciseId != null
          ? 'Getting latest record for exercise $exerciseId'
          : 'Getting latest exercise record',
    );
    try {
      final List<ExerciseRecord> records = await _exerciseRecordDao.selectMany(
        where: exerciseId != null
            ? ExerciseRecordColumns.exerciseId.equal
            : null,
        whereArgs: exerciseId != null ? [exerciseId] : null,
        orderBy: [
          ExerciseRecordColumns.recordDate.orderDesc,
          ExerciseRecordColumns.id.orderDesc,
        ],
        limit: 1,
      );
      if (records.isEmpty) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Latest exercise record not found',
          ),
        );
      }

      final record = records.first;
      ExerciseDto? exerciseDto;
      if (exerciseId == null) {
        final Exercise? exercise = await _exerciseDao.selectOne(
          record.exerciseId,
        );
        if (exercise != null) {
          final detailsResult = await loadExerciseDetails(
            failureType: SingleErrorTypes.operationFailure,
            exercise: exercise,
            strengthExerciseDao: _strengthExerciseDao,
            cardioExerciseDao: _cardioExerciseDao,
          );
          if (detailsResult.isErr()) return err(detailsResult.error);
          exerciseDto = ExerciseDto.fromModel(
            exercise,
            details: detailsResult.value,
          );
        }
      }

      _logger.info('Got latest exercise record');
      return ok(ExerciseRecordDto.fromModel(record, exercise: exerciseDto));
    } catch (e) {
      _logger.severe('Failed to get latest exercise record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get latest exercise record',
        ),
      );
    }
  }

  Future<Result<ExerciseRecordDto, ServiceError<SingleErrorTypes>>>
  updateExerciseRecord(int id, ExerciseRecordInput input) async {
    _logger.info('Updating exercise record with id $id');
    try {
      final ExerciseRecord? exerciseRecord = await _exerciseRecordDao.selectOne(
        id,
      );

      if (exerciseRecord == null) {
        _logger.info('Exercise record with id $id not found');
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Exercise record with id $id not found',
          ),
        );
      }

      final Exercise? exercise = await _exerciseDao.selectOne(input.exerciseId);
      if (exercise == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Exercise with id ${input.exerciseId} not found',
          ),
        );
      }

      final detailsResult = await loadExerciseDetails(
        failureType: SingleErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);
      final ExerciseDetails details = detailsResult.value;

      final ExerciseRecord updatedExerciseRecord = exerciseRecord.copyWith(
        exerciseId: input.exerciseId,
        weight: input.weight,
        reps: input.reps,
        picture: input.picture,
        video: input.video,
        recordDate: DateUtilities.getDateUnix(input.recordDate),
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      await _exerciseRecordDao.startTransaction((txn) async {
        await _exerciseRecordDao.update(updatedExerciseRecord, txn);
        if (details case final StrengthExerciseDetails strengthDetails) {
          final completionResult = await _completeMatchingStrengthGoals(
            txn,
            input,
            strengthDetails.weightProgress,
          );
          if (completionResult.isErr()) {
            throw completionResult.error;
          }
        }
      });
      _logger.info('Updated exercise record with id $id');
      return ok(
        ExerciseRecordDto.fromModel(
          updatedExerciseRecord,
          exercise: ExerciseDto.fromModel(exercise, details: details),
        ),
      );
    } catch (e) {
      if (e is ServiceError<SingleErrorTypes>) {
        return err(e);
      }
      _logger.severe('Failed to update exercise record with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to update exercise record with error ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _completeMatchingStrengthGoals(
    Transaction txn,
    ExerciseRecordInput input,
    ExerciseWeightProgress weightProgress,
  ) async {
    try {
      final openGoals = await _strengthGoalDao.selectMany(
        where:
            '${StrengthGoalColumns.exerciseId.equal} AND ${StrengthGoalColumns.status.equal}',
        whereArgs: [input.exerciseId, ProgressStatus.inProgress.value],
        trx: txn,
      );

      final int now = DateUtilities.getNowUtcUnix();
      final int recordNumericDate = DateUtilities.getNumericDate(
        input.recordDate.toLocal(),
      );
      for (final goal in openGoals) {
        final int goalStartNumericDate = DateUtilities.getNumericDate(
          DateUtilities.getDateFromUnix(goal.startDate),
        );
        final bool weightMet = weightProgress == ExerciseWeightProgress.negative
            ? input.weight <= goal.targetWeight
            : input.weight >= goal.targetWeight;
        if (recordNumericDate >= goalStartNumericDate &&
            weightMet &&
            input.reps >= goal.targetReps) {
          final completedGoal = goal.copyWith(
            status: ProgressStatus.completed,
            completedAt: Nullable(now),
            updatedAt: now,
          );
          await _strengthGoalDao.update(completedGoal, txn);
        }
      }
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to complete matching strength goals', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to complete matching strength goals with error ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteExerciseRecord(
    int id,
  ) async {
    _logger.info('Deleting exercise record with id $id');
    try {
      final bool deleted = await _exerciseRecordDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Exercise record not found',
          ),
        );
      }
      _logger.info('Deleted exercise record with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete exercise record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete exercise record',
        ),
      );
    }
  }

  Future<Result<StrengthGoalDto, ServiceError<SingleErrorTypes>>>
  createStrengthGoal(StrengthGoalInput input) async {
    _logger.info('Creating strength goal for exercise ${input.exerciseId}');
    try {
      final Exercise? exercise = await _exerciseDao.selectOne(input.exerciseId);
      if (exercise == null) {
        _logger.warning('Exercise with id ${input.exerciseId} not found');
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Exercise with id ${input.exerciseId} not found',
          ),
        );
      }

      final trimmedName = input.name.value?.trim();
      final StrengthGoal goal = StrengthGoal.create(
        exerciseId: input.exerciseId,
        name: trimmedName != null && trimmedName.isNotEmpty
            ? trimmedName
            : null,
        targetReps: input.targetReps,
        targetWeight: input.targetWeight,
        targetMaxStrength: input.targetMaxStrength,
        startDate: DateUtilities.getDateUnix(input.startDate),
        status: input.status,
        completedAt: input.completedAt.value != null
            ? DateUtilities.getDateUnix(input.completedAt.value!)
            : null,
      );

      if (input.status != ProgressStatus.inProgress) {
        final int id = await _strengthGoalDao.insert(goal);
        _logger.info('Created strength goal with id $id');
        return ok(StrengthGoalDto.fromModel(goal.copyWith(id: Nullable(id))));
      }

      final int id = input.status == ProgressStatus.inProgress
          ? await _strengthGoalDao.startTransaction((txn) async {
              final now = DateUtilities.getNowUtcUnix();
              await txn.update(
                StrengthGoal.table,
                {
                  StrengthGoalColumns.status.value:
                      ProgressStatus.abandoned.value,
                  StrengthGoalColumns.completedAt.value: now,
                  StrengthGoalColumns.updatedAt.value: now,
                },
                where:
                    '${StrengthGoalColumns.exerciseId.equal} AND ${StrengthGoalColumns.status.equal}',
                whereArgs: [input.exerciseId, ProgressStatus.inProgress.value],
              );
              return await _strengthGoalDao.insert(goal, txn);
            })
          : await _strengthGoalDao.insert(goal);
      _logger.info('Created strength goal with id $id');
      return ok(StrengthGoalDto.fromModel(goal.copyWith(id: Nullable(id))));
    } catch (e) {
      _logger.severe('Failed to create strength goal', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create strength goal',
        ),
      );
    }
  }

  Future<
    Result<
      PaginatedDto<StrengthGoalDto, StrengthGoal>,
      ServiceError<OperationErrorTypes>
    >
  >
  getStrengthGoals({
    int? exerciseId,
    bool skipInProgress = false,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting strength goals');
    try {
      final where = WhereBuilder();
      if (exerciseId != null) {
        where.and(StrengthGoalColumns.exerciseId.equal, exerciseId);
      }
      if (skipInProgress) {
        where.and(
          StrengthGoalColumns.status.notEqual,
          ProgressStatus.inProgress.value,
        );
      }

      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: _strengthGoalDao,
        limit: limit,
        offset: offset,
        where: where.where,
        whereArgs: where.args,
        orderBy: [
          StrengthGoalColumns.startDate.orderDesc,
          StrengthGoalColumns.createdAt.orderDesc,
        ],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (goals, total) = pageResult.value;
      _logger.info('Got ${goals.length} strength goals');

      if (exerciseId != null || goals.isEmpty) {
        return ok(
          PaginatedDto<StrengthGoalDto, StrengthGoal>.mapData(
            data: goals,
            mapper: (goal) => StrengthGoalDto.fromModel(goal),
            total: total,
            limit: limit,
            offset: offset,
          ),
        );
      }

      final Set<int> exerciseIds = goals.map((goal) => goal.exerciseId).toSet();
      final exercisesResult = await selectManyInChunks(
        failureType: OperationErrorTypes.operationFailure,
        dao: _exerciseDao,
        column: ExerciseColumns.id,
        values: exerciseIds,
      );
      if (exercisesResult.isErr()) return err(exercisesResult.error);
      final exerciseMapResult = await hydrateExerciseDtoMap(
        failureType: OperationErrorTypes.operationFailure,
        exercises: exercisesResult.value,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (exerciseMapResult.isErr()) return err(exerciseMapResult.error);
      final Map<int, ExerciseDto> exerciseMap = exerciseMapResult.value;

      return ok(
        PaginatedDto<StrengthGoalDto, StrengthGoal>.mapData(
          data: goals,
          mapper: (goal) => StrengthGoalDto.fromModel(
            goal,
            exercise: exerciseMap[goal.exerciseId],
          ),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get strength goals', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get strength goals',
        ),
      );
    }
  }

  Future<Result<StrengthGoalDto, ServiceError<SingleErrorTypes>>>
  getActiveStrengthGoal({int? exerciseId}) async {
    _logger.info('Getting active strength goal');
    try {
      final where = WhereBuilder();
      where.and(
        StrengthGoalColumns.status.equal,
        ProgressStatus.inProgress.value,
      );
      if (exerciseId != null) {
        where.and(StrengthGoalColumns.exerciseId.equal, exerciseId);
      }

      final List<StrengthGoal> goals = await _strengthGoalDao.selectMany(
        where: where.where,
        whereArgs: where.args,
        orderBy: [
          StrengthGoalColumns.startDate.orderDesc,
          StrengthGoalColumns.createdAt.orderDesc,
        ],
        limit: 1,
      );
      if (goals.isEmpty) {
        _logger.info('No active strength goal found');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'No active strength goal found',
          ),
        );
      }

      final goal = goals.first;
      ExerciseDto? exerciseDto;
      if (exerciseId == null) {
        final Exercise? exercise = await _exerciseDao.selectOne(
          goal.exerciseId,
        );
        if (exercise != null) {
          final detailsResult = await loadExerciseDetails(
            failureType: SingleErrorTypes.operationFailure,
            exercise: exercise,
            strengthExerciseDao: _strengthExerciseDao,
            cardioExerciseDao: _cardioExerciseDao,
          );
          if (detailsResult.isErr()) return err(detailsResult.error);
          exerciseDto = ExerciseDto.fromModel(
            exercise,
            details: detailsResult.value,
          );
        }
      }

      return ok(StrengthGoalDto.fromModel(goal, exercise: exerciseDto));
    } catch (e) {
      _logger.severe('Failed to get active strength goal', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get active strength goal',
        ),
      );
    }
  }

  Future<Result<StrengthGoalDto, ServiceError<SingleErrorTypes>>>
  getStrengthGoal(int id) async {
    _logger.info('Getting strength goal with id $id');
    try {
      final StrengthGoal? goal = await _strengthGoalDao.selectOne(id);
      if (goal == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Strength goal not found',
          ),
        );
      }
      return ok(StrengthGoalDto.fromModel(goal));
    } catch (e) {
      _logger.severe('Failed to get strength goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get strength goal',
        ),
      );
    }
  }

  Future<Result<StrengthGoalDto, ServiceError<SingleErrorTypes>>>
  updateStrengthGoal(int id, StrengthGoalInput input) async {
    _logger.info('Updating strength goal with id $id');
    try {
      final StrengthGoal? goal = await _strengthGoalDao.selectOne(id);
      if (goal == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Strength goal not found',
          ),
        );
      }

      if (input.exerciseId != goal.exerciseId) {
        final exercise = await _exerciseDao.selectOne(input.exerciseId);
        if (exercise == null) {
          return err(
            const ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Exercise not found',
            ),
          );
        }
      }
      final trimmedName = input.name.value?.trim();
      final StrengthGoal updated = goal.copyWith(
        exerciseId: input.exerciseId,
        name: Nullable(
          trimmedName != null && trimmedName.isNotEmpty ? trimmedName : null,
        ),
        targetReps: input.targetReps,
        targetWeight: input.targetWeight,
        targetMaxStrength: input.targetMaxStrength,
        startDate: DateUtilities.getDateUnix(input.startDate),
        status: input.status,
        completedAt: Nullable(
          input.completedAt.value != null
              ? DateUtilities.getDateUnix(input.completedAt.value!)
              : null,
        ),
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      if (input.status == ProgressStatus.inProgress) {
        final now = DateUtilities.getNowUtcUnix();
        await _strengthGoalDao.startTransaction((txn) async {
          await txn.update(
            StrengthGoal.table,
            {
              StrengthGoalColumns.status.value: ProgressStatus.abandoned.value,
              StrengthGoalColumns.completedAt.value: now,
              StrengthGoalColumns.updatedAt.value: now,
            },
            where:
                '${StrengthGoalColumns.exerciseId.equal} AND ${StrengthGoalColumns.status.equal} AND ${StrengthGoalColumns.id.notEqual}',
            whereArgs: [input.exerciseId, ProgressStatus.inProgress.value, id],
          );
          await _strengthGoalDao.update(updated, txn);
        });
      } else {
        await _strengthGoalDao.update(updated);
      }
      _logger.info('Updated strength goal with id $id');
      return ok(StrengthGoalDto.fromModel(updated));
    } catch (e) {
      _logger.severe('Failed to update strength goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update strength goal',
        ),
      );
    }
  }

  Future<Result<StrengthGoalDto, ServiceError<SingleErrorTypes>>>
  completeStrengthGoal(int id) async {
    _logger.info('Completing strength goal with id $id');
    try {
      final StrengthGoal? goal = await _strengthGoalDao.selectOne(id);
      if (goal == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Strength goal not found',
          ),
        );
      }

      final StrengthGoal updated = goal.copyWith(
        status: ProgressStatus.completed,
        completedAt: Nullable(DateUtilities.getNowUtcUnix()),
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      await _strengthGoalDao.update(updated);
      _logger.info('Completed strength goal with id $id');
      return ok(StrengthGoalDto.fromModel(updated));
    } catch (e) {
      _logger.severe('Failed to complete strength goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to complete strength goal',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteStrengthGoal(
    int id,
  ) async {
    _logger.info('Deleting strength goal with id $id');
    try {
      final bool deleted = await _strengthGoalDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Strength goal not found',
          ),
        );
      }
      _logger.info('Deleted strength goal with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete strength goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete strength goal',
        ),
      );
    }
  }
}
