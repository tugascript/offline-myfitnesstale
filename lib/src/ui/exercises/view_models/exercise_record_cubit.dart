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

import '../../../data/repositories/core/inputs/page_request.dart';
import '../../../data/repositories/exercises/dtos/cardio_exercise_record_dto.dart';
import '../../../data/repositories/exercises/dtos/cardio_goal_dto.dart';
import '../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../data/repositories/exercises/dtos/strength_goal_dto.dart';
import '../../../data/repositories/exercises/exercise_record_repository.dart';
import '../../../data/repositories/exercises/inputs/cardio_exercise_record_input.dart';
import '../../../data/repositories/exercises/inputs/cardio_goal_input.dart';
import '../../../data/repositories/exercises/inputs/exercise_record_input.dart';
import '../../../data/repositories/exercises/inputs/strength_goal_input.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/dates.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../../utils/result.dart';
import '../../core/view_models/states/common_state.dart';
import './states/exercise_record_state.dart';

class ExerciseRecordCubit extends Cubit<ExerciseRecordState> {
  final ExerciseRecordRepository _exerciseRecordService;
  final Logger _logger = Logger("ExerciseRecordCubit");

  ({
    int? exerciseId,
    (DateTime start, DateTime end)? dateRange,
    PageRequest? pagination,
  })?
  _activeCardioRecordsScope;
  ({PageRequest? pagination})? _activeRecordsScope;
  int? _activeLatestCardioExerciseId;
  bool _hasActiveLatestCardioScope = false;
  bool _lastRecordsErrorIsLoadMore = false;

  bool get hasUncappedRecordsLimit =>
      _activeRecordsScope != null && _activeRecordsScope!.pagination == null;

  bool get hasRequestedRecordsRange => _activeRecordsScope != null;

  bool get lastRecordsErrorIsLoadMore => _lastRecordsErrorIsLoadMore;

  bool get hasUncappedCardioRecordsLimit =>
      _activeCardioRecordsScope != null &&
      _activeCardioRecordsScope!.pagination == null;

  bool get hasRequestedCardioRecordsRange => _activeCardioRecordsScope != null;

  PageRequest? _resolveRefreshPagination({
    required bool hasScope,
    required PageRequest? scopedPagination,
    required int fallbackLimit,
  }) {
    if (hasScope) return scopedPagination;
    return fallbackLimit > 0 ? PageRequest(limit: fallbackLimit) : null;
  }

  ExerciseRecordCubit({
    required ExerciseRecordRepository exerciseRecordRepository,
  }) : _exerciseRecordService = exerciseRecordRepository,
       super(ExerciseRecordState.initial());

  Future<void> getExerciseRecords({
    PageRequest? pagination = const PageRequest(),
    (DateTime start, DateTime end)? dateRange,
    int? exerciseId,
  }) async {
    _logger.info("Getting exercise records");
    final requestId = state.recordsRequestId + 1;
    final previousRecordsError = state.recordsError;
    final scopeChanged = state.recordPagination.exerciseId != exerciseId;
    final dateRangeChanged = state.recordPagination.dateRange != dateRange;
    final isLoadMore =
        pagination != null &&
        pagination.offset > 0 &&
        !scopeChanged &&
        !dateRangeChanged &&
        !state.isLoadingRecords &&
        state.exerciseRecords.isNotEmpty;
    final effectivePagination = isLoadMore
        ? pagination
        : pagination?.copyWith(offset: 0);
    if (!isLoadMore) {
      _activeRecordsScope = (pagination: effectivePagination);
    }
    emit(
      state.copyWith(
        recordsRequestId: requestId,
        isLoadingRecords: true,
        isLoadingMoreRecords: isLoadMore,
        requestedRecordsExerciseId: Nullable(exerciseId),
        exerciseRecords: !isLoadMore ? const [] : null,
        recordPagination: !isLoadMore
            ? state.recordPagination.copyWith(
                exerciseId: Nullable(exerciseId),
                dateRange: Nullable(dateRange),
                limit: effectivePagination?.limit ?? 0,
                offset: 0,
                total: 0,
              )
            : null,
        recordsError: const Nullable(null),
        error:
            previousRecordsError != null && state.error == previousRecordsError
            ? const Nullable(null)
            : null,
      ),
    );

    final result = await _exerciseRecordService.getExerciseRecords(
      pagination: effectivePagination,
      exerciseId: exerciseId,
      dateRange: dateRange,
    );
    if (isClosed || requestId != state.recordsRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get exercise records", error);
      switch (error.type) {
        case SingleErrorTypes.notFound:
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.operationFailure:
          final errorState = ErrorState(
            type: error.type.name,
            description: "Failed to get exercise records",
          );
          _lastRecordsErrorIsLoadMore = isLoadMore;
          emit(
            state.copyWith(
              exerciseRecords: !isLoadMore ? const [] : null,
              error: Nullable(errorState),
              recordsError: Nullable(errorState),
              isLoadingRecords: false,
              isLoadingMoreRecords: false,
            ),
          );
          return;
      }
    }

    final paginatedData = result.value;
    final exerciseRecords = paginatedData.data;
    final preservedLimit = isLoadMore
        ? (_activeRecordsScope?.pagination?.limit ??
              state.recordPagination.limit)
        : paginatedData.limit;
    emit(
      state.copyWith(
        exerciseRecords: isLoadMore
            ? [...state.exerciseRecords, ...exerciseRecords]
            : exerciseRecords,
        recordPagination: state.recordPagination.copyWith(
          exerciseId: Nullable(exerciseId),
          dateRange: Nullable(dateRange),
          limit: preservedLimit,
          offset: paginatedData.offset,
          total: paginatedData.total,
        ),
        isLoadingRecords: false,
        isLoadingMoreRecords: false,
        error:
            previousRecordsError != null && state.error == previousRecordsError
            ? const Nullable(null)
            : null,
        recordsError: const Nullable(null),
      ),
    );
  }

  Future<ExerciseRecordDto?> fetchLatestExerciseRecord(int exerciseId) async {
    final result = await _exerciseRecordService.getLatestRecord(exerciseId);
    if (isClosed || result.isErr()) return null;
    return result.value;
  }

  Future<void> getLatestExerciseRecord([int? exerciseId]) async {
    _logger.info(
      exerciseId != null
          ? "Getting latest exercise record for exercise $exerciseId"
          : "Getting latest exercise record",
    );
    final requestId = state.latestRequestId + 1;
    final previousLatestError = state.latestError;
    emit(
      state.copyWith(
        latestRequestId: requestId,
        isLoadingLatest: true,
        latestError: const Nullable(null),
        error: previousLatestError != null && state.error == previousLatestError
            ? const Nullable(null)
            : null,
      ),
    );

    final result = await _exerciseRecordService.getLatestRecord(exerciseId);
    if (isClosed || requestId != state.latestRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to fetch latest exercise record", error);
      switch (error.type) {
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              latestExerciseRecord: const Nullable(null),
              latestExerciseId: Nullable(exerciseId),
              isLoadingLatest: false,
              error:
                  previousLatestError != null &&
                      state.error == previousLatestError
                  ? const Nullable(null)
                  : null,
              latestError: const Nullable(null),
            ),
          );
          return;
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.operationFailure:
          final errorState = ErrorState(
            type: error.type.name,
            description: "Failed to get latest exercise record",
          );
          emit(
            state.copyWith(
              latestExerciseRecord: const Nullable(null),
              latestExerciseId: Nullable(exerciseId),
              error: Nullable(errorState),
              latestError: Nullable(errorState),
              isLoadingLatest: false,
            ),
          );
          return;
      }
    }

    emit(
      state.copyWith(
        latestExerciseRecord: Nullable(result.value),
        latestExerciseId: Nullable(exerciseId),
        isLoadingLatest: false,
        error: previousLatestError != null && state.error == previousLatestError
            ? const Nullable(null)
            : null,
        latestError: const Nullable(null),
      ),
    );
  }

  Future<bool> createExerciseRecord(ExerciseRecordInput input) async {
    final initialRecordsRequestId = state.recordsRequestId;
    final initialLatestRequestId = state.latestRequestId;
    emit(state.copyWith(isLoading: true));

    final result = await _exerciseRecordService.createExerciseRecord(input);
    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to create exercise record", error);
      switch (error.type) {
        case SingleErrorTypes.notFound:
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to create exercise record",
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
      }
    }

    final record = result.value;
    await _syncRecordMutationState(
      record,
      initialRecordsRequestId: initialRecordsRequestId,
      initialLatestRequestId: initialLatestRequestId,
    );
    return true;
  }

  bool _isWithinDateRange(
    DateTime recordDate,
    (DateTime start, DateTime end)? dateRange,
  ) {
    if (dateRange == null) return true;
    final unix = DateUtilities.getDateUnix(recordDate);
    final startUnix = DateUtilities.getDateUnix(
      DateTime(
        dateRange.$1.year,
        dateRange.$1.month,
        dateRange.$1.day,
        0,
        0,
        0,
      ),
    );
    final endUnix = DateUtilities.getDateUnix(
      DateTime(
        dateRange.$2.year,
        dateRange.$2.month,
        dateRange.$2.day,
        23,
        59,
        59,
      ),
    );
    return unix >= startUnix && unix <= endUnix;
  }

  int _compareRecordDesc(DateTime aDate, int aId, DateTime bDate, int bId) {
    final byDate = DateUtilities.getDateUnix(bDate)
        .compareTo(DateUtilities.getDateUnix(aDate));
    return byDate != 0 ? byDate : bId.compareTo(aId);
  }

  ({List<T> records, int totalDelta}) _upsertSortedRecord<T>({
    required List<T> current,
    required T record,
    required int Function(T item) getId,
    required DateTime Function(T item) getDate,
    required (DateTime start, DateTime end)? dateRange,
  }) {
    final recordId = getId(record);
    final recordDate = getDate(record);
    final next = <T>[
      for (final item in current)
        if (getId(item) != recordId) item,
    ];
    final existed = next.length != current.length;
    if (!_isWithinDateRange(recordDate, dateRange)) {
      return (records: next, totalDelta: existed ? -1 : 0);
    }
    var insertAt = next.length;
    for (var i = 0; i < next.length; i++) {
      if (_compareRecordDesc(
            recordDate,
            recordId,
            getDate(next[i]),
            getId(next[i]),
          ) <
          0) {
        insertAt = i;
        break;
      }
    }
    next.insert(insertAt, record);
    return (records: next, totalDelta: existed ? 0 : 1);
  }

  Future<void> _syncRecordMutationState(
    ExerciseRecordDto record, {
    required int initialRecordsRequestId,
    required int initialLatestRequestId,
  }) async {
    final currentPagination = state.recordPagination;
    final initialLatestExerciseId = state.latestExerciseId;
    final shouldRefreshRecords =
        currentPagination.exerciseId == null ||
        currentPagination.exerciseId == record.exerciseId;

    var effectiveRecordsRequestId = initialRecordsRequestId;
    List<ExerciseRecordDto>? refreshedRecords;
    ExerciseRecordPagination? refreshedPagination;
    ErrorState? refreshRecordsError;

    final canSyncRecordsInMemory =
        shouldRefreshRecords &&
        !state.isLoadingRecords &&
        state.recordsError == null &&
        _activeRecordsScope != null &&
        state.exerciseRecords.length == currentPagination.total &&
        (currentPagination.exerciseId == record.exerciseId ||
            (currentPagination.exerciseId == null && record.exercise != null));
    final scopedLimit = _activeRecordsScope?.pagination?.limit;
    if (canSyncRecordsInMemory) {
      final upserted = _upsertSortedRecord<ExerciseRecordDto>(
        current: state.exerciseRecords,
        record: record,
        getId: (item) => item.id,
        getDate: (item) => item.recordDate,
        dateRange: currentPagination.dateRange,
      );
      if (scopedLimit == null || upserted.records.length <= scopedLimit) {
        refreshedRecords = upserted.records;
        refreshedPagination = currentPagination.copyWith(
          total: currentPagination.total + upserted.totalDelta,
          limit: scopedLimit ?? upserted.records.length,
        );
      }
    }

    if (shouldRefreshRecords && refreshedRecords == null) {
      effectiveRecordsRequestId = state.recordsRequestId + 1;
      emit(
        state.copyWith(
          recordsRequestId: effectiveRecordsRequestId,
          isLoadingMoreRecords: false,
        ),
      );
      final recordsResult = await _exerciseRecordService.getExerciseRecords(
        exerciseId: currentPagination.exerciseId,
        pagination: _resolveRefreshPagination(
          hasScope: _activeRecordsScope != null,
          scopedPagination: _activeRecordsScope?.pagination,
          fallbackLimit: currentPagination.limit,
        ),
        dateRange: currentPagination.dateRange,
      );
      if (isClosed) return;

      if (recordsResult.isErr()) {
        final recordsErr = recordsResult.error;
        _logger.warning(
          "Failed to refresh exercise records after mutation",
          recordsErr,
        );
        if (state.recordsRequestId == effectiveRecordsRequestId) {
          _lastRecordsErrorIsLoadMore = false;
          refreshRecordsError = ErrorState(
            type: recordsErr.type.name,
            description: "Failed to get exercise records",
          );
        }
      } else if (state.recordsRequestId == effectiveRecordsRequestId) {
        _lastRecordsErrorIsLoadMore = false;
        final paginatedData = recordsResult.value;
        refreshedRecords = paginatedData.data;
        refreshedPagination = currentPagination.copyWith(
          limit: paginatedData.limit,
          offset: paginatedData.offset,
          total: paginatedData.total,
        );
      }
    }

    final shouldRefreshLatest =
        state.latestRequestId == initialLatestRequestId &&
        (initialLatestExerciseId == null ||
            initialLatestExerciseId == record.exerciseId);
    Nullable<ExerciseRecordDto>? refreshedLatest;
    if (shouldRefreshLatest &&
        refreshedRecords != null &&
        currentPagination.dateRange == null &&
        currentPagination.exerciseId == initialLatestExerciseId) {
      refreshedLatest = Nullable(refreshedRecords.firstOrNull);
    } else if (shouldRefreshLatest) {
      final latestResult = await _exerciseRecordService.getLatestRecord(
        initialLatestExerciseId,
      );
      if (isClosed) return;
      if (state.latestRequestId == initialLatestRequestId) {
        if (latestResult.isOk()) {
          refreshedLatest = Nullable(latestResult.value);
        } else if (latestResult.error.type == SingleErrorTypes.notFound) {
          refreshedLatest = const Nullable(null);
        } else {
          _logger.warning(
            "Failed to refresh latest exercise record after mutation",
            latestResult.error,
          );
        }
      }
    }

    final recordsStillCurrent =
        state.recordsRequestId == effectiveRecordsRequestId;
    emit(
      state.copyWith(
        selectedExerciseRecord: Nullable(record),
        exerciseRecords: recordsStillCurrent ? refreshedRecords : null,
        recordPagination: recordsStillCurrent ? refreshedPagination : null,
        recordsError: recordsStillCurrent
            ? Nullable(refreshRecordsError)
            : null,
        isLoadingRecords: recordsStillCurrent ? false : null,
        isLoadingMoreRecords: recordsStillCurrent ? false : null,
        latestExerciseRecord: state.latestRequestId == initialLatestRequestId
            ? refreshedLatest
            : null,
        error: recordsStillCurrent && refreshRecordsError != null
            ? Nullable(refreshRecordsError)
            : const Nullable(null),
      ),
    );
    await _refreshStrengthGoals();
  }

  Future<bool> updateExerciseRecord(int id, ExerciseRecordInput input) async {
    final initialRecordsRequestId = state.recordsRequestId;
    final initialLatestRequestId = state.latestRequestId;
    emit(state.copyWith(isLoading: true));

    final result = await _exerciseRecordService.updateExerciseRecord(id, input);
    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to update exercise record", error);
      switch (error.type) {
        case SingleErrorTypes.notFound:
        case SingleErrorTypes.invalidInput:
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
          return false;
      }
    }

    _logger.info("Exercise record updated successfully");
    final exerciseRecord = result.value;
    await _syncRecordMutationState(
      exerciseRecord,
      initialRecordsRequestId: initialRecordsRequestId,
      initialLatestRequestId: initialLatestRequestId,
    );
    return true;
  }

  Future<bool> deleteExerciseRecord(int id) async {
    final initialRecordsRequestId = state.recordsRequestId;
    final initialLatestRequestId = state.latestRequestId;
    emit(state.copyWith(isLoading: true));

    final result = await _exerciseRecordService.deleteExerciseRecord(id);
    if (isClosed) return false;

    if (result.isErr()) {
      final error = result.error;
      switch (error.type) {
        case SingleErrorTypes.notFound:
        case SingleErrorTypes.invalidInput:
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
          return false;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to delete exercise record",
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
      }
    }

    var latestRecord = state.latestExerciseRecord;
    ErrorState? nextLatestError;
    if (latestRecord?.id == id) {
      final latestResult = await _exerciseRecordService.getLatestRecord(
        state.recordPagination.exerciseId ?? latestRecord!.exerciseId,
      );
      if (isClosed) return false;
      if (state.latestRequestId == initialLatestRequestId) {
        if (latestResult.isOk()) {
          latestRecord = latestResult.value;
        } else if (latestResult.error.type == SingleErrorTypes.notFound) {
          latestRecord = null;
        } else {
          _logger.warning(
            "Failed to fetch latest exercise record after delete",
            latestResult.error,
          );
          latestRecord = null;
          nextLatestError = ErrorState(
            type: latestResult.error.type.name,
            description: "Failed to get latest exercise record",
          );
        }
      }
    }

    final recordsUnchanged = state.recordsRequestId == initialRecordsRequestId;
    final reloadInFlight = !recordsUnchanged && state.isLoadingRecords;
    final latestUnchanged = state.latestRequestId == initialLatestRequestId;
    final wasInPage = state.exerciseRecords.any((r) => r.id == id);
    final shouldUpdateRecords = recordsUnchanged || wasInPage;
    final updatedRecords = shouldUpdateRecords
        ? state.exerciseRecords.where((r) => r.id != id).toList()
        : null;

    emit(
      state.copyWith(
        recordsRequestId: shouldUpdateRecords
            ? state.recordsRequestId + 1
            : null,
        exerciseRecords: updatedRecords,
        selectedExerciseRecord: Nullable(
          state.selectedExerciseRecord?.id == id
              ? null
              : state.selectedExerciseRecord,
        ),
        recordPagination: shouldUpdateRecords
            ? state.recordPagination.copyWith(
                total: wasInPage && state.recordPagination.total > 0
                    ? state.recordPagination.total - 1
                    : state.recordPagination.total,
              )
            : null,
        latestExerciseRecord: latestUnchanged ? Nullable(latestRecord) : null,
        latestError: latestUnchanged ? Nullable(nextLatestError) : null,
        isLoading: false,
        isLoadingRecords: shouldUpdateRecords ? false : null,
        isLoadingMoreRecords: shouldUpdateRecords ? false : null,
        error: latestUnchanged ? Nullable(nextLatestError) : null,
      ),
    );
    if (reloadInFlight && !shouldUpdateRecords) {
      await getExerciseRecords(
        exerciseId: state.recordPagination.exerciseId,
        dateRange: state.recordPagination.dateRange,
        pagination: _resolveRefreshPagination(
          hasScope: _activeRecordsScope != null,
          scopedPagination: _activeRecordsScope?.pagination,
          fallbackLimit: state.recordPagination.limit,
        ),
      );
    }
    return true;
  }

  bool _shouldClearSharedError({
    required ErrorState? previousSectionError,
    required ErrorState? siblingSectionError,
    required ExerciseType otherTabType,
    required List<ErrorState?> otherTabErrors,
  }) {
    final current = state.error;
    if (current == null) return false;
    if (current == previousSectionError) return true;
    if (state.errorGoalType == otherTabType) return true;
    if (current == siblingSectionError) return false;
    return otherTabErrors.contains(current);
  }

  void cancelGoalRequests(ExerciseType type) {
    final current = state.error;
    switch (type) {
      case ExerciseType.strength:
        final clearError =
            current != null &&
            (state.errorGoalType == ExerciseType.strength ||
                (current != state.activeCardioGoalError &&
                    current != state.cardioGoalsError &&
                    (current == state.activeGoalError ||
                        current == state.goalsError)));
        emit(
          state.copyWith(
            activeGoalRequestId: state.activeGoalRequestId + 1,
            goalsRequestId: state.goalsRequestId + 1,
            isLoadingActiveGoal: false,
            isLoadingGoals: false,
            error: clearError ? const Nullable(null) : null,
          ),
        );
      case ExerciseType.cardio:
        final clearError =
            current != null &&
            (state.errorGoalType == ExerciseType.cardio ||
                (current != state.activeGoalError &&
                    current != state.goalsError &&
                    (current == state.activeCardioGoalError ||
                        current == state.cardioGoalsError)));
        emit(
          state.copyWith(
            activeCardioGoalRequestId: state.activeCardioGoalRequestId + 1,
            cardioGoalsRequestId: state.cardioGoalsRequestId + 1,
            isLoadingActiveCardioGoal: false,
            isLoadingCardioGoals: false,
            error: clearError ? const Nullable(null) : null,
          ),
        );
    }
  }

  Future<void> getActiveStrengthGoal({int? exerciseId}) async {
    _logger.info("Getting active strength goal");
    final requestId = state.activeGoalRequestId + 1;
    final previousActiveGoalError = state.activeGoalError;
    emit(
      state.copyWith(
        activeGoalRequestId: requestId,
        isLoadingActiveGoal: true,
        activeGoalError: const Nullable(null),
        error:
            _shouldClearSharedError(
              previousSectionError: previousActiveGoalError,
              siblingSectionError: state.goalsError,
              otherTabType: ExerciseType.cardio,
              otherTabErrors: [
                state.activeCardioGoalError,
                state.cardioGoalsError,
              ],
            )
            ? const Nullable(null)
            : null,
      ),
    );
    final result = await _exerciseRecordService.getActiveStrengthGoal(
      exerciseId: exerciseId,
    );
    if (isClosed || requestId != state.activeGoalRequestId) return;
    if (result.isErr()) {
      final error = result.error;
      if (error.type == SingleErrorTypes.notFound) {
        emit(
          state.copyWith(
            activeStrengthGoal: const Nullable(null),
            hasLoadedActiveGoal: true,
            isLoadingActiveGoal: false,
            activeGoalError: const Nullable(null),
            error:
                _shouldClearSharedError(
                  previousSectionError: previousActiveGoalError,
                  siblingSectionError: state.goalsError,
                  otherTabType: ExerciseType.cardio,
                  otherTabErrors: [
                    state.activeCardioGoalError,
                    state.cardioGoalsError,
                  ],
                )
                ? const Nullable(null)
                : null,
          ),
        );
      } else {
        _logger.warning('Failed to load active entity', error);
        final errorState = ErrorState(
          type: error.type.name,
          description: error.description,
        );
        emit(
          state.copyWith(
            activeStrengthGoal: const Nullable(null),
            hasLoadedActiveGoal: false,
            isLoadingActiveGoal: false,
            activeGoalError: Nullable(errorState),
            error: Nullable(errorState),
            errorGoalType: const Nullable(ExerciseType.strength),
          ),
        );
      }
      return;
    }
    emit(
      state.copyWith(
        activeStrengthGoal: Nullable(result.value),
        hasLoadedActiveGoal: true,
        isLoadingActiveGoal: false,
        activeGoalError: const Nullable(null),
        error:
            _shouldClearSharedError(
              previousSectionError: previousActiveGoalError,
              siblingSectionError: state.goalsError,
              otherTabType: ExerciseType.cardio,
              otherTabErrors: [
                state.activeCardioGoalError,
                state.cardioGoalsError,
              ],
            )
            ? const Nullable(null)
            : null,
      ),
    );
  }

  Future<void> getStrengthGoals({
    int? exerciseId,
    bool skipInProgress = false,
    int limit = 20,
    int offset = 0,
  }) async {
    _logger.info("Getting strength goals");
    final requestId = state.goalsRequestId + 1;
    final previousGoalsError = state.goalsError;
    emit(
      state.copyWith(
        goalsRequestId: requestId,
        isLoadingGoals: true,
        goalsError: const Nullable(null),
        error:
            _shouldClearSharedError(
              previousSectionError: previousGoalsError,
              siblingSectionError: state.activeGoalError,
              otherTabType: ExerciseType.cardio,
              otherTabErrors: [
                state.activeCardioGoalError,
                state.cardioGoalsError,
              ],
            )
            ? const Nullable(null)
            : null,
      ),
    );
    final result = await _exerciseRecordService.getStrengthGoals(
      exerciseId: exerciseId,
      skipInProgress: skipInProgress,
      limit: limit,
      offset: offset,
    );
    if (isClosed || requestId != state.goalsRequestId) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get strength goals", error);
      final errorState = ErrorState(
        type: error.type.name,
        description: error.description,
      );
      emit(
        state.copyWith(
          strengthGoals: offset == 0 ? const [] : null,
          goalsError: Nullable(errorState),
          error: Nullable(errorState),
          errorGoalType: const Nullable(ExerciseType.strength),
          isLoadingGoals: false,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        strengthGoals: offset > 0
            ? [...state.strengthGoals, ...result.value.data]
            : result.value.data,
        strengthGoalPagination: StrengthGoalPagination(
          exerciseId: exerciseId,
          skipInProgress: skipInProgress,
          total: result.value.total,
          limit: limit,
          offset: offset,
        ),
        isLoadingGoals: false,
        goalsError: const Nullable(null),
        error:
            _shouldClearSharedError(
              previousSectionError: previousGoalsError,
              siblingSectionError: state.activeGoalError,
              otherTabType: ExerciseType.cardio,
              otherTabErrors: [
                state.activeCardioGoalError,
                state.cardioGoalsError,
              ],
            )
            ? const Nullable(null)
            : null,
      ),
    );
  }

  Future<bool> _mutateGoal<T>({
    required ExerciseType goalType,
    required String action,
    required Future<Result<T, ServiceError<SingleErrorTypes>>> Function() run,
    required Future<void> Function() refresh,
  }) async {
    _logger.info(action);
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));
    final result = await run();
    if (isClosed) return false;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed while $action", error);
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          errorGoalType: Nullable(goalType),
          isLoading: false,
        ),
      );
      return false;
    }

    await refresh();
    return true;
  }

  Future<bool> createStrengthGoal(StrengthGoalInput input) => _mutateGoal(
    goalType: ExerciseType.strength,
    action: "Creating strength goal",
    run: () => _exerciseRecordService.createStrengthGoal(input),
    refresh: _refreshStrengthGoals,
  );

  Future<bool> updateStrengthGoal(int id, StrengthGoalInput input) =>
      _mutateGoal(
        goalType: ExerciseType.strength,
        action: "Updating strength goal",
        run: () => _exerciseRecordService.updateStrengthGoal(id, input),
        refresh: _refreshStrengthGoals,
      );

  Future<bool> completeStrengthGoal(int id) => _mutateGoal(
    goalType: ExerciseType.strength,
    action: "Completing strength goal",
    run: () => _exerciseRecordService.completeStrengthGoal(id),
    refresh: _refreshStrengthGoals,
  );

  Future<bool> deleteStrengthGoal(int id) => _mutateGoal(
    goalType: ExerciseType.strength,
    action: "Deleting strength goal",
    run: () => _exerciseRecordService.deleteStrengthGoal(id),
    refresh: _refreshStrengthGoals,
  );

  Future<void> _refreshStrengthGoals() async {
    final exerciseId = state.strengthGoalPagination.exerciseId;
    final skipInProgress = state.strengthGoalPagination.skipInProgress;
    final limit = state.strengthGoalPagination.limit;
    final goalsReqId = state.goalsRequestId + 1;
    final activeReqId = state.activeGoalRequestId + 1;
    emit(
      state.copyWith(
        goalsRequestId: goalsReqId,
        activeGoalRequestId: activeReqId,
      ),
    );

    final activeFuture = _exerciseRecordService.getActiveStrengthGoal(
      exerciseId: exerciseId,
    );
    final listFuture = _exerciseRecordService.getStrengthGoals(
      exerciseId: exerciseId,
      skipInProgress: skipInProgress,
      limit: limit,
      offset: 0,
    );

    final activeResult = await activeFuture;
    final listResult = await listFuture;
    if (isClosed) return;

    final activeCurrent = activeReqId == state.activeGoalRequestId;
    final goalsCurrent = goalsReqId == state.goalsRequestId;

    Nullable<StrengthGoalDto>? activeStrengthGoal;
    bool? hasLoadedActiveGoal;
    Nullable<ErrorState>? activeGoalError;
    Nullable<ErrorState>? goalsError;
    ErrorState? error;

    if (activeCurrent) {
      if (activeResult.isErr()) {
        if (activeResult.error.type == SingleErrorTypes.notFound) {
          activeStrengthGoal = const Nullable(null);
          hasLoadedActiveGoal = true;
          activeGoalError = const Nullable(null);
        } else {
          _logger.warning('Failed to load active entity', activeResult.error);
          activeStrengthGoal = const Nullable(null);
          hasLoadedActiveGoal = false;
          error = ErrorState(
            type: activeResult.error.type.name,
            description: activeResult.error.description,
          );
          activeGoalError = Nullable(error);
        }
      } else {
        activeStrengthGoal = Nullable(activeResult.value);
        hasLoadedActiveGoal = true;
        activeGoalError = const Nullable(null);
      }
    }

    if (goalsCurrent) {
      if (listResult.isErr()) {
        _logger.warning("Failed to get strength goals", listResult.error);
        final listError = ErrorState(
          type: listResult.error.type.name,
          description: listResult.error.description,
        );
        goalsError = Nullable(listError);
        error ??= listError;
      } else {
        goalsError = const Nullable(null);
      }
    }

    emit(
      state.copyWith(
        activeStrengthGoal: activeStrengthGoal,
        hasLoadedActiveGoal: hasLoadedActiveGoal,
        activeGoalError: activeGoalError,
        goalsError: goalsError,
        strengthGoals: goalsCurrent
            ? (listResult.isOk() ? listResult.value.data : const [])
            : null,
        strengthGoalPagination: goalsCurrent && listResult.isOk()
            ? StrengthGoalPagination(
                exerciseId: exerciseId,
                skipInProgress: skipInProgress,
                total: listResult.value.total,
                limit: limit,
                offset: 0,
              )
            : null,
        isLoading: false,
        isLoadingGoals: goalsCurrent ? false : null,
        isLoadingActiveGoal: activeCurrent ? false : null,
        error: activeCurrent || goalsCurrent ? Nullable(error) : null,
        errorGoalType: (activeCurrent || goalsCurrent) && error != null
            ? const Nullable(ExerciseType.strength)
            : null,
      ),
    );
  }

  Future<void> getActiveCardioGoal({int? exerciseId}) async {
    _logger.info("Getting active cardio goal");
    final requestId = state.activeCardioGoalRequestId + 1;
    final previousError = state.activeCardioGoalError;
    emit(
      state.copyWith(
        activeCardioGoalRequestId: requestId,
        isLoadingActiveCardioGoal: true,
        activeCardioGoalError: const Nullable(null),
        error:
            _shouldClearSharedError(
              previousSectionError: previousError,
              siblingSectionError: state.cardioGoalsError,
              otherTabType: ExerciseType.strength,
              otherTabErrors: [state.activeGoalError, state.goalsError],
            )
            ? const Nullable(null)
            : null,
      ),
    );
    final result = await _exerciseRecordService.getActiveCardioGoal(
      exerciseId: exerciseId,
    );
    if (isClosed || requestId != state.activeCardioGoalRequestId) return;
    if (result.isErr()) {
      final error = result.error;
      if (error.type == SingleErrorTypes.notFound) {
        emit(
          state.copyWith(
            activeCardioGoal: const Nullable(null),
            hasLoadedActiveCardioGoal: true,
            isLoadingActiveCardioGoal: false,
            activeCardioGoalError: const Nullable(null),
            error:
                _shouldClearSharedError(
                  previousSectionError: previousError,
                  siblingSectionError: state.cardioGoalsError,
                  otherTabType: ExerciseType.strength,
                  otherTabErrors: [state.activeGoalError, state.goalsError],
                )
                ? const Nullable(null)
                : null,
          ),
        );
      } else {
        _logger.warning('Failed to load active cardio goal', error);
        final errorState = ErrorState(
          type: error.type.name,
          description: error.description,
        );
        emit(
          state.copyWith(
            activeCardioGoal: const Nullable(null),
            hasLoadedActiveCardioGoal: false,
            isLoadingActiveCardioGoal: false,
            activeCardioGoalError: Nullable(errorState),
            error: Nullable(errorState),
            errorGoalType: const Nullable(ExerciseType.cardio),
          ),
        );
      }
      return;
    }
    emit(
      state.copyWith(
        activeCardioGoal: Nullable(result.value),
        hasLoadedActiveCardioGoal: true,
        isLoadingActiveCardioGoal: false,
        activeCardioGoalError: const Nullable(null),
        error:
            _shouldClearSharedError(
              previousSectionError: previousError,
              siblingSectionError: state.cardioGoalsError,
              otherTabType: ExerciseType.strength,
              otherTabErrors: [state.activeGoalError, state.goalsError],
            )
            ? const Nullable(null)
            : null,
      ),
    );
  }

  Future<void> getCardioGoals({
    int? exerciseId,
    bool skipInProgress = false,
    int limit = 20,
    int offset = 0,
  }) async {
    _logger.info("Getting cardio goals");
    final requestId = state.cardioGoalsRequestId + 1;
    final previousError = state.cardioGoalsError;
    emit(
      state.copyWith(
        cardioGoalsRequestId: requestId,
        isLoadingCardioGoals: true,
        cardioGoalsError: const Nullable(null),
        error:
            _shouldClearSharedError(
              previousSectionError: previousError,
              siblingSectionError: state.activeCardioGoalError,
              otherTabType: ExerciseType.strength,
              otherTabErrors: [state.activeGoalError, state.goalsError],
            )
            ? const Nullable(null)
            : null,
      ),
    );
    final result = await _exerciseRecordService.getCardioGoals(
      exerciseId: exerciseId,
      skipInProgress: skipInProgress,
      limit: limit,
      offset: offset,
    );
    if (isClosed || requestId != state.cardioGoalsRequestId) return;
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get cardio goals", error);
      final errorState = ErrorState(
        type: error.type.name,
        description: error.description,
      );
      emit(
        state.copyWith(
          cardioGoals: offset == 0 ? const [] : null,
          cardioGoalsError: Nullable(errorState),
          error: Nullable(errorState),
          errorGoalType: const Nullable(ExerciseType.cardio),
          isLoadingCardioGoals: false,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        cardioGoals: offset > 0
            ? [...state.cardioGoals, ...result.value.data]
            : result.value.data,
        cardioGoalPagination: CardioGoalPagination(
          exerciseId: exerciseId,
          skipInProgress: skipInProgress,
          total: result.value.total,
          limit: limit,
          offset: offset,
        ),
        isLoadingCardioGoals: false,
        cardioGoalsError: const Nullable(null),
        error:
            _shouldClearSharedError(
              previousSectionError: previousError,
              siblingSectionError: state.activeCardioGoalError,
              otherTabType: ExerciseType.strength,
              otherTabErrors: [state.activeGoalError, state.goalsError],
            )
            ? const Nullable(null)
            : null,
      ),
    );
  }

  Future<bool> createCardioGoal(CardioGoalInput input) => _mutateGoal(
    goalType: ExerciseType.cardio,
    action: "Creating cardio goal",
    run: () => _exerciseRecordService.createCardioGoal(input),
    refresh: _refreshCardioGoals,
  );

  Future<bool> updateCardioGoal(int id, CardioGoalInput input) => _mutateGoal(
    goalType: ExerciseType.cardio,
    action: "Updating cardio goal",
    run: () => _exerciseRecordService.updateCardioGoal(id, input),
    refresh: _refreshCardioGoals,
  );

  Future<bool> completeCardioGoal(int id) => _mutateGoal(
    goalType: ExerciseType.cardio,
    action: "Completing cardio goal",
    run: () => _exerciseRecordService.completeCardioGoal(id),
    refresh: _refreshCardioGoals,
  );

  Future<bool> deleteCardioGoal(int id) => _mutateGoal(
    goalType: ExerciseType.cardio,
    action: "Deleting cardio goal",
    run: () => _exerciseRecordService.deleteCardioGoal(id),
    refresh: _refreshCardioGoals,
  );

  Future<void> _refreshCardioGoals({
    int? activeExerciseId,
    bool updateParentFlags = true,
  }) async {
    final exerciseId = state.cardioGoalPagination.exerciseId;
    final targetActiveExerciseId = activeExerciseId ?? exerciseId;
    final skipInProgress = state.cardioGoalPagination.skipInProgress;
    final limit = state.cardioGoalPagination.limit;
    final goalsReqId = state.cardioGoalsRequestId + 1;
    final activeReqId = state.activeCardioGoalRequestId + 1;
    emit(
      state.copyWith(
        cardioGoalsRequestId: goalsReqId,
        activeCardioGoalRequestId: activeReqId,
      ),
    );

    final activeFuture = _exerciseRecordService.getActiveCardioGoal(
      exerciseId: targetActiveExerciseId,
    );
    final listFuture = _exerciseRecordService.getCardioGoals(
      exerciseId: exerciseId,
      skipInProgress: skipInProgress,
      limit: limit,
      offset: 0,
    );

    final activeResult = await activeFuture;
    final listResult = await listFuture;
    if (isClosed) return;

    final activeCurrent = activeReqId == state.activeCardioGoalRequestId;
    final goalsCurrent = goalsReqId == state.cardioGoalsRequestId;

    Nullable<CardioGoalDto>? activeCardioGoal;
    bool? hasLoadedActiveCardioGoal;
    Nullable<ErrorState>? activeCardioGoalError;
    Nullable<ErrorState>? cardioGoalsError;
    ErrorState? error;

    if (activeCurrent) {
      if (activeResult.isErr()) {
        if (activeResult.error.type == SingleErrorTypes.notFound) {
          activeCardioGoal = const Nullable(null);
          hasLoadedActiveCardioGoal = true;
          activeCardioGoalError = const Nullable(null);
        } else {
          _logger.warning(
            'Failed to load active cardio goal',
            activeResult.error,
          );
          activeCardioGoal = const Nullable(null);
          hasLoadedActiveCardioGoal = false;
          error = ErrorState(
            type: activeResult.error.type.name,
            description: activeResult.error.description,
          );
          activeCardioGoalError = Nullable(error);
        }
      } else {
        activeCardioGoal = Nullable(activeResult.value);
        hasLoadedActiveCardioGoal = true;
        activeCardioGoalError = const Nullable(null);
      }
    }

    if (goalsCurrent) {
      if (listResult.isErr()) {
        _logger.warning("Failed to get cardio goals", listResult.error);
        final listError = ErrorState(
          type: listResult.error.type.name,
          description: listResult.error.description,
        );
        cardioGoalsError = Nullable(listError);
        error ??= listError;
      } else {
        cardioGoalsError = const Nullable(null);
      }
    }

    emit(
      state.copyWith(
        activeCardioGoal: activeCardioGoal,
        hasLoadedActiveCardioGoal: hasLoadedActiveCardioGoal,
        activeCardioGoalError: activeCardioGoalError,
        cardioGoalsError: cardioGoalsError,
        cardioGoals: goalsCurrent
            ? (listResult.isOk() ? listResult.value.data : const [])
            : null,
        cardioGoalPagination: goalsCurrent && listResult.isOk()
            ? CardioGoalPagination(
                exerciseId: exerciseId,
                skipInProgress: skipInProgress,
                total: listResult.value.total,
                limit: limit,
                offset: 0,
              )
            : null,
        isLoading: updateParentFlags ? false : null,
        isLoadingCardioGoals: goalsCurrent ? false : null,
        isLoadingActiveCardioGoal: activeCurrent ? false : null,
        error: updateParentFlags && (activeCurrent || goalsCurrent)
            ? Nullable(error)
            : null,
        errorGoalType:
            updateParentFlags &&
                (activeCurrent || goalsCurrent) &&
                error != null
            ? const Nullable(ExerciseType.cardio)
            : null,
      ),
    );
  }

  Future<void> getCardioExerciseRecords({
    int? exerciseId,
    (DateTime start, DateTime end)? dateRange,
    PageRequest? pagination = const PageRequest(),
  }) async {
    final requestId = state.cardioRecordsRequestId + 1;
    final previousError = state.cardioRecordsError;
    final scopeChanged = state.cardioRecordPagination.exerciseId != exerciseId;
    final dateRangeChanged =
        state.cardioRecordPagination.dateRange != dateRange;
    final isLoadMore =
        pagination != null &&
        pagination.offset > 0 &&
        !scopeChanged &&
        !dateRangeChanged &&
        !state.isLoadingCardioRecords &&
        state.cardioRecords.isNotEmpty;
    final effectiveRequestPagination = isLoadMore
        ? pagination
        : pagination?.copyWith(offset: 0);
    final effectiveScopePagination =
        isLoadMore && _activeCardioRecordsScope != null
        ? _activeCardioRecordsScope!.pagination
        : effectiveRequestPagination;
    _activeCardioRecordsScope = (
      exerciseId: exerciseId,
      dateRange: dateRange,
      pagination: effectiveScopePagination,
    );
    emit(
      state.copyWith(
        cardioRecordsRequestId: requestId,
        requestedCardioExerciseId: Nullable(exerciseId),
        cardioRecords: !isLoadMore ? const [] : null,
        cardioRecordPagination: !isLoadMore
            ? ExerciseRecordPagination(
                exerciseId: exerciseId,
                dateRange: dateRange,
                limit: effectiveScopePagination?.limit ?? 0,
                offset: 0,
                total: 0,
              )
            : null,
        isLoadingCardioRecords: true,
        isLoadingMoreCardioRecords: isLoadMore,
        cardioRecordsError: const Nullable(null),
      ),
    );

    final result = await _exerciseRecordService.getCardioExerciseRecords(
      exerciseId: exerciseId,
      dateRange: dateRange,
      pagination: effectiveRequestPagination,
    );
    if (isClosed || state.cardioRecordsRequestId != requestId) return;

    if (result.isErr()) {
      final errState = ErrorState(
        type: result.error.type.name,
        description: result.error.description,
      );
      emit(
        state.copyWith(
          cardioRecords: !isLoadMore ? const [] : null,
          isLoadingCardioRecords: false,
          isLoadingMoreCardioRecords: false,
          cardioRecordsError: Nullable(errState),
          error: Nullable(errState),
        ),
      );
      return;
    }

    final page = result.value;
    final nextRecords = isLoadMore
        ? [...state.cardioRecords, ...page.data]
        : page.data;

    emit(
      state.copyWith(
        cardioRecords: nextRecords,
        cardioRecordPagination: ExerciseRecordPagination(
          exerciseId: exerciseId,
          dateRange: dateRange,
          limit: effectiveScopePagination?.limit ?? nextRecords.length,
          offset: effectiveRequestPagination?.offset ?? 0,
          total: page.total,
        ),
        isLoadingCardioRecords: false,
        isLoadingMoreCardioRecords: false,
        cardioRecordsError: const Nullable(null),
        error: previousError != null && state.error == previousError
            ? const Nullable(null)
            : null,
      ),
    );
  }

  Future<void> getLatestCardioExerciseRecord({int? exerciseId}) async {
    final requestId = state.latestCardioRequestId + 1;
    final previousError = state.latestCardioError;
    _hasActiveLatestCardioScope = true;
    _activeLatestCardioExerciseId = exerciseId;
    emit(
      state.copyWith(
        latestCardioRequestId: requestId,
        isLoadingLatestCardio: true,
        latestCardioError: const Nullable(null),
      ),
    );

    final result = await _exerciseRecordService.getLatestCardioExerciseRecord(
      exerciseId: exerciseId,
      includeExercise: exerciseId == null,
    );
    if (isClosed || state.latestCardioRequestId != requestId) return;

    if (result.isErr()) {
      final errState = ErrorState(
        type: result.error.type.name,
        description: result.error.description,
      );
      emit(
        state.copyWith(
          latestCardioRecord: const Nullable(null),
          isLoadingLatestCardio: false,
          latestCardioError: Nullable(errState),
          error: Nullable(errState),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        latestCardioRecord: Nullable(result.value),
        latestCardioExerciseId: Nullable(exerciseId),
        isLoadingLatestCardio: false,
        latestCardioError: const Nullable(null),
        error: previousError != null && state.error == previousError
            ? const Nullable(null)
            : null,
      ),
    );
  }

  Future<CardioExerciseRecordDto?> createCardioExerciseRecord(
    CardioExerciseRecordInput input,
  ) => _saveCardioExerciseRecord(
    input,
    () => _exerciseRecordService.createCardioExerciseRecord(input),
  );

  Future<CardioExerciseRecordDto?> updateCardioExerciseRecord(
    int id,
    CardioExerciseRecordInput input,
  ) => _saveCardioExerciseRecord(
    input,
    () => _exerciseRecordService.updateCardioExerciseRecord(id, input),
  );

  Future<void> _refreshCardioAfterMutation({
    required int? exerciseId,
    CardioExerciseRecordDto? mutatedRecord,
    int? deletedRecordId,
    required bool refreshGoals,
    required bool refreshLatest,
  }) async {
    final recordScope = _activeCardioRecordsScope;
    final targetExerciseId = recordScope != null
        ? recordScope.exerciseId
        : state.cardioRecordPagination.exerciseId;
    final targetDateRange = recordScope != null
        ? recordScope.dateRange
        : state.cardioRecordPagination.dateRange;
    final targetPagination = _resolveRefreshPagination(
      hasScope: recordScope != null,
      scopedPagination: recordScope?.pagination,
      fallbackLimit: state.cardioRecordPagination.limit,
    );
    final shouldRefreshRecords =
        targetExerciseId == null ||
        exerciseId == null ||
        targetExerciseId == exerciseId;

    final targetLatestExerciseId = _hasActiveLatestCardioScope
        ? _activeLatestCardioExerciseId
        : state.latestCardioExerciseId;
    final shouldRefreshLatest =
        refreshLatest &&
        (targetLatestExerciseId == null ||
            exerciseId == null ||
            targetLatestExerciseId == exerciseId);

    final goalActiveExerciseId =
        refreshGoals &&
            state.cardioGoalPagination.exerciseId != null &&
            exerciseId != null
        ? exerciseId
        : null;

    // In-memory fast path avoids reloading all N cardio records and prevents
    // tearing down CardioExerciseRecordsChart into a loading skeleton.
    List<CardioExerciseRecordDto>? syncedRecords;
    ExerciseRecordPagination? syncedPagination;
    final canSyncCardioInMemory =
        shouldRefreshRecords &&
        !state.isLoadingCardioRecords &&
        state.cardioRecordsError == null &&
        recordScope != null &&
        state.cardioRecordPagination.exerciseId == targetExerciseId &&
        state.cardioRecordPagination.dateRange == targetDateRange &&
        state.cardioRecords.length == state.cardioRecordPagination.total;
    if (canSyncCardioInMemory &&
        mutatedRecord != null &&
        (targetExerciseId == mutatedRecord.exerciseId ||
            (targetExerciseId == null && mutatedRecord.exercise != null))) {
      final upserted = _upsertSortedRecord<CardioExerciseRecordDto>(
        current: state.cardioRecords,
        record: mutatedRecord,
        getId: (item) => item.id,
        getDate: (item) => item.recordDate,
        dateRange: targetDateRange,
      );
      if (targetPagination == null ||
          upserted.records.length <= targetPagination.limit) {
        syncedRecords = upserted.records;
        syncedPagination = state.cardioRecordPagination.copyWith(
          total: state.cardioRecordPagination.total + upserted.totalDelta,
          limit: targetPagination?.limit ?? upserted.records.length,
        );
      }
    } else if (canSyncCardioInMemory && deletedRecordId != null) {
      final next = [
        for (final item in state.cardioRecords)
          if (item.id != deletedRecordId) item,
      ];
      if (next.length != state.cardioRecords.length) {
        syncedRecords = next;
        syncedPagination = state.cardioRecordPagination.copyWith(
          total: (state.cardioRecordPagination.total - 1).clamp(
            0,
            state.cardioRecordPagination.total,
          ),
          limit: targetPagination?.limit ?? next.length,
        );
      }
    }

    Nullable<CardioExerciseRecordDto>? syncedLatest;
    var latestSyncedInMemory = false;
    if (shouldRefreshLatest &&
        syncedRecords != null &&
        targetDateRange == null &&
        targetExerciseId == targetLatestExerciseId &&
        !state.isLoadingLatestCardio &&
        state.latestCardioError == null) {
      syncedLatest = Nullable(syncedRecords.firstOrNull);
      latestSyncedInMemory = true;
    }

    final needDbRecords = shouldRefreshRecords && syncedRecords == null;
    final needDbLatest = shouldRefreshLatest && !latestSyncedInMemory;

    try {
      if (syncedRecords != null || latestSyncedInMemory) {
        emit(
          state.copyWith(
            cardioRecords: syncedRecords,
            cardioRecordPagination: syncedPagination,
            latestCardioRecord: latestSyncedInMemory ? syncedLatest : null,
            latestCardioExerciseId: latestSyncedInMemory
                ? Nullable(targetLatestExerciseId)
                : null,
          ),
        );
      }
      await Future.wait([
        if (needDbLatest)
          getLatestCardioExerciseRecord(exerciseId: targetLatestExerciseId),
        if (needDbRecords)
          getCardioExerciseRecords(
            exerciseId: targetExerciseId,
            dateRange: targetDateRange,
            pagination: targetPagination,
          ),
        if (refreshGoals)
          _refreshCardioGoals(
            activeExerciseId: goalActiveExerciseId,
            updateParentFlags: false,
          ),
      ]);
    } finally {
      if (!isClosed) {
        emit(state.copyWith(isLoading: false));
      }
    }
  }

  Future<CardioExerciseRecordDto?> _saveCardioExerciseRecord(
    CardioExerciseRecordInput input,
    Future<Result<CardioExerciseRecordDto, ServiceError<SingleErrorTypes>>>
    Function()
    run,
  ) async {
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await run();
    if (isClosed) return null;

    if (result.isErr()) {
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(
              type: result.error.type.name,
              description: result.error.description,
            ),
          ),
        ),
      );
      return null;
    }

    await _refreshCardioAfterMutation(
      exerciseId: input.exerciseId,
      mutatedRecord: result.value,
      refreshGoals: true,
      refreshLatest: true,
    );
    return result.value;
  }

  Future<bool> deleteCardioExerciseRecord(int id, {int? exerciseId}) async {
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _exerciseRecordService.deleteCardioExerciseRecord(id);
    if (isClosed) return false;

    if (result.isErr()) {
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(
              type: result.error.type.name,
              description: result.error.description,
            ),
          ),
        ),
      );
      return false;
    }

    final targetLatestExerciseId = _hasActiveLatestCardioScope
        ? _activeLatestCardioExerciseId
        : state.latestCardioExerciseId;
    final confirmedNotLatest =
        !state.isLoadingLatestCardio &&
        state.latestCardioError == null &&
        state.latestCardioExerciseId == targetLatestExerciseId &&
        state.latestCardioRecord != null &&
        state.latestCardioRecord!.id != id;

    await _refreshCardioAfterMutation(
      exerciseId: exerciseId,
      deletedRecordId: id,
      refreshGoals: false,
      refreshLatest: !confirmedNotLatest,
    );
    return true;
  }
}
