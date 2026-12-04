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
import '../../models/sqlite/exercise_model.dart';
import '../../models/sqlite/strength_exercise_model.dart';
import '../../services/sqlite/dao.dart';
import '../../utils/enums.dart';
import '../../utils/exercise_details.dart';
import '../core/repository_helpers.dart';
import 'dtos/exercise_dto.dart';

final _logger = Logger('ExerciseDetailsLoader');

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
        final rows = await strengthExerciseDao.selectMany(
          where: StrengthExerciseColumns.exerciseId.equal,
          whereArgs: [exerciseId],
          limit: 1,
          trx: trx,
        );
        if (rows.isEmpty) {
          _logger.severe(
            'Missing strength_exercises row for exercise id: $exerciseId',
          );
          return err(
            ServiceError(
              type: failureType,
              description: 'Failed to load exercise details',
            ),
          );
        }
        return ok(rows.first.toDetails());
      case ExerciseType.cardio:
        final rows = await cardioExerciseDao.selectMany(
          where: CardioExerciseColumns.exerciseId.equal,
          whereArgs: [exerciseId],
          limit: 1,
          trx: trx,
        );
        if (rows.isEmpty) {
          _logger.severe(
            'Missing cardio_exercises row for exercise id: $exerciseId',
          );
          return err(
            ServiceError(
              type: failureType,
              description: 'Failed to load exercise details',
            ),
          );
        }
        return ok(rows.first.toDetails());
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
}) async {
  final List<Exercise> exerciseList = exercises.toList();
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
  if (strengthIds.isNotEmpty) {
    final strengthResult = await selectManyInChunks(
      failureType: failureType,
      dao: strengthExerciseDao,
      column: StrengthExerciseColumns.exerciseId,
      values: strengthIds,
      trx: trx,
    );
    if (strengthResult.isErr()) return err(strengthResult.error);
    for (final row in strengthResult.value) {
      detailsMap[row.exerciseId] = row.toDetails();
    }
  }

  if (cardioIds.isNotEmpty) {
    final cardioResult = await selectManyInChunks(
      failureType: failureType,
      dao: cardioExerciseDao,
      column: CardioExerciseColumns.exerciseId,
      values: cardioIds,
      trx: trx,
    );
    if (cardioResult.isErr()) return err(cardioResult.error);
    for (final row in cardioResult.value) {
      detailsMap[row.exerciseId] = row.toDetails();
    }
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
}) async {
  final detailsResult = await loadExerciseDetailsMap(
    failureType: failureType,
    exercises: exercises,
    strengthExerciseDao: strengthExerciseDao,
    cardioExerciseDao: cardioExerciseDao,
    trx: trx,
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
  final List<Exercise> exerciseList = exercises.toList();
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
