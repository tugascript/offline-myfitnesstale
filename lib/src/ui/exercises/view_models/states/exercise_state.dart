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

import '../../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

final class ExercisePagination extends Equatable {
  final String name;
  final ExerciseType type;
  final MuscleGroup? muscleGroup;
  final CardioBaseMode? cardioBaseMode;
  final CardioUnitType? cardioUnitType;
  final Difficulty? difficulty;
  final int? equipmentId;
  final bool isFavorite;
  final CreatedBy? createdBy;
  final int total;
  final int limit;
  final int offset;

  const ExercisePagination({
    this.type = ExerciseType.strength,
    this.muscleGroup,
    this.cardioBaseMode,
    this.cardioUnitType,
    this.difficulty,
    this.equipmentId,
    required this.name,
    required this.isFavorite,
    this.createdBy,
    required this.total,
    required this.limit,
    required this.offset,
  });

  factory ExercisePagination.initial() {
    return const ExercisePagination(
      name: "",
      type: ExerciseType.strength,
      total: 0,
      limit: 10,
      offset: 0,
      isFavorite: false,
    );
  }

  ExercisePagination copyWith({
    String? name,
    ExerciseType? type,
    Nullable<MuscleGroup>? muscleGroup,
    Nullable<CardioBaseMode>? cardioBaseMode,
    Nullable<CardioUnitType>? cardioUnitType,
    Nullable<Difficulty>? difficulty,
    Nullable<int>? equipmentId,
    bool? isFavorite,
    Nullable<CreatedBy>? createdBy,
    int? total,
    int? limit,
    int? offset,
  }) {
    return ExercisePagination(
      name: name ?? this.name,
      type: type ?? this.type,
      muscleGroup: muscleGroup != null ? muscleGroup.value : this.muscleGroup,
      cardioBaseMode: cardioBaseMode != null
          ? cardioBaseMode.value
          : this.cardioBaseMode,
      cardioUnitType: cardioUnitType != null
          ? cardioUnitType.value
          : this.cardioUnitType,
      difficulty: difficulty != null ? difficulty.value : this.difficulty,
      equipmentId: equipmentId != null ? equipmentId.value : this.equipmentId,
      isFavorite: isFavorite ?? this.isFavorite,
      createdBy: createdBy != null ? createdBy.value : this.createdBy,
      total: total ?? this.total,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  bool matchesFilters(ExercisePagination other) =>
      name.trim() == other.name.trim() &&
      type == other.type &&
      muscleGroup == other.muscleGroup &&
      cardioBaseMode == other.cardioBaseMode &&
      cardioUnitType == other.cardioUnitType &&
      difficulty == other.difficulty &&
      equipmentId == other.equipmentId &&
      isFavorite == other.isFavorite &&
      createdBy == other.createdBy;

  @override
  List<Object?> get props => [
    name,
    type,
    muscleGroup,
    cardioBaseMode,
    cardioUnitType,
    difficulty,
    equipmentId,
    isFavorite,
    createdBy,
    total,
    limit,
    offset,
  ];
}

final class EquipmentPagination extends Equatable {
  final String name;
  final EquipmentRarity? rarity;
  final bool isFavorite;
  final CreatedBy? createdBy;
  final int total;
  final int limit;
  final int offset;

  const EquipmentPagination({
    required this.name,
    this.rarity,
    required this.isFavorite,
    this.createdBy,
    required this.total,
    required this.limit,
    required this.offset,
  });

  factory EquipmentPagination.initial() {
    return const EquipmentPagination(
      name: "",
      isFavorite: false,
      total: 0,
      limit: 10,
      offset: 0,
    );
  }

  EquipmentPagination copyWith({
    String? name,
    Nullable<EquipmentRarity>? rarity,
    bool? isFavorite,
    Nullable<CreatedBy>? createdBy,
    int? total,
    int? limit,
    int? offset,
  }) {
    return EquipmentPagination(
      name: name ?? this.name,
      rarity: rarity != null ? rarity.value : this.rarity,
      isFavorite: isFavorite ?? this.isFavorite,
      createdBy: createdBy != null ? createdBy.value : this.createdBy,
      total: total ?? this.total,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }

  bool matchesFilters(EquipmentPagination other) =>
      name.trim() == other.name.trim() &&
      rarity == other.rarity &&
      isFavorite == other.isFavorite &&
      createdBy == other.createdBy;

  @override
  List<Object?> get props => [
    name,
    rarity,
    isFavorite,
    createdBy,
    total,
    limit,
    offset,
  ];
}

final class SelectedEquipment extends Equatable {
  final EquipmentDto equipment;
  final List<ExerciseDto> relatedExercises;

  const SelectedEquipment({
    required this.equipment,
    required this.relatedExercises,
  });

  SelectedEquipment copyWith({
    EquipmentDto? equipment,
    List<ExerciseDto>? relatedExercises,
  }) {
    return SelectedEquipment(
      equipment: equipment ?? this.equipment,
      relatedExercises: relatedExercises ?? this.relatedExercises,
    );
  }

  @override
  List<Object?> get props => [equipment, relatedExercises];
}

final class ExerciseState extends Equatable {
  final int exercisesRequestId;
  final int equipmentsRequestId;
  final int selectionExercisesRequestId;
  final int lastCompletedSelectionRequestId;
  final List<ExerciseDto> exercises;
  final ExercisePagination exercisePagination;
  final ExercisePagination? activeExercisesQuery;
  final ExerciseDto? selectedExercise;
  final List<EquipmentDto> equipments;
  final EquipmentPagination equipmentPagination;
  final EquipmentPagination? activeEquipmentsQuery;
  final Map<int, String> equipmentSelection;
  final SelectedEquipment? selectedEquipment;
  final List<ExerciseDto> exerciseSelection;
  final ExercisePagination? pendingExercisesQuery;
  final ListLoadKind? pendingExercisesLoadKind;
  final EquipmentPagination? pendingEquipmentsQuery;
  final ListLoadKind? pendingEquipmentsLoadKind;
  final bool isLoadingEquipmentsSelection;
  final bool hasLoadedEquipmentSelection;
  final bool equipmentSelectionLoadFailed;
  final int equipmentSelectionRequestId;
  final int equipmentSelectionMutationVersion;
  final bool isSelectionLoading;
  final bool _isLoading;

  bool get isLoading =>
      _isLoading ||
      pendingExercisesQuery != null ||
      pendingEquipmentsQuery != null;

  bool get isLoadingExercisesInitial =>
      pendingExercisesQuery != null && exercises.isEmpty;
  bool get isRefreshingExercises =>
      pendingExercisesQuery != null &&
      pendingExercisesLoadKind == ListLoadKind.replace &&
      exercises.isNotEmpty;
  bool get isLoadingMoreExercises =>
      pendingExercisesQuery != null &&
      pendingExercisesLoadKind == ListLoadKind.append;
  bool get isCrossTabExercisesReload =>
      pendingExercisesQuery != null &&
      pendingExercisesQuery!.type != exercisePagination.type;
  ExercisePagination get effectiveExercisesQuery =>
      activeExercisesQuery ?? pendingExercisesQuery ?? exercisePagination;
  bool get isExercisesStale =>
      pendingExercisesQuery == null &&
      exercises.isNotEmpty &&
      !exercisePagination.matchesFilters(effectiveExercisesQuery);

  bool get isLoadingEquipmentsInitial =>
      pendingEquipmentsQuery != null && equipments.isEmpty;
  bool get isRefreshingEquipments =>
      pendingEquipmentsQuery != null &&
      pendingEquipmentsLoadKind == ListLoadKind.replace &&
      equipments.isNotEmpty;
  bool get isLoadingMoreEquipments =>
      pendingEquipmentsQuery != null &&
      pendingEquipmentsLoadKind == ListLoadKind.append;
  EquipmentPagination get effectiveEquipmentsQuery =>
      activeEquipmentsQuery ?? pendingEquipmentsQuery ?? equipmentPagination;
  bool get isEquipmentsStale =>
      pendingEquipmentsQuery == null &&
      equipments.isNotEmpty &&
      !equipmentPagination.matchesFilters(effectiveEquipmentsQuery);

  final ErrorState? error;

  const ExerciseState({
    this.exercisesRequestId = 0,
    this.pendingExercisesQuery,
    this.pendingExercisesLoadKind,
    this.activeExercisesQuery,
    this.equipmentsRequestId = 0,
    this.pendingEquipmentsQuery,
    this.pendingEquipmentsLoadKind,
    this.activeEquipmentsQuery,
    this.selectionExercisesRequestId = 0,
    this.lastCompletedSelectionRequestId = 0,
    this.isLoadingEquipmentsSelection = false,
    this.hasLoadedEquipmentSelection = false,
    this.equipmentSelectionLoadFailed = false,
    this.equipmentSelectionRequestId = 0,
    this.equipmentSelectionMutationVersion = 0,
    this.isSelectionLoading = false,
    required this.exercises,
    required this.exercisePagination,
    this.selectedExercise,
    required this._isLoading,
    required this.equipments,
    this.selectedEquipment,
    required this.equipmentPagination,
    this.error,
    required this.equipmentSelection,
    required this.exerciseSelection,
  });

  factory ExerciseState.initial() {
    return ExerciseState(
      exercises: const [],
      exercisePagination: ExercisePagination.initial(),
      isLoading: false,
      equipments: const [],
      equipmentPagination: EquipmentPagination.initial(),
      equipmentSelection: const {},
      exerciseSelection: const [],
    );
  }

  ExerciseState copyWith({
    int? exercisesRequestId,
    int? equipmentsRequestId,
    int? selectionExercisesRequestId,
    int? lastCompletedSelectionRequestId,
    List<ExerciseDto>? exercises,
    ExercisePagination? exercisePagination,
    Nullable<ExercisePagination>? activeExercisesQuery,
    Nullable<ExerciseDto>? selectedExercise,
    bool? isLoading,
    bool? isLoadingEquipmentsSelection,
    bool? hasLoadedEquipmentSelection,
    bool? equipmentSelectionLoadFailed,
    int? equipmentSelectionRequestId,
    int? equipmentSelectionMutationVersion,
    bool? isSelectionLoading,
    Nullable<ExercisePagination>? pendingExercisesQuery,
    Nullable<ListLoadKind>? pendingExercisesLoadKind,
    Nullable<EquipmentPagination>? pendingEquipmentsQuery,
    Nullable<ListLoadKind>? pendingEquipmentsLoadKind,
    Nullable<EquipmentPagination>? activeEquipmentsQuery,
    Nullable<ErrorState>? error,
    List<EquipmentDto>? equipments,
    EquipmentPagination? equipmentPagination,
    Nullable<SelectedEquipment>? selectedEquipment,
    Map<int, String>? equipmentSelection,
    List<ExerciseDto>? exerciseSelection,
  }) {
    return ExerciseState(
      exercisesRequestId: exercisesRequestId ?? this.exercisesRequestId,
      equipmentsRequestId: equipmentsRequestId ?? this.equipmentsRequestId,
      selectionExercisesRequestId:
          selectionExercisesRequestId ?? this.selectionExercisesRequestId,
      lastCompletedSelectionRequestId:
          lastCompletedSelectionRequestId ??
          this.lastCompletedSelectionRequestId,
      isLoadingEquipmentsSelection:
          isLoadingEquipmentsSelection ?? this.isLoadingEquipmentsSelection,
      hasLoadedEquipmentSelection:
          hasLoadedEquipmentSelection ?? this.hasLoadedEquipmentSelection,
      equipmentSelectionLoadFailed:
          equipmentSelectionLoadFailed ?? this.equipmentSelectionLoadFailed,
      equipmentSelectionRequestId:
          equipmentSelectionRequestId ?? this.equipmentSelectionRequestId,
      equipmentSelectionMutationVersion:
          equipmentSelectionMutationVersion ??
          this.equipmentSelectionMutationVersion,
      isSelectionLoading: isSelectionLoading ?? this.isSelectionLoading,
      exerciseSelection: exerciseSelection ?? this.exerciseSelection,
      exercises: exercises ?? this.exercises,
      exercisePagination: exercisePagination ?? this.exercisePagination,
      activeExercisesQuery: activeExercisesQuery != null
          ? activeExercisesQuery.value
          : this.activeExercisesQuery,
      selectedExercise: selectedExercise != null
          ? selectedExercise.value
          : this.selectedExercise,
      isLoading: isLoading ?? _isLoading,
      pendingExercisesQuery: pendingExercisesQuery != null
          ? pendingExercisesQuery.value
          : this.pendingExercisesQuery,
      pendingExercisesLoadKind: pendingExercisesLoadKind != null
          ? pendingExercisesLoadKind.value
          : this.pendingExercisesLoadKind,
      pendingEquipmentsQuery: pendingEquipmentsQuery != null
          ? pendingEquipmentsQuery.value
          : this.pendingEquipmentsQuery,
      pendingEquipmentsLoadKind: pendingEquipmentsLoadKind != null
          ? pendingEquipmentsLoadKind.value
          : this.pendingEquipmentsLoadKind,
      activeEquipmentsQuery: activeEquipmentsQuery != null
          ? activeEquipmentsQuery.value
          : this.activeEquipmentsQuery,
      error: error != null ? error.value : this.error,
      equipments: equipments ?? this.equipments,
      equipmentPagination: equipmentPagination ?? this.equipmentPagination,
      selectedEquipment: selectedEquipment != null
          ? selectedEquipment.value
          : this.selectedEquipment,
      equipmentSelection: equipmentSelection ?? this.equipmentSelection,
    );
  }

  @override
  List<Object?> get props => [
    exercisesRequestId,
    equipmentsRequestId,
    selectionExercisesRequestId,
    lastCompletedSelectionRequestId,
    isLoadingEquipmentsSelection,
    hasLoadedEquipmentSelection,
    equipmentSelectionLoadFailed,
    equipmentSelectionRequestId,
    equipmentSelectionMutationVersion,
    isSelectionLoading,
    _isLoading,
    pendingExercisesQuery,
    pendingExercisesLoadKind,
    activeExercisesQuery,
    pendingEquipmentsQuery,
    pendingEquipmentsLoadKind,
    activeEquipmentsQuery,
    error,
    exercises,
    selectedExercise,
    exercisePagination,
    equipments,
    selectedEquipment,
    equipmentPagination,
    equipmentSelection,
    exerciseSelection,
  ];
}
