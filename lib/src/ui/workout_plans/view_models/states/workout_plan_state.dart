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

import '../../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

final class WorkoutPlanPagination extends Equatable {
  final String name;
  final Difficulty? difficulty;
  final bool isFavorite;
  final CreatedBy? createdBy;
  final int limit;
  final int offset;
  final int total;

  const WorkoutPlanPagination({
    this.difficulty,
    required this.isFavorite,
    this.createdBy,
    required this.name,
    required this.limit,
    required this.offset,
    required this.total,
  });

  factory WorkoutPlanPagination.initial() {
    return const WorkoutPlanPagination(
      name: "",
      limit: 20,
      offset: 0,
      total: 0,
      isFavorite: false,
    );
  }

  WorkoutPlanPagination copyWith({
    String? name,
    Nullable<Difficulty>? difficulty,
    bool? isFavorite,
    Nullable<CreatedBy>? createdBy,
    int? limit,
    int? offset,
    int? total,
  }) {
    return WorkoutPlanPagination(
      name: name ?? this.name,
      difficulty: difficulty != null ? difficulty.value : this.difficulty,
      isFavorite: isFavorite ?? this.isFavorite,
      createdBy: createdBy != null ? createdBy.value : this.createdBy,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
      total: total ?? this.total,
    );
  }

  bool matchesFilters(WorkoutPlanPagination other) =>
      name.trim() == other.name.trim() &&
      difficulty == other.difficulty &&
      isFavorite == other.isFavorite &&
      createdBy == other.createdBy;

  @override
  List<Object?> get props => [
    name,
    difficulty,
    isFavorite,
    createdBy,
    limit,
    offset,
    total,
  ];
}

final class WorkoutPlanState extends Equatable {
  final int plansRequestId;
  final List<WorkoutPlanDto> workoutPlans;
  final WorkoutPlanPagination pagination;
  final WorkoutPlanPagination? activeWorkoutPlansQuery;
  final WorkoutPlanDto? selectedWorkoutPlan;
  final WorkoutPlanPagination? pendingWorkoutPlansQuery;
  final ListLoadKind? pendingWorkoutPlansLoadKind;
  final bool _isLoading;

  bool get isLoading => _isLoading || pendingWorkoutPlansQuery != null;
  bool get isDetailLoading => _isLoading;
  bool get isLoadingPlansInitial =>
      pendingWorkoutPlansQuery != null && workoutPlans.isEmpty;
  bool get isRefreshingPlans =>
      pendingWorkoutPlansQuery != null &&
      pendingWorkoutPlansLoadKind == ListLoadKind.replace &&
      workoutPlans.isNotEmpty;
  bool get isLoadingMorePlans =>
      pendingWorkoutPlansQuery != null &&
      pendingWorkoutPlansLoadKind == ListLoadKind.append;
  WorkoutPlanPagination get effectivePlansQuery =>
      activeWorkoutPlansQuery ?? pendingWorkoutPlansQuery ?? pagination;
  bool get isPlansStale =>
      pendingWorkoutPlansQuery == null &&
      workoutPlans.isNotEmpty &&
      !pagination.matchesFilters(effectivePlansQuery);
  final ErrorState? error;

  const WorkoutPlanState({
    this.plansRequestId = 0,
    this.pendingWorkoutPlansQuery,
    this.pendingWorkoutPlansLoadKind,
    this.activeWorkoutPlansQuery,
    required this.workoutPlans,
    required this.pagination,
    this.selectedWorkoutPlan,
    required this._isLoading,
    this.error,
  });

  factory WorkoutPlanState.initial() {
    return WorkoutPlanState(
      workoutPlans: const [],
      pagination: WorkoutPlanPagination.initial(),
      isLoading: false,
    );
  }

  WorkoutPlanState copyWith({
    int? plansRequestId,
    List<WorkoutPlanDto>? workoutPlans,
    WorkoutPlanPagination? pagination,
    Nullable<WorkoutPlanPagination>? activeWorkoutPlansQuery,
    Nullable<WorkoutPlanDto>? selectedWorkoutPlan,
    bool? isLoading,
    Nullable<WorkoutPlanPagination>? pendingWorkoutPlansQuery,
    Nullable<ListLoadKind>? pendingWorkoutPlansLoadKind,
    Nullable<ErrorState>? error,
  }) {
    return WorkoutPlanState(
      plansRequestId: plansRequestId ?? this.plansRequestId,
      workoutPlans: workoutPlans ?? this.workoutPlans,
      pagination: pagination ?? this.pagination,
      activeWorkoutPlansQuery: activeWorkoutPlansQuery != null
          ? activeWorkoutPlansQuery.value
          : this.activeWorkoutPlansQuery,
      selectedWorkoutPlan: selectedWorkoutPlan != null
          ? selectedWorkoutPlan.value
          : this.selectedWorkoutPlan,
      isLoading: isLoading ?? _isLoading,
      pendingWorkoutPlansQuery: pendingWorkoutPlansQuery != null
          ? pendingWorkoutPlansQuery.value
          : this.pendingWorkoutPlansQuery,
      pendingWorkoutPlansLoadKind: pendingWorkoutPlansLoadKind != null
          ? pendingWorkoutPlansLoadKind.value
          : this.pendingWorkoutPlansLoadKind,
      error: error != null ? error.value : this.error,
    );
  }

  @override
  List<Object?> get props => [
    plansRequestId,
    workoutPlans,
    pagination,
    activeWorkoutPlansQuery,
    selectedWorkoutPlan,
    _isLoading,
    pendingWorkoutPlansQuery,
    pendingWorkoutPlansLoadKind,
    error,
  ];
}
