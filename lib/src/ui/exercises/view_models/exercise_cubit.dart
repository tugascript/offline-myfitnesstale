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

import '../../../data/repositories/exercises/dtos/equipment_dto.dart';
import '../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../data/repositories/exercises/exercise_repository.dart';
import '../../../data/repositories/exercises/inputs/equipment_input.dart';
import '../../../data/repositories/exercises/inputs/exercise_input.dart';
import '../../../data/utils/enums.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/favorite_request_serializer.dart';
import '../../core/view_models/states/common_state.dart';
import './states/exercise_state.dart';

class ExerciseCubit extends Cubit<ExerciseState>
    with FavoriteRequestSerializer {
  final ExerciseRepository _exerciseService;

  final Logger _logger = Logger("ExerciseCubit");

  ExerciseCubit({required ExerciseRepository exerciseRepository})
    : _exerciseService = exerciseRepository,
      super(ExerciseState.initial());

  Future<String?> savePictureBytes(
    Uint8List bytes, {
    required String prefix,
  }) async {
    final result = await _exerciseService.savePictureBytes(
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
    final result = await _exerciseService.deletePictureIfUnreferenced(uri);
    if (result.isErr()) {
      _logger.warning(
        'deletePictureIfUnreferenced failed for uri=$uri: ${result.error.description}',
      );
    }
  }

  Future<void> getExercises({
    String? name,
    ExerciseType type = ExerciseType.strength,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    Difficulty? difficulty,
    int? equipmentId,
    int? limit,
    int? offset,
    bool isFavourite = false,
    CreatedBy? createdBy,
  }) => _loadExercises(
    ExercisePagination(
      name: name ?? '',
      type: type,
      muscleGroup: type == ExerciseType.strength ? muscleGroup : null,
      cardioBaseMode: type == ExerciseType.cardio ? cardioBaseMode : null,
      cardioUnitType: type == ExerciseType.cardio ? cardioUnitType : null,
      difficulty: difficulty,
      equipmentId: equipmentId,
      isFavorite: isFavourite,
      createdBy: createdBy,
      limit: limit ?? state.exercisePagination.limit,
      offset:
          offset ??
          (type == state.exercisePagination.type
              ? state.exercisePagination.offset
              : 0),
      total: 0,
    ),
  );

  Future<void> _loadExercises(
    ExercisePagination query, {
    ExerciseState? afterWrite,
    bool silent = false,
  }) async {
    final refresh = afterWrite != null;
    _logger.info('Getting exercises');
    final requestId = state.exercisesRequestId + 1;
    final limit = refresh ? query.offset + query.limit : query.limit;
    final offset = refresh ? 0 : query.offset;
    final loadKind = (!refresh && offset > 0)
        ? ListLoadKind.append
        : ListLoadKind.replace;
    emit(
      (afterWrite ?? state).copyWith(
        exercisesRequestId: requestId,
        pendingExercisesQuery: Nullable(query),
        pendingExercisesLoadKind: Nullable(loadKind),
        activeExercisesQuery: Nullable(query),
        error: silent ? null : const Nullable(null),
      ),
    );

    final result = await _exerciseService.getExercises(
      name: query.name,
      type: query.type,
      muscleGroup: query.muscleGroup,
      cardioBaseMode: query.cardioBaseMode,
      cardioUnitType: query.cardioUnitType,
      isFavorite: query.isFavorite,
      difficulty: query.difficulty,
      equipmentId: query.equipmentId,
      createdBy: query.createdBy,
      limit: limit,
      offset: offset,
    );
    if (isClosed || requestId != state.exercisesRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to get exercises, error: $error');
      if (silent) {
        emit(
          state.copyWith(
            pendingExercisesQuery: const Nullable(null),
            pendingExercisesLoadKind: const Nullable(null),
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
                  description: "Failed to get exercises",
                ),
              ),
              pendingExercisesQuery: const Nullable(null),
              pendingExercisesLoadKind: const Nullable(null),
              exercises: refresh ? const [] : null,
              exercisePagination: refresh
                  ? state.exercisePagination.copyWith(total: 0, offset: 0)
                  : null,
            ),
          );
          return;
      }
    }

    final page = result.value;
    emit(
      state.copyWith(
        exercises: offset > 0 ? [...state.exercises, ...page.data] : page.data,
        exercisePagination: query.copyWith(
          offset: page.offset,
          total: page.total,
        ),
        pendingExercisesQuery: const Nullable(null),
        pendingExercisesLoadKind: const Nullable(null),
        error: silent ? null : const Nullable(null),
      ),
    );
  }

  Future<void> _refreshExercises(
    ExerciseState afterWrite, {
    bool silent = false,
  }) {
    // A write can shift page boundaries. Reload the prefix for the latest query.
    final query =
        state.pendingExercisesQuery ??
        state.exercisePagination.copyWith(
          offset: max(
            0,
            state.exercises.length - state.exercisePagination.limit,
          ),
        );
    return _loadExercises(query, afterWrite: afterWrite, silent: silent);
  }

  Future<void> getExercise(int id) async {
    _logger.info('getExercise: getting exercise by id: $id');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));

    final result = await _exerciseService.getExercise(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get exercise, error: $error");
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
          return;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to get exercise",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    _logger.info('Exercise retrieved successfully');
    emit(
      state.copyWith(
        selectedExercise: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<ExerciseDto?> createExercise(
    ExerciseInput input, [
    CreatedBy createdBy = CreatedBy.user,
    String? draftScope,
  ]) async {
    _logger.info('createExercise: creating exercise');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));
    final result = await _exerciseService.createExercise(
      input,
      createdBy,
      draftScope,
    );

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to create exercise, error: $error");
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
          return null;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to create exercise",
                ),
              ),
              isLoading: false,
            ),
          );
          return null;
      }
    }

    _logger.info('Exercise created successfully');
    final created = result.value;
    if (isClosed) return created;
    await _refreshExercises(
      state.copyWith(
        selectedExercise: Nullable(created),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return created;
  }

  Future<bool> updateExercise(
    int id,
    ExerciseInput input, {
    String? draftScope,
  }) async {
    _logger.info('updateExercise: updating exercise by id: $id');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));
    final result = await _exerciseService.updateExercise(
      id,
      input,
      draftScope: draftScope,
    );

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to update exercise, error: $error");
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
                  description: "Failed to update exercise",
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
      }
    }
    if (isClosed) return true;
    await _refreshExercises(
      state.copyWith(
        selectedExercise: Nullable(result.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<DuplicateEntityOutcome<ExerciseDto>> duplicateExercise(
    int id, {
    String? name,
  }) async {
    _logger.info('duplicateExercise: duplicating exercise id: $id');
    final result = await _exerciseService.duplicateExercise(id, name: name);
    if (result.isErr()) {
      _logger.warning('Failed to duplicate exercise', result.error);
      return (value: null, errorMessage: result.error.description);
    }

    final duplicated = result.value;
    _logger.info('Exercise duplicated successfully');
    if (!isClosed) {
      await _refreshExercises(state, silent: true);
    }
    return (value: duplicated, errorMessage: null);
  }

  Future<void> updateExerciseFavorite(int id, bool isFavorite) {
    return serializeFavorite(() async {
      if (isClosed) return;
      _logger.info(
        'updateExerciseFavorite: updating exercise favorite by id: $id',
      );
      emit(state.copyWith(isLoading: true, error: const Nullable(null)));
      final result = await _exerciseService.updateExerciseFavorite(
        id,
        isFavorite,
      );
      if (result.isErr()) {
        if (isClosed) return;
        final error = result.error;
        _logger.warning("Failed to update exercise favorite, error: $error");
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
            return;
          case SingleErrorTypes.operationFailure:
            emit(
              state.copyWith(
                error: Nullable(
                  ErrorState(
                    type: error.type.name,
                    description: "Failed to update exercise favorite",
                  ),
                ),
                isLoading: false,
              ),
            );
            return;
        }
      }
      final updatedExercise = result.value;
      if (isClosed) return;
      await _refreshExercises(
        state.copyWith(
          selectedExercise: state.selectedExercise?.id == id
              ? Nullable(updatedExercise)
              : null,
          isLoading: false,
          error: const Nullable(null),
        ),
      );
    });
  }

  Future<bool> deleteExercise(int id) async {
    _logger.info('deleteExercise: deleting exercise by id: $id');
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));
    final result = await _exerciseService.deleteExercise(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to delete exercise, error: $error");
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
                  description: "Failed to delete exercise",
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
      }
    }

    if (isClosed) return true;
    await _refreshExercises(
      state.copyWith(
        selectedExercise: state.selectedExercise?.id == id
            ? const Nullable(null)
            : null,
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<void> getEquipments({
    String? name,
    EquipmentRarity? rarity,
    bool isFavorite = false,
    CreatedBy? createdBy,
    required int limit,
    required int offset,
  }) async {
    _logger.info('getEquipments: fetching equipments');
    final requestId = state.equipmentsRequestId + 1;
    final query = EquipmentPagination(
      name: name ?? '',
      rarity: rarity,
      isFavorite: isFavorite,
      createdBy: createdBy,
      limit: limit,
      offset: offset,
      total: state.equipmentPagination.total,
    );
    final loadKind = offset > 0 ? ListLoadKind.append : ListLoadKind.replace;
    emit(
      state.copyWith(
        equipmentsRequestId: requestId,
        pendingEquipmentsQuery: Nullable(query),
        pendingEquipmentsLoadKind: Nullable(loadKind),
        activeEquipmentsQuery: Nullable(query),
        error: const Nullable(null),
      ),
    );

    final result = await _exerciseService.getEquipments(
      name: name,
      rarity: rarity,
      isFavorite: isFavorite,
      createdBy: createdBy,
      limit: limit,
      offset: offset,
    );
    if (isClosed || requestId != state.equipmentsRequestId) return;

    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to fetch equipments, error: $error");
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: error.type.name,
              description: "Failed to fetch equipments",
            ),
          ),
          pendingEquipmentsQuery: const Nullable(null),
          pendingEquipmentsLoadKind: const Nullable(null),
        ),
      );
      return;
    }

    final paginatedData = result.value;
    emit(
      state.copyWith(
        equipments: offset > 0
            ? [...state.equipments, ...paginatedData.data]
            : paginatedData.data,
        equipmentPagination: query.copyWith(
          limit: paginatedData.limit,
          offset: paginatedData.offset,
          total: paginatedData.total,
        ),
        pendingEquipmentsQuery: const Nullable(null),
        pendingEquipmentsLoadKind: const Nullable(null),
        error: const Nullable(null),
      ),
    );
  }

  Future<void> getEquipment(int id) async {
    _logger.info('getEquipment: getting equipment by id: $id');
    emit(state.copyWith(isLoading: true));

    final result = await _exerciseService.getEquipment(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning("Failed to get equipment, error: $error");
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
          return;
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to get equipment",
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    final equipment = result.value;
    final exercisesResult = await _exerciseService.getExercisesByEquipmentId(
      id,
    );
    if (exercisesResult.isErr()) {
      final error = exercisesResult.error;
      _logger.warning("Failed to get exercises for equipment, error: $error");
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: error.type.name,
              description: "Failed to get exercises for equipment",
            ),
          ),
          isLoading: false,
        ),
      );
      return;
    }

    _logger.info('Equipment retrieved successfully');
    emit(
      state.copyWith(
        selectedEquipment: Nullable(
          SelectedEquipment(
            equipment: equipment,
            relatedExercises: exercisesResult.value,
          ),
        ),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<bool> createEquipment(
    EquipmentInput input, [
    CreatedBy createdBy = CreatedBy.user,
  ]) async {
    final created = await _createEquipment(
      input,
      createdBy: createdBy,
      selectCreated: true,
    );
    return created != null;
  }

  /// Creates equipment without overwriting `state.selectedEquipment` so an
  /// underlying [EquipmentDetailsScreen] stays intact on the back stack.
  Future<EquipmentDto?> createEquipmentInline(
    EquipmentInput input, [
    CreatedBy createdBy = CreatedBy.user,
  ]) => _createEquipment(input, createdBy: createdBy, selectCreated: false);

  bool get _hasEquipmentSelection =>
      state.hasLoadedEquipmentSelection || state.equipmentSelection.isNotEmpty;

  Map<int, String>? _withEquipmentSelectionEntry(int id, String name) =>
      _hasEquipmentSelection ? {...state.equipmentSelection, id: name} : null;

  Future<EquipmentDto?> _createEquipment(
    EquipmentInput input, {
    required CreatedBy createdBy,
    required bool selectCreated,
  }) async {
    _logger.info('createEquipment: creating equipment');
    emit(state.copyWith(isLoading: true));

    final result = await _exerciseService.createEquipment(input, createdBy);
    if (result.isErr()) {
      if (isClosed) return null;
      final error = result.error;
      _logger.warning('Failed to create equipment, error: $error');
      switch (error.type) {
        case OperationErrorTypes.invalidInput:
        case OperationErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to create equipment",
                ),
              ),
              isLoading: false,
            ),
          );
          return null;
      }
    }

    final created = result.value;
    if (isClosed) return created;

    final nextMutationVersion = state.equipmentSelectionMutationVersion + 1;
    final mergedSelection = _withEquipmentSelectionEntry(
      created.id,
      created.name,
    );
    final selectedValue = selectCreated
        ? Nullable(SelectedEquipment(equipment: created, relatedExercises: []))
        : null;
    final shouldHealCatalog =
        !state.hasLoadedEquipmentSelection &&
        state.equipmentSelectionLoadFailed;
    final hasLoadedList =
        state.equipments.isNotEmpty ||
        state.activeEquipmentsQuery != null ||
        state.pendingEquipmentsQuery != null;

    if (!hasLoadedList) {
      _logger.info('Equipment created successfully');
      emit(
        state.copyWith(
          isLoading: false,
          selectedEquipment: selectedValue,
          equipmentSelectionMutationVersion: nextMutationVersion,
          equipmentSelection: mergedSelection,
          error: const Nullable(null),
        ),
      );
    } else {
      final pagination = state.effectiveEquipmentsQuery;
      final refreshRequestId = state.equipmentsRequestId + 1;
      emit(
        state.copyWith(
          equipmentsRequestId: refreshRequestId,
          pendingEquipmentsQuery: const Nullable(null),
          pendingEquipmentsLoadKind: const Nullable(null),
          equipmentSelectionMutationVersion: nextMutationVersion,
          equipmentSelection: mergedSelection,
        ),
      );
      final reloadLimit = max(pagination.limit, state.equipments.length);
      final equipmentsResult = await _exerciseService.getEquipments(
        name: pagination.name,
        rarity: pagination.rarity,
        isFavorite: pagination.isFavorite,
        createdBy: pagination.createdBy,
        limit: reloadLimit,
        offset: 0,
      );
      if (isClosed) return created;
      final postRefreshMergedSelection =
          state.equipmentSelectionMutationVersion == nextMutationVersion
          ? _withEquipmentSelectionEntry(created.id, created.name)
          : null;
      if (equipmentsResult.isErr()) {
        _logger.warning(
          "Failed to refresh equipments after create, error: ${equipmentsResult.error}",
        );
        emit(
          state.copyWith(
            isLoading: false,
            selectedEquipment: selectedValue,
            equipmentSelection: postRefreshMergedSelection,
            error: const Nullable(null),
          ),
        );
      } else {
        final paginatedData = equipmentsResult.value;
        final equipmentsCurrent = state.equipmentsRequestId == refreshRequestId;
        _logger.info('Equipment created successfully');
        emit(
          state.copyWith(
            isLoading: false,
            equipments: equipmentsCurrent ? paginatedData.data : null,
            equipmentPagination: equipmentsCurrent
                ? pagination.copyWith(
                    name: pagination.name,
                    limit: pagination.limit,
                    offset: 0,
                    total: paginatedData.total,
                  )
                : null,
            selectedEquipment: selectedValue,
            equipmentSelection: postRefreshMergedSelection,
            error: const Nullable(null),
          ),
        );
      }
    }

    if (shouldHealCatalog) {
      unawaited(getSelectionEquipments());
    }
    return created;
  }

  Future<bool> deleteEquipment(int id) async {
    _logger.info('deleteEquipment: deleting equipment');
    emit(state.copyWith(isLoading: true));

    final result = await _exerciseService.deleteEquipment(id);
    if (result.isErr()) {
      final error = result.error;
      _logger.warning('Failed to delete equipment, error: $error');
      if (isClosed) return false;
      switch (error.type) {
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Equipment not found",
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to delete equipment",
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
      }
    }

    if (isClosed) return true;
    final pagination =
        state.pendingEquipmentsQuery ?? state.equipmentPagination;
    final wasInPage = state.equipments.any((e) => e.id == id);
    final nextTotal = wasInPage && pagination.total > 0
        ? pagination.total - 1
        : pagination.total;
    _logger.info('Equipment deleted successfully');
    emit(
      state.copyWith(
        isLoading: false,
        equipmentsRequestId: state.equipmentsRequestId + 1,
        equipmentSelectionMutationVersion:
            state.equipmentSelectionMutationVersion + 1,
        pendingEquipmentsQuery: const Nullable(null),
        pendingEquipmentsLoadKind: const Nullable(null),
        equipments: state.equipments.where((e) => e.id != id).toList(),
        selectedEquipment: state.selectedEquipment?.equipment.id == id
            ? const Nullable(null)
            : null,
        equipmentPagination: pagination.copyWith(total: nextTotal),
        equipmentSelection: _hasEquipmentSelection
            ? (Map<int, String>.of(state.equipmentSelection)..remove(id))
            : null,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<void> updateEquipmentFavorite(int id, bool isFavorite) {
    return serializeFavorite(() async {
      if (isClosed) return;
      _logger.info(
        'updateEquipmentFavorite: updating equipment favorite by id: $id',
      );
      emit(state.copyWith(isLoading: true));
      final result = await _exerciseService.updateEquipmentFavorite(
        id,
        isFavorite,
      );
      if (result.isErr()) {
        if (isClosed) return;
        final error = result.error;
        _logger.warning("Failed to update equipment favorite, error: $error");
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
            return;
          case SingleErrorTypes.operationFailure:
            emit(
              state.copyWith(
                error: Nullable(
                  ErrorState(
                    type: error.type.name,
                    description: "Failed to update equipment favorite",
                  ),
                ),
                isLoading: false,
              ),
            );
            return;
        }
      }
      final updatedEquipment = result.value;
      if (isClosed) return;
      final selected = state.selectedEquipment;
      final pagination =
          state.pendingEquipmentsQuery ?? state.equipmentPagination;
      final refreshRequestId = state.equipmentsRequestId + 1;
      emit(
        state.copyWith(
          equipmentsRequestId: refreshRequestId,
          pendingEquipmentsQuery: const Nullable(null),
          pendingEquipmentsLoadKind: const Nullable(null),
        ),
      );
      List<EquipmentDto>? refreshedEquipments;
      EquipmentPagination? refreshedPagination;

      if (pagination.isFavorite) {
        final reloadLimit = max(pagination.limit, state.equipments.length);
        final equipmentsResult = await _exerciseService.getEquipments(
          name: pagination.name,
          rarity: pagination.rarity,
          isFavorite: pagination.isFavorite,
          createdBy: pagination.createdBy,
          limit: reloadLimit,
          offset: 0,
        );
        if (isClosed) return;
        final isCurrent = state.equipmentsRequestId == refreshRequestId;
        if (!isCurrent) {
          emit(
            state.copyWith(
              selectedEquipment: selected?.equipment.id == id
                  ? Nullable(selected!.copyWith(equipment: updatedEquipment))
                  : null,
              isLoading: false,
              error: const Nullable(null),
            ),
          );
          return;
        }
        if (equipmentsResult.isOk()) {
          refreshedEquipments = equipmentsResult.value.data;
          refreshedPagination = pagination.copyWith(
            limit: pagination.limit,
            offset: 0,
            total: equipmentsResult.value.total,
          );
        } else {
          _logger.warning(
            'Failed to refresh favorite equipments after toggle: ${equipmentsResult.error}',
          );
          final wasInList = state.equipments.any((e) => e.id == id);
          refreshedEquipments = !isFavorite
              ? state.equipments.where((e) => e.id != id).toList()
              : wasInList
              ? state.equipments
                    .map((e) => e.id == id ? updatedEquipment : e)
                    .toList()
              : [updatedEquipment, ...state.equipments];
          refreshedPagination = pagination.copyWith(
            total: !isFavorite && wasInList && pagination.total > 0
                ? pagination.total - 1
                : isFavorite && !wasInList
                ? pagination.total + 1
                : pagination.total,
          );
        }
      } else {
        refreshedEquipments = state.equipments
            .map((e) => e.id == id ? updatedEquipment : e)
            .toList();
      }

      emit(
        state.copyWith(
          selectedEquipment: selected?.equipment.id == id
              ? Nullable(selected!.copyWith(equipment: updatedEquipment))
              : null,
          equipments: refreshedEquipments,
          equipmentPagination: refreshedPagination,
          isLoading: false,
          error: const Nullable(null),
        ),
      );
    });
  }

  Future<bool> updateEquipment(int id, EquipmentInput input) async {
    _logger.info('updateEquipment: updating equipment');
    emit(state.copyWith(isLoading: true));

    final result = await _exerciseService.updateEquipment(id, input);
    if (result.isErr()) {
      if (isClosed) return false;
      final error = result.error;
      _logger.warning('Failed to update equipment, error: $error');
      switch (error.type) {
        case SingleErrorTypes.notFound:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Equipment not found",
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
        case SingleErrorTypes.invalidInput:
        case SingleErrorTypes.operationFailure:
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: "Failed to update equipment",
                ),
              ),
              isLoading: false,
            ),
          );
          return false;
      }
    }

    if (isClosed) return true;
    final nextMutationVersion = state.equipmentSelectionMutationVersion + 1;
    emit(
      state.copyWith(
        equipmentSelectionMutationVersion: nextMutationVersion,
        equipmentSelection: _withEquipmentSelectionEntry(
          result.value.id,
          result.value.name,
        ),
      ),
    );

    final exercisesResult = await _exerciseService.getExercisesByEquipmentId(
      id,
    );
    if (isClosed) return true;
    if (exercisesResult.isErr()) {
      _logger.warning(
        "Failed to refresh exercises for equipment after update, error: ${exercisesResult.error}",
      );
    }

    final pagination =
        state.pendingEquipmentsQuery ?? state.equipmentPagination;
    final refreshRequestId = state.equipmentsRequestId + 1;
    emit(
      state.copyWith(
        equipmentsRequestId: refreshRequestId,
        pendingEquipmentsQuery: const Nullable(null),
        pendingEquipmentsLoadKind: const Nullable(null),
      ),
    );
    final reloadLimit = max(pagination.limit, state.equipments.length);
    final equipmentsResult = await _exerciseService.getEquipments(
      name: pagination.name,
      rarity: pagination.rarity,
      isFavorite: pagination.isFavorite,
      createdBy: pagination.createdBy,
      limit: reloadLimit,
      offset: 0,
    );
    if (isClosed) return true;
    final updatedSelection = _withEquipmentSelectionEntry(
      result.value.id,
      result.value.name,
    );
    if (equipmentsResult.isErr()) {
      _logger.warning(
        "Failed to refresh equipments after update, error: ${equipmentsResult.error}",
      );
      emit(
        state.copyWith(
          isLoading: false,
          selectedEquipment: Nullable(
            SelectedEquipment(
              equipment: result.value,
              relatedExercises: exercisesResult.isOk()
                  ? exercisesResult.value
                  : state.selectedEquipment?.relatedExercises ?? const [],
            ),
          ),
          equipmentSelection: updatedSelection,
          error: const Nullable(null),
        ),
      );
      return true;
    }

    final paginatedData = equipmentsResult.value;
    final equipmentsCurrent = state.equipmentsRequestId == refreshRequestId;
    _logger.info('Equipment updated successfully');
    emit(
      state.copyWith(
        isLoading: false,
        equipments: equipmentsCurrent ? paginatedData.data : null,
        equipmentPagination: equipmentsCurrent
            ? pagination.copyWith(
                name: pagination.name,
                limit: pagination.limit,
                offset: 0,
                total: paginatedData.total,
              )
            : null,
        selectedEquipment: Nullable(
          SelectedEquipment(
            equipment: result.value,
            relatedExercises: exercisesResult.isOk()
                ? exercisesResult.value
                : state.selectedEquipment?.relatedExercises ?? const [],
          ),
        ),
        equipmentSelection: updatedSelection,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<bool> getSelectionEquipments() =>
      _loadSelectionEquipments(retriesRemaining: 1);

  Future<bool> _loadSelectionEquipments({required int retriesRemaining}) async {
    final requestId = state.equipmentSelectionRequestId + 1;
    final startMutationVersion = state.equipmentSelectionMutationVersion;
    emit(
      state.copyWith(
        equipmentSelectionRequestId: requestId,
        isLoadingEquipmentsSelection: true,
        equipmentSelectionLoadFailed: false,
        error: const Nullable(null),
      ),
    );
    final equipmentsResult = await _exerciseService.getAllEquipments();
    if (isClosed || requestId != state.equipmentSelectionRequestId) {
      return false;
    }
    if (state.equipmentSelectionMutationVersion != startMutationVersion) {
      if (retriesRemaining > 0) {
        return _loadSelectionEquipments(retriesRemaining: retriesRemaining - 1);
      }
      _logger.warning(
        'Skipped stale equipment selection snapshot after repeated mutations',
      );
      emit(
        state.copyWith(
          isLoadingEquipmentsSelection: false,
          hasLoadedEquipmentSelection: false,
          equipmentSelectionLoadFailed: true,
          error: const Nullable(null),
        ),
      );
      return false;
    }
    if (equipmentsResult.isErr()) {
      final error = equipmentsResult.error;
      _logger.warning("Failed to get equipments, error: $error");
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: error.type.name,
              description: "Failed to get equipments",
            ),
          ),
          isLoadingEquipmentsSelection: false,
          hasLoadedEquipmentSelection: false,
          equipmentSelectionLoadFailed: true,
        ),
      );
      return false;
    }
    emit(
      state.copyWith(
        isLoadingEquipmentsSelection: false,
        hasLoadedEquipmentSelection: true,
        equipmentSelectionLoadFailed: false,
        equipmentSelection: equipmentsResult.value.fold<Map<int, String>>({}, (
          previousValue,
          element,
        ) {
          previousValue[element.id] = element.name;
          return previousValue;
        }),
        error: const Nullable(null),
      ),
    );
    return true;
  }

  /// Refreshes exercise and equipment lists after a starter pack install or
  /// update while preserving active filters and avoiding parallel `isLoading`
  /// races on this Cubit.
  Future<void> refreshAfterSeedInstall() async {
    if (isClosed) return;
    final pagination = state.pendingExercisesQuery ?? state.exercisePagination;
    await getExercises(
      name: pagination.name,
      type: pagination.type,
      muscleGroup: pagination.muscleGroup,
      cardioBaseMode: pagination.cardioBaseMode,
      cardioUnitType: pagination.cardioUnitType,
      difficulty: pagination.difficulty,
      equipmentId: pagination.equipmentId,
      limit: pagination.limit,
      offset: 0,
      isFavourite: pagination.isFavorite,
      createdBy: pagination.createdBy,
    );
    if (isClosed) return;
    final eqPagination =
        state.pendingEquipmentsQuery ?? state.equipmentPagination;
    await getEquipments(
      name: eqPagination.name,
      rarity: eqPagination.rarity,
      isFavorite: eqPagination.isFavorite,
      createdBy: eqPagination.createdBy,
      limit: eqPagination.limit,
      offset: 0,
    );
    if (isClosed) return;
    if (state.hasLoadedEquipmentSelection ||
        state.equipmentSelection.isNotEmpty ||
        state.equipmentSelectionLoadFailed ||
        state.isLoadingEquipmentsSelection) {
      await getSelectionEquipments();
    }
  }

  Future<void> getSelectionExercises({
    ExerciseType? type,
    MuscleGroup? muscleGroup,
    CardioBaseMode? cardioBaseMode,
    CardioUnitType? cardioUnitType,
    String name = "",
    bool isFavorite = false,
  }) async {
    final requestId = state.selectionExercisesRequestId + 1;
    emit(
      state.copyWith(
        selectionExercisesRequestId: requestId,
        isSelectionLoading: true,
        error: const Nullable(null),
      ),
    );
    final exercisesResult = await _exerciseService.getAllExercises(
      type: type,
      muscleGroup: muscleGroup,
      cardioBaseMode: cardioBaseMode,
      cardioUnitType: cardioUnitType,
      name: name,
      isFavorite: isFavorite,
    );
    if (isClosed || requestId != state.selectionExercisesRequestId) return;
    if (exercisesResult.isErr()) {
      final error = exercisesResult.error;
      _logger.warning("Failed to get exercises, error: $error");
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(
              type: error.type.name,
              description: "Failed to get exercises",
            ),
          ),
          isSelectionLoading: false,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        isSelectionLoading: false,
        lastCompletedSelectionRequestId: requestId,
        exerciseSelection: exercisesResult.value,
        error: const Nullable(null),
      ),
    );
  }
}
