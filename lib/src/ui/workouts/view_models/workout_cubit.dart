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

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../data/repositories/workouts/inputs/complex_set_input.dart';
import '../../../data/repositories/workouts/inputs/standard_set_input.dart';
import '../../../data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import '../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import '../../../data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import '../../../data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import '../../../data/repositories/workouts/workout_repository.dart';
import '../../../data/services/common.dart';
import '../../../data/utils/enums.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../core/view_models/favorite_request_serializer.dart';
import '../../core/view_models/states/common_state.dart';
import './states/workout_state.dart';

class WorkoutCubit extends Cubit<WorkoutState> with FavoriteRequestSerializer {
  final WorkoutRepository _workoutService;

  final Logger _logger = Logger('WorkoutCubit');

  WorkoutCubit({required WorkoutRepository workoutRepository})
    : _workoutService = workoutRepository,
      super(WorkoutState.initial());

  Future<String?> savePictureBytes(
    Uint8List bytes, {
    required String prefix,
  }) async {
    final result = await _workoutService.savePictureBytes(
      bytes,
      prefix: prefix,
    );
    if (result.isErr()) {
      _logger.warning(
        'savePictureBytes failed for prefix=$prefix: ${result.error.description}',
      );
      return null;
    }
    return result.value;
  }

  Future<void> deletePictureIfUnreferenced(String? uri) async {
    if (uri == null || uri.trim().isEmpty) return;
    final result = await _workoutService.deletePictureIfUnreferenced(uri);
    if (result.isErr()) {
      _logger.warning(
        'deletePictureIfUnreferenced failed for uri=$uri: ${result.error.description}',
      );
    }
  }

  /// Refreshes workouts after a starter pack install or update while
  /// preserving active type, search, and filter state.
  Future<void> refreshAfterSeedInstall() async {
    if (isClosed) return;
    final pagination = state.pendingWorkoutsQuery ?? state.pagination;
    await getWorkouts(
      name: pagination.name,
      difficulty: pagination.difficulty,
      muscleGroup: pagination.muscleGroup,
      limit: pagination.limit,
      offset: 0,
      isFavorite: pagination.isFavorite,
      createdBy: pagination.createdBy,
      type: pagination.type,
    );
  }

  Future<void> getWorkouts({
    String? name,
    Difficulty? difficulty,
    MuscleGroup? muscleGroup,
    int? limit,
    int? offset,
    bool isFavorite = false,
    CreatedBy? createdBy,
    ExerciseType type = ExerciseType.strength,
  }) => _loadWorkouts(
    WorkoutPagination(
      name: name ?? '',
      difficulty: difficulty,
      muscleGroup: type == ExerciseType.cardio ? null : muscleGroup,
      isFavorite: isFavorite,
      createdBy: createdBy,
      type: type,
      limit: limit ?? state.pagination.limit,
      offset:
          offset ??
          (type != state.pagination.type ? 0 : state.pagination.offset),
      total: 0,
    ),
  );

  Future<void> _loadWorkouts(
    WorkoutPagination query, {
    WorkoutState? afterWrite,
    bool silent = false,
  }) async {
    final refresh = afterWrite != null;
    _logger.info('Getting workouts');
    final requestId = state.workoutsRequestId + 1;
    final limit = refresh ? query.offset + query.limit : query.limit;
    final offset = refresh ? 0 : query.offset;
    final loadKind = (!refresh && offset > 0)
        ? ListLoadKind.append
        : ListLoadKind.replace;
    emit(
      (afterWrite ?? state).copyWith(
        workoutsRequestId: requestId,
        pendingWorkoutsQuery: Nullable(query),
        pendingWorkoutsLoadKind: Nullable(loadKind),
        activeWorkoutsQuery: Nullable(query),
        error: silent ? null : const Nullable(null),
      ),
    );

    final result = await _workoutService.getWorkouts(
      name: query.name,
      difficulty: query.difficulty,
      muscleGroup: query.muscleGroup,
      isFavorite: query.isFavorite,
      createdBy: query.createdBy,
      type: query.type,
      limit: limit,
      offset: offset,
    );
    if (isClosed || requestId != state.workoutsRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get workouts", error);
      if (silent) {
        emit(
          state.copyWith(
            pendingWorkoutsQuery: const Nullable(null),
            pendingWorkoutsLoadKind: const Nullable(null),
          ),
        );
        return;
      }

      switch (error.type) {
        case OperationErrorTypes.invalidInput:
        case OperationErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to get workouts",
                ),
              ),
              pendingWorkoutsQuery: const Nullable(null),
              pendingWorkoutsLoadKind: const Nullable(null),
              workouts: refresh ? const [] : null,
              pagination: refresh
                  ? state.pagination.copyWith(total: 0, offset: 0)
                  : null,
            ),
          );
          return;
      }
    }

    final page = result.value;
    emit(
      state.copyWith(
        workouts: offset > 0 ? [...state.workouts, ...page.data] : page.data,
        pagination: query.copyWith(offset: page.offset, total: page.total),
        pendingWorkoutsQuery: const Nullable(null),
        pendingWorkoutsLoadKind: const Nullable(null),
        error: silent ? null : const Nullable(null),
      ),
    );
  }

  Future<void> _refreshWorkouts(
    WorkoutState afterWrite, {
    bool silent = false,
  }) {
    // A write can shift page boundaries. Reload the prefix for the latest query.
    final query =
        state.pendingWorkoutsQuery ??
        state.pagination.copyWith(
          offset: max(0, state.workouts.length - state.pagination.limit),
        );
    return _loadWorkouts(query, afterWrite: afterWrite, silent: silent);
  }

  Future<void> createWorkout(WorkoutInput input) async {
    _logger.info('Creating workout');
    emit(state.copyWith(isLoading: true));

    final result = await _workoutService.createWorkout(input);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to create workout", error);

      switch (error.type) {
        case OperationErrorTypes.invalidInput:
        case OperationErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to create workout",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info("Workout created successfully");
    final workout = result.value;
    if (isClosed) return;
    await _refreshWorkouts(
      state.copyWith(
        selectedWorkout: Nullable(workout),
        selectedWorkoutRequestId: state.selectedWorkoutRequestId + 1,
        isLoading: false,
        targetRefreshFailed: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> getWorkout(
    int id, {
    int? version,
    int? targetsAsOf,
    bool refresh = false,
  }) => _getWorkout(
    id,
    version: version,
    targetsAsOf: targetsAsOf,
    refresh: refresh,
  );

  void cancelSelectedWorkoutRequest(int requestId) {
    if (state.selectedWorkoutRequestId != requestId) return;
    emit(
      state.copyWith(selectedWorkoutRequestId: requestId + 1, isLoading: false),
    );
  }

  Future<void> _getWorkout(
    int id, {
    int? version,
    int? targetsAsOf,
    bool refresh = false,
    bool clearTargetHistory = false,
  }) async {
    _logger.info('Getting workout with id $id');
    final int requestId = state.selectedWorkoutRequestId + 1;
    final bool shouldClearHistory =
        clearTargetHistory ||
        (state.selectedWorkout != null && state.selectedWorkout!.id != id);
    if (!refresh) {
      emit(
        shouldClearHistory
            ? state.withClearedTargetHistory(
                isLoading: true,
                selectedWorkoutRequestId: requestId,
              )
            : state.copyWith(
                isLoading: true,
                selectedWorkoutRequestId: requestId,
              ),
      );
    } else if (shouldClearHistory) {
      emit(state.withClearedTargetHistory(selectedWorkoutRequestId: requestId));
    } else {
      emit(state.copyWith(selectedWorkoutRequestId: requestId));
    }

    final result = await _workoutService.getWorkout(
      id,
      version: version,
      targetsAsOf: targetsAsOf,
    );
    if (isClosed || requestId != state.selectedWorkoutRequestId) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get workout", error);

      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to get workout",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info("Workout got successfully");
    emit(
      state.copyWith(
        selectedWorkout: Nullable(result.value),
        isLoading: false,
        targetRefreshFailed: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> updateWorkout(int id, WorkoutInput input) async {
    _logger.info('Updating workout with id $id');
    emit(state.copyWith(isLoading: true));

    final result = await _workoutService.updateWorkout(id, input);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to update workout", error);

      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to update workout",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info("Workout updated successfully");
    final workout = result.value.copyWith(
      sets: Nullable(
        state.selectedWorkout?.id == id
            ? state.selectedWorkout?.sets
            : result.value.sets,
      ),
      cardioSets: Nullable(
        state.selectedWorkout?.id == id
            ? state.selectedWorkout?.cardioSets
            : result.value.cardioSets,
      ),
    );
    if (isClosed) return;
    await _refreshWorkouts(
      state.copyWith(
        selectedWorkout: Nullable(workout),
        selectedWorkoutRequestId: state.selectedWorkoutRequestId + 1,
        isLoading: false,
        targetRefreshFailed: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> updateWorkoutFavorite(int id, bool isFavorite) {
    return serializeFavorite(() async {
      if (isClosed) return;
      _logger.info('Updating workout favorite status with id $id');
      emit(state.copyWith(isLoading: true));

      final result = await _workoutService.updateWorkoutFavorite(
        id,
        isFavorite,
      );
      if (result.isErr()) {
        if (isClosed) return;
        final error = result.error;
        _logger.warning("Failed to update workout favorite status", error);

        switch (error.type) {
          case SingleErrorTypes.invalidInput:
          case SingleErrorTypes.notFound:
            emit(
              state.copyWith(
                error: Nullable(
                  ErrorState(
                    type: error.type.name,
                    description: error.description,
                  ),
                ),
                isLoading: false,
              ),
            );
            return;
          case SingleErrorTypes.operationFailure:
            emit(
              state.copyWith(
                error: Nullable(
                  ErrorState(
                    type: error.type.name,
                    description: "Failed to update workout",
                  ),
                ),
                isLoading: false,
              ),
            );
            return;
        }
      }

      _logger.info("Workout favorite status updated successfully");
      final workout = result.value.copyWith(
        sets: Nullable(
          state.selectedWorkout?.id == id
              ? state.selectedWorkout?.sets
              : result.value.sets,
        ),
        cardioSets: Nullable(
          state.selectedWorkout?.id == id
              ? state.selectedWorkout?.cardioSets
              : result.value.cardioSets,
        ),
      );
      if (isClosed) return;
      await _refreshWorkouts(
        state.copyWith(
          selectedWorkout: state.selectedWorkout?.id == id
              ? Nullable(workout)
              : null,
          selectedWorkoutRequestId: state.selectedWorkout?.id == id
              ? state.selectedWorkoutRequestId + 1
              : null,
          isLoading: false,
          error: const Nullable(null),
        ),
      );
    });
  }

  Future<void> deleteWorkout(int id) async {
    _logger.info("Deleting workout id: $id");
    emit(state.copyWith(isLoading: true));

    final result = await _workoutService.deleteWorkout(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to delete workout", error);

      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to delete workout",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info("Workout deleted successfully");
    if (isClosed) return;
    await _refreshWorkouts(
      state
          .withClearedTargetHistory(
            selectedWorkout: const Nullable(null),
            selectedWorkoutRequestId: state.selectedWorkoutRequestId + 1,
            isLoading: false,
            error: const Nullable(null),
          )
          .copyWith(targetRefreshFailed: false),
    );
  }

  bool _shouldRefreshWorkoutsForDuplicate(WorkoutDto duplicated) {
    if (state.workoutsRequestId == 0) return false;
    final query = state.pendingWorkoutsQuery ?? state.pagination;
    if (query.isFavorite) return false;
    if (query.createdBy == CreatedBy.system) return false;
    final dupType = duplicated.isCardio
        ? ExerciseType.cardio
        : ExerciseType.strength;
    if (query.type != dupType) return false;
    if (query.difficulty != null && query.difficulty != duplicated.difficulty) {
      return false;
    }
    if (query.name.isNotEmpty &&
        !query.name.contains('%') &&
        !query.name.contains('_') &&
        !duplicated.name.toLowerCase().contains(query.name.toLowerCase())) {
      return false;
    }
    if (!duplicated.isCardio &&
        query.muscleGroup != null &&
        !duplicated.muscleGroups.contains(query.muscleGroup)) {
      return false;
    }
    return true;
  }

  Future<DuplicateEntityOutcome<WorkoutDto>> duplicateWorkout(
    int id, {
    String? name,
  }) async {
    _logger.info('Duplicating workout id: $id');
    final result = await _workoutService.duplicateWorkout(
      id,
      name: name,
      hydrateDetails: false,
    );
    if (result.isErr()) {
      _logger.warning('Failed to duplicate workout', result.error);
      return (value: null, errorMessage: result.error.description);
    }

    _logger.info('Workout duplicated successfully');
    if (!isClosed && _shouldRefreshWorkoutsForDuplicate(result.value)) {
      unawaited(_refreshWorkouts(state, silent: true));
    }
    return (value: result.value, errorMessage: null);
  }

  Future<void> refreshWorkoutSets(int workoutId, {int? targetsAsOf}) async {
    _logger.info('Refreshing workout sets for workout $workoutId');

    final int requestId = state.selectedWorkoutRequestId + 1;
    final int? expectedVersion = state.selectedWorkout?.id == workoutId
        ? state.selectedWorkout?.version
        : null;
    emit(state.copyWith(selectedWorkoutRequestId: requestId));

    if (state.selectedWorkout?.id == workoutId &&
        state.selectedWorkout?.isCardio == true) {
      final cardioSets = await _workoutService.getWorkoutCardioSets(
        workoutId,
        version: expectedVersion,
      );
      if (isClosed || requestId != state.selectedWorkoutRequestId) return;
      if (cardioSets.isErr()) {
        final error = cardioSets.error;
        _logger.warning("Failed to get workout cardio sets", error);
        emit(
          state.copyWith(
            error: Nullable(
              ErrorState(type: error.type.name, description: error.description),
            ),
            isLoading: false,
          ),
        );
        return;
      }

      emit(
        state.copyWith(
          selectedWorkout: state.selectedWorkout != null
              ? Nullable(
                  state.selectedWorkout!.copyWith(
                    cardioSets: Nullable(cardioSets.value),
                  ),
                )
              : null,
          error: const Nullable(null),
          isLoading: false,
        ),
      );
      return;
    }

    final sets = await _workoutService.getWorkoutSets(
      workoutId,
      version: expectedVersion,
      targetsAsOf: targetsAsOf,
    );
    if (isClosed || requestId != state.selectedWorkoutRequestId) return;
    if (sets.isErr()) {
      final error = sets.error;
      _logger.warning("Failed to get workout sets", error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return;
    }

    final updatedSets = sets.value;
    emit(
      state.copyWith(
        selectedWorkout: state.selectedWorkout != null
            ? Nullable(
                state.selectedWorkout!.copyWith(sets: Nullable(updatedSets)),
              )
            : null,
        error: const Nullable(null),
        isLoading: false,
      ),
    );
  }

  Future<bool> batchUpsertBasicWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<StandardSetInput> sets,
  }) async {
    _logger.info('Batch updating workout sets for workout $workoutId');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final List<WorkoutSetUpsertInput> setsToUpsert = [];
    for (int i = 0; i < sets.length; i++) {
      final s = sets[i];
      setsToUpsert.add(
        WorkoutSetUpsertInput(
          id: s.id,
          setType: WorkoutSetType.standard,
          minSets: s.minSets,
          maxSets: s.maxSets >= s.minSets ? s.maxSets : null,
          recommendedRestSecs: s.recommendedRestSecs,
          maxRestSecs: s.maxRestSecs > s.recommendedRestSecs
              ? s.maxRestSecs
              : null,
          position: i + 1,
          exercises: [
            WorkoutSetExerciseUpsertInput(
              id: s.setExerciseId,
              position: 1,
              exerciseId: s.exerciseId,
              minReps: s.minReps,
              maxReps: s.toMaxReps
                  ? null
                  : (s.maxReps >= s.minReps ? s.maxReps : null),
              toMaxReps: s.toMaxReps,
              targets: s.targets,
            ),
          ],
        ),
      );
    }

    final result = await _workoutService.batchUpsertWorkoutSets(
      creation: creation,
      workoutId: workoutId,
      inputs: setsToUpsert,
    );
    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to batch upsert workout sets", error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    await _getWorkout(result.value, refresh: true, clearTargetHistory: true);
    if (!isClosed) {
      await _refreshWorkouts(state, silent: true);
    }
    return true;
  }

  Future<bool> batchUpsertComplexWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<ComplexSetInput> sets,
  }) async {
    _logger.info('Batch updating complex workout sets for workout $workoutId');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    if (sets.isEmpty) {
      emit(state.copyWith(isLoading: false));
      return false;
    }

    final List<WorkoutSetUpsertInput> setsToUpsert = [];
    for (int i = 0; i < sets.length; i++) {
      final s = sets[i];
      final exercises = s.exercises.map((exercise) {
        return WorkoutSetExerciseUpsertInput(
          id: exercise.id,
          exerciseId: exercise.exerciseId,
          position: exercise.position,
          minReps: exercise.minReps,
          maxReps: exercise.toMaxReps
              ? null
              : (exercise.maxReps != null &&
                        exercise.maxReps! >= exercise.minReps
                    ? exercise.maxReps
                    : null),
          toMaxReps: exercise.toMaxReps,
          difficulty: exercise.difficulty,
          alternativeExerciseIds: exercise.alternativeExerciseIds.isEmpty
              ? null
              : exercise.alternativeExerciseIds.toList(),
          targets: exercise.targets,
          replacePrimaryTargetsOnly: exercise.replacePrimaryTargetsOnly,
        );
      }).toList();

      setsToUpsert.add(
        WorkoutSetUpsertInput(
          id: s.id,
          setType: s.setType,
          minSets: s.minSets,
          maxSets: s.maxSets != null && s.maxSets! >= s.minSets
              ? s.maxSets
              : null,
          recommendedRestSecs: s.recommendedRestSecs,
          maxRestSecs:
              s.maxRestSecs != null && s.maxRestSecs! > s.recommendedRestSecs
              ? s.maxRestSecs
              : null,
          position: s.position,
          exercises: exercises,
        ),
      );
    }

    final result = await _workoutService.batchUpsertWorkoutSets(
      creation: creation,
      workoutId: workoutId,
      inputs: setsToUpsert,
    );
    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to batch upsert complex workout sets", error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    await _getWorkout(result.value, refresh: true, clearTargetHistory: true);
    if (!isClosed) {
      await _refreshWorkouts(state, silent: true);
    }
    return true;
  }

  Future<bool> batchUpsertCardioWorkoutSets({
    WorkoutInput? creation,
    required int workoutId,
    required List<WorkoutCardioSetUpsertInput> sets,
  }) async {
    _logger.info('Batch updating cardio workout sets for workout $workoutId');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _workoutService.batchUpsertCardioWorkoutSets(
      creation: creation,
      workoutId: workoutId,
      inputs: sets,
    );
    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to batch upsert cardio workout sets", error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return false;
    }

    final updatedWorkout = result.value;
    final hasCachedListItem = state.workouts.any((w) => w.id == workoutId);
    final updatedWorkouts = hasCachedListItem
        ? state.workouts
              .map(
                (w) => w.id == workoutId
                    ? updatedWorkout.copyWith(
                        sets: const Nullable(null),
                        cardioSets: const Nullable(null),
                      )
                    : w,
              )
              .toList()
        : null;

    final nextState = state.copyWith(
      selectedWorkout: Nullable(updatedWorkout),
      targetRefreshFailed: false,
      selectedWorkoutRequestId: state.selectedWorkoutRequestId + 1,
      workouts: updatedWorkouts,
      isLoading: false,
      error: const Nullable(null),
    );
    if (workoutId == 0 || creation != null) {
      await _refreshWorkouts(nextState, silent: true);
    } else {
      emit(nextState);
    }
    return true;
  }

  Future<void> getSelectionWorkouts({
    ExerciseType? type = ExerciseType.strength,
    MuscleGroup? muscleGroup,
    String name = "",
    bool isFavorite = false,
  }) async {
    final requestId = state.selectionWorkoutsRequestId + 1;
    emit(
      state.copyWith(
        selectionWorkoutsRequestId: requestId,
        isSelectionLoading: true,
        error: const Nullable(null),
      ),
    );

    final result = await _workoutService.getAllWorkouts(
      type: type,
      muscleGroup: type == ExerciseType.cardio ? null : muscleGroup,
      name: name,
      isFavorite: isFavorite,
    );
    if (isClosed || requestId != state.selectionWorkoutsRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get selection workouts", error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isSelectionLoading: false,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        workoutSelection: result.value,
        lastCompletedSelectionRequestId: requestId,
        error: const Nullable(null),
        isSelectionLoading: false,
      ),
    );
  }

  Future<void> getWorkoutSetExerciseTargetHistory({
    required int workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
    int limit = kDefaultLimit,
    int offset = kDefaultOffset,
  }) async {
    _logger.info(
      'Getting target history for workout set exercise $workoutSetExerciseId',
    );
    final int requestId = state.targetHistoryRequestId + 1;
    final previousQuery = state.targetHistoryQuery;
    final bool sameScope =
        previousQuery?.workoutSetExerciseId == workoutSetExerciseId;
    final historyQuery = WorkoutTargetHistoryQuery(
      workoutSetExerciseId: workoutSetExerciseId,
      exerciseId: exerciseId,
      filterBySetNumber: setNumber != null,
      setNumber: setNumber?.value,
      limit: limit,
      offset: offset,
      total: sameScope ? previousQuery!.total : 0,
    );
    emit(
      state.copyWith(
        targetHistoryRequestId: requestId,
        targetHistoryQuery: Nullable(historyQuery),
        targetHistory: sameScope ? null : const [],
        isLoadingTargetHistory: true,
        targetHistoryError: const Nullable(null),
        error: const Nullable(null),
      ),
    );

    final result = await _workoutService.getWorkoutSetExerciseTargetHistory(
      workoutSetExerciseId: workoutSetExerciseId,
      exerciseId: exerciseId,
      setNumber: setNumber,
      limit: limit,
      offset: offset,
    );
    if (isClosed || requestId != state.targetHistoryRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to get target history', error);
      final errorState = ErrorState(
        type: error.type.name,
        description: error.description,
      );
      emit(
        state.copyWith(
          isLoadingTargetHistory: false,
          targetHistoryError: Nullable(errorState),
          error: Nullable(errorState),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        targetHistory: result.value.data,
        targetHistoryQuery: Nullable(
          historyQuery.copyWith(total: result.value.total),
        ),
        isLoadingTargetHistory: false,
        targetHistoryError: const Nullable(null),
        error: const Nullable(null),
      ),
    );
  }

  void clearTargetHistory() {
    emit(state.withClearedTargetHistory());
  }

  Future<bool> upsertWorkoutTargets({
    required int workoutId,
    required List<WorkoutSetExerciseTargetUpsertInput> targets,
  }) {
    _logger.info('Upserting ${targets.length} targets for workout $workoutId');
    return _mutateWorkoutTargets(
      workoutId: workoutId,
      failureLogMessage: 'Failed to upsert workout targets',
      operation: () => _workoutService.upsertWorkoutTargets(
        workoutId: workoutId,
        targets: targets,
      ),
      shouldRefreshHistory: (loadedSetExerciseId, _) =>
          targets.any((t) => t.workoutSetExerciseId == loadedSetExerciseId),
    );
  }

  Future<bool> deleteWorkoutTarget({
    required int workoutId,
    required int targetId,
  }) {
    _logger.info('Deleting workout target $targetId for workout $workoutId');
    final bool wasInLoadedHistory =
        state.targetHistorySetExerciseId != null &&
        state.targetHistory.any((t) => t.id == targetId);
    return _mutateWorkoutTargets(
      workoutId: workoutId,
      failureLogMessage: 'Failed to delete workout target',
      operation: () => _workoutService.deleteWorkoutTarget(
        workoutId: workoutId,
        targetId: targetId,
      ),
      shouldRefreshHistory: (_, wasLoadingHistory) =>
          wasInLoadedHistory || wasLoadingHistory,
    );
  }

  Future<bool> _mutateWorkoutTargets({
    required int workoutId,
    required String failureLogMessage,
    required Future<Result<Object?, ServiceError<SingleErrorTypes>>> Function()
    operation,
    required bool Function(int loadedSetExerciseId, bool wasLoadingHistory)
    shouldRefreshHistory,
  }) async {
    if (state.isSavingTargets) return false;
    final int? loadedSetExerciseId = state.targetHistorySetExerciseId;
    final bool wasLoadingHistory = state.isLoadingTargetHistory;
    final selectedBefore = state.selectedWorkout;
    final int? expectedVersion =
        (selectedBefore != null && selectedBefore.id == workoutId)
        ? selectedBefore.version
        : null;
    final bool selectedHadSets = selectedBefore?.sets != null;
    final int preMutationRequestId = state.selectedWorkoutRequestId;
    emit(state.copyWith(isSavingTargets: true, error: const Nullable(null)));

    final result = await operation();
    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning(failureLogMessage, error);
      emit(
        state.copyWith(
          isSavingTargets: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return false;
    }

    Map<int, List<WorkoutSetExerciseTargetDto>>? refreshedActiveBySetEx;
    WorkoutDto? loadedWorkout;
    ErrorState? activeRefreshError;

    final bool canRefreshSelected =
        expectedVersion != null &&
        state.selectedWorkoutRequestId == preMutationRequestId &&
        state.selectedWorkout?.id == workoutId &&
        state.selectedWorkout?.version == expectedVersion;

    if (canRefreshSelected) {
      if (selectedHadSets) {
        final activeResult = await _workoutService.getActiveWorkoutTargets(
          workoutId: workoutId,
          version: expectedVersion,
        );
        if (isClosed) return false;
        if (activeResult.isOk()) {
          refreshedActiveBySetEx = activeResult.value;
        } else {
          _logger.warning(
            'Failed to refresh active workout targets after target mutation',
            activeResult.error,
          );
          activeRefreshError = ErrorState(
            type: activeResult.error.type.name,
            description: activeResult.error.description,
          );
        }
      } else {
        final workoutResult = await _workoutService.getWorkout(workoutId);
        if (isClosed) return false;
        if (workoutResult.isOk()) {
          loadedWorkout = workoutResult.value;
        } else {
          _logger.warning(
            'Failed to refresh workout after target mutation',
            workoutResult.error,
          );
          activeRefreshError = ErrorState(
            type: workoutResult.error.type.name,
            description: workoutResult.error.description,
          );
        }
      }
    }

    List<WorkoutSetExerciseTargetDto>? refreshedHistory;
    WorkoutTargetHistoryQuery? refreshedHistoryQuery;
    int? refreshedHistoryRequestId;
    ErrorState? historyRefreshError;
    final historyQuery = state.targetHistoryQuery;
    final int historyRequestId = state.targetHistoryRequestId;
    if (loadedSetExerciseId != null &&
        historyQuery != null &&
        historyQuery.workoutSetExerciseId == loadedSetExerciseId &&
        shouldRefreshHistory(loadedSetExerciseId, wasLoadingHistory)) {
      var historyResult = await _workoutService
          .getWorkoutSetExerciseTargetHistory(
            workoutSetExerciseId: loadedSetExerciseId,
            exerciseId: historyQuery.exerciseId,
            setNumber: historyQuery.setNumberFilter,
            limit: historyQuery.limit,
            offset: historyQuery.offset,
          );
      if (isClosed) return false;

      if (state.targetHistoryQuery == historyQuery &&
          state.targetHistoryRequestId == historyRequestId) {
        if (historyResult.isErr()) {
          _logger.warning(
            'Failed to refresh target history after target mutation',
            historyResult.error,
          );
          historyRefreshError = ErrorState(
            type: historyResult.error.type.name,
            description: historyResult.error.description,
          );
        } else {
          int resolvedOffset = historyQuery.offset;
          if (historyResult.value.data.isEmpty &&
              historyResult.value.total > 0 &&
              historyQuery.offset >= historyResult.value.total) {
            resolvedOffset =
                ((historyResult.value.total - 1) ~/ historyQuery.limit) *
                historyQuery.limit;
            historyResult = await _workoutService
                .getWorkoutSetExerciseTargetHistory(
                  workoutSetExerciseId: loadedSetExerciseId,
                  exerciseId: historyQuery.exerciseId,
                  setNumber: historyQuery.setNumberFilter,
                  limit: historyQuery.limit,
                  offset: resolvedOffset,
                );
            if (isClosed) return false;
          }

          if (state.targetHistoryQuery == historyQuery &&
              state.targetHistoryRequestId == historyRequestId) {
            if (historyResult.isErr()) {
              _logger.warning(
                'Failed to refresh target history fallback page after target mutation',
                historyResult.error,
              );
              historyRefreshError = ErrorState(
                type: historyResult.error.type.name,
                description: historyResult.error.description,
              );
            } else {
              refreshedHistory = historyResult.value.data;
              refreshedHistoryQuery = historyQuery.copyWith(
                offset: resolvedOffset,
                total: historyResult.value.total,
              );
              refreshedHistoryRequestId = historyRequestId + 1;
            }
          }
        }
      }
    }

    WorkoutDto? updatedSelectedWorkout;
    final currentSelected = state.selectedWorkout;
    if (refreshedActiveBySetEx != null &&
        currentSelected != null &&
        currentSelected.id == workoutId &&
        currentSelected.version == expectedVersion &&
        state.selectedWorkoutRequestId == preMutationRequestId &&
        currentSelected.sets != null) {
      updatedSelectedWorkout = currentSelected.copyWith(
        sets: Nullable(
          currentSelected.sets!.map((s) {
            final exercises = s.exercises;
            if (exercises == null) return s;
            return s.copyWith(
              exercises: Nullable(
                exercises.map((se) {
                  final updated = refreshedActiveBySetEx![se.id];
                  return se.copyWith(
                    targets: Nullable(
                      updated == null || updated.isEmpty ? null : updated,
                    ),
                  );
                }).toList(),
              ),
            );
          }).toList(),
        ),
      );
    } else if (loadedWorkout != null &&
        currentSelected != null &&
        currentSelected.id == workoutId &&
        currentSelected.version == loadedWorkout.version &&
        state.selectedWorkoutRequestId == preMutationRequestId &&
        currentSelected.sets == null) {
      updatedSelectedWorkout = currentSelected.copyWith(
        sets: Nullable(loadedWorkout.sets),
      );
    }

    final ErrorState? refreshError = activeRefreshError ?? historyRefreshError;
    emit(
      state.copyWith(
        selectedWorkout: updatedSelectedWorkout != null
            ? Nullable(updatedSelectedWorkout)
            : null,
        targetHistoryRequestId: refreshedHistoryRequestId,
        targetHistoryQuery: refreshedHistoryQuery != null
            ? Nullable(refreshedHistoryQuery)
            : null,
        targetHistory: refreshedHistory,
        isLoadingTargetHistory:
            (refreshedHistory != null || historyRefreshError != null)
            ? false
            : null,
        targetHistoryError: historyRefreshError != null
            ? Nullable(historyRefreshError)
            : (refreshedHistory != null ? const Nullable(null) : null),
        targetRefreshFailed: activeRefreshError != null,
        isSavingTargets: false,
        error: refreshError != null
            ? Nullable(refreshError)
            : const Nullable(null),
      ),
    );
    return refreshError == null;
  }
}
