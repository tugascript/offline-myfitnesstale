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
import 'package:skeletonizer/skeletonizer.dart';

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/layout/app_text_button.dart';
import '../../../core/widgets/layout/empty_card.dart';
import '../../../core/widgets/not_found_list.dart';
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
  final DataDisplaySizesList sizes;
  final List<MacroGoalDto> goals;
  final int? activeGoalId;
  final bool isLoading;
  final bool hasLoaded;
  final bool hasError;
  final String? errorDescription;
  final VoidCallback? onRetry;
  final VoidCallback? onLoadMoreRetry;

  const MacroGoalHistory({
    super.key,
    required this.sizes,
    required this.goals,
    this.activeGoalId,
    this.isLoading = false,
    this.hasLoaded = true,
    this.hasError = false,
    this.errorDescription,
    this.onRetry,
    this.onLoadMoreRetry,
  });

  @override
  Widget build(BuildContext context) {
    final history = goals.where((g) => g.id != activeGoalId).toList();
    final showSkeleton =
        isLoading || (!hasLoaded && !hasError && history.isEmpty);

    if (!showSkeleton && hasError && history.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          SizedBox(height: sizes.spacing),
          EmptyCard(
            sizes: sizes,
            emoji: '⚠️',
            emptyText: 'Could not load macro goals history',
            actions: [
              if (onRetry != null)
                AppTextButton(
                  key: const ValueKey('macro-goal-history-retry'),
                  isLoading: false,
                  sizes: sizes,
                  isDense: true,
                  label: 'Retry',
                  icon: Icons.refresh,
                  onPressed: onRetry,
                ),
            ],
          ),
        ],
      );
    }

    if (!showSkeleton && history.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          SizedBox(height: sizes.spacing),
          NotFoundList(
            sizes: sizes,
            message: 'Empty history',
            icon: Icons.history,
          ),
        ],
      );
    }

    final showInitialSkeleton = showSkeleton && history.isEmpty;
    final showLoadMoreError =
        !isLoading && history.isNotEmpty && hasError && onLoadMoreRetry != null;
    final items = showInitialSkeleton ? _skeletonHistoryGoals : history;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(left: sizes.halfSpacing),
          child: _buildHeader(),
        ),
        SizedBox(height: sizes.spacing),
        Skeletonizer(
          enabled: showInitialSkeleton,
          child: ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length + (showLoadMoreError ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == items.length) {
                return Padding(
                  padding: EdgeInsets.all(sizes.padding),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        errorDescription ??
                            'Could not load more macro goals history',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: sizes.fontSize),
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      AppTextButton(
                        key: const ValueKey(
                          'macro-goal-history-load-more-retry',
                        ),
                        isLoading: false,
                        sizes: sizes,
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
                sizes: sizes,
                macroGoal: items[index],
                isSkeleton: showInitialSkeleton,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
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
