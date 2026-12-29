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

import '../../../../../data/repositories/weight/dtos/weight_goal_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../home/view_models/profile_cubit.dart';
import '../../../../home/view_models/states/profile_state.dart';
import '../../../view_models/states/weight_record_state.dart';
import '../../../view_models/weight_record_cubit.dart';
import './weight_goal_card.dart';

class WeightGoalHistory extends StatefulWidget {
  final bool fillRemaining;
  final double bottomClearance;

  const WeightGoalHistory({
    super.key,
    this.fillRemaining = false,
    this.bottomClearance = 0,
  });

  @override
  State<WeightGoalHistory> createState() => _WeightGoalHistoryState();
}

class _WeightGoalHistoryState extends State<WeightGoalHistory> {
  @override
  void initState() {
    super.initState();
    final cubit = context.read<WeightRecordCubit>();

    if (cubit.state.weightGoals.isEmpty) {
      cubit.getWeightGoals(skipInProgress: true, offset: 0, limit: 20);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocBuilder<WeightRecordCubit, WeightRecordState>(
      builder: (context, weightState) {
        final headerSliver = SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: sizes.spacing),
            child: Text(
              'Weight Goals History',
              style: TextStyle(
                fontSize: sizes.titleFontSize,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.start,
            ),
          ),
        );

        if (!weightState.isLoadingGoals &&
            weightState.weightGoals.isEmpty &&
            weightState.goalsError != null) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: AppCard(
                  fullWidth: true,
                  child: AppErrorState(
                    title: 'Could not load weight goals history',
                    description: weightState.goalsError?.description,
                    actionLabel: 'Retry',
                    actionIcon: Icons.refresh,
                    actionButtonKey: const ValueKey(
                      'weight-goal-history-retry',
                    ),
                    onAction: () {
                      context.read<WeightRecordCubit>().getWeightGoals(
                        skipInProgress: true,
                        offset: 0,
                        limit: 20,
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

        final isInitialLoading =
            weightState.isLoadingGoals && weightState.weightGoals.isEmpty;
        final isLoadingMore =
            weightState.isLoadingGoals && weightState.weightGoals.isNotEmpty;
        final showLoadMoreError =
            !weightState.isLoadingGoals &&
            weightState.weightGoals.isNotEmpty &&
            weightState.goalsError != null;

        return BlocBuilder<ProfileCubit, ProfileState>(
          builder: (context, profileState) {
            final units = profileState.system?.units ?? Units.metric;

            if (isInitialLoading) {
              return SliverMainAxisGroup(
                slivers: [
                  headerSliver,
                  SliverToBoxAdapter(
                    child: AppSkeleton(
                      enabled: true,
                      child: Column(
                        children: [
                          for (var i = 0; i < 3; i++) ...[
                            if (i > 0) SizedBox(height: sizes.halfSpacing),
                            WeightGoalCard(
                              units: units,
                              weightGoal: WeightGoalDto.empty(),
                            ),
                          ],
                        ],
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

            if (weightState.weightGoals.isEmpty) {
              final emptyContent = AppEmptyState.list(
                message: 'Empty history',
                scrollable: !widget.fillRemaining,
                illustration: const AppIllustration.compactEmptyState(
                  assetPath: 'assets/svgs/empty_states/empty_history.svg',
                ),
              );
              return SliverMainAxisGroup(
                slivers: [
                  headerSliver,
                  if (widget.fillRemaining)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.only(
                          bottom: widget.bottomClearance,
                        ),
                        child: emptyContent,
                      ),
                    )
                  else ...[
                    SliverToBoxAdapter(child: emptyContent),
                    if (widget.bottomClearance > 0)
                      SliverToBoxAdapter(
                        child: SizedBox(height: widget.bottomClearance),
                      ),
                  ],
                ],
              );
            }

            return SliverMainAxisGroup(
              slivers: [
                headerSliver,
                SliverList.separated(
                  itemCount:
                      weightState.weightGoals.length + (isLoadingMore ? 1 : 0),
                  separatorBuilder: (_, _) =>
                      SizedBox(height: sizes.halfSpacing),
                  itemBuilder: (context, index) {
                    if (index >= weightState.weightGoals.length) {
                      return AppSkeleton(
                        enabled: true,
                        child: WeightGoalCard(
                          units: units,
                          weightGoal: WeightGoalDto.empty(),
                        ),
                      );
                    }
                    return WeightGoalCard(
                      units: units,
                      weightGoal: weightState.weightGoals[index],
                      isMutating: weightState.isMutating,
                    );
                  },
                ),
                if (showLoadMoreError)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: sizes.spacing),
                      child: AppCard(
                        fullWidth: true,
                        child: AppErrorState(
                          title: 'Could not load more goals',
                          description: weightState.goalsError!.description,
                          actionLabel: 'Retry',
                          actionIcon: Icons.refresh,
                          actionButtonKey: const ValueKey(
                            'weight-goal-history-load-more-retry',
                          ),
                          onAction: () {
                            final pagination = weightState.goalPagination;
                            context.read<WeightRecordCubit>().getWeightGoals(
                              skipInProgress: true,
                              offset: weightState.weightGoals.length,
                              limit: pagination.limit,
                            );
                          },
                        ),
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
      },
    );
  }
}
