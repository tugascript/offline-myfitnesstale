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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/workouts/dtos/workout_record_dto.dart';
import '../../../data/repositories/workouts/inputs/workout_record_batch_input.dart';
import '../../../data/repositories/workouts/workout_record_repository.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/states/common_state.dart';
import './states/workout_record_state.dart';

class WorkoutRecordCubit extends Cubit<WorkoutRecordState> {
  final WorkoutRecordRepository _workoutRecordService;

  WorkoutRecordCubit({required WorkoutRecordRepository workoutRecordRepository})
    : _workoutRecordService = workoutRecordRepository,
      super(WorkoutRecordState.initial());

  final Logger _logger = Logger('WorkoutRecordCubit');
  int _latestRecordRequestId = 0;
  bool _hasRequestedRecordsRange = false;

  bool get hasRequestedRecordsRange => _hasRequestedRecordsRange;

  Future<void> getWorkoutRecords({
    int? workoutId,
    (DateTime, DateTime)? dateRange,
    bool? skipSkipped,
    int? limit,
    int? offset,
  }) async {
    _logger.info('Getting workout records');
    _hasRequestedRecordsRange = true;
    final requestId = state.recordsRequestId + 1;
    final isLoadMore = (offset ?? state.pagination.offset) > 0;
    final resolvedSkipSkipped = skipSkipped ?? state.pagination.skipSkipped;
    final previousRecordsError = state.recordsError;
    emit(
      state.copyWith(
        recordsRequestId: requestId,
        workoutRecords: !isLoadMore ? const [] : null,
        pagination: !isLoadMore
            ? state.pagination.copyWith(
                workoutId: Nullable(workoutId),
                dateRange: Nullable(dateRange),
                skipSkipped: resolvedSkipSkipped,
                offset: 0,
                total: 0,
              )
            : null,
        isLoadingRecords: true,
        recordsError: const Nullable(null),
        error:
            previousRecordsError != null && state.error == previousRecordsError
            ? const Nullable(null)
            : null,
      ),
    );

    final result = await _workoutRecordService.getWorkoutRecords(
      workoutId: workoutId,
      dateRange: dateRange,
      skipSkipped: resolvedSkipSkipped,
      limit: limit ?? state.pagination.limit,
      offset: offset ?? state.pagination.offset,
    );
    if (isClosed || requestId != state.recordsRequestId) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get workout records", error);

      final ErrorState errorState;
      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          errorState = ErrorState(
            type: error.type.name,
            description: error.description,
          );
          break;
        case SingleErrorTypes.operationFailure:
          errorState = ErrorState(
            type: error.type.name,
            description: "Failed to get workout records",
          );
          break;
      }
      emit(
        state.copyWith(
          workoutRecords: !isLoadMore ? const [] : null,
          error: Nullable(errorState),
          recordsError: Nullable(errorState),
          isLoadingRecords: false,
        ),
      );
      return;
    }

    _logger.info('Workout records: ${result.value.data}');
    final paginatedData = result.value;
    final workoutRecords = paginatedData.data;
    emit(
      state.copyWith(
        workoutRecords: isLoadMore
            ? [...state.workoutRecords, ...workoutRecords]
            : workoutRecords,
        pagination: state.pagination.copyWith(
          workoutId: Nullable(workoutId),
          dateRange: Nullable(dateRange),
          skipSkipped: resolvedSkipSkipped,
          total: paginatedData.total,
          limit: paginatedData.limit,
          offset: paginatedData.offset,
        ),
        isLoadingRecords: false,
        recordsError: const Nullable(null),
        error:
            previousRecordsError != null && state.error == previousRecordsError
            ? const Nullable(null)
            : null,
      ),
    );
  }

  Future<void> getLatestWorkoutRecord({
    int? workoutId,
    bool skipSkipped = false,
  }) async {
    _logger.info('Getting latest workout record for workout $workoutId');
    final requestId = ++_latestRecordRequestId;
    final previousLatestError = state.latestError;
    emit(
      state.copyWith(
        isLoadingLatest: true,
        latestError: const Nullable(null),
        error: previousLatestError != null && state.error == previousLatestError
            ? const Nullable(null)
            : null,
      ),
    );

    final result = await _workoutRecordService.getLatestWorkoutRecord(
      workoutId: workoutId,
      skipSkipped: skipSkipped,
    );
    if (isClosed || requestId != _latestRecordRequestId) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get latest workout record", error);
      switch (error.type) {
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              latestWorkoutRecord: const Nullable(null),
              latestError: const Nullable(null),
              isLoadingLatest: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          final errorState = ErrorState(
            type: error.type.name,
            description: "Failed to get latest workout record",
          );
          emit(
            state.copyWith(
              error: Nullable(errorState),
              latestError: Nullable(errorState),
              latestWorkoutRecord: const Nullable(null),
              isLoadingLatest: false,
            ),
          );
          return;
      }
    }

    _logger.info(
      'Latest workout record for workout $workoutId successfully found',
    );
    emit(
      state.copyWith(
        latestWorkoutRecord: Nullable(result.value),
        latestError: const Nullable(null),
        isLoadingLatest: false,
      ),
    );
  }

  Future<void> getWorkoutRecord(int id) async {
    _logger.info('Getting workout record $id');
    emit(state.copyWith(isLoading: true));

    final result = await _workoutRecordService.getWorkoutRecord(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get workout record", error);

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
                  description: "Failed to get workout record",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info('Workout record with id $id successfully found');
    emit(
      state.copyWith(
        selectedWorkoutRecord: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> deleteWorkoutRecord(int id) async {
    _logger.info('Deleting workout record $id');
    emit(state.copyWith(isLoading: true));

    final result = await _workoutRecordService.deleteWorkoutRecord(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to delete workout record", error);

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
                  description: "Failed to delete workout record",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info('Workout record with id $id successfully deleted');
    emit(
      state.copyWith(
        workoutRecords: state.workoutRecords.where((w) => w.id != id).toList(),
        pagination: state.pagination.copyWith(
          total: state.pagination.total - 1,
        ),
        selectedWorkoutRecord: Nullable(
          state.selectedWorkoutRecord?.id == id
              ? null
              : state.selectedWorkoutRecord,
        ),
        latestWorkoutRecord: Nullable(
          state.latestWorkoutRecord?.id == id
              ? null
              : state.latestWorkoutRecord,
        ),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<WorkoutRecordDto?> batchCreateWorkoutRecord(
    WorkoutRecordBatchInput input,
  ) async {
    _logger.info(
      'Batch creating workout record for workout ${input.workoutId}',
    );
    emit(state.copyWith(isLoading: true));

    final result = await _workoutRecordService.batchCreateWorkoutRecord(input);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to batch create workout record", error);

      switch (error.type) {
        case OperationErrorTypes.invalidInput:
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
          return null;
        case OperationErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to batch create workout record",
                ),
              ),
              isLoading: false,
            ),
          );
          return null;
      }
    }

    _logger.info('Workout record successfully batch created');
    emit(
      state.copyWith(
        workoutRecords: [result.value, ...state.workoutRecords],
        pagination: state.pagination.copyWith(
          total: state.pagination.total + 1,
        ),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return result.value;
  }

  Future<void> batchUpdateWorkoutRecord(
    int workoutRecordId,
    WorkoutRecordBatchInput input,
  ) async {
    _logger.info('Batch updating workout record $workoutRecordId');
    emit(state.copyWith(isLoading: true));

    final result = await _workoutRecordService.batchUpdateWorkoutRecord(
      workoutRecordId,
      input,
    );
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to batch update workout record", error);

      switch (error.type) {
        case OperationErrorTypes.invalidInput:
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
        case OperationErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to batch update workout record",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info('Workout record successfully batch updated');
    final updatedRecord = result.value;
    emit(
      state.copyWith(
        workoutRecords: state.workoutRecords
            .map((w) => w.id == updatedRecord.id ? updatedRecord : w)
            .toList(),
        selectedWorkoutRecord: Nullable(
          state.selectedWorkoutRecord?.id == updatedRecord.id
              ? updatedRecord
              : state.selectedWorkoutRecord,
        ),
        latestWorkoutRecord: Nullable(
          state.latestWorkoutRecord?.id == updatedRecord.id
              ? updatedRecord
              : state.latestWorkoutRecord,
        ),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }
}
