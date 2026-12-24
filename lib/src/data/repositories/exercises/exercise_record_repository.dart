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
import '../../models/sqlite/cardio_exercise_record_model.dart';
import '../../models/sqlite/cardio_goal_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/exercise_record_model.dart';
import '../../models/sqlite/model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../models/sqlite/strength_goal_model.dart';
import '../../services/common.dart';
import '../../services/sqlite/dao.dart';
import '../../services/sqlite/database_helper.dart';
import '../../utils/dates.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../../utils/where_builder.dart';
import '../core/dtos/dto.dart';
import '../core/dtos/paginated_dto.dart';
import '../core/inputs/page_request.dart';
import '../core/repository.dart';
import '../core/repository_helpers.dart';
import './dtos/cardio_exercise_record_dto.dart';
import './dtos/cardio_goal_dto.dart';
import './dtos/exercise_dto.dart';
import './dtos/exercise_record_dto.dart';
import './dtos/strength_goal_dto.dart';
import './inputs/cardio_exercise_record_input.dart';
import './inputs/cardio_goal_input.dart';
import './exercise_details_loader.dart';
import './inputs/exercise_record_input.dart';
import './inputs/strength_goal_input.dart';

final class ExerciseRecordRepository implements Repository {
  final Dao<ExerciseRecord> _exerciseRecordDao;
  final Dao<CardioExerciseRecord> _cardioExerciseRecordDao;
  final Dao<Exercise> _exerciseDao;
  final Dao<StrengthExercise> _strengthExerciseDao;
  final Dao<CardioExercise> _cardioExerciseDao;
  final Dao<StrengthGoal> _strengthGoalDao;
  final Dao<CardioGoal> _cardioGoalDao;
  final _GoalSpec<StrengthGoal, StrengthGoalDto> _strengthGoalSpec;
  final _GoalSpec<CardioGoal, CardioGoalDto> _cardioGoalSpec;

  final Logger _logger = Logger('Exercise Record Repository');

  ExerciseRecordRepository({
    required this._exerciseRecordDao,
    required this._cardioExerciseRecordDao,
    required this._exerciseDao,
    required this._strengthExerciseDao,
    required this._cardioExerciseDao,
    required this._strengthGoalDao,
    required this._cardioGoalDao,
  }) : _strengthGoalSpec = _GoalSpec.strength(_strengthGoalDao),
       _cardioGoalSpec = _GoalSpec.cardio(_cardioGoalDao);

  factory ExerciseRecordRepository.create([DatabaseHelper? databaseHelper]) {
    final helper = databaseHelper ?? DatabaseHelper();
    return ExerciseRecordRepository(
      exerciseRecordDao: Dao(
        databaseHelper: helper,
        tableName: ExerciseRecord.table,
        fromMap: ExerciseRecord.fromMap,
      ),
      cardioExerciseRecordDao: Dao(
        databaseHelper: helper,
        tableName: CardioExerciseRecord.table,
        fromMap: CardioExerciseRecord.fromMap,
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
      cardioGoalDao: Dao(
        databaseHelper: helper,
        tableName: CardioGoal.table,
        fromMap: CardioGoal.fromMap,
      ),
    );
  }

  Future<Result<ExerciseRecordDto, ServiceError<SingleErrorTypes>>>
  createExerciseRecord(ExerciseRecordInput input) async {
    _logger.info('Creating exercise record for exercise ${input.exerciseId}');
    if (input.weight < 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Weight cannot be negative',
        ),
      );
    }
    if (input.reps <= 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Reps must be greater than zero',
        ),
      );
    }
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
      if (exercise.type != ExerciseType.strength) {
        return err(
          ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Exercise with id ${input.exerciseId} is not a strength exercise',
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
      final txResult = await _exerciseRecordDao
          .startResultTransaction<int, SingleErrorTypes>((txn) async {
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
                return err(completionResult.error);
              }
            }

            return ok(recordId);
          });
      if (txResult.isErr()) return err(txResult.error);
      final int id = txResult.value;
      _logger.info('Created exercise record with id $id');
      return ok(
        ExerciseRecordDto.fromModel(
          exerciseRecord.copyWith(id: Nullable(id)),
          exercise: ExerciseDto.fromModel(exercise, details: details),
        ),
      );
    } catch (e) {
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
    Result<PaginatedDto<ExerciseRecordDto>, ServiceError<SingleErrorTypes>>
  >
  getExerciseRecords({
    (DateTime start, DateTime end)? dateRange,
    int? exerciseId,
    PageRequest? pagination = const PageRequest(),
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
        pagination: pagination,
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
          PaginatedDto.mapData<ExerciseRecordDto, ExerciseRecord>(
            data: records,
            mapper: ExerciseRecordDto.fromModel,
            total: total,
            limit: pagination?.limit ?? records.length,
            offset: pagination?.offset ?? 0,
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
        PaginatedDto.mapData<ExerciseRecordDto, ExerciseRecord>(
          data: records,
          mapper: (record) => ExerciseRecordDto.fromModel(
            record,
            exercise: exerciseMap[record.exerciseId],
          ),
          total: total,
          limit: pagination?.limit ?? records.length,
          offset: pagination?.offset ?? 0,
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
    if (input.weight < 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Weight cannot be negative',
        ),
      );
    }
    if (input.reps <= 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Reps must be greater than zero',
        ),
      );
    }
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
      if (exercise.type != ExerciseType.strength) {
        return err(
          ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Exercise with id ${input.exerciseId} is not a strength exercise',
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
      final txResult = await _exerciseRecordDao
          .startResultTransaction<void, SingleErrorTypes>((txn) async {
            await _exerciseRecordDao.update(updatedExerciseRecord, txn);
            if (details case final StrengthExerciseDetails strengthDetails) {
              final completionResult = await _completeMatchingStrengthGoals(
                txn,
                input,
                strengthDetails.weightProgress,
              );
              if (completionResult.isErr()) {
                return err(completionResult.error);
              }
            }
            return ok(null);
          });
      if (txResult.isErr()) return err(txResult.error);
      _logger.info('Updated exercise record with id $id');
      return ok(
        ExerciseRecordDto.fromModel(
          updatedExerciseRecord,
          exercise: ExerciseDto.fromModel(exercise, details: details),
        ),
      );
    } catch (e) {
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
  ) {
    return _completeMatchingGoals(
      _strengthGoalSpec,
      trx: txn,
      exerciseId: input.exerciseId,
      recordDate: input.recordDate,
      matches: (goal) {
        final bool weightMet = weightProgress == ExerciseWeightProgress.negative
            ? input.weight <= goal.targetWeight
            : input.weight >= goal.targetWeight;
        return weightMet && input.reps >= goal.targetReps;
      },
    );
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  completeMatchingCardioGoals({
    Transaction? trx,
    required int exerciseId,
    CardioBaseMode? mode,
    required int quantity,
    required int durationSecs,
    required DateTime recordDate,
  }) async {
    if (quantity < 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Quantity cannot be negative',
        ),
      );
    }
    if (durationSecs < 0) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'Duration cannot be negative',
        ),
      );
    }
    return _completeMatchingGoals(
      _cardioGoalSpec,
      trx: trx,
      exerciseId: exerciseId,
      recordDate: recordDate,
      matches: (goal) => _matchesCardioGoal(
        goal,
        mode: mode,
        quantity: quantity,
        durationSecs: durationSecs,
      ),
    );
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

  Result<void, ServiceError<SingleErrorTypes>> _validateCardioMetrics({
    required CardioBaseMode mode,
    required int quantity,
    required int durationSecs,
    int? rpe,
    String quantityLabel = 'Quantity',
    String durationLabel = 'Duration',
  }) {
    if (quantity < 0) {
      return err(
        ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: '$quantityLabel cannot be negative',
        ),
      );
    }
    if (durationSecs < 0) {
      return err(
        ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: '$durationLabel cannot be negative',
        ),
      );
    }
    if (mode == CardioBaseMode.units && quantity <= 0) {
      return err(
        ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: '$quantityLabel must be greater than 0 for units mode',
        ),
      );
    }
    if (mode == CardioBaseMode.time && durationSecs <= 0) {
      return err(
        ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: '$durationLabel must be greater than 0 for time mode',
        ),
      );
    }
    if (rpe != null && (rpe < 1 || rpe > 10)) {
      return err(
        const ServiceError(
          type: SingleErrorTypes.invalidInput,
          description: 'RPE must be between 1 and 10',
        ),
      );
    }
    return ok(null);
  }

  Result<void, ServiceError<SingleErrorTypes>> _validateCardioRecordInput(
    CardioExerciseRecordInput input,
  ) => _validateCardioMetrics(
    mode: input.mode,
    quantity: input.quantity,
    durationSecs: input.durationSecs,
    rpe: input.rpe.value,
  );

  Future<
    Result<
      ({Exercise exercise, ExerciseDetails details}),
      ServiceError<SingleErrorTypes>
    >
  >
  _loadValidatedCardioExercise(int exerciseId, Transaction txn) async {
    try {
      final Exercise? exercise = await _exerciseDao.selectOne(exerciseId, txn);
      if (exercise == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Exercise with id $exerciseId not found',
          ),
        );
      }
      if (exercise.type != ExerciseType.cardio) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description: 'Selected exercise must be a cardio exercise',
          ),
        );
      }

      final detailsResult = await loadExerciseDetails(
        failureType: SingleErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
        trx: txn,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);
      return ok((exercise: exercise, details: detailsResult.value));
    } catch (e) {
      _logger.severe('Failed to load cardio exercise $exerciseId', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to load exercise details',
        ),
      );
    }
  }

  Future<Result<CardioExerciseRecordDto, ServiceError<SingleErrorTypes>>>
  _completeCardioGoalsAndBuildDto({
    required Transaction txn,
    required CardioExerciseRecord record,
    required CardioExerciseRecordInput input,
    required Exercise exercise,
    required ExerciseDetails details,
  }) async {
    try {
      final completionResult = await completeMatchingCardioGoals(
        trx: txn,
        exerciseId: input.exerciseId,
        mode: input.mode,
        quantity: input.quantity,
        durationSecs: input.durationSecs,
        recordDate: input.recordDate,
      );
      if (completionResult.isErr()) {
        return err(completionResult.error);
      }
      return ok(
        CardioExerciseRecordDto.fromModel(
          record,
          exercise: ExerciseDto.fromModel(exercise, details: details),
        ),
      );
    } catch (e) {
      _logger.severe('Failed to complete cardio goals for record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update matching cardio goals',
        ),
      );
    }
  }

  Future<Result<CardioExerciseRecordDto, ServiceError<SingleErrorTypes>>>
  createCardioExerciseRecord(CardioExerciseRecordInput input) async {
    _logger.info(
      'Creating cardio exercise record for exercise ${input.exerciseId}',
    );
    final validation = _validateCardioRecordInput(input);
    if (validation.isErr()) return err(validation.error);

    try {
      final createdResult = await _cardioExerciseRecordDao
          .startResultTransaction<CardioExerciseRecordDto, SingleErrorTypes>((
            txn,
          ) async {
            final validatedResult = await _loadValidatedCardioExercise(
              input.exerciseId,
              txn,
            );
            if (validatedResult.isErr()) return err(validatedResult.error);
            final validated = validatedResult.value;

            final CardioExerciseRecord record = CardioExerciseRecord.create(
              exerciseId: input.exerciseId,
              mode: input.mode,
              quantity: input.quantity,
              durationSecs: input.durationSecs,
              rpe: input.rpe.value,
              recordDate: DateUtilities.getDateUnix(input.recordDate),
            );

            final int recordId = await _cardioExerciseRecordDao.insert(
              record,
              txn,
            );
            if (recordId <= 0) {
              return err(
                const ServiceError(
                  type: SingleErrorTypes.operationFailure,
                  description: 'Failed to insert cardio exercise record',
                ),
              );
            }
            return _completeCardioGoalsAndBuildDto(
              txn: txn,
              record: record.copyWith(id: Nullable(recordId)),
              input: input,
              exercise: validated.exercise,
              details: validated.details,
            );
          });
      if (createdResult.isErr()) return err(createdResult.error);
      _logger.info(
        'Created cardio exercise record with id ${createdResult.value.id}',
      );
      return createdResult;
    } catch (e) {
      _logger.severe('Failed to create cardio exercise record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create cardio exercise record',
        ),
      );
    }
  }

  Future<Result<CardioExerciseRecordDto, ServiceError<SingleErrorTypes>>>
  updateCardioExerciseRecord(int id, CardioExerciseRecordInput input) async {
    _logger.info('Updating cardio exercise record with id $id');
    final validation = _validateCardioRecordInput(input);
    if (validation.isErr()) return err(validation.error);

    try {
      final updatedResult = await _cardioExerciseRecordDao
          .startResultTransaction<CardioExerciseRecordDto, SingleErrorTypes>((
            txn,
          ) async {
            final CardioExerciseRecord? existing =
                await _cardioExerciseRecordDao.selectOne(id, txn);
            if (existing == null) {
              return err(
                ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Cardio exercise record with id $id not found',
                ),
              );
            }

            final validatedResult = await _loadValidatedCardioExercise(
              input.exerciseId,
              txn,
            );
            if (validatedResult.isErr()) return err(validatedResult.error);
            final validated = validatedResult.value;

            final CardioExerciseRecord updated = existing.copyWith(
              exerciseId: input.exerciseId,
              mode: input.mode,
              quantity: input.quantity,
              durationSecs: input.durationSecs,
              rpe: input.rpe,
              recordDate: DateUtilities.getDateUnix(input.recordDate),
              updatedAt: DateUtilities.getNowUtcUnix(),
            );

            final bool didUpdate = await _cardioExerciseRecordDao.update(
              updated,
              txn,
            );
            if (!didUpdate) {
              return err(
                ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: 'Cardio exercise record with id $id not found',
                ),
              );
            }
            return _completeCardioGoalsAndBuildDto(
              txn: txn,
              record: updated,
              input: input,
              exercise: validated.exercise,
              details: validated.details,
            );
          });
      if (updatedResult.isErr()) return err(updatedResult.error);
      _logger.info('Updated cardio exercise record with id $id');
      return updatedResult;
    } catch (e) {
      _logger.severe('Failed to update cardio exercise record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update cardio exercise record',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  deleteCardioExerciseRecord(int id) async {
    _logger.info('Deleting cardio exercise record with id $id');
    try {
      final bool deleted = await _cardioExerciseRecordDao.deleteOne(id);
      if (!deleted) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Cardio exercise record not found',
          ),
        );
      }
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete cardio exercise record with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete cardio exercise record',
        ),
      );
    }
  }

  Future<
    Result<
      PaginatedDto<CardioExerciseRecordDto>,
      ServiceError<SingleErrorTypes>
    >
  >
  getCardioExerciseRecords({
    (DateTime start, DateTime end)? dateRange,
    int? exerciseId,
    PageRequest? pagination = const PageRequest(),
  }) async {
    _logger.info('Getting cardio exercise records');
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
        CardioExerciseRecordColumns.recordDate.greaterThanOrEqual,
        DateUtilities.getDateUnix(startOfDay),
      );
      query.and(
        CardioExerciseRecordColumns.recordDate.lessThanOrEqual,
        DateUtilities.getDateUnix(endOfDay),
      );
    }

    try {
      Exercise? scopedExercise;
      if (exerciseId != null) {
        scopedExercise = await _exerciseDao.selectOne(exerciseId);
        if (scopedExercise == null) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: 'Exercise with id $exerciseId not found',
            ),
          );
        }
        query.and(CardioExerciseRecordColumns.exerciseId.equal, exerciseId);
      }

      final pageResult = await fetchPaginatedWithTotal(
        failureType: SingleErrorTypes.operationFailure,
        dao: _cardioExerciseRecordDao,
        pagination: pagination,
        where: query.where,
        whereArgs: query.args,
        orderBy: [
          CardioExerciseRecordColumns.recordDate.orderDesc,
          CardioExerciseRecordColumns.id.orderDesc,
        ],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (records, total) = pageResult.value;

      if (records.isEmpty) {
        return ok(
          PaginatedDto.mapData<CardioExerciseRecordDto, CardioExerciseRecord>(
            data: records,
            mapper: CardioExerciseRecordDto.fromModel,
            total: total,
            limit: pagination?.limit ?? records.length,
            offset: pagination?.offset ?? 0,
          ),
        );
      }

      final Map<int, ExerciseDto> exerciseDtosById;
      if (scopedExercise != null) {
        final detailsResult = await loadExerciseDetails(
          failureType: SingleErrorTypes.operationFailure,
          exercise: scopedExercise,
          strengthExerciseDao: _strengthExerciseDao,
          cardioExerciseDao: _cardioExerciseDao,
        );
        if (detailsResult.isErr()) return err(detailsResult.error);
        exerciseDtosById = {
          scopedExercise.id!: ExerciseDto.fromModel(
            scopedExercise,
            details: detailsResult.value,
          ),
        };
      } else {
        final Set<int> exerciseIds = records.map((r) => r.exerciseId).toSet();
        final exercisesResult = await selectManyInChunks(
          failureType: SingleErrorTypes.operationFailure,
          dao: _exerciseDao,
          column: ExerciseColumns.id,
          values: exerciseIds,
        );
        if (exercisesResult.isErr()) return err(exercisesResult.error);
        final exerciseMapResult = await hydrateExerciseDtoMap(
          failureType: SingleErrorTypes.operationFailure,
          exercises: exercisesResult.value,
          strengthExerciseDao: _strengthExerciseDao,
          cardioExerciseDao: _cardioExerciseDao,
        );
        if (exerciseMapResult.isErr()) return err(exerciseMapResult.error);
        exerciseDtosById = exerciseMapResult.value;
      }

      return ok(
        PaginatedDto.mapData<CardioExerciseRecordDto, CardioExerciseRecord>(
          data: records,
          mapper: (record) => CardioExerciseRecordDto.fromModel(
            record,
            exercise: exerciseDtosById[record.exerciseId],
          ),
          total: total,
          limit: pagination?.limit ?? records.length,
          offset: pagination?.offset ?? 0,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get cardio exercise records', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get cardio exercise records',
        ),
      );
    }
  }

  Future<Result<CardioExerciseRecordDto?, ServiceError<SingleErrorTypes>>>
  getLatestCardioExerciseRecord({
    int? exerciseId,
    bool includeExercise = true,
  }) async {
    _logger.info('Getting latest cardio exercise record');
    try {
      final WhereBuilder query = WhereBuilder();
      if (exerciseId != null) {
        query.and(CardioExerciseRecordColumns.exerciseId.equal, exerciseId);
      }
      final records = await _cardioExerciseRecordDao.selectMany(
        where: query.where,
        whereArgs: query.args,
        orderBy: [
          CardioExerciseRecordColumns.recordDate.orderDesc,
          CardioExerciseRecordColumns.id.orderDesc,
        ],
        limit: 1,
      );
      if (records.isEmpty) {
        return ok(null);
      }
      final record = records.first;
      if (!includeExercise) {
        return ok(CardioExerciseRecordDto.fromModel(record));
      }
      final Exercise? exercise = await _exerciseDao.selectOne(
        record.exerciseId,
      );
      if (exercise == null) {
        return ok(CardioExerciseRecordDto.fromModel(record));
      }
      final detailsResult = await loadExerciseDetails(
        failureType: SingleErrorTypes.operationFailure,
        exercise: exercise,
        strengthExerciseDao: _strengthExerciseDao,
        cardioExerciseDao: _cardioExerciseDao,
      );
      if (detailsResult.isErr()) return err(detailsResult.error);
      return ok(
        CardioExerciseRecordDto.fromModel(
          record,
          exercise: ExerciseDto.fromModel(
            exercise,
            details: detailsResult.value,
          ),
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get latest cardio exercise record', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get latest cardio exercise record',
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

      final StrengthGoal goal = StrengthGoal.create(
        exerciseId: input.exerciseId,
        name: _normalizeGoalName(input.name),
        targetReps: input.targetReps,
        targetWeight: input.targetWeight,
        targetMaxStrength: input.targetMaxStrength,
        startDate: DateUtilities.getDateUnix(input.startDate),
        status: input.status,
        completedAt: input.completedAt.value != null
            ? DateUtilities.getDateUnix(input.completedAt.value!)
            : null,
      );

      return await _insertGoal(_strengthGoalSpec, goal, input.status);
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
    Result<PaginatedDto<StrengthGoalDto>, ServiceError<OperationErrorTypes>>
  >
  getStrengthGoals({
    int? exerciseId,
    bool skipInProgress = false,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) => _getGoals(
    _strengthGoalSpec,
    exerciseId: exerciseId,
    skipInProgress: skipInProgress,
    limit: limit,
    offset: offset,
  );

  Future<Result<StrengthGoalDto, ServiceError<SingleErrorTypes>>>
  getActiveStrengthGoal({int? exerciseId}) =>
      _getActiveGoal(_strengthGoalSpec, exerciseId: exerciseId);

  Future<Result<StrengthGoalDto, ServiceError<SingleErrorTypes>>>
  getStrengthGoal(int id) => _getGoal(_strengthGoalSpec, id);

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
      final StrengthGoal updated = goal.copyWith(
        exerciseId: input.exerciseId,
        name: Nullable(_normalizeGoalName(input.name)),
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
      return await _updateGoal(_strengthGoalSpec, id, updated, input.status);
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
  completeStrengthGoal(int id) => _completeGoal(_strengthGoalSpec, id);

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteStrengthGoal(
    int id,
  ) => _deleteGoal(_strengthGoalSpec, id);

  Future<Result<CardioGoalDto, ServiceError<SingleErrorTypes>>>
  createCardioGoal(CardioGoalInput input) async {
    _logger.info('Creating cardio goal for exercise ${input.exerciseId}');
    final validationResult = _validateCardioGoalInput(input);
    if (validationResult.isErr()) {
      return err(validationResult.error);
    }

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
      if (exercise.type != ExerciseType.cardio) {
        _logger.warning(
          'Rejected cardio goal for non-cardio exercise ${input.exerciseId}',
        );
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Cardio goals can only be created for cardio exercises',
          ),
        );
      }

      final CardioGoal goal = CardioGoal.create(
        exerciseId: input.exerciseId,
        name: _normalizeGoalName(input.name),
        mode: input.mode,
        targetQuantity: input.targetQuantity,
        targetDurationSecs: input.targetDurationSecs,
        startDate: DateUtilities.getDateUnix(input.startDate),
        status: input.status,
        completedAt: input.completedAt.value != null
            ? DateUtilities.getDateUnix(input.completedAt.value!)
            : null,
      );

      return await _insertGoal(_cardioGoalSpec, goal, input.status);
    } catch (e) {
      _logger.severe('Failed to create cardio goal', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create cardio goal',
        ),
      );
    }
  }

  Future<Result<PaginatedDto<CardioGoalDto>, ServiceError<OperationErrorTypes>>>
  getCardioGoals({
    int? exerciseId,
    bool skipInProgress = false,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) => _getGoals(
    _cardioGoalSpec,
    exerciseId: exerciseId,
    skipInProgress: skipInProgress,
    limit: limit,
    offset: offset,
  );

  Future<Result<CardioGoalDto, ServiceError<SingleErrorTypes>>>
  getActiveCardioGoal({int? exerciseId}) =>
      _getActiveGoal(_cardioGoalSpec, exerciseId: exerciseId);

  Future<Result<CardioGoalDto, ServiceError<SingleErrorTypes>>> getCardioGoal(
    int id,
  ) => _getGoal(_cardioGoalSpec, id);

  Future<Result<CardioGoalDto, ServiceError<SingleErrorTypes>>>
  updateCardioGoal(int id, CardioGoalInput input) async {
    _logger.info('Updating cardio goal with id $id');
    final validationResult = _validateCardioGoalInput(input);
    if (validationResult.isErr()) {
      return err(validationResult.error);
    }

    try {
      final CardioGoal? goal = await _cardioGoalDao.selectOne(id);
      if (goal == null) {
        return err(
          const ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'Cardio goal not found',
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
      if (exercise.type != ExerciseType.cardio) {
        _logger.warning(
          'Rejected cardio goal update for non-cardio exercise ${input.exerciseId}',
        );
        return err(
          const ServiceError(
            type: SingleErrorTypes.invalidInput,
            description:
                'Cardio goals can only be assigned to cardio exercises',
          ),
        );
      }

      final CardioGoal updated = goal.copyWith(
        exerciseId: input.exerciseId,
        name: Nullable(_normalizeGoalName(input.name)),
        mode: input.mode,
        targetQuantity: input.targetQuantity,
        targetDurationSecs: input.targetDurationSecs,
        startDate: DateUtilities.getDateUnix(input.startDate),
        status: input.status,
        completedAt: Nullable(
          input.completedAt.value != null
              ? DateUtilities.getDateUnix(input.completedAt.value!)
              : null,
        ),
        updatedAt: DateUtilities.getNowUtcUnix(),
      );
      return await _updateGoal(_cardioGoalSpec, id, updated, input.status);
    } catch (e) {
      _logger.severe('Failed to update cardio goal with id $id', e);
      return err(
        const ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update cardio goal',
        ),
      );
    }
  }

  Future<Result<CardioGoalDto, ServiceError<SingleErrorTypes>>>
  completeCardioGoal(int id) => _completeGoal(_cardioGoalSpec, id);

  Future<Result<void, ServiceError<SingleErrorTypes>>> deleteCardioGoal(
    int id,
  ) => _deleteGoal(_cardioGoalSpec, id);

  String? _normalizeGoalName(Nullable<String> name) {
    final trimmed = name.value?.trim();
    return trimmed != null && trimmed.isNotEmpty ? trimmed : null;
  }

  Result<void, ServiceError<SingleErrorTypes>> _validateCardioGoalInput(
    CardioGoalInput input,
  ) => _validateCardioMetrics(
    mode: input.mode,
    quantity: input.targetQuantity,
    durationSecs: input.targetDurationSecs,
    quantityLabel: 'Target quantity',
    durationLabel: 'Target duration',
  );

  bool _matchesCardioGoal(
    CardioGoal goal, {
    CardioBaseMode? mode,
    required int quantity,
    required int durationSecs,
  }) {
    if (mode != null && goal.mode != mode) {
      return false;
    }
    return switch (goal.mode) {
      CardioBaseMode.units =>
        quantity >= goal.targetQuantity &&
            (goal.targetDurationSecs == 0 ||
                (durationSecs > 0 && durationSecs <= goal.targetDurationSecs)),
      CardioBaseMode.time =>
        durationSecs >= goal.targetDurationSecs &&
            (goal.targetQuantity == 0 || quantity >= goal.targetQuantity),
    };
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _abandonActiveGoals<G extends Model, D extends ModelDto<G>>(
    Transaction txn,
    _GoalSpec<G, D> spec, {
    required int exerciseId,
    int? excludeGoalId,
  }) async {
    try {
      final int now = DateUtilities.getNowUtcUnix();
      final WhereBuilder where = WhereBuilder()
        ..and(spec.exerciseIdColumn.equal, exerciseId)
        ..and(spec.statusColumn.equal, ProgressStatus.inProgress.value);
      if (excludeGoalId != null) {
        where.and(spec.idColumn.notEqual, excludeGoalId);
      }
      await txn.update(
        spec.table,
        {
          spec.statusColumn.value: ProgressStatus.abandoned.value,
          spec.completedAtColumn.value: now,
          spec.updatedAtColumn.value: now,
        },
        where: where.where,
        whereArgs: where.args,
      );
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to abandon active ${spec.pluralLabel}', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to abandon active ${spec.pluralLabel}',
        ),
      );
    }
  }

  Future<Result<D, ServiceError<SingleErrorTypes>>> _insertGoal<
    G extends Model,
    D extends ModelDto<G>
  >(_GoalSpec<G, D> spec, G goal, ProgressStatus status) async {
    try {
      if (status != ProgressStatus.inProgress) {
        final int id = await spec.dao.insert(goal);
        _logger.info('Created ${spec.label} with id $id');
        return ok(spec.toDto(spec.withId(goal, id)));
      }

      return await spec.dao
          .startTransaction<Result<D, ServiceError<SingleErrorTypes>>>((
            txn,
          ) async {
            final abandonResult = await _abandonActiveGoals(
              txn,
              spec,
              exerciseId: spec.getExerciseId(goal),
            );
            if (abandonResult.isErr()) return err(abandonResult.error);
            final int id = await spec.dao.insert(goal, txn);
            _logger.info('Created ${spec.label} with id $id');
            return ok(spec.toDto(spec.withId(goal, id)));
          });
    } catch (e) {
      _logger.severe('Failed to create ${spec.label}', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to create ${spec.label}',
        ),
      );
    }
  }

  Future<Result<D, ServiceError<SingleErrorTypes>>> _updateGoal<
    G extends Model,
    D extends ModelDto<G>
  >(_GoalSpec<G, D> spec, int id, G updated, ProgressStatus status) async {
    try {
      if (status != ProgressStatus.inProgress) {
        final bool didUpdate = await spec.dao.update(updated);
        if (!didUpdate) {
          return err(
            ServiceError(
              type: SingleErrorTypes.notFound,
              description: '${spec.capitalizedLabel} not found',
            ),
          );
        }
        _logger.info('Updated ${spec.label} with id $id');
        return ok(spec.toDto(updated));
      }

      return await spec.dao
          .startTransaction<Result<D, ServiceError<SingleErrorTypes>>>((
            txn,
          ) async {
            final abandonResult = await _abandonActiveGoals(
              txn,
              spec,
              exerciseId: spec.getExerciseId(updated),
              excludeGoalId: id,
            );
            if (abandonResult.isErr()) return err(abandonResult.error);
            final bool didUpdate = await spec.dao.update(updated, txn);
            if (!didUpdate) {
              return err(
                ServiceError(
                  type: SingleErrorTypes.notFound,
                  description: '${spec.capitalizedLabel} not found',
                ),
              );
            }
            _logger.info('Updated ${spec.label} with id $id');
            return ok(spec.toDto(updated));
          });
    } catch (e) {
      _logger.severe('Failed to update ${spec.label} with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to update ${spec.label}',
        ),
      );
    }
  }

  Future<Result<PaginatedDto<D>, ServiceError<OperationErrorTypes>>>
  _getGoals<G extends Model, D extends ModelDto<G>>(
    _GoalSpec<G, D> spec, {
    int? exerciseId,
    bool skipInProgress = false,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    if (limit <= 0 || offset < 0) {
      return err(
        const ServiceError(
          type: OperationErrorTypes.invalidInput,
          description: 'Invalid pagination parameters',
        ),
      );
    }
    _logger.info('Getting ${spec.pluralLabel}');
    try {
      final where = WhereBuilder();
      if (exerciseId != null) {
        where.and(spec.exerciseIdColumn.equal, exerciseId);
      }
      if (skipInProgress) {
        where.and(spec.statusColumn.notEqual, ProgressStatus.inProgress.value);
      }

      final pageResult = await fetchPaginatedWithTotal(
        failureType: OperationErrorTypes.operationFailure,
        dao: spec.dao,
        pagination: PageRequest(limit: limit, offset: offset),
        where: where.where,
        whereArgs: where.args,
        orderBy: [
          spec.startDateColumn.orderDesc,
          spec.createdAtColumn.orderDesc,
          spec.idColumn.orderDesc,
        ],
      );
      if (pageResult.isErr()) return err(pageResult.error);
      final (goals, total) = pageResult.value;
      _logger.info('Got ${goals.length} ${spec.pluralLabel}');

      if (exerciseId != null || goals.isEmpty) {
        return ok(
          PaginatedDto.mapData<D, G>(
            data: goals,
            mapper: (goal) => spec.toDto(goal),
            total: total,
            limit: limit,
            offset: offset,
          ),
        );
      }

      final Set<int> exerciseIds = goals.map(spec.getExerciseId).toSet();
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
        PaginatedDto.mapData<D, G>(
          data: goals,
          mapper: (goal) =>
              spec.toDto(goal, exercise: exerciseMap[spec.getExerciseId(goal)]),
          total: total,
          limit: limit,
          offset: offset,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to get ${spec.pluralLabel}', e);
      return err(
        ServiceError(
          type: OperationErrorTypes.operationFailure,
          description: 'Failed to get ${spec.pluralLabel}',
        ),
      );
    }
  }

  Future<Result<D, ServiceError<SingleErrorTypes>>> _getActiveGoal<
    G extends Model,
    D extends ModelDto<G>
  >(_GoalSpec<G, D> spec, {int? exerciseId}) async {
    _logger.info('Getting active ${spec.label}');
    try {
      final where = WhereBuilder();
      where.and(spec.statusColumn.equal, ProgressStatus.inProgress.value);
      if (exerciseId != null) {
        where.and(spec.exerciseIdColumn.equal, exerciseId);
      }

      final List<G> goals = await spec.dao.selectMany(
        where: where.where,
        whereArgs: where.args,
        orderBy: [
          spec.startDateColumn.orderDesc,
          spec.createdAtColumn.orderDesc,
          spec.idColumn.orderDesc,
        ],
        limit: 1,
      );
      if (goals.isEmpty) {
        _logger.info('No active ${spec.label} found');
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: 'No active ${spec.label} found',
          ),
        );
      }

      final goal = goals.first;
      ExerciseDto? exerciseDto;
      if (exerciseId == null) {
        final Exercise? exercise = await _exerciseDao.selectOne(
          spec.getExerciseId(goal),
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

      return ok(spec.toDto(goal, exercise: exerciseDto));
    } catch (e) {
      _logger.severe('Failed to get active ${spec.label}', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get active ${spec.label}',
        ),
      );
    }
  }

  Future<Result<D, ServiceError<SingleErrorTypes>>> _getGoal<
    G extends Model,
    D extends ModelDto<G>
  >(_GoalSpec<G, D> spec, int id) async {
    _logger.info('Getting ${spec.label} with id $id');
    try {
      final G? goal = await spec.dao.selectOne(id);
      if (goal == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: '${spec.capitalizedLabel} not found',
          ),
        );
      }
      return ok(spec.toDto(goal));
    } catch (e) {
      _logger.severe('Failed to get ${spec.label} with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to get ${spec.label}',
        ),
      );
    }
  }

  Future<Result<D, ServiceError<SingleErrorTypes>>> _completeGoal<
    G extends Model,
    D extends ModelDto<G>
  >(_GoalSpec<G, D> spec, int id) async {
    _logger.info('Completing ${spec.label} with id $id');
    try {
      final G? goal = await spec.dao.selectOne(id);
      if (goal == null) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: '${spec.capitalizedLabel} not found',
          ),
        );
      }

      final int now = DateUtilities.getNowUtcUnix();
      final G updated = spec.markCompleted(goal, now);
      await spec.dao.update(updated);
      _logger.info('Completed ${spec.label} with id $id');
      return ok(spec.toDto(updated));
    } catch (e) {
      _logger.severe('Failed to complete ${spec.label} with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to complete ${spec.label}',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>> _deleteGoal<
    G extends Model,
    D extends ModelDto<G>
  >(_GoalSpec<G, D> spec, int id) async {
    _logger.info('Deleting ${spec.label} with id $id');
    try {
      final bool deleted = await spec.dao.deleteOne(id);
      if (!deleted) {
        return err(
          ServiceError(
            type: SingleErrorTypes.notFound,
            description: '${spec.capitalizedLabel} not found',
          ),
        );
      }
      _logger.info('Deleted ${spec.label} with id $id');
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to delete ${spec.label} with id $id', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description: 'Failed to delete ${spec.label}',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _completeMatchingGoals<G extends Model, D extends ModelDto<G>>(
    _GoalSpec<G, D> spec, {
    Transaction? trx,
    required int exerciseId,
    required DateTime recordDate,
    required bool Function(G goal) matches,
  }) async {
    try {
      if (trx != null) {
        return await _completeMatchingGoalsInTransaction(
          trx,
          spec,
          exerciseId: exerciseId,
          recordDate: recordDate,
          matches: matches,
        );
      }
      return await spec.dao.startTransaction(
        (txn) => _completeMatchingGoalsInTransaction(
          txn,
          spec,
          exerciseId: exerciseId,
          recordDate: recordDate,
          matches: matches,
        ),
      );
    } catch (e) {
      _logger.severe('Failed to complete matching ${spec.pluralLabel}', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to complete matching ${spec.pluralLabel} with error ${e.toString()}',
        ),
      );
    }
  }

  Future<Result<void, ServiceError<SingleErrorTypes>>>
  _completeMatchingGoalsInTransaction<G extends Model, D extends ModelDto<G>>(
    Transaction txn,
    _GoalSpec<G, D> spec, {
    required int exerciseId,
    required DateTime recordDate,
    required bool Function(G goal) matches,
  }) async {
    try {
      final openGoals = await spec.dao.selectMany(
        where: '${spec.exerciseIdColumn.equal} AND ${spec.statusColumn.equal}',
        whereArgs: [exerciseId, ProgressStatus.inProgress.value],
        trx: txn,
      );

      final int now = DateUtilities.getNowUtcUnix();
      final int recordNumericDate = DateUtilities.getNumericDate(
        recordDate.toLocal(),
      );
      for (final goal in openGoals) {
        final int goalStartNumericDate = DateUtilities.getNumericDate(
          DateUtilities.getDateFromUnix(spec.getStartDate(goal)),
        );
        if (recordNumericDate >= goalStartNumericDate && matches(goal)) {
          final completedGoal = spec.markCompleted(goal, now);
          await spec.dao.update(completedGoal, txn);
        }
      }
      return ok(null);
    } catch (e) {
      _logger.severe('Failed to complete matching ${spec.pluralLabel}', e);
      return err(
        ServiceError(
          type: SingleErrorTypes.operationFailure,
          description:
              'Failed to complete matching ${spec.pluralLabel} with error ${e.toString()}',
        ),
      );
    }
  }
}

final class _GoalSpec<G extends Model, D extends ModelDto<G>> {
  final String label;
  final String capitalizedLabel;
  final String pluralLabel;
  final String table;
  final Dao<G> dao;
  final Columns idColumn;
  final Columns exerciseIdColumn;
  final Columns statusColumn;
  final Columns startDateColumn;
  final Columns completedAtColumn;
  final Columns createdAtColumn;
  final Columns updatedAtColumn;
  final int Function(G goal) getExerciseId;
  final int Function(G goal) getStartDate;
  final G Function(G goal, int id) withId;
  final G Function(G goal, int now) markCompleted;
  final D Function(G goal, {ExerciseDto? exercise}) toDto;

  const _GoalSpec({
    required this.label,
    required this.capitalizedLabel,
    required this.pluralLabel,
    required this.table,
    required this.dao,
    required this.idColumn,
    required this.exerciseIdColumn,
    required this.statusColumn,
    required this.startDateColumn,
    required this.completedAtColumn,
    required this.createdAtColumn,
    required this.updatedAtColumn,
    required this.getExerciseId,
    required this.getStartDate,
    required this.withId,
    required this.markCompleted,
    required this.toDto,
  });

  static _GoalSpec<StrengthGoal, StrengthGoalDto> strength(
    Dao<StrengthGoal> dao,
  ) => _GoalSpec(
    label: 'strength goal',
    capitalizedLabel: 'Strength goal',
    pluralLabel: 'strength goals',
    table: StrengthGoal.table,
    dao: dao,
    idColumn: StrengthGoalColumns.id,
    exerciseIdColumn: StrengthGoalColumns.exerciseId,
    statusColumn: StrengthGoalColumns.status,
    startDateColumn: StrengthGoalColumns.startDate,
    completedAtColumn: StrengthGoalColumns.completedAt,
    createdAtColumn: StrengthGoalColumns.createdAt,
    updatedAtColumn: StrengthGoalColumns.updatedAt,
    getExerciseId: (goal) => goal.exerciseId,
    getStartDate: (goal) => goal.startDate,
    withId: (goal, id) => goal.copyWith(id: Nullable(id)),
    markCompleted: (goal, now) => goal.copyWith(
      status: ProgressStatus.completed,
      completedAt: Nullable(now),
      updatedAt: now,
    ),
    toDto: StrengthGoalDto.fromModel,
  );

  static _GoalSpec<CardioGoal, CardioGoalDto> cardio(Dao<CardioGoal> dao) =>
      _GoalSpec(
        label: 'cardio goal',
        capitalizedLabel: 'Cardio goal',
        pluralLabel: 'cardio goals',
        table: CardioGoal.table,
        dao: dao,
        idColumn: CardioGoalColumns.id,
        exerciseIdColumn: CardioGoalColumns.exerciseId,
        statusColumn: CardioGoalColumns.status,
        startDateColumn: CardioGoalColumns.startDate,
        completedAtColumn: CardioGoalColumns.completedAt,
        createdAtColumn: CardioGoalColumns.createdAt,
        updatedAtColumn: CardioGoalColumns.updatedAt,
        getExerciseId: (goal) => goal.exerciseId,
        getStartDate: (goal) => goal.startDate,
        withId: (goal, id) => goal.copyWith(id: Nullable(id)),
        markCompleted: (goal, now) => goal.copyWith(
          status: ProgressStatus.completed,
          completedAt: Nullable(now),
          updatedAt: now,
        ),
        toDto: CardioGoalDto.fromModel,
      );
}
