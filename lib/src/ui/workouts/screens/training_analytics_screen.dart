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

import '../../../data/repositories/workouts/dtos/training_analytics_dto.dart';
import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/states/training_analytics_state.dart';
import '../view_models/training_analytics_cubit.dart';
import '../widgets/analytics/training_analytics_summary_cards.dart';
import '../widgets/analytics/training_muscle_volume_section.dart';
import '../widgets/analytics/training_weekly_volume_chart.dart';

class TrainingAnalyticsScreen extends StatefulWidget {
  static const name = 'training-analytics';

  const TrainingAnalyticsScreen({super.key});

  @override
  State<TrainingAnalyticsScreen> createState() =>
      _TrainingAnalyticsScreenState();
}

class _TrainingAnalyticsScreenState extends State<TrainingAnalyticsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<TrainingAnalyticsCubit>().loadAnalytics();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Training Analytics',
      scrollable: true,
      body: BlocBuilder<ProfileCubit, ProfileState>(
        buildWhen: (prev, curr) => prev.system?.units != curr.system?.units,
        builder: (context, profileState) {
          final units = profileState.system?.units ?? Units.metric;

          return BlocBuilder<TrainingAnalyticsCubit, TrainingAnalyticsState>(
            builder: (context, state) {
              return Padding(
                padding: EdgeInsets.all(sizes.viewPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSegmentedButton<int>(
                      key: const ValueKey('analytics-window-toggle'),
                      showSelectedIcon: false,
                      enabled: !state.isLoading,
                      segments: [
                        ButtonSegment(
                          value: 4,
                          label: Text(
                            '4W',
                            style: TextStyle(fontSize: sizes.smallFontSize),
                          ),
                        ),
                        ButtonSegment(
                          value: 8,
                          label: Text(
                            '8W',
                            style: TextStyle(fontSize: sizes.smallFontSize),
                          ),
                        ),
                        ButtonSegment(
                          value: 12,
                          label: Text(
                            '12W',
                            style: TextStyle(fontSize: sizes.smallFontSize),
                          ),
                        ),
                      ],
                      selected: {state.selectedWeeks},
                      onSelectionChanged: (selection) {
                        if (selection.isNotEmpty) {
                          context.read<TrainingAnalyticsCubit>().loadAnalytics(
                            weeks: selection.first,
                          );
                        }
                      },
                    ),
                    SizedBox(height: sizes.betweenSpacing),
                    if (!state.isLoading && state.error != null)
                      AppErrorState(
                        title: 'Could not load training analytics',
                        description: state.error!.description,
                        actionLabel: 'Retry',
                        actionIcon: Icons.refresh,
                        onAction: () => context
                            .read<TrainingAnalyticsCubit>()
                            .loadAnalytics(),
                      )
                    else if (!state.isLoading &&
                        (state.analytics == null || state.analytics!.isEmpty))
                      const AppEmptyState(
                        icon: Icons.analytics_outlined,
                        title: 'No Completed Workouts Yet',
                        subtitle: 'Complete a strength or cardio workout to unlock weekly volume and muscle distribution analytics.',
                      )
                    else
                      AppSkeleton(
                        enabled: state.isLoading,
                        child: _buildLoadedContent(
                          context,
                          state.analytics ??
                              TrainingAnalyticsDto.empty(
                                weeks: state.selectedWeeks,
                              ),
                          units,
                          isLoading: state.isLoading,
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildLoadedContent(
    BuildContext context,
    TrainingAnalyticsDto analytics,
    Units units, {
    required bool isLoading,
  }) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final hasStrengthData = isLoading || analytics.totalStrengthSets > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrainingAnalyticsSummaryCards(analytics: analytics, units: units),
        SizedBox(height: sizes.betweenSpacing),
        if (hasStrengthData) ...[
          TrainingWeeklyVolumeChart(
            buckets: analytics.weeklyBuckets,
            units: units,
          ),
          SizedBox(height: sizes.betweenSpacing),
          TrainingMuscleVolumeSection(analytics: analytics),
        ] else
          AppCard(
            fullWidth: true,
            child: Text(
              'Only cardio workouts were completed in this window. '
              'Complete a strength workout to view weekly tonnage and muscle distribution.',
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                color: colors.textSubtle,
              ),
            ),
          ),
      ],
    );
  }
}
