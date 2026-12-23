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

import 'package:equatable/equatable.dart';

import '../../../../data/repositories/exercises/dtos/cardio_exercise_record_dto.dart';
import '../../../../data/repositories/exercises/dtos/cardio_goal_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/repositories/exercises/dtos/strength_goal_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

final class ExerciseRecordPagination extends Equatable {
  final int? exerciseId;
  final (DateTime start, DateTime end)? dateRange;
  final int limit;
  final int offset;
  final int total;

  const ExerciseRecordPagination({
    this.exerciseId,
    this.dateRange,
    required this.limit,
    required this.offset,
    required this.total,
  });

  factory ExerciseRecordPagination.initial() {
    return const ExerciseRecordPagination(limit: 10, offset: 0, total: 0);
  }

  ExerciseRecordPagination copyWith({
    Nullable<int>? exerciseId,
    Nullable<(DateTime start, DateTime end)>? dateRange,
    int? limit,
    int? offset,
    int? total,
  }) {
    return ExerciseRecordPagination(
      exerciseId: exerciseId != null ? exerciseId.value : this.exerciseId,
      dateRange: dateRange != null ? dateRange.value : this.dateRange,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
      total: total ?? this.total,
    );
  }

  @override
  List<Object?> get props => [exerciseId, dateRange, limit, offset, total];
}

final class ExerciseGoalPagination extends Equatable {
  final int? exerciseId;
  final bool skipInProgress;
  final int total;
  final int limit;
  final int offset;

  const ExerciseGoalPagination({
    this.exerciseId,
    this.skipInProgress = false,
    this.total = 0,
    this.limit = 20,
    this.offset = 0,
  });

  ExerciseGoalPagination copyWith({
    Nullable<int>? exerciseId,
    bool? skipInProgress,
    int? total,
    int? limit,
    int? offset,
  }) => ExerciseGoalPagination(
    exerciseId: exerciseId != null ? exerciseId.value : this.exerciseId,
    skipInProgress: skipInProgress ?? this.skipInProgress,
    total: total ?? this.total,
    limit: limit ?? this.limit,
    offset: offset ?? this.offset,
  );

  @override
  List<Object?> get props => [exerciseId, skipInProgress, total, limit, offset];
}

typedef StrengthGoalPagination = ExerciseGoalPagination;
typedef CardioGoalPagination = ExerciseGoalPagination;

final class ExerciseRecordState extends Equatable {
  final int recordsRequestId;
  final int latestRequestId;
  final int cardioRecordsRequestId;
  final int latestCardioRequestId;
  final int goalsRequestId;
  final int activeGoalRequestId;
  final int cardioGoalsRequestId;
  final int activeCardioGoalRequestId;
  final List<ExerciseRecordDto> exerciseRecords;
  final ExerciseRecordDto? selectedExerciseRecord;
  final ExerciseRecordDto? latestExerciseRecord;
  final int? latestExerciseId;
  final ExerciseRecordPagination recordPagination;
  final List<CardioExerciseRecordDto> cardioRecords;
  final CardioExerciseRecordDto? latestCardioRecord;
  final int? latestCardioExerciseId;
  final ExerciseRecordPagination cardioRecordPagination;
  final StrengthGoalDto? activeStrengthGoal;
  final List<StrengthGoalDto> strengthGoals;
  final StrengthGoalPagination strengthGoalPagination;
  final CardioGoalDto? activeCardioGoal;
  final List<CardioGoalDto> cardioGoals;
  final CardioGoalPagination cardioGoalPagination;
  final bool _isLoading;
  final bool isLoadingLatest;
  final bool isLoadingRecords;
  final bool isLoadingMoreRecords;
  final bool hasRequestedRecordsScope;
  final int? requestedRecordsExerciseId;
  final bool isLoadingLatestCardio;
  final bool isLoadingCardioRecords;
  final bool isLoadingMoreCardioRecords;
  final bool hasRequestedCardioScope;
  final int? requestedCardioExerciseId;
  final bool isLoadingActiveGoal;
  final bool hasLoadedActiveGoal;
  final bool isLoadingGoals;
  final bool isLoadingActiveCardioGoal;
  final bool hasLoadedActiveCardioGoal;
  final bool isLoadingCardioGoals;
  final ErrorState? error;
  final ExerciseType? errorGoalType;
  final ErrorState? latestError;
  final ErrorState? recordsError;
  final ErrorState? latestCardioError;
  final ErrorState? cardioRecordsError;
  final ErrorState? activeGoalError;
  final ErrorState? goalsError;
  final ErrorState? activeCardioGoalError;
  final ErrorState? cardioGoalsError;

  bool get isLoading =>
      _isLoading ||
      isLoadingLatest ||
      isLoadingRecords ||
      isLoadingLatestCardio ||
      isLoadingCardioRecords ||
      isLoadingActiveGoal ||
      isLoadingGoals ||
      isLoadingActiveCardioGoal ||
      isLoadingCardioGoals;
  bool get isLatestLoading => isLoadingLatest;
  bool get isRecordsLoading => isLoadingRecords;
  bool get isActiveGoalLoading => isLoadingActiveGoal;
  bool get isGoalsLoading => isLoadingGoals;
  bool get isActiveCardioGoalLoading => isLoadingActiveCardioGoal;
  bool get isCardioGoalsLoading => isLoadingCardioGoals;
  bool get isMutating => _isLoading;

  const ExerciseRecordState({
    this.recordsRequestId = 0,
    this.latestRequestId = 0,
    this.cardioRecordsRequestId = 0,
    this.latestCardioRequestId = 0,
    this.goalsRequestId = 0,
    this.activeGoalRequestId = 0,
    this.cardioGoalsRequestId = 0,
    this.activeCardioGoalRequestId = 0,
    required this.exerciseRecords,
    this.selectedExerciseRecord,
    this.latestExerciseRecord,
    this.latestExerciseId,
    required this.recordPagination,
    this.cardioRecords = const [],
    this.latestCardioRecord,
    this.latestCardioExerciseId,
    this.cardioRecordPagination = const ExerciseRecordPagination(
      limit: 10,
      offset: 0,
      total: 0,
    ),
    this.activeStrengthGoal,
    this.strengthGoals = const [],
    this.strengthGoalPagination = const StrengthGoalPagination(),
    this.activeCardioGoal,
    this.cardioGoals = const [],
    this.cardioGoalPagination = const CardioGoalPagination(),
    required this._isLoading,
    this.isLoadingLatest = false,
    this.isLoadingRecords = false,
    this.isLoadingMoreRecords = false,
    this.hasRequestedRecordsScope = false,
    this.requestedRecordsExerciseId,
    this.isLoadingLatestCardio = false,
    this.isLoadingCardioRecords = false,
    this.isLoadingMoreCardioRecords = false,
    this.hasRequestedCardioScope = false,
    this.requestedCardioExerciseId,
    this.isLoadingActiveGoal = false,
    this.hasLoadedActiveGoal = false,
    this.isLoadingGoals = false,
    this.isLoadingActiveCardioGoal = false,
    this.hasLoadedActiveCardioGoal = false,
    this.isLoadingCardioGoals = false,
    this.error,
    this.errorGoalType,
    this.latestError,
    this.recordsError,
    this.latestCardioError,
    this.cardioRecordsError,
    this.activeGoalError,
    this.goalsError,
    this.activeCardioGoalError,
    this.cardioGoalsError,
  });

  factory ExerciseRecordState.initial() {
    return ExerciseRecordState(
      exerciseRecords: const [],
      recordPagination: ExerciseRecordPagination.initial(),
      strengthGoals: const [],
      strengthGoalPagination: const StrengthGoalPagination(),
      cardioGoals: const [],
      cardioGoalPagination: const CardioGoalPagination(),
      isLoading: false,
    );
  }

  ExerciseRecordState copyWith({
    int? recordsRequestId,
    int? latestRequestId,
    int? cardioRecordsRequestId,
    int? latestCardioRequestId,
    int? goalsRequestId,
    int? activeGoalRequestId,
    int? cardioGoalsRequestId,
    int? activeCardioGoalRequestId,
    List<ExerciseRecordDto>? exerciseRecords,
    Nullable<ExerciseRecordDto>? selectedExerciseRecord,
    Nullable<ExerciseRecordDto>? latestExerciseRecord,
    Nullable<int>? latestExerciseId,
    ExerciseRecordPagination? recordPagination,
    List<CardioExerciseRecordDto>? cardioRecords,
    Nullable<CardioExerciseRecordDto>? latestCardioRecord,
    Nullable<int>? latestCardioExerciseId,
    ExerciseRecordPagination? cardioRecordPagination,
    Nullable<StrengthGoalDto>? activeStrengthGoal,
    List<StrengthGoalDto>? strengthGoals,
    StrengthGoalPagination? strengthGoalPagination,
    Nullable<CardioGoalDto>? activeCardioGoal,
    List<CardioGoalDto>? cardioGoals,
    CardioGoalPagination? cardioGoalPagination,
    bool? isLoading,
    bool? isLoadingLatest,
    bool? isLoadingRecords,
    bool? isLoadingMoreRecords,
    bool? hasRequestedRecordsScope,
    Nullable<int>? requestedRecordsExerciseId,
    bool? isLoadingLatestCardio,
    bool? isLoadingCardioRecords,
    bool? isLoadingMoreCardioRecords,
    bool? hasRequestedCardioScope,
    Nullable<int>? requestedCardioExerciseId,
    bool? isLoadingActiveGoal,
    bool? hasLoadedActiveGoal,
    bool? isLoadingGoals,
    bool? isLoadingActiveCardioGoal,
    bool? hasLoadedActiveCardioGoal,
    bool? isLoadingCardioGoals,
    Nullable<ErrorState>? error,
    Nullable<ExerciseType>? errorGoalType,
    Nullable<ErrorState>? latestError,
    Nullable<ErrorState>? recordsError,
    Nullable<ErrorState>? latestCardioError,
    Nullable<ErrorState>? cardioRecordsError,
    Nullable<ErrorState>? activeGoalError,
    Nullable<ErrorState>? goalsError,
    Nullable<ErrorState>? activeCardioGoalError,
    Nullable<ErrorState>? cardioGoalsError,
  }) {
    return ExerciseRecordState(
      recordsRequestId: recordsRequestId ?? this.recordsRequestId,
      latestRequestId: latestRequestId ?? this.latestRequestId,
      cardioRecordsRequestId:
          cardioRecordsRequestId ?? this.cardioRecordsRequestId,
      latestCardioRequestId:
          latestCardioRequestId ?? this.latestCardioRequestId,
      goalsRequestId: goalsRequestId ?? this.goalsRequestId,
      activeGoalRequestId: activeGoalRequestId ?? this.activeGoalRequestId,
      cardioGoalsRequestId: cardioGoalsRequestId ?? this.cardioGoalsRequestId,
      activeCardioGoalRequestId:
          activeCardioGoalRequestId ?? this.activeCardioGoalRequestId,
      exerciseRecords: exerciseRecords ?? this.exerciseRecords,
      selectedExerciseRecord: selectedExerciseRecord != null
          ? selectedExerciseRecord.value
          : this.selectedExerciseRecord,
      latestExerciseRecord: latestExerciseRecord != null
          ? latestExerciseRecord.value
          : this.latestExerciseRecord,
      latestExerciseId: latestExerciseId != null
          ? latestExerciseId.value
          : this.latestExerciseId,
      recordPagination: recordPagination ?? this.recordPagination,
      cardioRecords: cardioRecords ?? this.cardioRecords,
      latestCardioRecord: latestCardioRecord != null
          ? latestCardioRecord.value
          : this.latestCardioRecord,
      latestCardioExerciseId: latestCardioExerciseId != null
          ? latestCardioExerciseId.value
          : this.latestCardioExerciseId,
      cardioRecordPagination:
          cardioRecordPagination ?? this.cardioRecordPagination,
      activeStrengthGoal: activeStrengthGoal != null
          ? activeStrengthGoal.value
          : this.activeStrengthGoal,
      strengthGoals: strengthGoals ?? this.strengthGoals,
      strengthGoalPagination:
          strengthGoalPagination ?? this.strengthGoalPagination,
      activeCardioGoal: activeCardioGoal != null
          ? activeCardioGoal.value
          : this.activeCardioGoal,
      cardioGoals: cardioGoals ?? this.cardioGoals,
      cardioGoalPagination: cardioGoalPagination ?? this.cardioGoalPagination,
      isLoading: isLoading ?? _isLoading,
      isLoadingLatest: isLoadingLatest ?? this.isLoadingLatest,
      isLoadingRecords: isLoadingRecords ?? this.isLoadingRecords,
      isLoadingMoreRecords: isLoadingMoreRecords ?? this.isLoadingMoreRecords,
      hasRequestedRecordsScope:
          hasRequestedRecordsScope ?? this.hasRequestedRecordsScope,
      requestedRecordsExerciseId: requestedRecordsExerciseId != null
          ? requestedRecordsExerciseId.value
          : this.requestedRecordsExerciseId,
      isLoadingLatestCardio:
          isLoadingLatestCardio ?? this.isLoadingLatestCardio,
      isLoadingCardioRecords:
          isLoadingCardioRecords ?? this.isLoadingCardioRecords,
      isLoadingMoreCardioRecords:
          isLoadingMoreCardioRecords ?? this.isLoadingMoreCardioRecords,
      hasRequestedCardioScope:
          hasRequestedCardioScope ?? this.hasRequestedCardioScope,
      requestedCardioExerciseId: requestedCardioExerciseId != null
          ? requestedCardioExerciseId.value
          : this.requestedCardioExerciseId,
      isLoadingActiveGoal: isLoadingActiveGoal ?? this.isLoadingActiveGoal,
      hasLoadedActiveGoal: hasLoadedActiveGoal ?? this.hasLoadedActiveGoal,
      isLoadingGoals: isLoadingGoals ?? this.isLoadingGoals,
      isLoadingActiveCardioGoal:
          isLoadingActiveCardioGoal ?? this.isLoadingActiveCardioGoal,
      hasLoadedActiveCardioGoal:
          hasLoadedActiveCardioGoal ?? this.hasLoadedActiveCardioGoal,
      isLoadingCardioGoals: isLoadingCardioGoals ?? this.isLoadingCardioGoals,
      error: error != null ? error.value : this.error,
      errorGoalType: errorGoalType != null
          ? errorGoalType.value
          : (error != null ? null : this.errorGoalType),
      latestError: latestError != null ? latestError.value : this.latestError,
      recordsError: recordsError != null
          ? recordsError.value
          : this.recordsError,
      latestCardioError: latestCardioError != null
          ? latestCardioError.value
          : this.latestCardioError,
      cardioRecordsError: cardioRecordsError != null
          ? cardioRecordsError.value
          : this.cardioRecordsError,
      activeGoalError: activeGoalError != null
          ? activeGoalError.value
          : this.activeGoalError,
      goalsError: goalsError != null ? goalsError.value : this.goalsError,
      activeCardioGoalError: activeCardioGoalError != null
          ? activeCardioGoalError.value
          : this.activeCardioGoalError,
      cardioGoalsError: cardioGoalsError != null
          ? cardioGoalsError.value
          : this.cardioGoalsError,
    );
  }

  @override
  List<Object?> get props => [
    recordsRequestId,
    latestRequestId,
    cardioRecordsRequestId,
    latestCardioRequestId,
    goalsRequestId,
    activeGoalRequestId,
    cardioGoalsRequestId,
    activeCardioGoalRequestId,
    exerciseRecords,
    selectedExerciseRecord,
    latestExerciseRecord,
    latestExerciseId,
    recordPagination,
    cardioRecords,
    latestCardioRecord,
    latestCardioExerciseId,
    cardioRecordPagination,
    activeStrengthGoal,
    strengthGoals,
    strengthGoalPagination,
    activeCardioGoal,
    cardioGoals,
    cardioGoalPagination,
    _isLoading,
    isLoadingLatest,
    isLoadingRecords,
    isLoadingMoreRecords,
    hasRequestedRecordsScope,
    requestedRecordsExerciseId,
    isLoadingLatestCardio,
    isLoadingCardioRecords,
    isLoadingMoreCardioRecords,
    hasRequestedCardioScope,
    requestedCardioExerciseId,
    isLoadingActiveGoal,
    hasLoadedActiveGoal,
    isLoadingGoals,
    isLoadingActiveCardioGoal,
    hasLoadedActiveCardioGoal,
    isLoadingCardioGoals,
    error,
    errorGoalType,
    latestError,
    recordsError,
    latestCardioError,
    cardioRecordsError,
    activeGoalError,
    goalsError,
    activeCardioGoalError,
    cardioGoalsError,
  ];
}
