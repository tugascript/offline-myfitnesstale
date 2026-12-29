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

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import './cardio_goal_history_list.dart';

class CardioGoalHistory extends StatefulWidget {
  final Units units;
  final bool asSliver;
  final double bottomClearance;

  const CardioGoalHistory({
    super.key,
    required this.units,
    this.asSliver = false,
    this.bottomClearance = 0,
  });

  @override
  State<CardioGoalHistory> createState() => _CardioGoalHistoryState();
}

class _CardioGoalHistoryState extends State<CardioGoalHistory> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }

    final cubit = context.read<ExerciseRecordCubit>();
    final state = cubit.state;
    final isNearBottom =
        _scrollController.offset >=
        _scrollController.position.maxScrollExtent * 0.9;
    final hasMore = state.cardioGoals.length < state.cardioGoalPagination.total;

    if (isNearBottom &&
        hasMore &&
        !state.isCardioGoalsLoading &&
        state.cardioGoalsError == null) {
      cubit.getCardioGoals(
        exerciseId: state.cardioGoalPagination.exerciseId,
        skipInProgress: state.cardioGoalPagination.skipInProgress,
        limit: state.cardioGoalPagination.limit,
        offset: state.cardioGoals.length,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final breakPoint = AppBreakPoint.fromContext(context);

    final header = Text(
      'Goal History',
      style: TextStyle(
        fontSize: sizes.titleFontSize,
        fontWeight: FontWeight.bold,
      ),
    );

    if (widget.asSliver) {
      return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
        builder: (context, state) {
          final history = state.cardioGoals
              .where((g) => g.id != state.activeCardioGoal?.id)
              .toList();

          final headerSliver = SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(bottom: sizes.spacing),
              child: header,
            ),
          );

          if (!state.isCardioGoalsLoading &&
              history.isEmpty &&
              state.cardioGoalsError != null) {
            return SliverMainAxisGroup(
              slivers: [
                headerSliver,
                SliverToBoxAdapter(
                  child: AppCard(
                    fullWidth: true,
                    padding: EdgeInsets.all(sizes.doublePadding),
                    child: AppErrorState(
                      title: 'Could not load cardio goals history',
                      actionLabel: 'Retry',
                      actionIcon: Icons.refresh,
                      actionButtonKey: const ValueKey(
                        'cardio-goal-history-retry',
                      ),
                      onAction: () {
                        final pagination = state.cardioGoalPagination;
                        context.read<ExerciseRecordCubit>().getCardioGoals(
                          exerciseId: pagination.exerciseId,
                          skipInProgress: pagination.skipInProgress,
                          limit: pagination.limit,
                          offset: 0,
                        );
                      },
                    ),
                  ),
                ),
                if (widget.bottomClearance > 0)
                  SliverToBoxAdapter(
                    child: SizedBox(height: widget.bottomClearance),
                  ),
              ],
            );
          }

          if (!state.isCardioGoalsLoading && history.isEmpty) {
            return SliverMainAxisGroup(
              slivers: [
                headerSliver,
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: widget.bottomClearance),
                    child: AppEmptyState.list(
                      message: 'Empty history',
                      scrollable: false,
                      illustration: const AppIllustration.compactEmptyState(
                        assetPath: 'assets/svgs/empty_states/empty_history.svg',
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: SizedBox(
                  height: breakPoint.height / 2,
                  child: CardioGoalHistoryList(
                    units: widget.units,
                    scrollController: _scrollController,
                  ),
                ),
              ),
              if (widget.bottomClearance > 0)
                SliverToBoxAdapter(
                  child: SizedBox(height: widget.bottomClearance),
                ),
            ],
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        SizedBox(height: sizes.spacing),
        BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
          builder: (context, state) {
            final history = state.cardioGoals
                .where((g) => g.id != state.activeCardioGoal?.id)
                .toList();

            if (!state.isCardioGoalsLoading &&
                history.isEmpty &&
                state.cardioGoalsError != null) {
              return AppCard(
                fullWidth: true,
                padding: EdgeInsets.all(sizes.doublePadding),
                child: AppErrorState(
                  title: 'Could not load cardio goals history',
                  actionLabel: 'Retry',
                  actionIcon: Icons.refresh,
                  actionButtonKey: const ValueKey('cardio-goal-history-retry'),
                  onAction: () {
                    final pagination = state.cardioGoalPagination;
                    context.read<ExerciseRecordCubit>().getCardioGoals(
                      exerciseId: pagination.exerciseId,
                      skipInProgress: pagination.skipInProgress,
                      limit: pagination.limit,
                      offset: 0,
                    );
                  },
                ),
              );
            }

            if (!state.isCardioGoalsLoading && history.isEmpty) {
              return AppEmptyState.list(
                message: 'Empty history',
                illustration: const AppIllustration.compactEmptyState(
                  assetPath: 'assets/svgs/empty_states/empty_history.svg',
                ),
              );
            }

            return SizedBox(
              height: breakPoint.height / 2,
              child: CardioGoalHistoryList(
                units: widget.units,
                scrollController: _scrollController,
              ),
            );
          },
        ),
      ],
    );
  }
}
