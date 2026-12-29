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

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/exercises/dtos/strength_goal_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../data/utils/json_data.dart';
import '../../../core/design_system/design_system.dart';
import '../../../home/view_models/profile_cubit.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import 'strength_goal_history_card.dart';

final _skeletonHistoryGoal = StrengthGoalDto(
  id: 0,
  name: 'Loading Strength Goal...',
  targetReps: 5,
  targetWeight: 100000,
  targetMaxStrength: 116667,
  exerciseId: 0,
  status: ProgressStatus.completed,
  startDate: DateTime(2026, 1, 1),
  completedAt: DateTime(2026, 1, 15),
  exercise: const ExerciseDto(
    id: 0,
    name: 'Loading Exercise Name...',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: TargetMuscles(primary: {}, secondary: {}),
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  ),
);

class StrengthGoalHistoryList extends StatelessWidget {
  final bool shrinkWrap;
  final Units? units;
  final ScrollController? scrollController;
  final bool asSliver;

  const StrengthGoalHistoryList({
    super.key,
    this.shrinkWrap = false,
    this.units,
    this.scrollController,
    this.asSliver = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final effectiveUnits =
        units ??
        context.select((ProfileCubit c) => c.state.system?.units) ??
        Units.metric;

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      buildWhen: (previous, current) =>
          previous.isGoalsLoading != current.isGoalsLoading ||
          previous.strengthGoals != current.strengthGoals ||
          previous.activeStrengthGoal != current.activeStrengthGoal ||
          previous.strengthGoalPagination != current.strengthGoalPagination ||
          previous.goalsError != current.goalsError ||
          previous.isMutating != current.isMutating,
      builder: (context, state) {
        final history = state.strengthGoals
            .where((g) => g.id != state.activeStrengthGoal?.id)
            .toList();
        final isInitialLoading = state.isGoalsLoading && history.isEmpty;

        if (!isInitialLoading && history.isEmpty) {
          final empty = AppEmptyState.list(
            message: 'Empty history',
            illustration: const AppIllustration.compactEmptyState(
              assetPath: 'assets/svgs/empty_states/empty_history.svg',
            ),
          );
          return asSliver ? SliverToBoxAdapter(child: empty) : empty;
        }

        final hasMore =
            state.strengthGoals.length < state.strengthGoalPagination.total;
        final showLoadingMore =
            state.isGoalsLoading &&
            !isInitialLoading &&
            history.isNotEmpty &&
            hasMore;
        final showLoadMoreError =
            !state.isGoalsLoading &&
            history.isNotEmpty &&
            state.goalsError != null;
        final showFooter = showLoadingMore || showLoadMoreError;
        final itemCount = isInitialLoading
            ? 3
            : history.length + (showFooter ? 1 : 0);

        Widget itemBuilder(BuildContext context, int index) {
          if (isInitialLoading) {
            return StrengthGoalHistoryCard(
              units: effectiveUnits,
              goal: _skeletonHistoryGoal,
              isSkeleton: true,
            );
          }

          if (index == history.length) {
            if (showLoadMoreError) {
              return Padding(
                padding: EdgeInsets.all(sizes.padding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.goalsError!.description,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: sizes.fontSize),
                    ),
                    SizedBox(height: sizes.halfSpacing),
                    AppTextButton(
                      key: const ValueKey(
                        'strength-goal-history-load-more-retry',
                      ),
                      isLoading: false,
                      isDense: true,
                      label: 'Retry',
                      icon: Icons.refresh,
                      onPressed: () {
                        final pagination = state.strengthGoalPagination;
                        context.read<ExerciseRecordCubit>().getStrengthGoals(
                          exerciseId: pagination.exerciseId,
                          skipInProgress: pagination.skipInProgress,
                          limit: pagination.limit,
                          offset: state.strengthGoals.length,
                        );
                      },
                    ),
                  ],
                ),
              );
            }
            return AppSkeleton(
              enabled: true,
              child: StrengthGoalHistoryCard(
                units: effectiveUnits,
                goal: _skeletonHistoryGoal,
                isSkeleton: true,
              ),
            );
          }

          return StrengthGoalHistoryCard(
            units: effectiveUnits,
            goal: history[index],
            isMutating: state.isMutating,
          );
        }

        if (asSliver) {
          return AppSkeleton.sliver(
            enabled: isInitialLoading,
            sliver: SliverList.builder(
              itemCount: itemCount,
              itemBuilder: itemBuilder,
            ),
          );
        }

        return AppSkeleton(
          enabled: isInitialLoading,
          child: ListView.builder(
            controller: scrollController,
            shrinkWrap: shrinkWrap,
            physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
            itemCount: itemCount,
            itemBuilder: itemBuilder,
          ),
        );
      },
    );
  }
}
