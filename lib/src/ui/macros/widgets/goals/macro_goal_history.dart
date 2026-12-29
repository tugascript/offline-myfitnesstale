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

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import './macro_goal_card.dart';

const List<MacroGoalDto> _skeletonHistoryGoals = [
  MacroGoalDto(
    id: -1,
    name: 'Previous Macro Goal',
    targetCalories: 2200,
    targetProtein: 165,
    targetCarbs: 220,
    targetFat: 70,
    targetWaterIntakeMl: 2500,
    isActive: false,
    phase: WeightGoalPhase.bulk,
  ),
  MacroGoalDto(
    id: -2,
    name: 'Earlier Macro Goal',
    targetCalories: 2000,
    targetProtein: 150,
    targetCarbs: 200,
    targetFat: 65,
    targetWaterIntakeMl: 2500,
    isActive: false,
    phase: WeightGoalPhase.maintain,
  ),
  MacroGoalDto(
    id: -3,
    name: 'Initial Macro Goal',
    targetCalories: 1800,
    targetProtein: 150,
    targetCarbs: 170,
    targetFat: 55,
    targetWaterIntakeMl: 2500,
    isActive: false,
    phase: WeightGoalPhase.cut,
  ),
];

class MacroGoalHistory extends StatelessWidget {
  final List<MacroGoalDto> goals;
  final int? activeGoalId;
  final bool isLoading;
  final bool hasLoaded;
  final bool hasError;
  final String? errorDescription;
  final VoidCallback? onRetry;
  final VoidCallback? onLoadMoreRetry;
  final bool fillRemaining;
  final double bottomClearance;

  const MacroGoalHistory({
    super.key,
    required this.goals,
    this.activeGoalId,
    this.isLoading = false,
    this.hasLoaded = true,
    this.hasError = false,
    this.errorDescription,
    this.onRetry,
    this.onLoadMoreRetry,
    this.fillRemaining = false,
    this.bottomClearance = 0,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final history = goals.where((g) => g.id != activeGoalId).toList();
    final showSkeleton =
        isLoading || (!hasLoaded && !hasError && history.isEmpty);

    if (!showSkeleton && hasError && history.isEmpty) {
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(bottom: sizes.spacing),
              child: _buildHeader(sizes),
            ),
          ),
          SliverToBoxAdapter(
            child: AppCard(
              fullWidth: true,
              padding: EdgeInsets.all(sizes.doublePadding),
              child: AppErrorState(
                title: 'Could not load macro goals history',
                actionLabel: onRetry != null ? 'Retry' : null,
                actionIcon: Icons.refresh,
                actionButtonKey: const ValueKey('macro-goal-history-retry'),
                onAction: onRetry,
              ),
            ),
          ),
          if (bottomClearance > 0)
            SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
        ],
      );
    }

    if (!showSkeleton && history.isEmpty) {
      final emptyContent = AppEmptyState.list(
        message: 'Empty history',
        scrollable: !fillRemaining,
        illustration: const AppIllustration.compactEmptyState(
          assetPath: 'assets/svgs/empty_states/empty_history.svg',
        ),
      );
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(bottom: sizes.spacing),
              child: _buildHeader(sizes),
            ),
          ),
          if (fillRemaining)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomClearance),
                child: emptyContent,
              ),
            )
          else ...[
            SliverToBoxAdapter(child: emptyContent),
            if (bottomClearance > 0)
              SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
          ],
        ],
      );
    }

    final showInitialSkeleton = showSkeleton && history.isEmpty;
    final showLoadMoreError =
        !isLoading && history.isNotEmpty && hasError && onLoadMoreRetry != null;
    final items = showInitialSkeleton ? _skeletonHistoryGoals : history;
    final itemCount = items.length + (showLoadMoreError ? 1 : 0);

    Widget buildItem(BuildContext context, int index) {
      if (index == items.length) {
        return Padding(
          padding: EdgeInsets.all(sizes.padding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                errorDescription ?? 'Could not load more macro goals history',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: sizes.fontSize),
              ),
              SizedBox(height: sizes.halfSpacing),
              AppTextButton(
                key: const ValueKey('macro-goal-history-load-more-retry'),
                isDense: true,
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: onLoadMoreRetry,
              ),
            ],
          ),
        );
      }

      return MacroGoalCard(
        macroGoal: items[index],
        isSkeleton: showInitialSkeleton,
      );
    }

    final sliverList = SliverList.builder(
      itemCount: itemCount,
      itemBuilder: buildItem,
    );
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: sizes.spacing),
            child: _buildHeader(sizes),
          ),
        ),
        showInitialSkeleton
            ? AppSkeleton.sliver(enabled: true, sliver: sliverList)
            : sliverList,
        if (bottomClearance > 0)
          SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
      ],
    );
  }

  Widget _buildHeader(AppSizes sizes) {
    return SizedBox(
      width: double.infinity,
      child: Text(
        'Macro Goals History',
        style: TextStyle(
          fontSize: sizes.titleFontSize,
          fontWeight: FontWeight.bold,
        ),
        textAlign: TextAlign.start,
      ),
    );
  }
}
