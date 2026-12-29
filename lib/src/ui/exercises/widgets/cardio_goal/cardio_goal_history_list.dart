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

import '../../../../data/repositories/exercises/dtos/cardio_goal_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../core/design_system/design_system.dart';
import '../../../home/view_models/profile_cubit.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import 'cardio_goal_history_card.dart';

final _skeletonHistoryGoal = CardioGoalDto(
  id: 0,
  name: 'Loading Cardio Goal...',
  mode: CardioBaseMode.units,
  targetQuantity: 5000,
  targetDurationSecs: 1500,
  exerciseId: 0,
  status: ProgressStatus.completed,
  startDate: DateTime(2026, 1, 1),
  completedAt: DateTime(2026, 1, 15),
  exercise: const ExerciseDto(
    id: 0,
    name: 'Loading Exercise Name...',
    description: '',
    details: CardioExerciseDetails(
      defaultMode: CardioBaseMode.units,
      unitType: CardioUnitType.distance,
      unit: 'm',
    ),
    createdBy: CreatedBy.system,
  ),
);

class CardioGoalHistoryList extends StatelessWidget {
  final bool shrinkWrap;
  final Units? units;
  final ScrollController? scrollController;
  final bool asSliver;

  const CardioGoalHistoryList({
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
          previous.isCardioGoalsLoading != current.isCardioGoalsLoading ||
          previous.cardioGoals != current.cardioGoals ||
          previous.activeCardioGoal != current.activeCardioGoal ||
          previous.cardioGoalPagination != current.cardioGoalPagination ||
          previous.cardioGoalsError != current.cardioGoalsError ||
          previous.isMutating != current.isMutating,
      builder: (context, state) {
        final history = state.cardioGoals
            .where((g) => g.id != state.activeCardioGoal?.id)
            .toList();
        final isInitialLoading = state.isCardioGoalsLoading && history.isEmpty;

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
            state.cardioGoals.length < state.cardioGoalPagination.total;
        final showLoadingMore =
            state.isCardioGoalsLoading &&
            !isInitialLoading &&
            history.isNotEmpty &&
            hasMore;
        final showLoadMoreError =
            !state.isCardioGoalsLoading &&
            history.isNotEmpty &&
            state.cardioGoalsError != null;
        final showFooter = showLoadingMore || showLoadMoreError;
        final itemCount = isInitialLoading
            ? 3
            : history.length + (showFooter ? 1 : 0);

        Widget itemBuilder(BuildContext context, int index) {
          if (isInitialLoading) {
            return CardioGoalHistoryCard(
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
                      state.cardioGoalsError!.description,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: sizes.fontSize),
                    ),
                    SizedBox(height: sizes.halfSpacing),
                    AppTextButton(
                      key: const ValueKey(
                        'cardio-goal-history-load-more-retry',
                      ),
                      isLoading: false,
                      isDense: true,
                      label: 'Retry',
                      icon: Icons.refresh,
                      onPressed: () {
                        final pagination = state.cardioGoalPagination;
                        context.read<ExerciseRecordCubit>().getCardioGoals(
                          exerciseId: pagination.exerciseId,
                          skipInProgress: pagination.skipInProgress,
                          limit: pagination.limit,
                          offset: state.cardioGoals.length,
                        );
                      },
                    ),
                  ],
                ),
              );
            }
            return AppSkeleton(
              enabled: true,
              child: CardioGoalHistoryCard(
                units: effectiveUnits,
                goal: _skeletonHistoryGoal,
                isSkeleton: true,
              ),
            );
          }

          return CardioGoalHistoryCard(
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
