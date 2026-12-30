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
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/enums.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/states/workout_state.dart';
import '../view_models/workout_cubit.dart';
import '../widgets/details/create_workout_modal.dart';
import '../widgets/workouts_list.dart';

class WorkoutsScreen extends StatefulWidget {
  static const name = "workouts";

  const WorkoutsScreen({super.key});

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  final ScrollController _scrollController = ScrollController();
  late final _SharedWorkoutSearchDraft _draft;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<WorkoutCubit>();
    final pagination = cubit.state.effectiveWorkoutsQuery;
    _draft = _SharedWorkoutSearchDraft(
      name: pagination.name,
      difficulty: pagination.difficulty,
      isFavorite: pagination.isFavorite,
      createdBy: pagination.createdBy,
    );

    if (cubit.state.workouts.isEmpty &&
        cubit.state.pendingWorkoutsQuery == null) {
      cubit.getWorkouts(
        name: pagination.name,
        difficulty: pagination.difficulty,
        muscleGroup: pagination.muscleGroup,
        isFavorite: pagination.isFavorite,
        createdBy: pagination.createdBy,
        type: pagination.type,
        limit: 20,
        offset: 0,
      );
    }

    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isBottom) {
      final cubit = context.read<WorkoutCubit>();
      if (cubit.state.pendingWorkoutsQuery == null &&
          !cubit.state.isWorkoutsStale &&
          cubit.state.pagination.total > cubit.state.workouts.length) {
        final pagination = cubit.state.pagination;
        cubit.getWorkouts(
          name: pagination.name,
          difficulty: pagination.difficulty,
          muscleGroup: pagination.muscleGroup,
          isFavorite: pagination.isFavorite,
          createdBy: pagination.createdBy,
          type: pagination.type,
          offset: cubit.state.workouts.length,
          limit: 20,
        );
      }
    }
  }

  void _retrySearch() {
    final cubit = context.read<WorkoutCubit>();
    final query = cubit.state.effectiveWorkoutsQuery;
    cubit.getWorkouts(
      name: query.name,
      difficulty: query.difficulty,
      muscleGroup: query.muscleGroup,
      isFavorite: query.isFavorite,
      createdBy: query.createdBy,
      type: query.type,
      limit: 20,
      offset: 0,
    );
    _scrollController.resetToTop();
  }

  bool get _isBottom {
    if (!_scrollController.hasClients) return false;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    return currentScroll >= (maxScroll * 0.9);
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
      ..isFavorite = isFavourite
      ..createdBy = createdBy;
  }

  void _onTypeChanged(ExerciseType nextType) {
    context.read<WorkoutCubit>().getWorkouts(
      name: _draft.name,
      difficulty: _draft.difficulty,
      muscleGroup: null,
      isFavorite: _draft.isFavorite,
      createdBy: _draft.createdBy,
      type: nextType,
      limit: 20,
      offset: 0,
    );
    _scrollController.resetToTop();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final route = ModalRoute.of(context);

    return AppScaffold(
      title: 'Workouts',
      body: Padding(
        padding: EdgeInsets.all(sizes.viewPadding),
        child: BlocConsumer<WorkoutCubit, WorkoutState>(
          buildWhen: (previous, current) =>
              previous.workouts != current.workouts ||
              previous.pagination != current.pagination ||
              previous.activeWorkoutsQuery != current.activeWorkoutsQuery ||
              previous.pendingWorkoutsQuery != current.pendingWorkoutsQuery ||
              previous.pendingWorkoutsLoadKind !=
                  current.pendingWorkoutsLoadKind ||
              previous.isWorkoutsStale != current.isWorkoutsStale,
          listenWhen: (previous, current) =>
              (route?.isCurrent ?? true) &&
              previous.error != current.error &&
              current.error != null,
          listener: (context, state) {
            if (state.error == null) {
              return;
            }
            AppSnackBar.showError(context, state.error!.description);
          },
          builder: (context, state) {
            final effectiveQuery = state.effectiveWorkoutsQuery;
            final activeType = effectiveQuery.type;
            final isCardio = activeType == ExerciseType.cardio;
            final isCrossTab = state.isCrossTabWorkoutsReload;
            final isLoadingInitial = state.isLoadingWorkoutsInitial;
            final isRefreshing = state.isRefreshingWorkouts && !isCrossTab;
            final isLoadingMore = state.isLoadingMoreWorkouts;
            final isStale = state.isWorkoutsStale;

            return Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                ExerciseTypeToggle(
                  key: const ValueKey('workout-search-type-toggle'),
                  selectedType: activeType,
                  enabled: true,
                  onChanged: _onTypeChanged,
                ),
                SizedBox(height: sizes.inputSpacing),
                CommonEntitySearchForm(
                  isLoading: false,
                  nameLabel: "Workouts",
                  initialName: _draft.name,
                  initialDifficulty: _draft.difficulty,
                  initialMuscleGroup: isCardio
                      ? null
                      : effectiveQuery.muscleGroup,
                  initialIsFavorite: _draft.isFavorite,
                  initialCreatedBy: _draft.createdBy,
                  showMuscleGroup: !isCardio,
                  showCreatedBy: true,
                  onSharedFiltersChanged: _updateDraft,
                  onSubmit:
                      ({
                        required difficulty,
                        required isFavourite,
                        required muscleGroup,
                        required equipmentId,
                        required name,
                        required createdBy,
                      }) {
                        _updateDraft(
                          name: name,
                          difficulty: difficulty,
                          equipmentId: equipmentId,
                          isFavourite: isFavourite,
                          createdBy: createdBy,
                        );
                        context.read<WorkoutCubit>().getWorkouts(
                          name: name,
                          difficulty: difficulty,
                          muscleGroup: isCardio ? null : muscleGroup,
                          type: activeType,
                          limit: 20,
                          offset: 0,
                          isFavorite: isFavourite,
                          createdBy: createdBy,
                        );
                        _scrollController.resetToTop();
                      },
                ),
                SizedBox(height: sizes.inputSpacing),
                Expanded(
                  child: LiveSearchResultsFrame(
                    key: const ValueKey('workouts-search-results-frame'),
                    isRefreshing: isRefreshing,
                    isStale: isStale,
                    hasItems: state.workouts.isNotEmpty,
                    onRetry: _retrySearch,
                    retryButtonKey: const ValueKey('workouts-search-retry'),
                    child: WorkoutsList(
                      isLoading: isLoadingInitial,
                      isReloading: isCrossTab,
                      isLoadingMore: isLoadingMore,
                      skeletonType: activeType,
                      workouts: state.workouts,
                      pagination: state.pagination,
                      scrollController: _scrollController,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: AppFab(
        key: const ValueKey('workout-add'),
        tooltip: 'Create workout',
        onPressed: () {
          final state = context.read<WorkoutCubit>().state;
          final activeType = state.effectiveWorkoutsQuery.type;
          final initialEditorType = activeType == ExerciseType.cardio
              ? EditorType.cardio
              : EditorType.basic;
          showAppModal(
            context: context,
            builder: (_) =>
                CreateWorkoutDialog(initialEditorType: initialEditorType),
          );
        },
      ),
    );
  }
}

final class _SharedWorkoutSearchDraft {
  String name;
  Difficulty? difficulty;
  bool isFavorite;
  CreatedBy? createdBy;

  _SharedWorkoutSearchDraft({
    required this.name,
    required this.difficulty,
    required this.isFavorite,
    required this.createdBy,
  });
}
