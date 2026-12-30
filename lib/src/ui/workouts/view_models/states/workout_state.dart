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

import '../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../../data/services/common.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

final class WorkoutPagination extends Equatable {
  final String name;
  final MuscleGroup? muscleGroup;
  final Difficulty? difficulty;
  final bool isFavorite;
  final CreatedBy? createdBy;
  final ExerciseType type;
  final int limit;
  final int offset;
  final int total;

  const WorkoutPagination({
    this.muscleGroup,
    this.difficulty,
    required this.isFavorite,
    this.createdBy,
    this.type = ExerciseType.strength,
    required this.name,
    required this.limit,
    required this.offset,
    required this.total,
  });

  factory WorkoutPagination.initial() {
    return const WorkoutPagination(
      name: "",
      limit: 10,
      offset: 0,
      total: 0,
      isFavorite: false,
      type: ExerciseType.strength,
    );
  }

  WorkoutPagination copyWith({
    String? name,
    Nullable<MuscleGroup>? muscleGroup,
    Nullable<Difficulty>? difficulty,
    int? limit,
    int? offset,
    int? total,
    bool? isFavorite,
    Nullable<CreatedBy>? createdBy,
    ExerciseType? type,
  }) {
    return WorkoutPagination(
      name: name ?? this.name,
      muscleGroup: muscleGroup != null ? muscleGroup.value : this.muscleGroup,
      difficulty: difficulty != null ? difficulty.value : this.difficulty,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
      total: total ?? this.total,
      isFavorite: isFavorite ?? this.isFavorite,
      createdBy: createdBy != null ? createdBy.value : this.createdBy,
      type: type ?? this.type,
    );
  }

  bool matchesFilters(WorkoutPagination other) =>
      name.trim() == other.name.trim() &&
      type == other.type &&
      muscleGroup == other.muscleGroup &&
      difficulty == other.difficulty &&
      isFavorite == other.isFavorite &&
      createdBy == other.createdBy;

  @override
  List<Object?> get props => [
    name,
    muscleGroup,
    difficulty,
    isFavorite,
    createdBy,
    type,
    limit,
    offset,
    total,
  ];
}

final class WorkoutTargetHistoryQuery extends Equatable {
  final int workoutSetExerciseId;
  final int? exerciseId;
  final bool filterBySetNumber;
  final int? setNumber;
  final int limit;
  final int offset;
  final int total;

  const WorkoutTargetHistoryQuery({
    required this.workoutSetExerciseId,
    this.exerciseId,
    this.filterBySetNumber = false,
    this.setNumber,
    this.limit = kDefaultLimit,
    this.offset = kDefaultOffset,
    this.total = 0,
  });

  bool get hasMore => offset + limit < total;

  Nullable<int>? get setNumberFilter =>
      filterBySetNumber ? Nullable(setNumber) : null;

  WorkoutTargetHistoryQuery copyWith({
    int? workoutSetExerciseId,
    Nullable<int>? exerciseId,
    bool? filterBySetNumber,
    Nullable<int>? setNumber,
    int? limit,
    int? offset,
    int? total,
  }) {
    return WorkoutTargetHistoryQuery(
      workoutSetExerciseId: workoutSetExerciseId ?? this.workoutSetExerciseId,
      exerciseId: exerciseId != null ? exerciseId.value : this.exerciseId,
      filterBySetNumber: filterBySetNumber ?? this.filterBySetNumber,
      setNumber: setNumber != null ? setNumber.value : this.setNumber,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
      total: total ?? this.total,
    );
  }

  @override
  List<Object?> get props => [
    workoutSetExerciseId,
    exerciseId,
    filterBySetNumber,
    setNumber,
    limit,
    offset,
    total,
  ];
}

final class WorkoutState extends Equatable {
  final int workoutsRequestId;
  final int selectionWorkoutsRequestId;
  final int selectedWorkoutRequestId;
  final int targetHistoryRequestId;
  final List<WorkoutDto> workouts;
  final WorkoutPagination pagination;
  final WorkoutPagination? activeWorkoutsQuery;
  final WorkoutDto? selectedWorkout;
  final List<WorkoutDto> workoutSelection;
  final WorkoutPagination? pendingWorkoutsQuery;
  final ListLoadKind? pendingWorkoutsLoadKind;
  final int lastCompletedSelectionRequestId;
  final bool isSelectionLoading;
  final WorkoutTargetHistoryQuery? targetHistoryQuery;
  final List<WorkoutSetExerciseTargetDto> targetHistory;
  final bool isLoadingTargetHistory;
  final ErrorState? targetHistoryError;
  final bool isSavingTargets;
  final bool targetRefreshFailed;
  final bool _isLoading;

  int? get targetHistorySetExerciseId =>
      targetHistoryQuery?.workoutSetExerciseId;

  bool get isLoading => _isLoading || pendingWorkoutsQuery != null;
  bool get isDetailLoading => _isLoading;
  bool get isLoadingWorkoutsInitial =>
      pendingWorkoutsQuery != null && workouts.isEmpty;
  bool get isRefreshingWorkouts =>
      pendingWorkoutsQuery != null &&
      pendingWorkoutsLoadKind == ListLoadKind.replace &&
      workouts.isNotEmpty;
  bool get isLoadingMoreWorkouts =>
      pendingWorkoutsQuery != null &&
      pendingWorkoutsLoadKind == ListLoadKind.append;
  bool get isCrossTabWorkoutsReload =>
      pendingWorkoutsQuery != null &&
      pendingWorkoutsQuery!.type != pagination.type;
  WorkoutPagination get effectiveWorkoutsQuery =>
      activeWorkoutsQuery ?? pendingWorkoutsQuery ?? pagination;
  bool get isWorkoutsStale =>
      pendingWorkoutsQuery == null &&
      workouts.isNotEmpty &&
      !pagination.matchesFilters(effectiveWorkoutsQuery);
  final ErrorState? error;

  const WorkoutState({
    this.workoutsRequestId = 0,
    this.pendingWorkoutsQuery,
    this.pendingWorkoutsLoadKind,
    this.activeWorkoutsQuery,
    this.selectionWorkoutsRequestId = 0,
    this.lastCompletedSelectionRequestId = 0,
    this.isSelectionLoading = false,
    this.selectedWorkoutRequestId = 0,
    this.targetHistoryRequestId = 0,
    required this.workouts,
    required this.pagination,
    this.selectedWorkout,
    required this._isLoading,
    required this.workoutSelection,
    this.targetHistoryQuery,
    this.targetHistory = const [],
    this.isLoadingTargetHistory = false,
    this.targetHistoryError,
    this.isSavingTargets = false,
    this.targetRefreshFailed = false,
    this.error,
  });

  factory WorkoutState.initial() {
    return WorkoutState(
      workouts: const [],
      pagination: WorkoutPagination.initial(),
      isLoading: false,
      workoutSelection: const [],
    );
  }

  WorkoutState withClearedTargetHistory({
    Nullable<WorkoutDto>? selectedWorkout,
    int? selectedWorkoutRequestId,
    bool? isLoading,
    Nullable<ErrorState>? error,
  }) => copyWith(
    selectedWorkout: selectedWorkout,
    selectedWorkoutRequestId: selectedWorkoutRequestId,
    isLoading: isLoading,
    error: error,
    targetHistoryRequestId: targetHistoryRequestId + 1,
    targetHistoryQuery: const Nullable(null),
    targetHistory: const [],
    isLoadingTargetHistory: false,
    targetHistoryError: const Nullable(null),
  );

  WorkoutState copyWith({
    int? workoutsRequestId,
    int? selectionWorkoutsRequestId,
    int? lastCompletedSelectionRequestId,
    bool? isSelectionLoading,
    int? selectedWorkoutRequestId,
    int? targetHistoryRequestId,
    List<WorkoutDto>? workouts,
    WorkoutPagination? pagination,
    Nullable<WorkoutPagination>? activeWorkoutsQuery,
    Nullable<WorkoutDto>? selectedWorkout,
    bool? isLoading,
    Nullable<WorkoutPagination>? pendingWorkoutsQuery,
    Nullable<ListLoadKind>? pendingWorkoutsLoadKind,
    Nullable<ErrorState>? error,
    List<WorkoutDto>? workoutSelection,
    Nullable<WorkoutTargetHistoryQuery>? targetHistoryQuery,
    List<WorkoutSetExerciseTargetDto>? targetHistory,
    bool? isLoadingTargetHistory,
    Nullable<ErrorState>? targetHistoryError,
    bool? isSavingTargets,
    bool? targetRefreshFailed,
  }) {
    return WorkoutState(
      workoutsRequestId: workoutsRequestId ?? this.workoutsRequestId,
      selectionWorkoutsRequestId:
          selectionWorkoutsRequestId ?? this.selectionWorkoutsRequestId,
      lastCompletedSelectionRequestId:
          lastCompletedSelectionRequestId ??
          this.lastCompletedSelectionRequestId,
      isSelectionLoading: isSelectionLoading ?? this.isSelectionLoading,
      selectedWorkoutRequestId:
          selectedWorkoutRequestId ?? this.selectedWorkoutRequestId,
      targetHistoryRequestId:
          targetHistoryRequestId ?? this.targetHistoryRequestId,
      workouts: workouts ?? this.workouts,
      pagination: pagination ?? this.pagination,
      activeWorkoutsQuery: activeWorkoutsQuery != null
          ? activeWorkoutsQuery.value
          : this.activeWorkoutsQuery,
      selectedWorkout: selectedWorkout != null
          ? selectedWorkout.value
          : this.selectedWorkout,
      isLoading: isLoading ?? _isLoading,
      pendingWorkoutsQuery: pendingWorkoutsQuery != null
          ? pendingWorkoutsQuery.value
          : this.pendingWorkoutsQuery,
      pendingWorkoutsLoadKind: pendingWorkoutsLoadKind != null
          ? pendingWorkoutsLoadKind.value
          : this.pendingWorkoutsLoadKind,
      workoutSelection: workoutSelection ?? this.workoutSelection,
      targetHistoryQuery: targetHistoryQuery != null
          ? targetHistoryQuery.value
          : this.targetHistoryQuery,
      targetHistory: targetHistory ?? this.targetHistory,
      isLoadingTargetHistory:
          isLoadingTargetHistory ?? this.isLoadingTargetHistory,
      targetHistoryError: targetHistoryError != null
          ? targetHistoryError.value
          : this.targetHistoryError,
      isSavingTargets: isSavingTargets ?? this.isSavingTargets,
      targetRefreshFailed: targetRefreshFailed ?? this.targetRefreshFailed,
      error: error != null ? error.value : this.error,
    );
  }

  @override
  List<Object?> get props => [
    workoutsRequestId,
    selectionWorkoutsRequestId,
    lastCompletedSelectionRequestId,
    isSelectionLoading,
    selectedWorkoutRequestId,
    targetHistoryRequestId,
    workouts,
    pagination,
    activeWorkoutsQuery,
    selectedWorkout,
    workoutSelection,
    targetHistoryQuery,
    targetHistory,
    isLoadingTargetHistory,
    targetHistoryError,
    isSavingTargets,
    targetRefreshFailed,
    _isLoading,
    pendingWorkoutsQuery,
    pendingWorkoutsLoadKind,
    error,
  ];
}
