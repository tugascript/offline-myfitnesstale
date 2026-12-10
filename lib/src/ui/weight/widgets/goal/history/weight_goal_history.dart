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
  const WeightGoalHistory({super.key});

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
        if (!weightState.isLoadingGoals &&
            weightState.weightGoals.isEmpty &&
            weightState.goalsError != null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Weight Goals History',
                style: TextStyle(
                  fontSize: sizes.titleFontSize,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.start,
              ),
              SizedBox(height: sizes.spacing),
              Expanded(
                child: SingleChildScrollView(
                  child: AppEmptyState(
                    emoji: '⚠️',
                    title: 'Could not load weight goals history',
                    actions: [
                      AppTextButton(
                        key: const ValueKey('weight-goal-history-retry'),
                        isLoading: false,
                        isDense: true,
                        label: 'Retry',
                        icon: Icons.refresh,
                        onPressed: () {
                          context.read<WeightRecordCubit>().getWeightGoals(
                            skipInProgress: true,
                            offset: 0,
                            limit: 20,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        final showLoadMoreError =
            !weightState.isLoadingGoals &&
            weightState.weightGoals.isNotEmpty &&
            weightState.goalsError != null;
        final hasMore =
            weightState.goalsError == null &&
            weightState.goalPagination.total > weightState.weightGoals.length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Weight Goals History',
              style: TextStyle(
                fontSize: sizes.titleFontSize,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.start,
            ),
            SizedBox(height: sizes.spacing),
            Expanded(
              child: BlocBuilder<ProfileCubit, ProfileState>(
                builder: (context, state) {
                  final units = state.system?.units ?? Units.metric;
                  return AppPaginatedList<WeightGoalDto>(
                    items: weightState.weightGoals,
                    isLoading:
                        weightState.isLoadingGoals &&
                        weightState.weightGoals.isEmpty,
                    isLoadingMore:
                        weightState.isLoadingGoals &&
                        weightState.weightGoals.isNotEmpty,
                    hasMore: hasMore,
                    padding: EdgeInsets.zero,
                    separatorSpacing: sizes.halfSpacing,
                    onLoadMore: () {
                      final pagination = weightState.goalPagination;
                      context.read<WeightRecordCubit>().getWeightGoals(
                        skipInProgress: true,
                        offset: weightState.weightGoals.length,
                        limit: pagination.limit,
                      );
                    },
                    emptyState: AppEmptyState.list(
                      message: 'Empty history',
                      icon: Icons.history,
                    ),
                    loadingPlaceholder: AppSkeleton(
                      enabled: true,
                      child: ListView.separated(
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: 3,
                        separatorBuilder: (_, _) =>
                            SizedBox(height: sizes.halfSpacing),
                        itemBuilder: (_, _) => WeightGoalCard(
                          units: units,
                          weightGoal: WeightGoalDto.empty(),
                        ),
                      ),
                    ),
                    itemBuilder: (context, weightGoal, index) =>
                        WeightGoalCard(units: units, weightGoal: weightGoal),
                  );
                },
              ),
            ),
            if (showLoadMoreError)
              Padding(
                padding: EdgeInsets.all(sizes.padding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      weightState.goalsError!.description,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: sizes.fontSize),
                    ),
                    SizedBox(height: sizes.halfSpacing),
                    AppTextButton(
                      key: const ValueKey(
                        'weight-goal-history-load-more-retry',
                      ),
                      isLoading: false,
                      isDense: true,
                      label: 'Retry',
                      icon: Icons.refresh,
                      onPressed: () {
                        final pagination = weightState.goalPagination;
                        context.read<WeightRecordCubit>().getWeightGoals(
                          skipInProgress: true,
                          offset: weightState.weightGoals.length,
                          limit: pagination.limit,
                        );
                      },
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
