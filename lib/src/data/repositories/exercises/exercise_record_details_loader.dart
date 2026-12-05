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
import '../../../utils/result.dart';
import '../../models/sqlite/cardio_exercise_record_model.dart';
import '../../models/sqlite/exercise_record_details_model.dart';
import '../../models/sqlite/exercise_record_model.dart';
import '../../models/sqlite/model.dart';
import '../../models/sqlite/strength_exercise_record_model.dart';
import '../../services/sqlite/dao.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_record_details.dart';
import '../core/repository_helpers.dart';
import 'dtos/exercise_dto.dart';
import 'dtos/exercise_record_dto.dart';

final _logger = Logger('ExerciseRecordDetailsLoader');

Future<Result<ExerciseRecordDetails, ServiceError<E>>> _loadSingleRecordDetails<
  M extends ExerciseRecordDetailsModel<ExerciseRecordDetails>,
  E extends ErrorTypes
>({
  required E failureType,
  required Dao<M> dao,
  required Columns exerciseRecordIdColumn,
  required int exerciseRecordId,
  required String tableName,
  Transaction? trx,
}) async {
  final rows = await dao.selectMany(
    where: exerciseRecordIdColumn.equal,
    whereArgs: [exerciseRecordId],
    limit: 1,
    trx: trx,
  );
  if (rows.isEmpty) {
    _logger.severe(
      'Missing $tableName row for exercise record id: $exerciseRecordId',
    );
    return err(
      ServiceError(
        type: failureType,
        description: 'Failed to load exercise record details',
      ),
    );
  }
  return ok(rows.first.toDetails());
}

Future<Result<void, ServiceError<E>>> _loadSubtypeRecordDetailsIntoMap<
  M extends ExerciseRecordDetailsModel<ExerciseRecordDetails>,
  E extends ErrorTypes
>({
  required E failureType,
  required Dao<M> dao,
  required Columns exerciseRecordIdColumn,
  required Set<int> exerciseRecordIds,
  required Map<int, ExerciseRecordDetails> detailsMap,
  Transaction? trx,
}) async {
  if (exerciseRecordIds.isEmpty) {
    return ok(null);
  }

  final result = await selectManyInChunks(
    failureType: failureType,
    dao: dao,
    column: exerciseRecordIdColumn,
    values: exerciseRecordIds,
    trx: trx,
  );
  if (result.isErr()) return err(result.error);

  for (final row in result.value) {
    detailsMap[row.exerciseRecordId] = row.toDetails();
  }
  return ok(null);
}

/// Loads the subtype [ExerciseRecordDetails] row for a single persisted [record].
Future<Result<ExerciseRecordDetails, ServiceError<E>>>
loadExerciseRecordDetails<E extends ErrorTypes>({
  required E failureType,
  required ExerciseRecord record,
  required Dao<StrengthExerciseRecord> strengthExerciseRecordDao,
  required Dao<CardioExerciseRecord> cardioExerciseRecordDao,
  Transaction? trx,
}) async {
  final int? recordId = record.id;
  if (recordId == null) {
    _logger.severe('Cannot load details for an exercise record without an id');
    return err(
      ServiceError(
        type: failureType,
        description: 'Failed to load exercise record details',
      ),
    );
  }

  try {
    switch (record.type) {
      case ExerciseType.strength:
        return await _loadSingleRecordDetails(
          failureType: failureType,
          dao: strengthExerciseRecordDao,
          exerciseRecordIdColumn:
              StrengthExerciseRecordColumns.exerciseRecordId,
          exerciseRecordId: recordId,
          tableName: StrengthExerciseRecord.table,
          trx: trx,
        );
      case ExerciseType.cardio:
        return await _loadSingleRecordDetails(
          failureType: failureType,
          dao: cardioExerciseRecordDao,
          exerciseRecordIdColumn: CardioExerciseRecordColumns.exerciseRecordId,
          exerciseRecordId: recordId,
          tableName: CardioExerciseRecord.table,
          trx: trx,
        );
    }
  } catch (error, stackTrace) {
    _logger.severe(
      'Failed to load exercise record details for record id: $recordId',
      error,
      stackTrace,
    );
    return err(
      ServiceError(
        type: failureType,
        description: 'Failed to load exercise record details',
      ),
    );
  }
}

/// Batch-loads subtype [ExerciseRecordDetails] rows keyed by `record.id` for
/// all given [records], partitioning by [ExerciseType] and chunking SQLite `IN`
/// queries via [selectManyInChunks].
Future<Result<Map<int, ExerciseRecordDetails>, ServiceError<E>>>
loadExerciseRecordDetailsMap<E extends ErrorTypes>({
  required E failureType,
  required Iterable<ExerciseRecord> records,
  required Dao<StrengthExerciseRecord> strengthExerciseRecordDao,
  required Dao<CardioExerciseRecord> cardioExerciseRecordDao,
  Transaction? trx,
}) async {
  final List<ExerciseRecord> recordList = records.toList();
  if (recordList.isEmpty) {
    return ok(<int, ExerciseRecordDetails>{});
  }

  final Set<int> strengthIds = {};
  final Set<int> cardioIds = {};
  for (final record in recordList) {
    final int? recordId = record.id;
    if (recordId == null) {
      _logger.severe(
        'Cannot load details for an exercise record without an id',
      );
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load exercise record details',
        ),
      );
    }
    switch (record.type) {
      case ExerciseType.strength:
        strengthIds.add(recordId);
      case ExerciseType.cardio:
        cardioIds.add(recordId);
    }
  }

  final Map<int, ExerciseRecordDetails> detailsMap = {};
  if (trx == null && strengthIds.isNotEmpty && cardioIds.isNotEmpty) {
    final (strengthResult, cardioResult) = await (
      _loadSubtypeRecordDetailsIntoMap(
        failureType: failureType,
        dao: strengthExerciseRecordDao,
        exerciseRecordIdColumn: StrengthExerciseRecordColumns.exerciseRecordId,
        exerciseRecordIds: strengthIds,
        detailsMap: detailsMap,
      ),
      _loadSubtypeRecordDetailsIntoMap(
        failureType: failureType,
        dao: cardioExerciseRecordDao,
        exerciseRecordIdColumn: CardioExerciseRecordColumns.exerciseRecordId,
        exerciseRecordIds: cardioIds,
        detailsMap: detailsMap,
      ),
    ).wait;
    if (strengthResult.isErr()) return err(strengthResult.error);
    if (cardioResult.isErr()) return err(cardioResult.error);
  } else {
    final strengthResult = await _loadSubtypeRecordDetailsIntoMap(
      failureType: failureType,
      dao: strengthExerciseRecordDao,
      exerciseRecordIdColumn: StrengthExerciseRecordColumns.exerciseRecordId,
      exerciseRecordIds: strengthIds,
      detailsMap: detailsMap,
      trx: trx,
    );
    if (strengthResult.isErr()) return err(strengthResult.error);

    final cardioResult = await _loadSubtypeRecordDetailsIntoMap(
      failureType: failureType,
      dao: cardioExerciseRecordDao,
      exerciseRecordIdColumn: CardioExerciseRecordColumns.exerciseRecordId,
      exerciseRecordIds: cardioIds,
      detailsMap: detailsMap,
      trx: trx,
    );
    if (cardioResult.isErr()) return err(cardioResult.error);
  }

  for (final record in recordList) {
    final int recordId = record.id!;
    final ExerciseRecordDetails? details = detailsMap[recordId];
    if (details == null || details.type != record.type) {
      _logger.severe(
        'Missing or mismatched subtype details row for exercise record id: $recordId (type: ${record.type.value})',
      );
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load exercise record details',
        ),
      );
    }
  }

  return ok(detailsMap);
}

/// Hydrates an ordered list of [ExerciseRecord] rows into [ExerciseRecordDto]
/// instances, optionally attaching hydrated [ExerciseDto] entries.
Future<Result<List<ExerciseRecordDto>, ServiceError<E>>>
hydrateExerciseRecordDtos<E extends ErrorTypes>({
  required E failureType,
  required List<ExerciseRecord> records,
  required Dao<StrengthExerciseRecord> strengthExerciseRecordDao,
  required Dao<CardioExerciseRecord> cardioExerciseRecordDao,
  Map<int, ExerciseDto>? exerciseMap,
  Transaction? trx,
}) async {
  final detailsResult = await loadExerciseRecordDetailsMap(
    failureType: failureType,
    records: records,
    strengthExerciseRecordDao: strengthExerciseRecordDao,
    cardioExerciseRecordDao: cardioExerciseRecordDao,
    trx: trx,
  );
  if (detailsResult.isErr()) return err(detailsResult.error);
  final detailsMap = detailsResult.value;
  return ok(
    records
        .map(
          (record) => ExerciseRecordDto.fromModel(
            record,
            details: detailsMap[record.id!]!,
            exercise: exerciseMap?[record.exerciseId],
          ),
        )
        .toList(),
  );
}
