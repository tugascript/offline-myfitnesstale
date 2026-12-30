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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/exercise_cubit.dart';
import '../view_models/states/exercise_state.dart';
import '../widgets/cardio_exercise_search_form.dart';
import '../widgets/exercises_list.dart';
import 'exercise_edit_screen.dart';

class ExercisesListScreen extends StatefulWidget {
  static const name = "exercises";

  const ExercisesListScreen({super.key});

  @override
  State<ExercisesListScreen> createState() => _ExercisesListScreenState();
}

class _ExercisesListScreenState extends State<ExercisesListScreen> {
  final ScrollController _scrollController = ScrollController();
  late final _SharedSearchDraft _draft;
  int _draftsRefreshKey = 0;

  @override
  void initState() {
    super.initState();
    final pagination = context
        .read<ExerciseCubit>()
        .state
        .effectiveExercisesQuery;
    _draft = _SharedSearchDraft(
      name: pagination.name,
      difficulty: pagination.difficulty,
      equipmentId: pagination.equipmentId,
      isFavorite: pagination.isFavorite,
      createdBy: pagination.createdBy,
    );
    _loadInitialData();
  }

  void _loadInitialData() {
    final cubit = context.read<ExerciseCubit>();
    if (!cubit.state.isLoadingEquipmentsSelection) {
      cubit.getSelectionEquipments();
    }
    if (cubit.state.exercises.isEmpty &&
        cubit.state.pendingExercisesQuery == null) {
      final pagination = cubit.state.effectiveExercisesQuery;
      cubit.getExercises(
        name: pagination.name,
        type: pagination.type,
        difficulty: pagination.difficulty,
        muscleGroup: pagination.muscleGroup,
        cardioBaseMode: pagination.cardioBaseMode,
        cardioUnitType: pagination.cardioUnitType,
        equipmentId: pagination.equipmentId,
        isFavourite: pagination.isFavorite,
        createdBy: pagination.createdBy,
        limit: 20,
        offset: 0,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _loadMore() {
    final cubit = context.read<ExerciseCubit>();
    if (cubit.state.pendingExercisesQuery == null &&
        !cubit.state.isExercisesStale &&
        cubit.state.exercisePagination.total > cubit.state.exercises.length) {
      final pagination = cubit.state.exercisePagination;
      cubit.getExercises(
        name: pagination.name,
        type: pagination.type,
        difficulty: pagination.difficulty,
        muscleGroup: pagination.muscleGroup,
        cardioBaseMode: pagination.cardioBaseMode,
        cardioUnitType: pagination.cardioUnitType,
        equipmentId: pagination.equipmentId,
        isFavourite: pagination.isFavorite,
        createdBy: pagination.createdBy,
        offset: cubit.state.exercises.length,
        limit: 20,
      );
    }
  }

  void _retrySearch() {
    final cubit = context.read<ExerciseCubit>();
    final query = cubit.state.effectiveExercisesQuery;
    cubit.getExercises(
      name: query.name,
      type: query.type,
      difficulty: query.difficulty,
      muscleGroup: query.muscleGroup,
      cardioBaseMode: query.cardioBaseMode,
      cardioUnitType: query.cardioUnitType,
      equipmentId: query.equipmentId,
      isFavourite: query.isFavorite,
      createdBy: query.createdBy,
      limit: 20,
      offset: 0,
    );
    _scrollController.resetToTop();
  }

  void _updateDraft({
    required String name,
    required Difficulty? difficulty,
    required int? equipmentId,
    required bool isFavourite,
    required CreatedBy? createdBy,
  }) {
    _draft
      ..name = name
      ..difficulty = difficulty
      ..equipmentId = equipmentId
      ..isFavorite = isFavourite
      ..createdBy = createdBy;
  }

  void _onTypeChanged(ExerciseType nextType) {
    context.read<ExerciseCubit>().getExercises(
      name: _draft.name,
      type: nextType,
      difficulty: _draft.difficulty,
      equipmentId: _draft.equipmentId,
      isFavourite: _draft.isFavorite,
      createdBy: _draft.createdBy,
      limit: 20,
      offset: 0,
    );
    _scrollController.resetToTop();
  }

  Future<void> _openCreate({
    required ExerciseType initialType,
    String? draftScope,
  }) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final query = <String, String>{'type': initialType.value};
      if (draftScope != null) {
        query['draftScope'] = draftScope;
      }
      final uri = Uri(path: Routes.exerciseCreate.name, queryParameters: query);
      await router.push(uri.toString());
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ExerciseEditScreen.create(
            initialType: initialType,
            draftScope: draftScope,
          ),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _draftsRefreshKey++);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: "Exercises",
      showBackButton: true,
      body: Padding(
        padding: EdgeInsets.all(sizes.viewPadding),
        child: BlocConsumer<ExerciseCubit, ExerciseState>(
          buildWhen: (previous, current) =>
              previous.exercises != current.exercises ||
              previous.exercisePagination != current.exercisePagination ||
              previous.activeExercisesQuery != current.activeExercisesQuery ||
              previous.pendingExercisesQuery != current.pendingExercisesQuery ||
              previous.pendingExercisesLoadKind !=
                  current.pendingExercisesLoadKind ||
              previous.isExercisesStale != current.isExercisesStale ||
              previous.equipmentSelection != current.equipmentSelection,
          listenWhen: (previous, current) =>
              (ModalRoute.of(context)?.isCurrent ?? true) &&
              previous.error != current.error &&
              current.error != null,
          listener: (context, state) {
            if (state.error == null) {
              return;
            }
            AppSnackBar.showError(context, state.error!.description);
          },
          builder: (context, state) {
            final pagination = state.exercisePagination;
            final effectiveQuery = state.effectiveExercisesQuery;
            final activeType = effectiveQuery.type;
            final isCardio = activeType == ExerciseType.cardio;
            final isCrossTab = state.isCrossTabExercisesReload;
            final isLoadingInitial = state.isLoadingExercisesInitial;
            final isRefreshing = state.isRefreshingExercises && !isCrossTab;
            final isLoadingMore = state.isLoadingMoreExercises;
            final isStale = state.isExercisesStale;

            return Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                UnpublishedEditors(
                  key: ValueKey(_draftsRefreshKey),
                  kinds: const ['exercise'],
                  onSelect: (entry) {
                    final rawType = entry.details['exerciseType'];
                    final type = rawType == ExerciseType.cardio.name
                        ? ExerciseType.cardio
                        : ExerciseType.strength;
                    _openCreate(initialType: type, draftScope: entry.scope);
                  },
                ),
                ExerciseTypeToggle(
                  key: const ValueKey('exercise-search-type-toggle'),
                  selectedType: activeType,
                  enabled: true,
                  onChanged: _onTypeChanged,
                ),
                SizedBox(height: sizes.inputSpacing),
                if (isCardio)
                  CardioExerciseSearchForm(
                    key: const ValueKey('cardio-exercise-search-form'),
                    isLoading: false,
                    initialName: _draft.name,
                    initialDifficulty: _draft.difficulty,
                    initialCardioBaseMode: effectiveQuery.cardioBaseMode,
                    initialCardioUnitType: effectiveQuery.cardioUnitType,
                    initialEquipmentId: _draft.equipmentId,
                    equipmentSelection: state.equipmentSelection,
                    initialIsFavorite: _draft.isFavorite,
                    initialCreatedBy: _draft.createdBy,
                    showCreatedBy: true,
                    onSharedFiltersChanged: _updateDraft,
                    onSubmit:
                        ({
                          String? name,
                          Difficulty? difficulty,
                          CardioBaseMode? cardioBaseMode,
                          CardioUnitType? cardioUnitType,
                          int? equipmentId,
                          bool isFavourite = false,
                          CreatedBy? createdBy,
                        }) {
                          _updateDraft(
                            name: name ?? '',
                            difficulty: difficulty,
                            equipmentId: equipmentId,
                            isFavourite: isFavourite,
                            createdBy: createdBy,
                          );
                          context.read<ExerciseCubit>().getExercises(
                            name: name,
                            type: ExerciseType.cardio,
                            difficulty: difficulty,
                            cardioBaseMode: cardioBaseMode,
                            cardioUnitType: cardioUnitType,
                            equipmentId: equipmentId,
                            isFavourite: isFavourite,
                            createdBy: createdBy,
                            limit: 20,
                            offset: 0,
                          );
                          _scrollController.resetToTop();
                        },
                  )
                else
                  CommonEntitySearchForm(
                    key: const ValueKey('strength-exercise-search-form'),
                    nameLabel: "Exercise",
                    isLoading: false,
                    initialName: _draft.name,
                    initialDifficulty: _draft.difficulty,
                    initialMuscleGroup: effectiveQuery.muscleGroup,
                    initialEquipmentId: _draft.equipmentId,
                    equipmentSelection: state.equipmentSelection,
                    initialIsFavorite: _draft.isFavorite,
                    initialCreatedBy: _draft.createdBy,
                    showCreatedBy: true,
                    collapsibleFilters: true,
                    onSharedFiltersChanged: _updateDraft,
                    onSubmit:
                        ({
                          required String name,
                          required Difficulty? difficulty,
                          required MuscleGroup? muscleGroup,
                          required int? equipmentId,
                          required bool isFavourite,
                          required CreatedBy? createdBy,
                        }) {
                          _updateDraft(
                            name: name,
                            difficulty: difficulty,
                            equipmentId: equipmentId,
                            isFavourite: isFavourite,
                            createdBy: createdBy,
                          );
                          context.read<ExerciseCubit>().getExercises(
                            name: name,
                            type: ExerciseType.strength,
                            difficulty: difficulty,
                            muscleGroup: muscleGroup,
                            equipmentId: equipmentId,
                            isFavourite: isFavourite,
                            createdBy: createdBy,
                            limit: 20,
                            offset: 0,
                          );
                          _scrollController.resetToTop();
                        },
                  ),
                SizedBox(height: sizes.inputSpacing),
                Expanded(
                  child: LiveSearchResultsFrame(
                    key: const ValueKey('exercises-search-results-frame'),
                    isRefreshing: isRefreshing,
                    isStale: isStale,
                    hasItems: state.exercises.isNotEmpty,
                    onRetry: _retrySearch,
                    retryButtonKey: const ValueKey('exercises-search-retry'),
                    child: ExercisesList(
                      isLoading: isLoadingInitial,
                      isReloading: isCrossTab,
                      isRefreshing: isRefreshing,
                      isLoadingMore: isLoadingMore,
                      skeletonType: activeType,
                      exercises: state.exercises,
                      scrollController: _scrollController,
                      hasMore:
                          !isStale && pagination.total > state.exercises.length,
                      onLoadMore: _loadMore,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: AppFab(
        key: const ValueKey('exercise-add'),
        tooltip: 'Create exercise',
        onPressed: () {
          final state = context.read<ExerciseCubit>().state;
          final initialType = state.effectiveExercisesQuery.type;
          _openCreate(initialType: initialType);
        },
      ),
    );
  }
}

final class _SharedSearchDraft {
  String name;
  Difficulty? difficulty;
  int? equipmentId;
  bool isFavorite;
  CreatedBy? createdBy;

  _SharedSearchDraft({
    required this.name,
    required this.difficulty,
    required this.equipmentId,
    required this.isFavorite,
    required this.createdBy,
  });
}
