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

import '../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../data/repositories/workout_plans/inputs/workout_plan_input.dart';
import '../../../data/repositories/workout_plans/inputs/workout_plan_week_batch_create_input.dart';
import '../../../data/repositories/workout_plans/workout_plan_repository.dart';
import '../../../data/utils/enums.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/favorite_request_serializer.dart';
import '../../core/view_models/states/common_state.dart';
import './states/workout_plan_state.dart';

class WorkoutPlanCubit extends Cubit<WorkoutPlanState>
    with FavoriteRequestSerializer {
  final WorkoutPlanRepository _workoutPlanService;

  WorkoutPlanCubit({required WorkoutPlanRepository workoutPlanRepository})
    : _workoutPlanService = workoutPlanRepository,
      super(WorkoutPlanState.initial());

  Future<String?> savePictureBytes(
    Uint8List bytes, {
    required String prefix,
  }) async {
    final result = await _workoutPlanService.savePictureBytes(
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
    final result = await _workoutPlanService.deletePictureIfUnreferenced(uri);
    if (result.isErr()) {
      _logger.warning(
        'deletePictureIfUnreferenced failed for uri=$uri: ${result.error.description}',
      );
    }
  }

  final Logger _logger = Logger('WorkoutPlanCubit');

  /// Refreshes workout plans after a starter pack install or update while
  /// preserving active search, difficulty, favorite, and creator filters.
  Future<void> refreshAfterSeedInstall() async {
    if (isClosed) return;
    final query = state.pendingWorkoutPlansQuery ?? state.pagination;
    await getWorkoutPlans(
      name: query.name,
      difficulty: query.difficulty,
      isFavorite: query.isFavorite,
      createdBy: query.createdBy,
      limit: query.limit,
      offset: 0,
    );
  }

  Future<void> getWorkoutPlans({
    String? name,
    Difficulty? difficulty,
    bool isFavorite = false,
    CreatedBy? createdBy,
    int? limit,
    int? offset,
  }) => _loadWorkoutPlans(
    WorkoutPlanPagination(
      name: name ?? '',
      difficulty: difficulty,
      isFavorite: isFavorite,
      createdBy: createdBy,
      limit: limit ?? state.pagination.limit,
      offset: offset ?? state.pagination.offset,
      total: 0,
    ),
  );

  Future<void> _loadWorkoutPlans(
    WorkoutPlanPagination query, {
    WorkoutPlanState? afterWrite,
    bool silent = false,
  }) async {
    final refresh = afterWrite != null;
    _logger.info('Getting workout plans');
    final requestId = state.plansRequestId + 1;
    final limit = refresh ? query.offset + query.limit : query.limit;
    final offset = refresh ? 0 : query.offset;
    final loadKind = (!refresh && offset > 0)
        ? ListLoadKind.append
        : ListLoadKind.replace;
    emit(
      (afterWrite ?? state).copyWith(
        plansRequestId: requestId,
        pendingWorkoutPlansQuery: Nullable(query),
        pendingWorkoutPlansLoadKind: Nullable(loadKind),
        activeWorkoutPlansQuery: Nullable(query),
        error: silent ? null : const Nullable(null),
      ),
    );

    final result = await _workoutPlanService.getWorkoutPlans(
      name: query.name,
      difficulty: query.difficulty,
      isFavorite: query.isFavorite,
      createdBy: query.createdBy,
      limit: limit,
      offset: offset,
    );
    if (isClosed || requestId != state.plansRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get workout plans", error);
      if (silent) {
        emit(
          state.copyWith(
            pendingWorkoutPlansQuery: const Nullable(null),
            pendingWorkoutPlansLoadKind: const Nullable(null),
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
                  description: "Failed to get workout plans",
                ),
              ),
              pendingWorkoutPlansQuery: const Nullable(null),
              pendingWorkoutPlansLoadKind: const Nullable(null),
              workoutPlans: refresh ? const [] : null,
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
        workoutPlans: offset > 0
            ? [...state.workoutPlans, ...page.data]
            : page.data,
        pagination: query.copyWith(offset: page.offset, total: page.total),
        pendingWorkoutPlansQuery: const Nullable(null),
        pendingWorkoutPlansLoadKind: const Nullable(null),
        error: silent ? null : const Nullable(null),
      ),
    );
  }

  Future<void> _refreshWorkoutPlans(
    WorkoutPlanState afterWrite, {
    bool silent = false,
  }) {
    // A write can shift page boundaries. Reload the prefix for the latest query.
    final query =
        state.pendingWorkoutPlansQuery ??
        state.pagination.copyWith(
          offset: max(0, state.workoutPlans.length - state.pagination.limit),
        );
    return _loadWorkoutPlans(query, afterWrite: afterWrite, silent: silent);
  }

  Future<void> getWorkoutPlan(int id, {bool isRefresh = false}) async {
    _logger.info('Getting workout plan $id');
    if (!isRefresh) {
      emit(state.copyWith(isLoading: true));
    }

    final result = await _workoutPlanService.getWorkoutPlan(id);
    if (isClosed) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get workout plan $id", error);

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
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info('Workout plan $id retrieved successfully');
    emit(
      state.copyWith(
        selectedWorkoutPlan: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<bool> createWorkoutPlanVersionWithWeeks({
    WorkoutPlanInput? creation,
    required int workoutPlanId,
    required List<WorkoutPlanWeekBatchCreateInput> weeks,
  }) async {
    _logger.info('Creating workout plan version for plan $workoutPlanId');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _workoutPlanService.createWorkoutPlanVersionWithWeeks(
      creation: creation,
      workoutPlanId: workoutPlanId,
      weeks: weeks,
    );

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to create workout plan version", error);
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

    final updatedPlan = result.value;
    if (isClosed) return false;
    await _refreshWorkoutPlans(
      state.copyWith(
        selectedWorkoutPlan: Nullable(updatedPlan),
        isLoading: false,
        error: const Nullable(null),
      ),
      silent: true,
    );
    return true;
  }

  Future<void> createWorkoutPlan(WorkoutPlanInput input) async {
    _logger.info('Creating workout plan');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _workoutPlanService.createWorkoutPlan(input);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to create workout plan", error);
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

    _logger.info('Workout plan created successfully');
    final newPlan = result.value;
    if (isClosed) return;
    await _refreshWorkoutPlans(
      state.copyWith(
        selectedWorkoutPlan: Nullable(newPlan),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> updateWorkoutPlan(int id, WorkoutPlanInput input) async {
    _logger.info('Updating workout plan $id');
    emit(state.copyWith(isLoading: true));

    final result = await _workoutPlanService.updateWorkoutPlan(id, input);

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to update workout plan $id", error);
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

    _logger.info('Workout plan $id updated successfully');
    final updatedPlan = result.value.copyWith(
      weeks: Nullable(
        state.selectedWorkoutPlan?.id == id
            ? state.selectedWorkoutPlan?.weeks
            : result.value.weeks,
      ),
    );
    if (isClosed) return;
    await _refreshWorkoutPlans(
      state.copyWith(
        selectedWorkoutPlan: Nullable(updatedPlan),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> updateWorkoutPlanFavorite(int id, bool isFavorite) {
    return serializeFavorite(() async {
      if (isClosed) return;
      _logger.info('Updating workout plan favorite $id');
      emit(state.copyWith(isLoading: true));

      final result = await _workoutPlanService.updateWorkoutPlanFavorite(
        id,
        isFavorite,
      );

      if (result.isErr()) {
        if (isClosed) return;
        final error = result.error;
        _logger.warning("Failed to update workout plan favorite $id", error);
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

      _logger.info('Workout plan favorite $id updated successfully');
      final updatedPlan = result.value.copyWith(
        weeks: Nullable(
          state.selectedWorkoutPlan?.id == id
              ? state.selectedWorkoutPlan?.weeks
              : result.value.weeks,
        ),
      );
      if (isClosed) return;
      await _refreshWorkoutPlans(
        state.copyWith(
          selectedWorkoutPlan: state.selectedWorkoutPlan?.id == id
              ? Nullable(updatedPlan)
              : null,
          isLoading: false,
          error: const Nullable(null),
        ),
      );
    });
  }

  Future<bool> deleteWorkoutPlan(int id) async {
    _logger.info('Deleting workout plan $id');
    emit(state.copyWith(isLoading: true));

    final result = await _workoutPlanService.deleteWorkoutPlan(id);

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to delete workout plan $id", error);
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

    _logger.info('Workout plan $id deleted successfully');
    if (isClosed) return true;
    await _refreshWorkoutPlans(
      state.copyWith(
        selectedWorkoutPlan: state.selectedWorkoutPlan?.id == id
            ? const Nullable(null)
            : null,
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  bool _shouldRefreshPlansForDuplicate(WorkoutPlanDto duplicated) {
    if (state.plansRequestId == 0) return false;
    final query = state.pendingWorkoutPlansQuery ?? state.pagination;
    if (query.isFavorite) return false;
    if (query.createdBy == CreatedBy.system) return false;
    if (query.difficulty != null && query.difficulty != duplicated.difficulty) {
      return false;
    }
    if (query.name.isNotEmpty &&
        !query.name.contains('%') &&
        !query.name.contains('_') &&
        !duplicated.name.toLowerCase().contains(query.name.toLowerCase())) {
      return false;
    }
    return true;
  }

  Future<DuplicateEntityOutcome<WorkoutPlanDto>> duplicateWorkoutPlan(
    int id, {
    String? name,
  }) async {
    _logger.info('Duplicating workout plan $id');
    final result = await _workoutPlanService.duplicateWorkoutPlan(
      id,
      name: name,
      hydrateDetails: false,
    );
    if (result.isErr()) {
      _logger.warning('Failed to duplicate workout plan $id', result.error);
      return (value: null, errorMessage: result.error.description);
    }

    _logger.info('Workout plan $id duplicated successfully');
    if (!isClosed && _shouldRefreshPlansForDuplicate(result.value)) {
      unawaited(_refreshWorkoutPlans(state, silent: true));
    }
    return (value: result.value, errorMessage: null);
  }
}
