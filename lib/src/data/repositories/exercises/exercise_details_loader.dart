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
import '../../models/sqlite/cardio_exercise_model.dart';
import '../../models/sqlite/exercise_details_model.dart';
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../services/sqlite/dao.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../core/repository_helpers.dart';
import 'dtos/exercise_dto.dart';

final _logger = Logger('ExerciseDetailsLoader');

Future<Result<ExerciseDetails, ServiceError<E>>> _loadSingleDetails<
  M extends ExerciseDetailsModel<ExerciseDetails>,
  E extends ErrorTypes
>({
  required E failureType,
  required Dao<M> dao,
  required Columns exerciseIdColumn,
  required int exerciseId,
  required String tableName,
  Transaction? trx,
}) async {
  final rows = await dao.selectMany(
    where: exerciseIdColumn.equal,
    whereArgs: [exerciseId],
    limit: 1,
    trx: trx,
  );
  if (rows.isEmpty) {
    _logger.severe('Missing $tableName row for exercise id: $exerciseId');
    return err(
      ServiceError(
        type: failureType,
        description: 'Failed to load exercise details',
      ),
    );
  }
  return ok(rows.first.toDetails());
}

Future<Result<void, ServiceError<E>>> _loadSubtypeDetailsIntoMap<
  M extends ExerciseDetailsModel<ExerciseDetails>,
  E extends ErrorTypes
>({
  required E failureType,
  required Dao<M> dao,
  required Columns exerciseIdColumn,
  required Set<int> exerciseIds,
  required Map<int, ExerciseDetails> detailsMap,
  Transaction? trx,
  int? isolateDecodeThreshold,
}) async {
  if (exerciseIds.isEmpty) {
    return ok(null);
  }

  final result = await selectManyInChunks(
    failureType: failureType,
    dao: dao,
    column: exerciseIdColumn,
    values: exerciseIds,
    trx: trx,
    isolateDecodeThreshold: isolateDecodeThreshold,
  );
  if (result.isErr()) return err(result.error);

  for (final row in result.value) {
    detailsMap[row.exerciseId] = row.toDetails();
  }
  return ok(null);
}

/// Loads the subtype [ExerciseDetails] row for a single persisted [exercise].
Future<Result<ExerciseDetails, ServiceError<E>>>
loadExerciseDetails<E extends ErrorTypes>({
  required E failureType,
  required Exercise exercise,
  required Dao<StrengthExercise> strengthExerciseDao,
  required Dao<CardioExercise> cardioExerciseDao,
  Transaction? trx,
}) async {
  final int? exerciseId = exercise.id;
  if (exerciseId == null) {
    _logger.severe('Cannot load details for an exercise without an id');
    return err(
      ServiceError(
        type: failureType,
        description: 'Failed to load exercise details',
      ),
    );
  }

  try {
    switch (exercise.type) {
      case ExerciseType.strength:
        return await _loadSingleDetails(
          failureType: failureType,
          dao: strengthExerciseDao,
          exerciseIdColumn: StrengthExerciseColumns.exerciseId,
          exerciseId: exerciseId,
          tableName: StrengthExercise.table,
          trx: trx,
        );
      case ExerciseType.cardio:
        return await _loadSingleDetails(
          failureType: failureType,
          dao: cardioExerciseDao,
          exerciseIdColumn: CardioExerciseColumns.exerciseId,
          exerciseId: exerciseId,
          tableName: CardioExercise.table,
          trx: trx,
        );
    }
  } catch (error, stackTrace) {
    _logger.severe(
      'Failed to load exercise details for exercise id: $exerciseId',
      error,
      stackTrace,
    );
    return err(
      ServiceError(
        type: failureType,
        description: 'Failed to load exercise details',
      ),
    );
  }
}

/// Batch-loads subtype [ExerciseDetails] rows keyed by `exercise.id` for all
/// given [exercises], partitioning by [ExerciseType] and chunking SQLite `IN`
/// queries via [selectManyInChunks].
Future<Result<Map<int, ExerciseDetails>, ServiceError<E>>>
loadExerciseDetailsMap<E extends ErrorTypes>({
  required E failureType,
  required Iterable<Exercise> exercises,
  required Dao<StrengthExercise> strengthExerciseDao,
  required Dao<CardioExercise> cardioExerciseDao,
  Transaction? trx,
  int? isolateDecodeThreshold,
}) async {
  final List<Exercise> exerciseList = exercises is List<Exercise>
      ? exercises
      : exercises.toList(growable: false);
  if (exerciseList.isEmpty) {
    return ok(<int, ExerciseDetails>{});
  }

  final Set<int> strengthIds = {};
  final Set<int> cardioIds = {};
  for (final exercise in exerciseList) {
    final int? exerciseId = exercise.id;
    if (exerciseId == null) {
      _logger.severe('Cannot load details for an exercise without an id');
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load exercise details',
        ),
      );
    }
    switch (exercise.type) {
      case ExerciseType.strength:
        strengthIds.add(exerciseId);
      case ExerciseType.cardio:
        cardioIds.add(exerciseId);
    }
  }

  final Map<int, ExerciseDetails> detailsMap = {};
  if (trx == null && strengthIds.isNotEmpty && cardioIds.isNotEmpty) {
    final (strengthResult, cardioResult) = await (
      _loadSubtypeDetailsIntoMap(
        failureType: failureType,
        dao: strengthExerciseDao,
        exerciseIdColumn: StrengthExerciseColumns.exerciseId,
        exerciseIds: strengthIds,
        detailsMap: detailsMap,
        isolateDecodeThreshold: isolateDecodeThreshold,
      ),
      _loadSubtypeDetailsIntoMap(
        failureType: failureType,
        dao: cardioExerciseDao,
        exerciseIdColumn: CardioExerciseColumns.exerciseId,
        exerciseIds: cardioIds,
        detailsMap: detailsMap,
      ),
    ).wait;
    if (strengthResult.isErr()) return err(strengthResult.error);
    if (cardioResult.isErr()) return err(cardioResult.error);
  } else {
    final strengthResult = await _loadSubtypeDetailsIntoMap(
      failureType: failureType,
      dao: strengthExerciseDao,
      exerciseIdColumn: StrengthExerciseColumns.exerciseId,
      exerciseIds: strengthIds,
      detailsMap: detailsMap,
      trx: trx,
      isolateDecodeThreshold: isolateDecodeThreshold,
    );
    if (strengthResult.isErr()) return err(strengthResult.error);

    final cardioResult = await _loadSubtypeDetailsIntoMap(
      failureType: failureType,
      dao: cardioExerciseDao,
      exerciseIdColumn: CardioExerciseColumns.exerciseId,
      exerciseIds: cardioIds,
      detailsMap: detailsMap,
      trx: trx,
    );
    if (cardioResult.isErr()) return err(cardioResult.error);
  }

  for (final exercise in exerciseList) {
    final int exerciseId = exercise.id!;
    final ExerciseDetails? details = detailsMap[exerciseId];
    if (details == null || details.type != exercise.type) {
      _logger.severe(
        'Missing or mismatched subtype details row for exercise id: $exerciseId (type: ${exercise.type.value})',
      );
      return err(
        ServiceError(
          type: failureType,
          description: 'Failed to load exercise details',
        ),
      );
    }
  }

  return ok(detailsMap);
}

/// Hydrates an ordered list of [Exercise] rows into [ExerciseDto] instances.
Future<Result<List<ExerciseDto>, ServiceError<E>>>
hydrateExerciseDtos<E extends ErrorTypes>({
  required E failureType,
  required List<Exercise> exercises,
  required Dao<StrengthExercise> strengthExerciseDao,
  required Dao<CardioExercise> cardioExerciseDao,
  Transaction? trx,
  int? isolateDecodeThreshold,
}) async {
  final detailsResult = await loadExerciseDetailsMap(
    failureType: failureType,
    exercises: exercises,
    strengthExerciseDao: strengthExerciseDao,
    cardioExerciseDao: cardioExerciseDao,
    trx: trx,
    isolateDecodeThreshold: isolateDecodeThreshold,
  );
  if (detailsResult.isErr()) return err(detailsResult.error);
  final detailsMap = detailsResult.value;
  return ok(
    exercises
        .map(
          (exercise) => ExerciseDto.fromModel(
            exercise,
            details: detailsMap[exercise.id!]!,
          ),
        )
        .toList(),
  );
}

/// Hydrates [Exercise] rows into a map of `exercise.id -> ExerciseDto`.
Future<Result<Map<int, ExerciseDto>, ServiceError<E>>>
hydrateExerciseDtoMap<E extends ErrorTypes>({
  required E failureType,
  required Iterable<Exercise> exercises,
  required Dao<StrengthExercise> strengthExerciseDao,
  required Dao<CardioExercise> cardioExerciseDao,
  Transaction? trx,
}) async {
  final List<Exercise> exerciseList = exercises is List<Exercise>
      ? exercises
      : exercises.toList(growable: false);
  final detailsResult = await loadExerciseDetailsMap(
    failureType: failureType,
    exercises: exerciseList,
    strengthExerciseDao: strengthExerciseDao,
    cardioExerciseDao: cardioExerciseDao,
    trx: trx,
  );
  if (detailsResult.isErr()) return err(detailsResult.error);
  final detailsMap = detailsResult.value;
  return ok({
    for (final exercise in exerciseList)
      exercise.id!: ExerciseDto.fromModel(
        exercise,
        details: detailsMap[exercise.id!]!,
      ),
  });
}
