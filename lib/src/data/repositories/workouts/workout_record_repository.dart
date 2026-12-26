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
import '../../models/sqlite/workout_cardio_set_exercise_record_model.dart';
import '../../models/sqlite/workout_cardio_set_record_model.dart';
import '../../models/sqlite/workout_model.dart';
import '../../models/sqlite/workout_record_model.dart';
import '../../models/sqlite/workout_set_model.dart';
import '../../models/sqlite/workout_set_exercise_model.dart';
import '../../models/sqlite/workout_set_exercise_option_model.dart';
import '../../models/sqlite/workout_set_exercise_record_model.dart';
import '../../models/sqlite/workout_set_record_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart' show Dao;
import '../../services/sqlite/database_helper.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../../utils/json_data.dart';
import '../../utils/training_analytics_calculator.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import '../exercises/dtos/exercise_dto.dart';
import '../exercises/exercise_details_loader.dart';
import './dtos/training_analytics_dto.dart';
import './dtos/workout_cardio_set_exercise_record_dto.dart';
import './dtos/workout_cardio_set_record_dto.dart';
import './dtos/workout_dto.dart';
import './dtos/workout_record_dto.dart';
import './dtos/workout_set_exercise_record_dto.dart';
import './dtos/workout_set_record_dto.dart';
import './inputs/workout_cardio_set_exercise_record_input.dart';
import './inputs/workout_cardio_exercise_log_input.dart';
import './inputs/workout_cardio_set_record_batch_input.dart';
import './inputs/workout_cardio_set_record_input.dart';
import './inputs/workout_record_batch_input.dart';
import './inputs/workout_record_input.dart';
import './inputs/workout_set_exercise_record_input.dart';
import './inputs/workout_set_record_batch_input.dart';
import './inputs/workout_set_record_input.dart';

final class WorkoutRecordRepository implements Repository {
  final Dao<WorkoutRecord> _workoutRecordDao;
  final Dao<WorkoutSetRecord> _setRecordDao;
  final Dao<WorkoutSetExerciseRecord> _setExerciseRecordDao;
  final Dao<WorkoutCardioSetRecord> _cardioSetRecordDao;
  final Dao<WorkoutCardioSetExerciseRecord> _cardioSetExerciseRecordDao;
  final Dao<Workout> _workoutDao;
  final Dao<WorkoutSet> _setDao;
  final Dao<WorkoutSetExercise> _setExerciseDao;
  final Dao<WorkoutSetExerciseOption> _setExerciseOptionDao;
  final Dao<Exercise> _exerciseDao;
  final Dao<StrengthExercise> _strengthExerciseDao;
  final Dao<CardioExercise> _cardioExerciseDao;

  final Logger _logger = Logger('Workout Record Repository');

  WorkoutRecordRepository({
    required this._workoutRecordDao,
    required this._setRecordDao,
    required this._setExerciseRecordDao,
    required this._cardioSetRecordDao,
    required this._cardioSetExerciseRecordDao,
    required this._workoutDao,
    Dao<WorkoutSet>? setDao,
    Dao<WorkoutSetExercise>? setExerciseDao,
    Dao<WorkoutSetExerciseOption>? setExerciseOptionDao,
    required this._exerciseDao,
    required this._strengthExerciseDao,
    required this._cardioExerciseDao,
  }) : _setDao =
           setDao ??
           Dao<WorkoutSet>(
             databaseHelper: DatabaseHelper(),
             tableName: WorkoutSet.table,
             fromMap: WorkoutSet.fromMap,
           ),
       _setExerciseDao =
           setExerciseDao ??
           Dao<WorkoutSetExercise>(
             databaseHelper: DatabaseHelper(),
             tableName: WorkoutSetExercise.table,
             fromMap: WorkoutSetExercise.fromMap,
           ),
       _setExerciseOptionDao =
           setExerciseOptionDao ??
           Dao<WorkoutSetExerciseOption>(
             databaseHelper: DatabaseHelper(),
             tableName: WorkoutSetExerciseOption.table,
             fromMap: WorkoutSetExerciseOption.fromMap,
           );

  factory WorkoutRecordRepository.create([DatabaseHelper? databaseHelper]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return WorkoutRecordRepository(
      workoutRecordDao: Dao<WorkoutRecord>(
        databaseHelper: helper,
        tableName: WorkoutRecord.table,
        fromMap: WorkoutRecord.fromMap,
      ),
      setRecordDao: Dao<WorkoutSetRecord>(
        databaseHelper: helper,
        tableName: WorkoutSetRecord.table,
        fromMap: WorkoutSetRecord.fromMap,
      ),
      setExerciseRecordDao: Dao<WorkoutSetExerciseRecord>(
        databaseHelper: helper,
        tableName: WorkoutSetExerciseRecord.table,
        fromMap: WorkoutSetExerciseRecord.fromMap,
      ),
      cardioSetRecordDao: Dao<WorkoutCardioSetRecord>(
        databaseHelper: helper,
        tableName: WorkoutCardioSetRecord.table,
        fromMap: WorkoutCardioSetRecord.fromMap,
      ),
      cardioSetExerciseRecordDao: Dao<WorkoutCardioSetExerciseRecord>(
        databaseHelper: helper,
        tableName: WorkoutCardioSetExerciseRecord.table,
        fromMap: WorkoutCardioSetExerciseRecord.fromMap,
      ),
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
    );
  }

  Future<Result<PaginatedDto<WorkoutRecordDto>, ServiceError<SingleErrorTypes>>>
  getWorkoutRecords({
    int? workoutId,
    (DateTime start, DateTime end)? dateRange,
    bool skipSkipped = false,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info('Getting workout records');
    final pageRequestResult = validatePageRequest(
      limit: limit,
      offset: offset,
      invalidInputType: SingleErrorTypes.invalidInput,
    );
    if (pageRequestResult.isErr()) return err(pageRequestResult.error);
    final WhereBuilder query = WhereBuilder();

    if (skipSkipped) {
      query.and(
        WorkoutRecordColumns.status.notEqual,
        ProgressStatus.skipped.value,
      );
    }

    applyDateRangeFilter(query, WorkoutRecordColumns.startedAt, dateRange);

    try {
      if (workoutId != null) {
        final Workout? workout = await _workoutDao.selectOne(workoutId);
        if (workout == null) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Workout with id: $workoutId not found',
            ),
          );
        }

        query.and(WorkoutRecordColumns.workoutId.equal, workoutId);
      }

      final pageResult = await fetchPaginatedWithTotal(
        failureType: SingleErrorTypes.operationFailure,
        dao: _workoutRecordDao,
        pagination: pageRequestResult.value,
        where: query.where,
        whereArgs: query.args,
        orderBy: [WorkoutRecordColumns.startedAt.orderDesc],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (records, total) = pageResult.value;
      _logger.info('Got ${records.length} workout records');
      if (workoutId != null || records.isEmpty) {
        return ok(
          PaginatedDto.mapData<WorkoutRecordDto, WorkoutRecord>(
            data: records,
            mapper: WorkoutRecordDto.fromModel,
            total: total,
            limit: limit,
            offset: offset,
          ),
        );
      }

      final workoutsResult = await selectManyInChunks(
        failureType: SingleErrorTypes.operationFailure,
        dao: _workoutDao,
        column: WorkoutColumns.id,
        values: records.map((r) => r.workoutId),
      );
      if (workoutsResult.isErr()) return err(workoutsResult.error);
      final List<Workout> workouts = workoutsResult.value;
      final Map<int, WorkoutDto> workoutMap = {
        for (final workout in workouts)
          workout.id!: WorkoutDto.fromModel(workout),
      };

      return ok(
        PaginatedDto.mapData<WorkoutRecordDto, WorkoutRecord>(
          data: records,
          mapper: (record) => WorkoutRecordDto.fromModel(
            record,
            workout: workoutMap[record.workoutId],
          ),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get workout records', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout records error: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<SingleErrorTypes>>>
  getWorkoutRecord(int id, {bool? isCardio}) async {
    _logger.info('Getting workout record with id $id');
    try {
      final WorkoutRecord? record = await _workoutRecordDao.selectOne(id);
      if (record == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout record not found',
          ),
        );
      }

      final fetchStrength = isCardio != true;
      final fetchCardio = isCardio != false;
      final childResults = await Future.wait([
        if (fetchStrength)
          _setRecordDao.selectMany(
            where: WorkoutSetRecordColumns.workoutRecordId.equal,
            whereArgs: [id],
            orderBy: [
              WorkoutSetRecordColumns.workoutRecordId.orderAsc,
              WorkoutSetRecordColumns.setNumber.orderAsc,
              WorkoutSetRecordColumns.id.orderAsc,
            ],
          )
        else
          Future.value(const <WorkoutSetRecord>[]),
        if (fetchStrength)
          _setExerciseRecordDao.selectMany(
            where: WorkoutSetExerciseRecordColumns.workoutRecordId.equal,
            whereArgs: [id],
            orderBy: [
              WorkoutSetExerciseRecordColumns.workoutSetRecordId.orderAsc,
              WorkoutSetExerciseRecordColumns.position.orderAsc,
              WorkoutSetExerciseRecordColumns.id.orderAsc,
            ],
          )
        else
          Future.value(const <WorkoutSetExerciseRecord>[]),
        if (fetchCardio)
          _cardioSetRecordDao.selectMany(
            where: WorkoutCardioSetRecordColumns.workoutRecordId.equal,
            whereArgs: [id],
            orderBy: [
              WorkoutCardioSetRecordColumns.workoutRecordId.orderAsc,
              WorkoutCardioSetRecordColumns.roundNumber.orderAsc,
              WorkoutCardioSetRecordColumns.id.orderAsc,
            ],
          )
        else
          Future.value(const <WorkoutCardioSetRecord>[]),
        if (fetchCardio)
          _cardioSetExerciseRecordDao.selectMany(
            where: WorkoutCardioSetExerciseRecordColumns.workoutRecordId.equal,
            whereArgs: [id],
            orderBy: [
              WorkoutCardioSetExerciseRecordColumns
                  .workoutCardioSetRecordId
                  .orderAsc,
              WorkoutCardioSetExerciseRecordColumns.position.orderAsc,
              WorkoutCardioSetExerciseRecordColumns.id.orderAsc,
            ],
          )
        else
          Future.value(const <WorkoutCardioSetExerciseRecord>[]),
      ]);
      final setRecords = childResults[0] as List<WorkoutSetRecord>;
      final setExerciseRecords =
          childResults[1] as List<WorkoutSetExerciseRecord>;
      final cardioSetRecords = childResults[2] as List<WorkoutCardioSetRecord>;
      final cardioSetExerciseRecords =
          childResults[3] as List<WorkoutCardioSetExerciseRecord>;

      if (setRecords.isEmpty && cardioSetRecords.isEmpty) {
        _logger.info('Got workout record with id $id');
        return ok(WorkoutRecordDto.fromModel(record));
      }

      final allExerciseIds = <int>{
        ...setExerciseRecords.map((s) => s.exerciseId),
        ...cardioSetExerciseRecords.map((c) => c.exerciseId),
      };

      final exercisesMap = <int, ExerciseDto>{};
      if (allExerciseIds.isNotEmpty) {
        final exercisesResult = await selectManyInChunks(
          failureType: SingleErrorTypes.operationFailure,
          dao: _exerciseDao,
          column: ExerciseColumns.id,
          values: allExerciseIds,
        );
        if (exercisesResult.isErr()) return err(exercisesResult.error);
        final hydratedMapResult = await hydrateExerciseDtoMap(
          failureType: SingleErrorTypes.operationFailure,
          exercises: exercisesResult.value,
          strengthExerciseDao: _strengthExerciseDao,
          cardioExerciseDao: _cardioExerciseDao,
        );
        if (hydratedMapResult.isErr()) return err(hydratedMapResult.error);
        exercisesMap.addAll(hydratedMapResult.value);
      }

      List<WorkoutSetRecordDto>? mappedSetRecords;
      if (setRecords.isNotEmpty) {
        final setExerciseRecordsMap = setExerciseRecords
            .fold<Map<int, List<WorkoutSetExerciseRecordDto>>>({}, (
              map,
              setExerciseRecord,
            ) {
              map.update(
                setExerciseRecord.workoutSetRecordId,
                (list) => list
                  ..add(
                    WorkoutSetExerciseRecordDto.fromModel(
                      setExerciseRecord,
                      exercise: exercisesMap[setExerciseRecord.exerciseId],
                    ),
                  ),
                ifAbsent: () => [
                  WorkoutSetExerciseRecordDto.fromModel(
                    setExerciseRecord,
                    exercise: exercisesMap[setExerciseRecord.exerciseId],
                  ),
                ],
              );
              return map;
            });
        mappedSetRecords = setRecords
            .map(
              (sr) => WorkoutSetRecordDto.fromModel(
                sr,
                setExerciseRecords: setExerciseRecordsMap[sr.id!],
              ),
            )
            .toList();
      }

      List<WorkoutCardioSetRecordDto>? mappedCardioSetRecords;
      if (cardioSetRecords.isNotEmpty) {
        final cardioExerciseRecordsMap = cardioSetExerciseRecords
            .fold<Map<int, List<WorkoutCardioSetExerciseRecordDto>>>({}, (
              map,
              cardioExerciseRecord,
            ) {
              map.update(
                cardioExerciseRecord.workoutCardioSetRecordId,
                (list) => list
                  ..add(
                    WorkoutCardioSetExerciseRecordDto.fromModel(
                      cardioExerciseRecord,
                      exercise: exercisesMap[cardioExerciseRecord.exerciseId],
                    ),
                  ),
                ifAbsent: () => [
                  WorkoutCardioSetExerciseRecordDto.fromModel(
                    cardioExerciseRecord,
                    exercise: exercisesMap[cardioExerciseRecord.exerciseId],
                  ),
                ],
              );
              return map;
            });
        mappedCardioSetRecords = cardioSetRecords
            .map(
              (sr) => WorkoutCardioSetRecordDto.fromModel(
                sr,
                exerciseRecords: cardioExerciseRecordsMap[sr.id!],
              ),
            )
            .toList();
      }

      _logger.info('Got workout record with id $id');
      return ok(
        WorkoutRecordDto.fromModel(
          record,
          setRecords: mappedSetRecords,
          cardioSetRecords: mappedCardioSetRecords,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get workout record with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get workout record error: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<SingleErrorTypes>>>
  getLatestWorkoutRecord({int? workoutId, bool skipSkipped = false}) async {
    _logger.info('Getting latest workout record for workout $workoutId');
    try {
      final WhereBuilder query = WhereBuilder();
      if (workoutId != null) {
        query.and(WorkoutRecordColumns.workoutId.equal, workoutId);
      }
      if (skipSkipped) {
        query.and(
          WorkoutRecordColumns.status.notEqual,
          ProgressStatus.skipped.value,
        );
      }

      final List<WorkoutRecord> records = await _workoutRecordDao.selectMany(
        where: query.where,
        whereArgs: query.args,
        orderBy: [WorkoutRecordColumns.startedAt.orderDesc],
        limit: 1,
      );
      if (records.isEmpty) {
        _logger.info('No latest workout record found for workout $workoutId');
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Latest workout record not found',
          ),
        );
      }

      final record = records.first;
      WorkoutDto? workoutDto;
      if (workoutId == null) {
        final Workout? workout = await _workoutDao.selectOne(record.workoutId);
        if (workout != null) {
          workoutDto = WorkoutDto.fromModel(workout);
        }
      }

      _logger.info('Got latest workout record for workout $workoutId');
      return ok(WorkoutRecordDto.fromModel(record, workout: workoutDto));
    } catch (e) {
      _logger.severe(
        'Failed to get latest workout record for workout $workoutId',
        e,
      );
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to get latest workout record error: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<OperationErrorTypes>>>
  getOrCreateWorkoutRecord(WorkoutRecordInput input) async {
    _logger.info('Creating workout record');
    try {
      final Workout? workout = await _workoutDao.selectOne(input.workoutId);
      if (workout == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout with id: ${input.workoutId} not found',
          ),
        );
      }

      final where = WhereBuilder();
      where.and(WorkoutRecordColumns.workoutId.equal, input.workoutId);
      where.and(
        WorkoutRecordColumns.status.equal,
        ProgressStatus.inProgress.value,
      );
      final List<WorkoutRecord> records = await _workoutRecordDao.selectMany(
        where: where.where,
        whereArgs: where.args,
        limit: 1,
      );
      if (records.isNotEmpty) {
        _logger.info(
          'Found existing workout record for workout ${input.workoutId}',
        );
        return ok(WorkoutRecordDto.fromModel(records.first));
      }

      final ProgressStatus status = input.completedAt.value != null
          ? ProgressStatus.completed
          : input.droppedAt.value != null
          ? ProgressStatus.abandoned
          : ProgressStatus.inProgress;

      final WorkoutRecord record = WorkoutRecord.create(
        version: workout.version,
        workoutId: input.workoutId,
        startedAt: DateUtilities.getDateUnix(input.startedAt),
        completedAt: input.completedAt.value != null
            ? DateUtilities.getDateUnix(input.completedAt.value!)
            : null,
        droppedAt: input.droppedAt.value != null
            ? DateUtilities.getDateUnix(input.droppedAt.value!)
            : null,
        status: status,
      );
      final int id = await _workoutRecordDao.insert(record);
      _logger.info('Created workout record with id $id');
      return ok(WorkoutRecordDto.fromModel(record.copyWith(id: Nullable(id))));
    } catch (e) {
      _logger.severe('Failed to create workout record', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workout record',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<OperationErrorTypes>>>
  createWorkoutRecordWithStatus({
    required int workoutId,
    required ProgressStatus status,
  }) async {
    _logger.info('Creating workout record with status $status');
    try {
      final Workout? workout = await _workoutDao.selectOne(workoutId);
      if (workout == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout with id: $workoutId not found',
          ),
        );
      }

      final now = DateUtilities.getNowUtcUnix();
      final isTerminal =
          status == ProgressStatus.skipped ||
          status == ProgressStatus.abandoned ||
          status == ProgressStatus.completed;
      final WorkoutRecord record = WorkoutRecord.create(
        version: workout.version,
        workoutId: workoutId,
        startedAt: now,
        completedAt: status == ProgressStatus.completed ? now : null,
        droppedAt:
            status == ProgressStatus.skipped ||
                status == ProgressStatus.abandoned
            ? now
            : null,
        status: isTerminal ? status : ProgressStatus.inProgress,
      );
      final int id = await _workoutRecordDao.insert(record);
      _logger.info('Created workout record with id $id and status $status');
      return ok(WorkoutRecordDto.fromModel(record.copyWith(id: Nullable(id))));
    } catch (e) {
      _logger.severe('Failed to create workout record with status', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workout record',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutRecordStatus({
    required int id,
    required ProgressStatus status,
  }) async {
    _logger.info('Updating workout record $id status to $status');
    try {
      final WorkoutRecord? record = await _workoutRecordDao.selectOne(id);
      if (record == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout record with id: $id not found',
          ),
        );
      }

      final now = DateUtilities.getNowUtcUnix();
      final updatedRecord = record.copyWith(
        status: status,
        completedAt: Nullable(
          status == ProgressStatus.completed ? now : record.completedAt,
        ),
        droppedAt: Nullable(
          status == ProgressStatus.skipped || status == ProgressStatus.abandoned
              ? (record.droppedAt ?? now)
              : record.droppedAt,
        ),
        updatedAt: now,
      );
      await _workoutRecordDao.update(updatedRecord);
      return ok(WorkoutRecordDto.fromModel(updatedRecord));
    } catch (e) {
      _logger.severe('Failed to update workout record status', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout record status',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutRecord(int id, WorkoutRecordInput input) async {
    _logger.info('Updating workout record with id $id');
    try {
      final WorkoutRecord? record = await _workoutRecordDao.selectOne(id);
      if (record == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout record with id: $id not found',
          ),
        );
      }

      final WorkoutRecord updatedRecord = record.copyWith(
        workoutId: input.workoutId,
        startedAt: DateUtilities.getDateUnix(input.startedAt),
        completedAt: Nullable(
          input.completedAt.value != null
              ? DateUtilities.getDateUnix(input.completedAt.value!)
              : null,
        ),
        droppedAt: Nullable(
          input.droppedAt.value != null
              ? DateUtilities.getDateUnix(input.droppedAt.value!)
              : null,
        ),
        status: input.completedAt.value != null
            ? ProgressStatus.completed
            : input.droppedAt.value != null
            ? ProgressStatus.abandoned
            : ProgressStatus.inProgress,
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      await _workoutRecordDao.update(updatedRecord);
      _logger.info('Updated workout record with id $id');
      return ok(WorkoutRecordDto.fromModel(updatedRecord));
    } catch (e) {
      _logger.severe('Failed to update workout record with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout record error: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<SingleErrorTypes>>>
  updateWorkoutRecordCursor(
    int id, {
    required int currentSetPosition,
    required int currentSetNumber,
    required int currentExercisePosition,
  }) async {
    if (currentSetPosition < 0 ||
        currentSetNumber < 1 ||
        currentExercisePosition < 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Workout record cursor values are out of range',
        ),
      );
    }

    _logger.info(
      'Updating workout record $id cursor to '
      '($currentSetPosition, $currentSetNumber, $currentExercisePosition)',
    );
    try {
      final WorkoutRecord? record = await _workoutRecordDao.selectOne(id);
      if (record == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout record with id: $id not found',
          ),
        );
      }

      final WorkoutRecord updatedRecord = record.copyWith(
        currentSetPosition: currentSetPosition,
        currentSetNumber: currentSetNumber,
        currentExercisePosition: currentExercisePosition,
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      await _workoutRecordDao.update(updatedRecord);
      return ok(WorkoutRecordDto.fromModel(updatedRecord));
    } catch (e) {
      _logger.severe('Failed to update workout record cursor for id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update workout record cursor: $e',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteWorkoutRecord(
    int id,
  ) async {
    _logger.info('Deleting workout record with id $id');
    try {
      final bool deleted = await _workoutRecordDao.deleteOne(id);
      if (!deleted) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Workout record with id: $id not found',
          ),
        );
      }
      _logger.info('Deleted workout record with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete workout record with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete workout record error: ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<WorkoutSetRecordDto, ServiceError<OperationErrorTypes>>>
  upsertWorkoutSetRecord(WorkoutSetRecordInput input) async {
    _logger.info('Creating workout set record');
    final whereBuild = WhereBuilder();
    whereBuild.and(
      WorkoutSetRecordColumns.workoutSetId.equal,
      input.workoutSetId,
    );
    whereBuild.and(
      WorkoutSetRecordColumns.workoutRecordId.equal,
      input.workoutRecordId,
    );
    whereBuild.and(WorkoutSetRecordColumns.setNumber.equal, input.setNumber);

    try {
      return await _workoutRecordDao.startTransaction<
        Result<WorkoutSetRecordDto, ServiceError<OperationErrorTypes>>
      >((trx) async {
        final WorkoutRecord? workoutRecord = await _workoutRecordDao.selectOne(
          input.workoutRecordId,
          trx,
        );
        if (workoutRecord == null) {
          return err(
            ServiceError(
              type: OperationErrorTypes.invalidInput,
              description:
                  'Workout record with id: ${input.workoutRecordId} not found',
            ),
          );
        }

        final List<WorkoutSetRecord> records = await _setRecordDao.selectMany(
          where: whereBuild.where,
          whereArgs: whereBuild.args,
          limit: 1,
          trx: trx,
        );

        if (records.isNotEmpty) {
          final WorkoutSetRecord record = records.first;
          final int? oldRest = record.totalRestSecs;
          final WorkoutSetRecord updatedRecord = record.copyWith(
            startedAt: DateUtilities.getDateUnix(input.startedAt),
            totalRestSecs: input.totalRestSecs,
            completedAt: Nullable(
              input.completedAt.value != null
                  ? DateUtilities.getDateUnix(input.completedAt.value!)
                  : null,
            ),
            updatedAt: DateUtilities.getNowUtcUnix(),
          );
          await _setRecordDao.update(updatedRecord, trx);
          final updatedWorkoutRecord = workoutRecord.copyWith(
            totalRestSecs:
                workoutRecord.totalRestSecs +
                (updatedRecord.totalRestSecs ?? 0) -
                (oldRest ?? 0),
            updatedAt: DateUtilities.getNowUtcUnix(),
          );
          await _workoutRecordDao.update(updatedWorkoutRecord, trx);

          _logger.info('Updated workout set record with id ${record.id}');
          return ok(WorkoutSetRecordDto.fromModel(updatedRecord));
        }

        final WorkoutSetRecord record = WorkoutSetRecord.create(
          workoutSetId: input.workoutSetId,
          workoutRecordId: input.workoutRecordId,
          setNumber: input.setNumber,
          startedAt: DateUtilities.getDateUnix(input.startedAt),
          totalRestSecs: input.totalRestSecs.value,
          completedAt: input.completedAt.value != null
              ? DateUtilities.getDateUnix(input.completedAt.value!)
              : null,
        );
        final int id = await _setRecordDao.insert(record, trx);

        final updatedWorkoutRecord = workoutRecord.copyWith(
          totalSets: workoutRecord.totalSets + 1,
          totalRestSecs:
              workoutRecord.totalRestSecs + (record.totalRestSecs ?? 0),
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutRecordDao.update(updatedWorkoutRecord, trx);

        _logger.info('Created workout set record with id $id');
        return ok(
          WorkoutSetRecordDto.fromModel(record.copyWith(id: Nullable(id))),
        );
      });
    } catch (e) {
      _logger.severe('Failed to create workout set record', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workout set record',
        ),
      );
    }
  }

  Future<Result<WorkoutSetExerciseRecordDto, ServiceError<OperationErrorTypes>>>
  upsertWorkoutSetExerciseRecord(WorkoutSetExerciseRecordInput input) async {
    _logger.info('Creating workout set exercise record');
    try {
      final groupRecordsWhere = WhereBuilder()
        ..and(
          WorkoutSetExerciseRecordColumns.workoutRecordId.equal,
          input.workoutRecordId,
        )
        ..and(
          WorkoutSetExerciseRecordColumns.workoutSetExerciseId.equal,
          input.workoutSetExerciseId,
        );
      final preloads = await Future.wait([
        _exerciseDao.selectOne(input.exerciseId),
        _setExerciseDao.selectOne(input.workoutSetExerciseId),
        _setExerciseOptionDao.selectMany(
          where: WorkoutSetExerciseOptionColumns.workoutSetExerciseId.equal,
          whereArgs: [input.workoutSetExerciseId],
        ),
      ]);

      final Exercise? exercise = preloads[0] as Exercise?;
      if (exercise == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Exercise with id: ${input.exerciseId} not found',
          ),
        );
      }
      if (exercise.type != ExerciseType.strength) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Exercise with id: ${input.exerciseId} is not a strength exercise',
          ),
        );
      }

      final WorkoutSetExercise? setExercise =
          preloads[1] as WorkoutSetExercise?;
      if (setExercise == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Workout set exercise with id: ${input.workoutSetExerciseId} does not belong to this workout set',
          ),
        );
      }

      final List<WorkoutSetExerciseOption> options =
          preloads[2] as List<WorkoutSetExerciseOption>;
      bool isAllowedExercise =
          input.exerciseId == setExercise.exerciseId ||
          options.any((option) => option.exerciseId == input.exerciseId);
      if (!isAllowedExercise) {
        final sharedResult = await _isAllowedViaSharedSetOptions(
          workoutSetId: setExercise.workoutSetId,
          chosenExerciseId: input.exerciseId,
        );
        if (sharedResult.isErr()) return err(sharedResult.error);
        isAllowedExercise = sharedResult.value;
      }
      if (!isAllowedExercise) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Exercise with id: ${input.exerciseId} is not a valid option for workout set exercise ${input.workoutSetExerciseId}',
          ),
        );
      }

      final detailsResult = await loadExerciseDetails(
        failureType: OperationErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);
      final StrengthExerciseDetails? strengthDetails =
          switch (detailsResult.value) {
            final StrengthExerciseDetails details => details,
            CardioExerciseDetails() => null,
          };

      return await runResultTransaction<
        WorkoutSetExerciseRecordDto,
        OperationErrorTypes
      >(
        dao: _workoutRecordDao,
        logger: _logger,
        failureType: OperationErrorTypes.operationFailure,
        failureDescription: 'Failed to create workout set exercise record',
        action: (trx) async {
          final WorkoutRecord? workoutRecord = await _workoutRecordDao
              .selectOne(input.workoutRecordId, trx);
          if (workoutRecord == null) {
            return err(
              ServiceError(
                type: OperationErrorTypes.invalidInput,
                description:
                    'Workout record with id: ${input.workoutRecordId} not found',
              ),
            );
          }

          final WorkoutSetRecord? workoutSetRecord = await _setRecordDao
              .selectOne(input.workoutSetRecordId, trx);
          if (workoutSetRecord == null) {
            return err(
              ServiceError(
                type: OperationErrorTypes.invalidInput,
                description:
                    'Workout set record with id: ${input.workoutSetRecordId} not found',
              ),
            );
          }
          if (workoutSetRecord.workoutRecordId != input.workoutRecordId) {
            return err(
              ServiceError(
                type: OperationErrorTypes.invalidInput,
                description:
                    'Workout set record ${input.workoutSetRecordId} does not belong to workout record ${input.workoutRecordId}',
              ),
            );
          }

          if (setExercise.workoutId != workoutRecord.workoutId ||
              setExercise.workoutVersion != workoutRecord.version ||
              setExercise.workoutSetId != workoutSetRecord.workoutSetId) {
            return err(
              ServiceError(
                type: OperationErrorTypes.invalidInput,
                description:
                    'Workout set exercise with id: ${input.workoutSetExerciseId} does not belong to this workout set',
              ),
            );
          }

          final List<WorkoutSetExerciseRecord> groupRecords =
              await _setExerciseRecordDao.selectMany(
                where: groupRecordsWhere.where,
                whereArgs: groupRecordsWhere.args,
                trx: trx,
              );
          final bool hasConflictingGroupExercise = groupRecords.any(
            (existing) =>
                !(existing.workoutSetRecordId == input.workoutSetRecordId &&
                    existing.position == input.position) &&
                existing.exerciseId != input.exerciseId,
          );
          if (hasConflictingGroupExercise) {
            return err(
              const ServiceError(
                type: OperationErrorTypes.invalidInput,
                description: 'Exercise option must stay consistent across all sets in a group',
              ),
            );
          }

          WorkoutSetExerciseRecord? existingRecord;
          for (final existing in groupRecords) {
            if (existing.workoutSetRecordId == input.workoutSetRecordId &&
                existing.position == input.position) {
              existingRecord = existing;
              break;
            }
          }

          if (existingRecord != null) {
            final int previousReps = existingRecord.reps;
            final int previousVolume =
                existingRecord.reps * existingRecord.weightGrams;
            final bool exerciseChanged =
                existingRecord.exerciseId != input.exerciseId;
            final WorkoutSetExerciseRecord updatedRecord = existingRecord
                .copyWith(
                  reps: input.reps,
                  weightGrams: input.weight,
                  difficulty: input.difficulty,
                  exerciseId: input.exerciseId,
                  updatedAt: DateUtilities.getNowUtcUnix(),
                );
            await _setExerciseRecordDao.update(updatedRecord, trx);
            Set<MuscleGroup> updatedMuscleGroups = workoutRecord.muscleGroups;
            TargetMuscles updatedMuscles = workoutRecord.muscles;
            if (exerciseChanged) {
              final recomputedResult = await _recomputeWorkoutRecordMuscles(
                workoutRecordId: input.workoutRecordId,
                trx: trx,
              );
              if (recomputedResult.isErr()) return err(recomputedResult.error);
              updatedMuscleGroups = recomputedResult.value.muscleGroups;
              updatedMuscles = recomputedResult.value.muscles;
            }
            final updatedWorkoutRecord = workoutRecord.copyWith(
              totalReps: workoutRecord.totalReps + (input.reps - previousReps),
              totalVolume:
                  workoutRecord.totalVolume +
                  (input.reps * input.weight - previousVolume),
              muscleGroups: updatedMuscleGroups,
              muscles: updatedMuscles,
              updatedAt: DateUtilities.getNowUtcUnix(),
            );
            await _workoutRecordDao.update(updatedWorkoutRecord, trx);

            return ok(WorkoutSetExerciseRecordDto.fromModel(updatedRecord));
          }

          final WorkoutSetExerciseRecord record =
              WorkoutSetExerciseRecord.create(
                workoutSetExerciseId: input.workoutSetExerciseId,
                workoutRecordId: input.workoutRecordId,
                workoutSetRecordId: input.workoutSetRecordId,
                exerciseId: input.exerciseId,
                position: input.position,
                reps: input.reps,
                weightGrams: input.weight,
                difficulty: input.difficulty,
              );
          final int id = await _setExerciseRecordDao.insert(record, trx);
          final updatedWorkoutRecord = workoutRecord.copyWith(
            totalReps: workoutRecord.totalReps + input.reps,
            totalVolume:
                workoutRecord.totalVolume + (input.reps * input.weight),
            muscleGroups: strengthDetails != null
                ? {...workoutRecord.muscleGroups, strengthDetails.muscleGroup}
                : workoutRecord.muscleGroups,
            muscles: strengthDetails != null
                ? workoutRecord.muscles.addOther(strengthDetails.muscles)
                : workoutRecord.muscles,
            updatedAt: DateUtilities.getNowUtcUnix(),
          );
          await _workoutRecordDao.update(updatedWorkoutRecord, trx);
          _logger.info('Created workout set exercise record with id $id');

          return ok(
            WorkoutSetExerciseRecordDto.fromModel(
              record.copyWith(id: Nullable(id)),
            ),
          );
        },
      );
    } catch (e) {
      _logger.severe('Failed to create workout set exercise record', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workout set exercise record',
        ),
      );
    }
  }

  Future<
    Result<
      ({Set<MuscleGroup> muscleGroups, TargetMuscles muscles}),
      ServiceError<OperationErrorTypes>
    >
  >
  _recomputeWorkoutRecordMuscles({
    required int workoutRecordId,
    required Transaction trx,
  }) async {
    final allRecords = await _setExerciseRecordDao.selectMany(
      where: WorkoutSetExerciseRecordColumns.workoutRecordId.equal,
      whereArgs: [workoutRecordId],
      trx: trx,
    );
    final exerciseIds = allRecords.map((record) => record.exerciseId).toSet();
    if (exerciseIds.isEmpty) {
      return ok((
        muscleGroups: const <MuscleGroup>{},
        muscles: const TargetMuscles(
          primary: <Muscle>{},
          secondary: <Muscle>{},
        ),
      ));
    }

    final exercisesResult = await selectManyInChunks(
      failureType: OperationErrorTypes.operationFailure,
      dao: _exerciseDao,
      column: ExerciseColumns.id,
      values: exerciseIds,
      trx: trx,
    );
    if (exercisesResult.isErr()) return err(exercisesResult.error);

    final detailsResult = await loadExerciseDetailsMap(
      failureType: OperationErrorTypes.operationFailure,
      exercises: exercisesResult.value,
      strengthExerciseDao: _strengthExerciseDao,
      cardioExerciseDao: _cardioExerciseDao,
      trx: trx,
    );
    if (detailsResult.isErr()) return err(detailsResult.error);

    final Set<MuscleGroup> muscleGroups = {};
    TargetMuscles muscles = const TargetMuscles(
      primary: <Muscle>{},
      secondary: <Muscle>{},
    );
    for (final details in detailsResult.value.values) {
      if (details case final StrengthExerciseDetails strengthDetails) {
        muscleGroups.add(strengthDetails.muscleGroup);
        muscles = muscles.addOther(strengthDetails.muscles);
      }
    }
    return ok((muscleGroups: muscleGroups, muscles: muscles));
  }

  Future<Result<WorkoutCardioSetRecordDto, ServiceError<OperationErrorTypes>>>
  upsertWorkoutCardioSetRecord(WorkoutCardioSetRecordInput input) async {
    _logger.info('Upserting workout cardio set record');
    if (input.roundNumber < 1) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Round number must be at least 1',
        ),
      );
    }
    if ((input.totalRestSecs.value ?? 0) < 0) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Rest duration cannot be negative',
        ),
      );
    }

    final whereBuild = WhereBuilder()
      ..and(
        WorkoutCardioSetRecordColumns.workoutCardioSetId.equal,
        input.workoutCardioSetId,
      )
      ..and(
        WorkoutCardioSetRecordColumns.workoutRecordId.equal,
        input.workoutRecordId,
      )
      ..and(WorkoutCardioSetRecordColumns.roundNumber.equal, input.roundNumber);

    try {
      final WorkoutRecord? workoutRecord = await _workoutRecordDao.selectOne(
        input.workoutRecordId,
      );
      if (workoutRecord == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Workout record with id: ${input.workoutRecordId} not found',
          ),
        );
      }

      final List<WorkoutCardioSetRecord> records = await _cardioSetRecordDao
          .selectMany(
            where: whereBuild.where,
            whereArgs: whereBuild.args,
            limit: 1,
          );

      if (records.isNotEmpty) {
        final WorkoutCardioSetRecord record = records.first;
        final int oldRest = record.totalRestSecs ?? 0;
        final int incomingStartedAt = DateUtilities.getDateUnix(
          input.startedAt,
        );
        final WorkoutCardioSetRecord updatedRecord = record.copyWith(
          startedAt: incomingStartedAt < record.startedAt
              ? incomingStartedAt
              : record.startedAt,
          totalRestSecs: input.totalRestSecs,
          completedAt: Nullable(
            input.completedAt.value != null
                ? DateUtilities.getDateUnix(input.completedAt.value!)
                : record.completedAt,
          ),
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutRecordDao.startTransaction((trx) async {
          await _cardioSetRecordDao.update(updatedRecord, trx);
          final updatedWorkoutRecord = workoutRecord.copyWith(
            totalRestSecs:
                workoutRecord.totalRestSecs +
                (updatedRecord.totalRestSecs ?? 0) -
                oldRest,
            updatedAt: DateUtilities.getNowUtcUnix(),
          );
          await _workoutRecordDao.update(updatedWorkoutRecord, trx);
        });

        _logger.info('Updated workout cardio set record with id ${record.id}');
        return ok(WorkoutCardioSetRecordDto.fromModel(updatedRecord));
      }

      final WorkoutCardioSetRecord record = WorkoutCardioSetRecord.create(
        workoutCardioSetId: input.workoutCardioSetId,
        workoutRecordId: input.workoutRecordId,
        roundNumber: input.roundNumber,
        startedAt: DateUtilities.getDateUnix(input.startedAt),
        totalRestSecs: input.totalRestSecs.value,
        completedAt: input.completedAt.value != null
            ? DateUtilities.getDateUnix(input.completedAt.value!)
            : null,
      );
      final int id = await _workoutRecordDao.startTransaction((trx) async {
        final int id = await _cardioSetRecordDao.insert(record, trx);

        final updatedWorkoutRecord = workoutRecord.copyWith(
          totalSets: workoutRecord.totalSets + 1,
          totalRestSecs:
              workoutRecord.totalRestSecs + (record.totalRestSecs ?? 0),
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutRecordDao.update(updatedWorkoutRecord, trx);

        return id;
      });
      _logger.info('Created workout cardio set record with id $id');
      return ok(
        WorkoutCardioSetRecordDto.fromModel(record.copyWith(id: Nullable(id))),
      );
    } catch (e) {
      _logger.severe('Failed to upsert workout cardio set record', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workout cardio set record',
        ),
      );
    }
  }

  Future<
    Result<WorkoutCardioSetExerciseRecordDto, ServiceError<OperationErrorTypes>>
  >
  upsertWorkoutCardioSetExerciseRecord(
    WorkoutCardioSetExerciseRecordInput input,
  ) async {
    _logger.info('Upserting workout cardio set exercise record');
    final validationError = _validateCardioExerciseValues(
      position: input.position,
      mode: input.mode,
      quantity: input.quantity,
      durationSecs: input.durationSecs,
      restSecs: input.restSecs,
      rpe: input.rpe,
    );
    if (validationError != null) {
      return err(validationError);
    }

    try {
      final whereBuild = WhereBuilder()
        ..and(
          WorkoutCardioSetExerciseRecordColumns
              .workoutCardioSetExerciseId
              .equal,
          input.workoutCardioSetExerciseId,
        )
        ..and(
          WorkoutCardioSetExerciseRecordColumns.workoutRecordId.equal,
          input.workoutRecordId,
        )
        ..and(
          WorkoutCardioSetExerciseRecordColumns.workoutCardioSetRecordId.equal,
          input.workoutCardioSetRecordId,
        )
        ..and(
          WorkoutCardioSetExerciseRecordColumns.position.equal,
          input.position,
        );
      final preloads = await Future.wait([
        _workoutRecordDao.selectOne(input.workoutRecordId),
        _cardioSetRecordDao.selectOne(input.workoutCardioSetRecordId),
        _exerciseDao.selectOne(input.exerciseId),
        _cardioSetExerciseRecordDao.selectMany(
          where: whereBuild.where,
          whereArgs: whereBuild.args,
          limit: 1,
        ),
      ]);
      final WorkoutRecord? workoutRecord = preloads[0] as WorkoutRecord?;
      if (workoutRecord == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Workout record with id: ${input.workoutRecordId} not found',
          ),
        );
      }

      final WorkoutCardioSetRecord? cardioSetRecord =
          preloads[1] as WorkoutCardioSetRecord?;
      if (cardioSetRecord == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Workout cardio set record with id: ${input.workoutCardioSetRecordId} not found',
          ),
        );
      }

      final Exercise? exercise = preloads[2] as Exercise?;
      if (exercise == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Exercise with id: ${input.exerciseId} not found',
          ),
        );
      }
      if (exercise.type != ExerciseType.cardio) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Exercise with id: ${input.exerciseId} is not a cardio exercise',
          ),
        );
      }

      final detailsResult = await loadExerciseDetails(
        failureType: OperationErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);
      final ExerciseDto exerciseDto = ExerciseDto.fromModel(
        exercise,
        details: detailsResult.value,
      );

      final List<WorkoutCardioSetExerciseRecord> records =
          preloads[3] as List<WorkoutCardioSetExerciseRecord>;
      if (records.isNotEmpty) {
        final WorkoutCardioSetExerciseRecord record = records.first;
        final int oldRest = record.restSecs;
        final WorkoutCardioSetExerciseRecord updatedRecord = record.copyWith(
          mode: input.mode,
          quantity: input.quantity,
          durationSecs: input.durationSecs,
          restSecs: input.restSecs,
          rpe: input.rpe,
          exerciseId: input.exerciseId,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutRecordDao.startTransaction((trx) async {
          await _cardioSetExerciseRecordDao.update(updatedRecord, trx);
          final updatedWorkoutRecord = workoutRecord.copyWith(
            totalRestSecs:
                workoutRecord.totalRestSecs + input.restSecs - oldRest,
            updatedAt: DateUtilities.getNowUtcUnix(),
          );
          await _workoutRecordDao.update(updatedWorkoutRecord, trx);
        });

        return ok(
          WorkoutCardioSetExerciseRecordDto.fromModel(
            updatedRecord,
            exercise: exerciseDto,
          ),
        );
      }

      final WorkoutCardioSetExerciseRecord record =
          WorkoutCardioSetExerciseRecord.create(
            workoutCardioSetExerciseId: input.workoutCardioSetExerciseId,
            workoutRecordId: input.workoutRecordId,
            workoutCardioSetRecordId: input.workoutCardioSetRecordId,
            exerciseId: input.exerciseId,
            position: input.position,
            mode: input.mode,
            quantity: input.quantity,
            durationSecs: input.durationSecs,
            restSecs: input.restSecs,
            rpe: input.rpe,
          );
      final int id = await _workoutRecordDao.startTransaction((trx) async {
        final int id = await _cardioSetExerciseRecordDao.insert(record, trx);
        final updatedWorkoutRecord = workoutRecord.copyWith(
          totalRestSecs: workoutRecord.totalRestSecs + input.restSecs,
          updatedAt: DateUtilities.getNowUtcUnix(),
        );
        await _workoutRecordDao.update(updatedWorkoutRecord, trx);
        return id;
      });
      _logger.info('Created workout cardio set exercise record with id $id');

      return ok(
        WorkoutCardioSetExerciseRecordDto.fromModel(
          record.copyWith(id: Nullable(id)),
          exercise: exerciseDto,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to upsert workout cardio set exercise record', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to create workout cardio set exercise record',
        ),
      );
    }
  }

  Future<
    Result<WorkoutCardioSetExerciseRecordDto, ServiceError<OperationErrorTypes>>
  >
  logWorkoutCardioExercise(WorkoutCardioExerciseLogInput input) async {
    _logger.info('Atomically logging workout cardio exercise');
    if (input.roundNumber < 1) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Round number must be at least 1',
        ),
      );
    }
    if (input.roundRestSecs != null && input.roundRestSecs! < 0) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Rest duration cannot be negative',
        ),
      );
    }
    final validationError = _validateCardioExerciseValues(
      position: input.position,
      mode: input.mode,
      quantity: input.quantity,
      durationSecs: input.durationSecs,
      restSecs: input.exerciseRestSecs,
      rpe: input.rpe,
    );
    if (validationError != null) {
      return err(validationError);
    }

    final setWhere = WhereBuilder()
      ..and(
        WorkoutCardioSetRecordColumns.workoutCardioSetId.equal,
        input.workoutCardioSetId,
      )
      ..and(
        WorkoutCardioSetRecordColumns.workoutRecordId.equal,
        input.workoutRecordId,
      )
      ..and(WorkoutCardioSetRecordColumns.roundNumber.equal, input.roundNumber);

    try {
      return await _workoutRecordDao.startTransaction<
        Result<
          WorkoutCardioSetExerciseRecordDto,
          ServiceError<OperationErrorTypes>
        >
      >((trx) async {
        final WorkoutRecord? workoutRecord = await _workoutRecordDao.selectOne(
          input.workoutRecordId,
          trx,
        );
        if (workoutRecord == null) {
          return err(
            ServiceError(
              type: OperationErrorTypes.invalidInput,
              description:
                  'Workout record with id: ${input.workoutRecordId} not found',
            ),
          );
        }

        final Exercise? exercise = await _exerciseDao.selectOne(
          input.exerciseId,
          trx,
        );
        if (exercise == null) {
          return err(
            ServiceError(
              type: OperationErrorTypes.invalidInput,
              description: 'Exercise with id: ${input.exerciseId} not found',
            ),
          );
        }
        if (exercise.type != ExerciseType.cardio) {
          return err(
            ServiceError(
              type: OperationErrorTypes.invalidInput,
              description:
                  'Exercise with id: ${input.exerciseId} is not a cardio exercise',
            ),
          );
        }

        final detailsResult = await loadExerciseDetails(
          failureType: OperationErrorTypes.operationFailure,
          exercise: exercise,
          strengthExerciseDao: _strengthExerciseDao,
          cardioExerciseDao: _cardioExerciseDao,
          trx: trx,
        );
        if (detailsResult.isErr()) return err(detailsResult.error);
        final ExerciseDetails exerciseDetails = detailsResult.value;

        final int nowUnix = DateUtilities.getNowUtcUnix();
        final int incomingStartedAt = DateUtilities.getDateUnix(
          input.startedAt,
        );
        final List<WorkoutCardioSetRecord> existingSetRecords =
            await _cardioSetRecordDao.selectMany(
              where: setWhere.where,
              whereArgs: setWhere.args,
              limit: 1,
              trx: trx,
            );

        late final int setRecordId;
        late final int setRestDelta;
        late final bool isNewSetRecord;

        if (existingSetRecords.isNotEmpty) {
          final WorkoutCardioSetRecord existingSet = existingSetRecords.first;
          final int oldSetRest = existingSet.totalRestSecs ?? 0;
          final WorkoutCardioSetRecord updatedSet = existingSet.copyWith(
            startedAt: incomingStartedAt < existingSet.startedAt
                ? incomingStartedAt
                : existingSet.startedAt,
            totalRestSecs: input.roundRestSecs != null
                ? Nullable(input.roundRestSecs)
                : null,
            completedAt: input.completedAt != null
                ? Nullable(DateUtilities.getDateUnix(input.completedAt!))
                : null,
            updatedAt: nowUnix,
          );
          final bool updated = await _cardioSetRecordDao.update(
            updatedSet,
            trx,
          );
          if (!updated) {
            return err(
              const ServiceError(
                type: OperationErrorTypes.operationFailure,
                description: 'Failed to update workout cardio set record',
              ),
            );
          }
          setRecordId = existingSet.id!;
          setRestDelta = (updatedSet.totalRestSecs ?? 0) - oldSetRest;
          isNewSetRecord = false;
        } else {
          final WorkoutCardioSetRecord newSet = WorkoutCardioSetRecord.create(
            workoutCardioSetId: input.workoutCardioSetId,
            workoutRecordId: input.workoutRecordId,
            roundNumber: input.roundNumber,
            startedAt: incomingStartedAt,
            totalRestSecs: input.roundRestSecs,
            completedAt: input.completedAt != null
                ? DateUtilities.getDateUnix(input.completedAt!)
                : null,
          );
          final int insertedSetId = await _cardioSetRecordDao.insert(
            newSet,
            trx,
          );
          if (insertedSetId <= 0) {
            return err(
              const ServiceError(
                type: OperationErrorTypes.operationFailure,
                description: 'Failed to create workout cardio set record',
              ),
            );
          }
          setRecordId = insertedSetId;
          setRestDelta = newSet.totalRestSecs ?? 0;
          isNewSetRecord = true;
        }

        final exerciseWhere = WhereBuilder()
          ..and(
            WorkoutCardioSetExerciseRecordColumns
                .workoutCardioSetExerciseId
                .equal,
            input.workoutCardioSetExerciseId,
          )
          ..and(
            WorkoutCardioSetExerciseRecordColumns.workoutRecordId.equal,
            input.workoutRecordId,
          )
          ..and(
            WorkoutCardioSetExerciseRecordColumns
                .workoutCardioSetRecordId
                .equal,
            setRecordId,
          )
          ..and(
            WorkoutCardioSetExerciseRecordColumns.position.equal,
            input.position,
          );

        final List<WorkoutCardioSetExerciseRecord> existingExerciseRecords =
            await _cardioSetExerciseRecordDao.selectMany(
              where: exerciseWhere.where,
              whereArgs: exerciseWhere.args,
              limit: 1,
              trx: trx,
            );

        late final WorkoutCardioSetExerciseRecord savedExerciseRecord;
        late final int exerciseRestDelta;

        if (existingExerciseRecords.isNotEmpty) {
          final WorkoutCardioSetExerciseRecord existingExercise =
              existingExerciseRecords.first;
          final int oldExerciseRest = existingExercise.restSecs;
          final WorkoutCardioSetExerciseRecord updatedExercise =
              existingExercise.copyWith(
                mode: input.mode,
                quantity: input.quantity,
                durationSecs: input.durationSecs,
                restSecs: input.exerciseRestSecs,
                rpe: input.rpe,
                exerciseId: input.exerciseId,
                updatedAt: nowUnix,
              );
          final bool updated = await _cardioSetExerciseRecordDao.update(
            updatedExercise,
            trx,
          );
          if (!updated) {
            return err(
              const ServiceError(
                type: OperationErrorTypes.operationFailure,
                description:
                    'Failed to update workout cardio set exercise record',
              ),
            );
          }
          savedExerciseRecord = updatedExercise;
          exerciseRestDelta = input.exerciseRestSecs - oldExerciseRest;
        } else {
          final WorkoutCardioSetExerciseRecord newExercise =
              WorkoutCardioSetExerciseRecord.create(
                workoutCardioSetExerciseId: input.workoutCardioSetExerciseId,
                workoutRecordId: input.workoutRecordId,
                workoutCardioSetRecordId: setRecordId,
                exerciseId: input.exerciseId,
                position: input.position,
                mode: input.mode,
                quantity: input.quantity,
                durationSecs: input.durationSecs,
                restSecs: input.exerciseRestSecs,
                rpe: input.rpe,
              );
          final int insertedExerciseId = await _cardioSetExerciseRecordDao
              .insert(newExercise, trx);
          if (insertedExerciseId <= 0) {
            return err(
              const ServiceError(
                type: OperationErrorTypes.operationFailure,
                description:
                    'Failed to create workout cardio set exercise record',
              ),
            );
          }
          savedExerciseRecord = newExercise.copyWith(
            id: Nullable(insertedExerciseId),
          );
          exerciseRestDelta = input.exerciseRestSecs;
        }

        final WorkoutRecord updatedWorkoutRecord = workoutRecord.copyWith(
          totalSets: workoutRecord.totalSets + (isNewSetRecord ? 1 : 0),
          totalRestSecs:
              workoutRecord.totalRestSecs + setRestDelta + exerciseRestDelta,
          updatedAt: nowUnix,
        );
        final bool workoutUpdated = await _workoutRecordDao.update(
          updatedWorkoutRecord,
          trx,
        );
        if (!workoutUpdated) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.operationFailure,
              description: 'Failed to update workout record totals',
            ),
          );
        }

        return ok(
          WorkoutCardioSetExerciseRecordDto.fromModel(
            savedExerciseRecord,
            exercise: ExerciseDto.fromModel(exercise, details: exerciseDetails),
          ),
        );
      });
    } catch (e) {
      _logger.severe('Failed to log workout cardio exercise', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to log workout cardio exercise',
        ),
      );
    }
  }

  ServiceError<OperationErrorTypes>? _validateCardioExerciseValues({
    required int position,
    required CardioBaseMode mode,
    required int quantity,
    required int durationSecs,
    required int restSecs,
    required int rpe,
  }) {
    if (position < 1) {
      return const ServiceError(
        type: OperationErrorTypes.invalidInput,
        description: 'Exercise position must be at least 1',
      );
    }
    if (mode == CardioBaseMode.units && quantity <= 0) {
      return const ServiceError(
        type: OperationErrorTypes.invalidInput,
        description: 'Completed units must be greater than 0',
      );
    }
    if (mode == CardioBaseMode.time && quantity < 0) {
      return const ServiceError(
        type: OperationErrorTypes.invalidInput,
        description: 'Logged time cannot be negative',
      );
    }
    if (durationSecs < 0) {
      return const ServiceError(
        type: OperationErrorTypes.invalidInput,
        description: 'Duration cannot be negative',
      );
    }
    if (restSecs < 0) {
      return const ServiceError(
        type: OperationErrorTypes.invalidInput,
        description: 'Rest duration cannot be negative',
      );
    }
    if (rpe < WorkoutSetExerciseDifficultyType.rpe.minValue ||
        rpe > WorkoutSetExerciseDifficultyType.rpe.maxValue) {
      return ServiceError(
        type: OperationErrorTypes.invalidInput,
        description:
            'RPE must be between ${WorkoutSetExerciseDifficultyType.rpe.minValue} and ${WorkoutSetExerciseDifficultyType.rpe.maxValue}',
      );
    }
    return null;
  }

  Future<
    Result<
      ({
        int totalRestSecs,
        int totalReps,
        int totalVolume,
        Set<MuscleGroup> muscleGroups,
        TargetMuscles muscles,
        Map<int, ExerciseDto> exerciseMap,
      }),
      ServiceError<OperationErrorTypes>
    >
  >
  _prepareBatchRecordData(WorkoutRecordBatchInput input) async {
    int totalRestSecs = 0;
    int totalReps = 0;
    int totalVolume = 0;
    final Set<int> allExerciseIds = {};
    final Map<int, int> selectedExerciseBySlot = {};
    final Map<int, int> expectedSetIdBySlot = {};

    for (final set in input.sets) {
      totalRestSecs += set.totalRestSecs;
      for (final ex in set.exercises) {
        final previousSelected =
            selectedExerciseBySlot[ex.workoutSetExerciseId];
        if (previousSelected != null && previousSelected != ex.exerciseId) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.invalidInput,
              description: 'Exercise option must stay consistent across all sets in a group',
            ),
          );
        }
        selectedExerciseBySlot[ex.workoutSetExerciseId] = ex.exerciseId;

        final previousSetId = expectedSetIdBySlot[ex.workoutSetExerciseId];
        if (previousSetId != null && previousSetId != set.workoutSetId) {
          return err(
            ServiceError(
              type: OperationErrorTypes.invalidInput,
              description:
                  'Workout set exercise ${ex.workoutSetExerciseId} cannot belong to multiple workout sets',
            ),
          );
        }
        expectedSetIdBySlot[ex.workoutSetExerciseId] = set.workoutSetId;

        totalReps += ex.reps;
        totalVolume += ex.reps * ex.weight;
        allExerciseIds.add(ex.exerciseId);
      }
    }

    final slotIds = selectedExerciseBySlot.keys;
    final preloadFutures = await Future.wait([
      if (selectedExerciseBySlot.isNotEmpty)
        selectManyInChunks(
          failureType: OperationErrorTypes.operationFailure,
          dao: _setExerciseDao,
          column: WorkoutSetExerciseColumns.id,
          values: slotIds,
        )
      else
        Future.value(
          ok<List<WorkoutSetExercise>, ServiceError<OperationErrorTypes>>(
            const [],
          ),
        ),
      if (selectedExerciseBySlot.isNotEmpty)
        selectManyInChunks(
          failureType: OperationErrorTypes.operationFailure,
          dao: _setExerciseOptionDao,
          column: WorkoutSetExerciseOptionColumns.workoutSetExerciseId,
          values: slotIds,
        )
      else
        Future.value(
          ok<List<WorkoutSetExerciseOption>, ServiceError<OperationErrorTypes>>(
            const [],
          ),
        ),
      selectManyInChunks(
        failureType: OperationErrorTypes.operationFailure,
        dao: _exerciseDao,
        column: ExerciseColumns.id,
        values: allExerciseIds,
      ),
    ]);

    if (selectedExerciseBySlot.isNotEmpty) {
      final slotsResult =
          preloadFutures[0]
              as Result<
                List<WorkoutSetExercise>,
                ServiceError<OperationErrorTypes>
              >;
      if (slotsResult.isErr()) return err(slotsResult.error);
      final optionsResult =
          preloadFutures[1]
              as Result<
                List<WorkoutSetExerciseOption>,
                ServiceError<OperationErrorTypes>
              >;
      if (optionsResult.isErr()) return err(optionsResult.error);

      final Map<int, WorkoutSetExercise> slotById = {
        for (final slot in slotsResult.value) slot.id!: slot,
      };
      final Map<int, Set<int>> optionExerciseIdsBySlot = {};
      for (final option in optionsResult.value) {
        optionExerciseIdsBySlot
            .putIfAbsent(option.workoutSetExerciseId, () => <int>{})
            .add(option.exerciseId);
      }

      Map<int, WorkoutSet?>? setCache;
      Map<int, Set<int>>? setOptionCache;
      for (final entry in selectedExerciseBySlot.entries) {
        final slotId = entry.key;
        final chosenExerciseId = entry.value;
        final slot = slotById[slotId];
        final expectedSetId = expectedSetIdBySlot[slotId];
        if (slot == null ||
            slot.workoutId != input.workoutId ||
            slot.workoutVersion != input.version ||
            slot.workoutSetId != expectedSetId) {
          return err(
            ServiceError(
              type: OperationErrorTypes.invalidInput,
              description:
                  'Workout set exercise with id: $slotId does not belong to this workout set',
            ),
          );
        }
        final allowedOptions = optionExerciseIdsBySlot[slotId];
        bool isAllowed =
            chosenExerciseId == slot.exerciseId ||
            (allowedOptions?.contains(chosenExerciseId) ?? false);
        if (!isAllowed) {
          final sharedResult = await _isAllowedViaSharedSetOptions(
            workoutSetId: slot.workoutSetId,
            chosenExerciseId: chosenExerciseId,
            setCache: setCache ??= <int, WorkoutSet?>{},
            setOptionCache: setOptionCache ??= <int, Set<int>>{},
          );
          if (sharedResult.isErr()) return err(sharedResult.error);
          isAllowed = sharedResult.value;
        }
        if (!isAllowed) {
          return err(
            ServiceError(
              type: OperationErrorTypes.invalidInput,
              description:
                  'Exercise with id: $chosenExerciseId is not a valid option for workout set exercise $slotId',
            ),
          );
        }
      }
    }

    final fetchedExercisesResult =
        preloadFutures[2]
            as Result<List<Exercise>, ServiceError<OperationErrorTypes>>;
    if (fetchedExercisesResult.isErr()) {
      return err(fetchedExercisesResult.error);
    }
    final fetchedExercises = fetchedExercisesResult.value;
    if (fetchedExercises.length != allExerciseIds.length) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'One or more strength exercises were not found',
        ),
      );
    }
    for (final exercise in fetchedExercises) {
      if (exercise.type != ExerciseType.strength) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Exercise with id: ${exercise.id} is not a strength exercise',
          ),
        );
      }
    }
    final detailsMapResult = await loadExerciseDetailsMap(
      failureType: OperationErrorTypes.operationFailure,
      exercises: fetchedExercises,
      strengthExerciseDao: _strengthExerciseDao,
      cardioExerciseDao: _cardioExerciseDao,
    );
    if (detailsMapResult.isErr()) {
      return err(detailsMapResult.error);
    }
    final detailsMap = detailsMapResult.value;
    final Set<MuscleGroup> muscleGroups = {};
    TargetMuscles muscles = const TargetMuscles(
      primary: <Muscle>{},
      secondary: <Muscle>{},
    );
    final exerciseMap = <int, ExerciseDto>{};
    for (final exercise in fetchedExercises) {
      final ExerciseDetails details = detailsMap[exercise.id!]!;
      if (details case final StrengthExerciseDetails strengthDetails) {
        muscleGroups.add(strengthDetails.muscleGroup);
        muscles = muscles.addOther(strengthDetails.muscles);
      }
      exerciseMap[exercise.id!] = ExerciseDto.fromModel(
        exercise,
        details: details,
      );
    }

    return ok((
      totalRestSecs: totalRestSecs,
      totalReps: totalReps,
      totalVolume: totalVolume,
      muscleGroups: muscleGroups,
      muscles: muscles,
      exerciseMap: exerciseMap,
    ));
  }

  Future<
    Result<
      ({int totalRestSecs, Map<int, ExerciseDto> exerciseMap}),
      ServiceError<OperationErrorTypes>
    >
  >
  _prepareCardioBatchRecordData(WorkoutRecordBatchInput input) async {
    if (input.cardioSets.isEmpty) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Please log at least one cardio round',
        ),
      );
    }

    int totalRestSecs = 0;
    final Set<int> allExerciseIds = {};

    for (final set in input.cardioSets) {
      if (set.roundNumber < 1) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Round number must be at least 1',
          ),
        );
      }
      if (set.totalRestSecs < 0) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Rest duration cannot be negative',
          ),
        );
      }
      if (set.exercises.isEmpty) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Each cardio round must include at least one exercise',
          ),
        );
      }

      totalRestSecs += set.totalRestSecs;
      for (final ex in set.exercises) {
        final validationError = _validateCardioExerciseValues(
          position: ex.position,
          mode: ex.mode,
          quantity: ex.quantity,
          durationSecs: ex.durationSecs,
          restSecs: ex.restSecs,
          rpe: ex.rpe,
        );
        if (validationError != null) {
          return err(validationError);
        }
        totalRestSecs += ex.restSecs;
        allExerciseIds.add(ex.exerciseId);
      }
    }

    final fetchedExercisesResult = await selectManyInChunks(
      failureType: OperationErrorTypes.operationFailure,
      dao: _exerciseDao,
      column: ExerciseColumns.id,
      values: allExerciseIds,
    );
    if (fetchedExercisesResult.isErr()) {
      return err(fetchedExercisesResult.error);
    }
    final fetchedExercises = fetchedExercisesResult.value;
    for (final exercise in fetchedExercises) {
      if (exercise.type != ExerciseType.cardio) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Exercise with id: ${exercise.id} is not a cardio exercise',
          ),
        );
      }
    }
    if (fetchedExercises.length != allExerciseIds.length) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'One or more cardio exercises were not found',
        ),
      );
    }

    final exerciseMapResult = await hydrateExerciseDtoMap(
      failureType: OperationErrorTypes.operationFailure,
      exercises: fetchedExercises,
      strengthExerciseDao: _strengthExerciseDao,
      cardioExerciseDao: _cardioExerciseDao,
    );
    if (exerciseMapResult.isErr()) {
      return err(exerciseMapResult.error);
    }

    return ok((
      totalRestSecs: totalRestSecs,
      exerciseMap: exerciseMapResult.value,
    ));
  }

  Future<Result<List<TSetDto>, ServiceError<OperationErrorTypes>>>
  _insertBatchSetRecords<
    TSetInput,
    TSetModel extends Model,
    TExModel extends Model,
    TSetDto,
    TExDto
  >({
    required Transaction trx,
    required List<TSetInput> sets,
    required Dao<TSetModel> setDao,
    required Dao<TExModel> exerciseDao,
    required TSetModel Function(TSetInput input) buildSetModel,
    required Iterable<TExModel> Function(TSetInput input, int setRecordId)
    buildExerciseModels,
    required int Function(TExModel model) parentSetIdOf,
    required int Function(TExModel model) positionOf,
    required TExDto Function(TExModel model, int id) buildExerciseDto,
    required int Function(TExDto dto) exerciseDtoId,
    required TSetDto Function(TSetModel model, int id, List<TExDto>? exercises)
    buildSetDto,
    required int Function(TSetDto a, TSetDto b) compareSetDtos,
    required String failureDescription,
  }) async {
    try {
      if (sets.isEmpty) return ok(const []);
      final setModels = [for (final s in sets) buildSetModel(s)];
      final setIds = await setDao.insertManyReturningIds(setModels, trx);

      final exModels = <TExModel>[
        for (int i = 0; i < sets.length; i++)
          ...buildExerciseModels(sets[i], setIds[i]),
      ];
      final exBySetId = <int, List<(int, TExDto)>>{};
      if (exModels.isNotEmpty) {
        final exIds = await exerciseDao.insertManyReturningIds(exModels, trx);
        for (int i = 0; i < exModels.length; i++) {
          final model = exModels[i];
          exBySetId.putIfAbsent(parentSetIdOf(model), () => []).add((
            positionOf(model),
            buildExerciseDto(model, exIds[i]),
          ));
        }
      }

      final result = <TSetDto>[
        for (int i = 0; i < sets.length; i++)
          () {
            final exs = exBySetId[setIds[i]];
            exs?.sort((a, b) {
              final byPos = a.$1.compareTo(b.$1);
              return byPos == 0
                  ? exerciseDtoId(a.$2).compareTo(exerciseDtoId(b.$2))
                  : byPos;
            });
            return buildSetDto(
              setModels[i],
              setIds[i],
              exs == null ? null : [for (final e in exs) e.$2],
            );
          }(),
      ]..sort(compareSetDtos);
      return ok(result);
    } catch (error, stackTrace) {
      _logger.severe(failureDescription, error, stackTrace);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: failureDescription,
        ),
      );
    }
  }

  Future<Result<List<WorkoutSetRecordDto>, ServiceError<OperationErrorTypes>>>
  _insertBatchSetsAndExercises({
    required Transaction trx,
    required int workoutRecordId,
    required List<WorkoutSetRecordBatchInput> sets,
    required Map<int, ExerciseDto> exerciseMap,
  }) => _insertBatchSetRecords(
    trx: trx,
    sets: sets,
    setDao: _setRecordDao,
    exerciseDao: _setExerciseRecordDao,
    buildSetModel: (s) => WorkoutSetRecord.create(
      workoutSetId: s.workoutSetId,
      workoutRecordId: workoutRecordId,
      setNumber: s.setNumber,
      startedAt: DateUtilities.getDateUnix(s.startedAt),
      completedAt: s.completedAt != null
          ? DateUtilities.getDateUnix(s.completedAt!)
          : null,
      totalRestSecs: s.totalRestSecs,
    ),
    buildExerciseModels: (s, setRecordId) => [
      for (final ex in s.exercises)
        WorkoutSetExerciseRecord.create(
          workoutSetExerciseId: ex.workoutSetExerciseId,
          workoutRecordId: workoutRecordId,
          workoutSetRecordId: setRecordId,
          exerciseId: ex.exerciseId,
          position: ex.position,
          reps: ex.reps,
          weightGrams: ex.weight,
          difficulty: ex.difficulty,
        ),
    ],
    parentSetIdOf: (m) => m.workoutSetRecordId,
    positionOf: (m) => m.position,
    buildExerciseDto: (m, id) => WorkoutSetExerciseRecordDto.fromModel(
      m.copyWith(id: Nullable(id)),
      exercise: exerciseMap[m.exerciseId],
    ),
    exerciseDtoId: (dto) => dto.id,
    buildSetDto: (m, id, exercises) => WorkoutSetRecordDto.fromModel(
      m.copyWith(id: Nullable(id)),
      setExerciseRecords: exercises,
    ),
    compareSetDtos: (a, b) {
      final byNum = a.setNumber.compareTo(b.setNumber);
      return byNum == 0 ? a.id.compareTo(b.id) : byNum;
    },
    failureDescription: 'Failed to save workout record sets',
  );

  Future<
    Result<List<WorkoutCardioSetRecordDto>, ServiceError<OperationErrorTypes>>
  >
  _insertBatchCardioSetsAndExercises({
    required Transaction trx,
    required int workoutRecordId,
    required List<WorkoutCardioSetRecordBatchInput> cardioSets,
    required Map<int, ExerciseDto> exerciseMap,
  }) => _insertBatchSetRecords(
    trx: trx,
    sets: cardioSets,
    setDao: _cardioSetRecordDao,
    exerciseDao: _cardioSetExerciseRecordDao,
    buildSetModel: (s) => WorkoutCardioSetRecord.create(
      workoutCardioSetId: s.workoutCardioSetId,
      workoutRecordId: workoutRecordId,
      roundNumber: s.roundNumber,
      startedAt: DateUtilities.getDateUnix(s.startedAt),
      completedAt: s.completedAt != null
          ? DateUtilities.getDateUnix(s.completedAt!)
          : null,
      totalRestSecs: s.totalRestSecs,
    ),
    buildExerciseModels: (s, setRecordId) => [
      for (final ex in s.exercises)
        WorkoutCardioSetExerciseRecord.create(
          workoutCardioSetExerciseId: ex.workoutCardioSetExerciseId,
          workoutRecordId: workoutRecordId,
          workoutCardioSetRecordId: setRecordId,
          exerciseId: ex.exerciseId,
          position: ex.position,
          mode: ex.mode,
          quantity: ex.quantity,
          durationSecs: ex.durationSecs,
          restSecs: ex.restSecs,
          rpe: ex.rpe,
        ),
    ],
    parentSetIdOf: (m) => m.workoutCardioSetRecordId,
    positionOf: (m) => m.position,
    buildExerciseDto: (m, id) => WorkoutCardioSetExerciseRecordDto.fromModel(
      m.copyWith(id: Nullable(id)),
      exercise: exerciseMap[m.exerciseId],
    ),
    exerciseDtoId: (dto) => dto.id,
    buildSetDto: (m, id, exercises) => WorkoutCardioSetRecordDto.fromModel(
      m.copyWith(id: Nullable(id)),
      exerciseRecords: exercises,
    ),
    compareSetDtos: (a, b) {
      final byNum = a.roundNumber.compareTo(b.roundNumber);
      return byNum == 0 ? a.id.compareTo(b.id) : byNum;
    },
    failureDescription: 'Failed to save cardio workout record sets',
  );

  Future<Result<void, ServiceError<OperationErrorTypes>>>
  _enqueueClearWorkoutRecordBatch(
    Transaction trx,
    int workoutRecordId,
    WorkoutRecord updatedRecord,
  ) async {
    try {
      final clearBatch = trx.batch()
        ..delete(
          WorkoutCardioSetExerciseRecord.table,
          where: WorkoutCardioSetExerciseRecordColumns.workoutRecordId.equal,
          whereArgs: [workoutRecordId],
        )
        ..delete(
          WorkoutCardioSetRecord.table,
          where: WorkoutCardioSetRecordColumns.workoutRecordId.equal,
          whereArgs: [workoutRecordId],
        )
        ..delete(
          WorkoutSetExerciseRecord.table,
          where: WorkoutSetExerciseRecordColumns.workoutRecordId.equal,
          whereArgs: [workoutRecordId],
        )
        ..delete(
          WorkoutSetRecord.table,
          where: WorkoutSetRecordColumns.workoutRecordId.equal,
          whereArgs: [workoutRecordId],
        )
        ..update(
          WorkoutRecord.table,
          updatedRecord.toMap(),
          where: WorkoutRecordColumns.id.equal,
          whereArgs: [updatedRecord.id],
        );
      await clearBatch.commit(noResult: true);
      return ok(null);
    } catch (e) {
      _logger.severe(
        'Failed to clear and update workout record $workoutRecordId',
        e,
      );
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to batch update workout record',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<OperationErrorTypes>>>
  batchCreateWorkoutRecord(WorkoutRecordBatchInput input) async {
    _logger.info('Batch creating workout record');
    try {
      final Workout? workout = await _workoutDao.selectOne(input.workoutId);
      if (workout == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout with id: ${input.workoutId} not found',
          ),
        );
      }

      final bool isCardio = workout.editorType == EditorType.cardio;
      if (isCardio) {
        if (input.sets.isNotEmpty) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.invalidInput,
              description:
                  'Strength set records cannot be saved for a cardio workout',
            ),
          );
        }
        final preparedResult = await _prepareCardioBatchRecordData(input);
        if (preparedResult.isErr()) return err(preparedResult.error);
        final prepared = preparedResult.value;
        final WorkoutRecord baseRecord = WorkoutRecord.create(
          version: input.version,
          workoutId: input.workoutId,
          startedAt: DateUtilities.getDateUnix(input.startedAt),
          completedAt: DateUtilities.getDateUnix(input.completedAt),
          status: ProgressStatus.completed,
          totalSets: input.cardioSets.length,
          totalRestSecs: prepared.totalRestSecs,
          totalReps: 0,
          totalVolume: 0,
          muscleGroups: const <MuscleGroup>{},
          muscles: const TargetMuscles(
            primary: <Muscle>{},
            secondary: <Muscle>{},
          ),
        );

        final createdResult =
            await runResultTransaction<WorkoutRecordDto, OperationErrorTypes>(
              dao: _workoutRecordDao,
              logger: _logger,
              failureType: OperationErrorTypes.operationFailure,
              failureDescription: 'Failed to batch create workout record',
              action: (trx) async {
                final int recordId = await _workoutRecordDao.insert(
                  baseRecord,
                  trx,
                );
                final savedChildren = await _insertBatchCardioSetsAndExercises(
                  trx: trx,
                  workoutRecordId: recordId,
                  cardioSets: input.cardioSets,
                  exerciseMap: prepared.exerciseMap,
                );
                if (savedChildren.isErr()) return err(savedChildren.error);
                final cardioSetRecordDtos = savedChildren.value;
                return ok(
                  WorkoutRecordDto.fromModel(
                    baseRecord.copyWith(id: Nullable(recordId)),
                    cardioSetRecords: cardioSetRecordDtos.isEmpty
                        ? null
                        : cardioSetRecordDtos,
                  ),
                );
              },
            );
        if (createdResult.isOk()) {
          _logger.info(
            'Batch created cardio workout record with id ${createdResult.value.id}',
          );
        }
        return createdResult;
      }

      if (input.cardioSets.isNotEmpty) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Cardio set records cannot be saved for a strength workout',
          ),
        );
      }

      final preparedResult = await _prepareBatchRecordData(input);
      if (preparedResult.isErr()) return err(preparedResult.error);
      final prepared = preparedResult.value;
      final WorkoutRecord baseRecord = WorkoutRecord.create(
        version: input.version,
        workoutId: input.workoutId,
        startedAt: DateUtilities.getDateUnix(input.startedAt),
        completedAt: DateUtilities.getDateUnix(input.completedAt),
        status: ProgressStatus.completed,
        totalSets: input.sets.length,
        totalRestSecs: prepared.totalRestSecs,
        totalReps: prepared.totalReps,
        totalVolume: prepared.totalVolume,
        muscleGroups: prepared.muscleGroups,
        muscles: prepared.muscles,
      );

      final createdResult =
          await runResultTransaction<WorkoutRecordDto, OperationErrorTypes>(
            dao: _workoutRecordDao,
            logger: _logger,
            failureType: OperationErrorTypes.operationFailure,
            failureDescription: 'Failed to batch create workout record',
            action: (trx) async {
              final int recordId = await _workoutRecordDao.insert(
                baseRecord,
                trx,
              );
              final savedChildren = await _insertBatchSetsAndExercises(
                trx: trx,
                workoutRecordId: recordId,
                sets: input.sets,
                exerciseMap: prepared.exerciseMap,
              );
              if (savedChildren.isErr()) return err(savedChildren.error);
              final setRecordDtos = savedChildren.value;
              return ok(
                WorkoutRecordDto.fromModel(
                  baseRecord.copyWith(id: Nullable(recordId)),
                  setRecords: setRecordDtos.isEmpty ? null : setRecordDtos,
                ),
              );
            },
          );
      if (createdResult.isOk()) {
        _logger.info(
          'Batch created workout record with id ${createdResult.value.id}',
        );
      }
      return createdResult;
    } catch (e) {
      _logger.severe('Failed to batch create workout record', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to batch create workout record',
        ),
      );
    }
  }

  Future<Result<WorkoutRecordDto, ServiceError<OperationErrorTypes>>>
  batchUpdateWorkoutRecord(
    int workoutRecordId,
    WorkoutRecordBatchInput input,
  ) async {
    _logger.info('Batch updating workout record with id $workoutRecordId');
    try {
      final preloads = await Future.wait([
        _workoutRecordDao.selectOne(workoutRecordId),
        _workoutDao.selectOne(input.workoutId),
      ]);
      final WorkoutRecord? record = preloads[0] as WorkoutRecord?;
      if (record == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout record with id: $workoutRecordId not found',
          ),
        );
      }
      final Workout? workout = preloads[1] as Workout?;
      if (workout == null) {
        return err(
          ServiceError(
            type: OperationErrorTypes.invalidInput,
            description: 'Workout with id: ${input.workoutId} not found',
          ),
        );
      }

      final bool isCardio = workout.editorType == EditorType.cardio;
      if (isCardio) {
        if (input.sets.isNotEmpty) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.invalidInput,
              description:
                  'Strength set records cannot be saved for a cardio workout',
            ),
          );
        }
        final preparedResult = await _prepareCardioBatchRecordData(input);
        if (preparedResult.isErr()) return err(preparedResult.error);
        final prepared = preparedResult.value;
        final updatedRecord = record.copyWith(
          workoutId: input.workoutId,
          version: input.version,
          startedAt: DateUtilities.getDateUnix(input.startedAt),
          completedAt: Nullable(DateUtilities.getDateUnix(input.completedAt)),
          droppedAt: const Nullable(null),
          status: ProgressStatus.completed,
          totalSets: input.cardioSets.length,
          totalRestSecs: prepared.totalRestSecs,
          totalReps: 0,
          totalVolume: 0,
          muscleGroups: const <MuscleGroup>{},
          muscles: const TargetMuscles(
            primary: <Muscle>{},
            secondary: <Muscle>{},
          ),
          updatedAt: DateUtilities.getNowUtcUnix(),
        );

        final updatedDto =
            await runResultTransaction<WorkoutRecordDto, OperationErrorTypes>(
              dao: _workoutRecordDao,
              logger: _logger,
              failureType: OperationErrorTypes.operationFailure,
              failureDescription: 'Failed to batch update workout record',
              action: (trx) async {
                final clearResult = await _enqueueClearWorkoutRecordBatch(
                  trx,
                  workoutRecordId,
                  updatedRecord,
                );
                if (clearResult.isErr()) return err(clearResult.error);

                final savedChildren = await _insertBatchCardioSetsAndExercises(
                  trx: trx,
                  workoutRecordId: workoutRecordId,
                  cardioSets: input.cardioSets,
                  exerciseMap: prepared.exerciseMap,
                );
                if (savedChildren.isErr()) return err(savedChildren.error);
                final cardioSetRecordDtos = savedChildren.value;
                return ok(
                  WorkoutRecordDto.fromModel(
                    updatedRecord,
                    cardioSetRecords: cardioSetRecordDtos.isEmpty
                        ? null
                        : cardioSetRecordDtos,
                  ),
                );
              },
            );
        if (updatedDto.isOk()) {
          _logger.info(
            'Batch updated cardio workout record with id $workoutRecordId',
          );
        }
        return updatedDto;
      }

      if (input.cardioSets.isNotEmpty) {
        return err(
          const ServiceError(
            type: OperationErrorTypes.invalidInput,
            description:
                'Cardio set records cannot be saved for a strength workout',
          ),
        );
      }

      final preparedResult = await _prepareBatchRecordData(input);
      if (preparedResult.isErr()) return err(preparedResult.error);
      final prepared = preparedResult.value;
      final updatedRecord = record.copyWith(
        workoutId: input.workoutId,
        version: input.version,
        startedAt: DateUtilities.getDateUnix(input.startedAt),
        completedAt: Nullable(DateUtilities.getDateUnix(input.completedAt)),
        droppedAt: const Nullable(null),
        status: ProgressStatus.completed,
        totalSets: input.sets.length,
        totalRestSecs: prepared.totalRestSecs,
        totalReps: prepared.totalReps,
        totalVolume: prepared.totalVolume,
        muscleGroups: prepared.muscleGroups,
        muscles: prepared.muscles,
        updatedAt: DateUtilities.getNowUtcUnix(),
      );

      final updatedDto =
          await runResultTransaction<WorkoutRecordDto, OperationErrorTypes>(
            dao: _workoutRecordDao,
            logger: _logger,
            failureType: OperationErrorTypes.operationFailure,
            failureDescription: 'Failed to batch update workout record',
            action: (trx) async {
              final clearResult = await _enqueueClearWorkoutRecordBatch(
                trx,
                workoutRecordId,
                updatedRecord,
              );
              if (clearResult.isErr()) return err(clearResult.error);

              final savedChildren = await _insertBatchSetsAndExercises(
                trx: trx,
                workoutRecordId: workoutRecordId,
                sets: input.sets,
                exerciseMap: prepared.exerciseMap,
              );
              if (savedChildren.isErr()) return err(savedChildren.error);
              final setRecordDtos = savedChildren.value;
              return ok(
                WorkoutRecordDto.fromModel(
                  updatedRecord,
                  setRecords: setRecordDtos.isEmpty ? null : setRecordDtos,
                ),
              );
            },
          );
      if (updatedDto.isOk()) {
        _logger.info('Batch updated workout record with id $workoutRecordId');
      }
      return updatedDto;
    } catch (e) {
      _logger.severe('Failed to batch update workout record', e);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to batch update workout record',
        ),
      );
    }
  }

  Future<Result<bool, ServiceError<OperationErrorTypes>>>
  _isAllowedViaSharedSetOptions({
    required int workoutSetId,
    required int chosenExerciseId,
    Map<int, WorkoutSet?>? setCache,
    Map<int, Set<int>>? setOptionCache,
  }) async {
    try {
      final parentSet = setCache != null && setCache.containsKey(workoutSetId)
          ? setCache[workoutSetId]
          : await _setDao.selectOne(workoutSetId);
      if (setCache != null) {
        setCache[workoutSetId] = parentSet;
      }
      if (parentSet == null || !parentSet.setType.sharesSingleExercise) {
        return ok(false);
      }
      var siblingOptionIds = setOptionCache?[workoutSetId];
      if (siblingOptionIds == null) {
        final siblingOptions = await _setExerciseOptionDao.selectMany(
          where: WorkoutSetExerciseOptionColumns.workoutSetId.equal,
          whereArgs: [workoutSetId],
        );
        siblingOptionIds = siblingOptions
            .map((option) => option.exerciseId)
            .toSet();
        if (setOptionCache != null) {
          setOptionCache[workoutSetId] = siblingOptionIds;
        }
      }
      return ok(siblingOptionIds.contains(chosenExerciseId));
    } catch (e, st) {
      _logger.severe(
        'Failed to verify shared exercise options for set $workoutSetId',
        e,
        st,
      );
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to validate workout set exercise options',
        ),
      );
    }
  }

  /// Updates only the rest duration on an existing strength [WorkoutSetRecord]
  /// and adjusts the parent [WorkoutRecord.totalRestSecs] by the delta.
  Future<Result<void, ServiceError<OperationErrorTypes>>>
  updateWorkoutSetRestSecs({
    required int workoutRecordId,
    required int workoutSetId,
    required int setNumber,
    required int restSecs,
  }) async {
    if (restSecs < 0) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Rest seconds cannot be negative',
        ),
      );
    }
    try {
      return await _workoutRecordDao.startTransaction<
        Result<void, ServiceError<OperationErrorTypes>>
      >((trx) async {
        final workoutRecord = await _workoutRecordDao.selectOne(
          workoutRecordId,
          trx,
        );
        if (workoutRecord == null) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.invalidInput,
              description: 'Workout record not found',
            ),
          );
        }
        final setWhere = WhereBuilder()
          ..and(WorkoutSetRecordColumns.workoutRecordId.equal, workoutRecordId)
          ..and(WorkoutSetRecordColumns.workoutSetId.equal, workoutSetId)
          ..and(WorkoutSetRecordColumns.setNumber.equal, setNumber);
        final setRecords = await _setRecordDao.selectMany(
          where: setWhere.where,
          whereArgs: setWhere.args,
          limit: 1,
          trx: trx,
        );
        final existing = setRecords.firstOrNull;
        if (existing == null) {
          return ok(null);
        }
        final now = DateUtilities.getNowUtcUnix();
        final oldRest = existing.totalRestSecs ?? 0;
        final updatedSet = existing.copyWith(
          totalRestSecs: Nullable(restSecs),
          updatedAt: now,
        );
        await _setRecordDao.update(updatedSet, trx);
        final nextTotal = workoutRecord.totalRestSecs + restSecs - oldRest;
        await _workoutRecordDao.update(
          workoutRecord.copyWith(
            totalRestSecs: nextTotal < 0 ? 0 : nextTotal,
            updatedAt: now,
          ),
          trx,
        );
        return ok(null);
      });
    } catch (e, st) {
      _logger.severe('Failed to update strength set rest seconds', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to update set rest duration',
        ),
      );
    }
  }

  /// Updates only the rest duration on an existing cardio round or exercise
  /// record and adjusts the parent [WorkoutRecord.totalRestSecs] by the delta.
  Future<Result<void, ServiceError<OperationErrorTypes>>>
  updateCardioSetRestSecs({
    required int workoutRecordId,
    required int workoutCardioSetId,
    required int roundNumber,
    required int exercisePosition,
    required bool isRoundRest,
    required int restSecs,
  }) async {
    if (restSecs < 0) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Rest seconds cannot be negative',
        ),
      );
    }
    try {
      return await _workoutRecordDao.startTransaction<
        Result<void, ServiceError<OperationErrorTypes>>
      >((trx) async {
        final workoutRecord = await _workoutRecordDao.selectOne(
          workoutRecordId,
          trx,
        );
        if (workoutRecord == null) {
          return err(
            const ServiceError(
              type: OperationErrorTypes.invalidInput,
              description: 'Workout record not found',
            ),
          );
        }
        final setWhere = WhereBuilder()
          ..and(
            WorkoutCardioSetRecordColumns.workoutRecordId.equal,
            workoutRecordId,
          )
          ..and(
            WorkoutCardioSetRecordColumns.workoutCardioSetId.equal,
            workoutCardioSetId,
          )
          ..and(WorkoutCardioSetRecordColumns.roundNumber.equal, roundNumber);
        final setRecords = await _cardioSetRecordDao.selectMany(
          where: setWhere.where,
          whereArgs: setWhere.args,
          limit: 1,
          trx: trx,
        );
        final existingSet = setRecords.firstOrNull;
        if (existingSet == null || existingSet.id == null) {
          return ok(null);
        }
        final now = DateUtilities.getNowUtcUnix();
        late final int delta;
        if (isRoundRest) {
          final oldRest = existingSet.totalRestSecs ?? 0;
          await _cardioSetRecordDao.update(
            existingSet.copyWith(
              totalRestSecs: Nullable(restSecs),
              updatedAt: now,
            ),
            trx,
          );
          delta = restSecs - oldRest;
        } else {
          final exWhere = WhereBuilder()
            ..and(
              WorkoutCardioSetExerciseRecordColumns
                  .workoutCardioSetRecordId
                  .equal,
              existingSet.id,
            )
            ..and(
              WorkoutCardioSetExerciseRecordColumns.position.equal,
              exercisePosition,
            );
          final exRecords = await _cardioSetExerciseRecordDao.selectMany(
            where: exWhere.where,
            whereArgs: exWhere.args,
            limit: 1,
            trx: trx,
          );
          final existingEx = exRecords.firstOrNull;
          if (existingEx == null) {
            return ok(null);
          }
          final oldRest = existingEx.restSecs;
          await _cardioSetExerciseRecordDao.update(
            existingEx.copyWith(restSecs: restSecs, updatedAt: now),
            trx,
          );
          delta = restSecs - oldRest;
        }
        final nextTotal = workoutRecord.totalRestSecs + delta;
        await _workoutRecordDao.update(
          workoutRecord.copyWith(
            totalRestSecs: nextTotal < 0 ? 0 : nextTotal,
            updatedAt: now,
          ),
          trx,
        );
        return ok(null);
      });
    } catch (e, st) {
      _logger.severe('Failed to update cardio rest seconds', e, st);
      return err(
        const ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to update cardio rest duration',
        ),
      );
    }
  }

  Future<Result<TrainingAnalyticsDto, ServiceError<SingleErrorTypes>>>
  getTrainingAnalytics({required int weeks, DateTime? now}) async {
    try {
      final safeWeeks = (weeks == 4 || weeks == 8 || weeks == 12) ? weeks : 4;
      final referenceNow = now ?? DateTime.now();
      final windowStart = TrainingAnalyticsCalculator.windowStartFor(
        referenceNow,
        safeWeeks,
      );
      final windowStartUnix = DateUtilities.getDateUnix(windowStart);
      final windowEndUnix = DateUtilities.getDateUnix(referenceNow) + 1;

      return await _workoutRecordDao.startTransaction((txn) async {
        // 1. Completed sessions joined with originating workout template; if
        // template version lookup misses, fall back to cardio set records.
        final sessionRows = await _workoutRecordDao.rawQuery(
          'SELECT '
          'wr.${WorkoutRecordColumns.id.value} AS id, '
          'wr.${WorkoutRecordColumns.completedAt.value} AS completed_at, '
          'CASE '
          'WHEN w.${WorkoutColumns.editorType.value} IS NOT NULL '
          'THEN (w.${WorkoutColumns.editorType.value} = ?) '
          'ELSE EXISTS ('
          'SELECT 1 FROM ${WorkoutCardioSetExerciseRecord.table} cser '
          'WHERE cser.${WorkoutCardioSetExerciseRecordColumns.workoutRecordId.value} = wr.${WorkoutRecordColumns.id.value}'
          ') END AS is_cardio '
          'FROM ${WorkoutRecord.table} wr '
          'LEFT JOIN ${Workout.table} w '
          'ON w.${WorkoutColumns.id.value} = wr.${WorkoutRecordColumns.workoutId.value} '
          'AND w.${WorkoutColumns.version.value} = wr.${WorkoutRecordColumns.version.value} '
          'WHERE wr.${WorkoutRecordColumns.status.value} = ? '
          'AND wr.${WorkoutRecordColumns.completedAt.value} >= ? '
          'AND wr.${WorkoutRecordColumns.completedAt.value} < ?',
          arguments: [
            EditorType.cardio.value,
            ProgressStatus.completed.value,
            windowStartUnix,
            windowEndUnix,
          ],
          trx: txn,
        );
        if (sessionRows.isEmpty) {
          return ok(TrainingAnalyticsDto.empty(weeks: safeWeeks));
        }

        final sessions = <AnalyticsWorkoutSession>[
          for (final row in sessionRows)
            if (row['id'] is int && row['completed_at'] is int)
              AnalyticsWorkoutSession(
                id: row['id'] as int,
                completedAt: DateUtilities.getDateFromUnix(
                  row['completed_at'] as int,
                ),
                isCardio: row['is_cardio'] == 1,
              ),
        ];
        if (sessions.isEmpty) {
          return ok(TrainingAnalyticsDto.empty(weeks: safeWeeks));
        }

        final weekIndexBySession =
            TrainingAnalyticsCalculator.resolveSessionWeekIndices(
              weeks: safeWeeks,
              now: referenceNow,
              sessions: sessions,
            );
        if (weekIndexBySession.isEmpty) {
          return ok(TrainingAnalyticsDto.empty(weeks: safeWeeks));
        }

        final inWindowSessionIds = weekIndexBySession.keys.toList();
        final strengthSessionsData = <AggregatedStrengthSessionEntry>[];
        final exerciseSetCounts = <int, int>{};
        final exerciseMeta =
            <int, ({MuscleGroup? group, TargetMuscles? muscles})>{};
        final analyticsCardioSets = <AnalyticsCardioSetEntry>[];

        for (var i = 0; i < inWindowSessionIds.length; i += kMaxSqlVariables) {
          final end = i + kMaxSqlVariables < inWindowSessionIds.length
              ? i + kMaxSqlVariables
              : inWindowSessionIds.length;
          final chunk = inWindowSessionIds.sublist(i, end);
          final idList = WorkoutSetExerciseRecordColumns.workoutRecordId.inList(
            chunk.length,
          );
          final cardioIdList = WorkoutCardioSetExerciseRecordColumns
              .workoutRecordId
              .inList(chunk.length);

          // 2a. Per-session strength set count & tonnage aggregated in SQL.
          final sessionAggRows = await _workoutRecordDao.rawQuery(
            'SELECT '
            '${WorkoutSetExerciseRecordColumns.workoutRecordId.value} AS workout_record_id, '
            'COUNT(*) AS set_count, '
            'SUM(CASE WHEN ${WorkoutSetExerciseRecordColumns.weightGrams.value} > 0 '
            'THEN ${WorkoutSetExerciseRecordColumns.weightGrams.value} * '
            '${WorkoutSetExerciseRecordColumns.reps.value} ELSE 0 END) AS tonnage_grams '
            'FROM ${WorkoutSetExerciseRecord.table} '
            'WHERE $idList '
            'AND ${WorkoutSetExerciseRecordColumns.reps.value} > 0 '
            'GROUP BY ${WorkoutSetExerciseRecordColumns.workoutRecordId.value}',
            arguments: chunk,
            trx: txn,
          );
          for (final row in sessionAggRows) {
            final workoutRecordId = row['workout_record_id'];
            final setCount = row['set_count'];
            final tonnageGrams = row['tonnage_grams'];
            if (workoutRecordId is int &&
                setCount is num &&
                tonnageGrams is num) {
              strengthSessionsData.add(
                AggregatedStrengthSessionEntry(
                  workoutRecordId: workoutRecordId,
                  setCount: setCount.toInt(),
                  tonnageGrams: tonnageGrams.toInt(),
                ),
              );
            }
          }

          // 2b. Per-exercise set count aggregated in SQL so each muscles JSON
          // string crosses SQLite -> Dart once per exercise instead of per set.
          final exerciseAggRows = await _workoutRecordDao.rawQuery(
            'SELECT '
            'ser.${WorkoutSetExerciseRecordColumns.exerciseId.value} AS exercise_id, '
            'COUNT(*) AS set_count, '
            'se.${StrengthExerciseColumns.muscleGroup.value} AS muscle_group, '
            'se.${StrengthExerciseColumns.muscles.value} AS muscles '
            'FROM ${WorkoutSetExerciseRecord.table} ser '
            'LEFT JOIN ${StrengthExercise.table} se '
            'ON se.${StrengthExerciseColumns.exerciseId.value} = '
            'ser.${WorkoutSetExerciseRecordColumns.exerciseId.value} '
            'WHERE ser.$idList '
            'AND ser.${WorkoutSetExerciseRecordColumns.reps.value} > 0 '
            'GROUP BY ser.${WorkoutSetExerciseRecordColumns.exerciseId.value}',
            arguments: chunk,
            trx: txn,
          );
          for (final row in exerciseAggRows) {
            final exerciseId = row['exercise_id'];
            final setCount = row['set_count'];
            if (exerciseId is! int || setCount is! num) continue;
            exerciseSetCounts[exerciseId] =
                (exerciseSetCounts[exerciseId] ?? 0) + setCount.toInt();
            exerciseMeta.putIfAbsent(exerciseId, () {
              final group = row['muscle_group'] is String
                  ? MuscleGroup.fromValue(row['muscle_group'] as String)
                  : null;
              TargetMuscles? muscles;
              if (row['muscles'] is String) {
                try {
                  muscles = TargetMuscles.fromJson(row['muscles'] as String);
                } catch (_) {
                  muscles = null;
                }
              }
              return (group: group, muscles: muscles);
            });
          }

          // 3. Cardio duration pre-aggregated in SQL per workout record.
          final cardioRows = await _workoutRecordDao.rawQuery(
            'SELECT '
            '${WorkoutCardioSetExerciseRecordColumns.workoutRecordId.value} AS workout_record_id, '
            'SUM(CASE WHEN ${WorkoutCardioSetExerciseRecordColumns.durationSecs.value} > 0 '
            'THEN ${WorkoutCardioSetExerciseRecordColumns.durationSecs.value} ELSE 0 END) AS total_duration_secs '
            'FROM ${WorkoutCardioSetExerciseRecord.table} '
            'WHERE $cardioIdList '
            'GROUP BY ${WorkoutCardioSetExerciseRecordColumns.workoutRecordId.value}',
            arguments: chunk,
            trx: txn,
          );
          for (final row in cardioRows) {
            final workoutRecordId = row['workout_record_id'];
            final durationSecs = row['total_duration_secs'];
            if (workoutRecordId is int && durationSecs is num) {
              analyticsCardioSets.add(
                AnalyticsCardioSetEntry(
                  workoutRecordId: workoutRecordId,
                  durationSecs: durationSecs.toInt(),
                ),
              );
            }
          }
        }

        final strengthExercisesData = <AggregatedStrengthExerciseEntry>[
          for (final entry in exerciseSetCounts.entries)
            AggregatedStrengthExerciseEntry(
              setCount: entry.value,
              muscleGroup: exerciseMeta[entry.key]?.group,
              muscles: exerciseMeta[entry.key]?.muscles,
            ),
        ];

        return ok(
          TrainingAnalyticsCalculator.calculateAggregated(
            weeks: safeWeeks,
            now: referenceNow,
            sessions: sessions,
            weekIndexBySession: weekIndexBySession,
            strengthSessionsData: strengthSessionsData,
            strengthExercisesData: strengthExercisesData,
            cardioSets: analyticsCardioSets,
          ),
        );
      });
    } catch (e, st) {
      _logger.severe('Failed to load training analytics', e, st);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to load training analytics',
        ),
      );
    }
  }
}
