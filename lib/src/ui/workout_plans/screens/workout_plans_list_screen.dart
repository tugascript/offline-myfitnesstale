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
import '../view_models/states/workout_plan_state.dart';
import '../view_models/workout_plan_cubit.dart';
import '../widgets/editor/create_workout_plan_modal.dart';
import '../widgets/workout_plans_list.dart';

class WorkoutPlanListScreen extends StatefulWidget {
  const WorkoutPlanListScreen({super.key});

  @override
  State<WorkoutPlanListScreen> createState() => _WorkoutPlanListScreenState();
}

class _WorkoutPlanListScreenState extends State<WorkoutPlanListScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final cubit = context.read<WorkoutPlanCubit>();
    final cubitState = cubit.state;

    if (cubitState.workoutPlans.isEmpty &&
        cubitState.pendingWorkoutPlansQuery == null) {
      final query = cubitState.effectivePlansQuery;
      cubit.getWorkoutPlans(
        name: query.name,
        difficulty: query.difficulty,
        isFavorite: query.isFavorite,
        createdBy: query.createdBy,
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
      final cubit = context.read<WorkoutPlanCubit>();
      if (cubit.state.pendingWorkoutPlansQuery == null &&
          !cubit.state.isPlansStale &&
          cubit.state.pagination.total > cubit.state.workoutPlans.length) {
        final pagination = cubit.state.pagination;
        cubit.getWorkoutPlans(
          name: pagination.name,
          difficulty: pagination.difficulty,
          isFavorite: pagination.isFavorite,
          createdBy: pagination.createdBy,
          offset: cubit.state.workoutPlans.length,
        );
      }
    }
  }

  void _retrySearch() {
    final cubit = context.read<WorkoutPlanCubit>();
    final query = cubit.state.effectivePlansQuery;
    cubit.getWorkoutPlans(
      name: query.name,
      difficulty: query.difficulty,
      isFavorite: query.isFavorite,
      createdBy: query.createdBy,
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

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Workout Plans',
      body: Padding(
        padding: EdgeInsets.all(sizes.viewPadding),
        child: BlocConsumer<WorkoutPlanCubit, WorkoutPlanState>(
          buildWhen: (previous, current) =>
              previous.workoutPlans != current.workoutPlans ||
              previous.pagination != current.pagination ||
              previous.activeWorkoutPlansQuery !=
                  current.activeWorkoutPlansQuery ||
              previous.pendingWorkoutPlansQuery !=
                  current.pendingWorkoutPlansQuery ||
              previous.pendingWorkoutPlansLoadKind !=
                  current.pendingWorkoutPlansLoadKind ||
              previous.isPlansStale != current.isPlansStale,
          listenWhen: (previous, current) =>
              (ModalRoute.of(context)?.isCurrent ?? true) &&
              previous.error != current.error &&
              current.error != null,
          listener: (context, state) {
            if (state.error != null) {
              AppSnackBar.showError(
                context,
                'Error: ${state.error!.description}',
              );
            }
          },
          builder: (context, state) {
            final effectiveQuery = state.effectivePlansQuery;
            return Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                CommonEntitySearchForm(
                  nameLabel: 'Plans',
                  isLoading: false,
                  initialName: effectiveQuery.name,
                  initialDifficulty: effectiveQuery.difficulty,
                  initialIsFavorite: effectiveQuery.isFavorite,
                  initialCreatedBy: effectiveQuery.createdBy,
                  showMuscleGroup: false,
                  showCreatedBy: true,
                  onSubmit:
                      ({
                        required String name,
                        required Difficulty? difficulty,
                        required MuscleGroup? muscleGroup,
                        required int? equipmentId,
                        required bool isFavourite,
                        required CreatedBy? createdBy,
                      }) {
                        context.read<WorkoutPlanCubit>().getWorkoutPlans(
                          name: name,
                          difficulty: difficulty,
                          isFavorite: isFavourite,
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
                    key: const ValueKey('workout-plans-search-results-frame'),
                    isRefreshing: state.isRefreshingPlans,
                    isStale: state.isPlansStale,
                    hasItems: state.workoutPlans.isNotEmpty,
                    onRetry: _retrySearch,
                    retryButtonKey: const ValueKey(
                      'workout-plans-search-retry',
                    ),
                    child: WorkoutPlansList(
                      isLoading: state.isLoadingPlansInitial,
                      isLoadingMore: state.isLoadingMorePlans,
                      workoutPlans: state.workoutPlans,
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
        key: const ValueKey('workout-plan-add'),
        tooltip: 'Create workout plan',
        onPressed: () {
          showAppModal(
            context: context,
            builder: (_) => const CreateWorkoutPlanModal(),
          );
        },
      ),
    );
  }
}
