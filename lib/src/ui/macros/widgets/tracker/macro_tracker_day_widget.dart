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

import '../../../../data/utils/dates.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/macro_tracking_cubit.dart';
import '../../view_models/states/macro_tracking_state.dart';
import '../log_food_modal.dart';
import '../nutrition_timeline_widget.dart';
import 'macro_progress_bar.dart';

class MacroTrackerDayWidget extends StatelessWidget {
  final DateTime selectedDate;
  final bool isLoading;
  final ValueChanged<int>? onAddHour;

  const MacroTrackerDayWidget({
    super.key,
    required this.selectedDate,
    this.isLoading = false,
    this.onAddHour,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final selectedNumericDate = DateUtilities.getNumericDate(selectedDate);
    return BlocBuilder<MacroTrackingCubit, MacroTrackingState>(
      buildWhen: (previous, current) =>
          previous.selectedDailyLog != current.selectedDailyLog ||
          previous.activeGoal != current.activeGoal,
      builder: (context, state) {
        final rawDailyLog = state.selectedDailyLog;
        final isLogSynced =
            rawDailyLog != null && rawDailyLog.date == selectedNumericDate;
        final dailyLog = isLogSynced ? rawDailyLog : null;
        final activeGoal = state.activeGoal;
        final dayGoal = activeGoal?.effectiveGoalForDate(selectedDate);

        final currentCal = dailyLog?.totalCalories ?? 0;
        final targetCal = dayGoal?.targetCalories ?? 2000;
        final calProgress = targetCal > 0
            ? (currentCal / targetCal).clamp(0.0, 1.0)
            : 0.0;

        final currentProtein = dailyLog?.totalProtein ?? 0;
        final targetProtein = dayGoal?.targetProtein ?? 150;

        final currentCarbs = dailyLog?.totalCarbs ?? 0;
        final targetCarbs = dayGoal?.targetCarbs ?? 200;

        final currentFat = dailyLog?.totalFat ?? 0;
        final targetFat = dayGoal?.targetFat ?? 65;

        final currentWater = dailyLog?.waterIntakeMl ?? 0;
        final targetWater = dayGoal?.targetWaterIntakeMl ?? 2500;

        return ListView(
          children: [
            SizedBox(height: sizes.halfSpacing),
            // Macro Target Summary Card
            AppCard(
              child: Column(
                children: [
                  Text(
                    'Calories: $currentCal / $targetCal kcal',
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: sizes.spacing),
                  AppLinearProgressBar(
                    value: calProgress,
                    minHeight: sizes.halfSpacing,
                    color: colors.primary,
                    backgroundColor: colors.surfaceVariant,
                  ),
                  SizedBox(height: sizes.spacing),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final minWidth = MediaQuery.textScalerOf(context)
                          .scale(sizes.fontSize * 7);
                      final columns =
                          ((constraints.maxWidth + sizes.spacing) /
                                  (minWidth + sizes.spacing))
                              .floor()
                              .clamp(1, 3);
                      final width =
                          (constraints.maxWidth -
                              sizes.spacing * (columns - 1)) /
                          columns;
                      final metrics = <Widget>[
                        MacroProgressBar(
                          label: 'Protein',
                          current: currentProtein,
                          target: targetProtein,
                          unit: 'g',
                          color: colors.info,
                        ),
                        MacroProgressBar(
                          label: 'Carbs',
                          current: currentCarbs,
                          target: targetCarbs,
                          unit: 'g',
                          color: colors.warning,
                        ),
                        MacroProgressBar(
                          label: 'Fat',
                          current: currentFat,
                          target: targetFat,
                          unit: 'g',
                          color: colors.danger,
                        ),
                      ];
                      return Wrap(
                        spacing: sizes.spacing,
                        runSpacing: sizes.halfSpacing,
                        children: [
                          for (final metric in metrics)
                            SizedBox(width: width, child: metric),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: sizes.spacing),
            // Water Intake Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.water_drop,
                        color: colors.water,
                        size: sizes.buttonIconSize,
                      ),
                      SizedBox(width: sizes.spacing),
                      Expanded(
                        child: Text(
                          'Water: $currentWater / $targetWater ml',
                          style: TextStyle(
                            fontSize: sizes.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      AppIconButton(
                        icon: Icons.remove,
                        tooltip: 'Decrease water intake',
                        iconSize: sizes.compactIconSize,
                        onPressed: isLogSynced
                            ? () {
                                final newWater = (currentWater - 250).clamp(
                                  0,
                                  100000,
                                );
                                context
                                    .read<MacroTrackingCubit>()
                                    .updateWaterIntake(
                                      newWater,
                                      date: selectedDate,
                                    );
                              }
                            : null,
                      ),
                      AppIconButton(
                        icon: Icons.add,
                        tooltip: 'Increase water intake',
                        iconSize: sizes.compactIconSize,
                        onPressed: isLogSynced
                            ? () {
                                context
                                    .read<MacroTrackingCubit>()
                                    .updateWaterIntake(
                                      currentWater + 250,
                                      date: selectedDate,
                                    );
                              }
                            : null,
                      ),
                    ],
                  ),
                  SizedBox(height: sizes.halfSpacing),
                  AppLinearProgressBar(
                    value: targetWater > 0
                        ? (currentWater / targetWater).clamp(0.0, 1.0)
                        : 0.0,
                    color: colors.water,
                    backgroundColor: colors.water.withValues(alpha: 0.1),
                  ),
                ],
              ),
            ),
            SizedBox(height: sizes.betweenSpacing),
            NutritionTimelineWidget(
              meals: dailyLog?.meals ?? const [],
              selectedDate: selectedDate,
              onAdd: isLoading
                  ? null
                  : (hour) {
                      if (onAddHour != null) {
                        onAddHour!(hour);
                        return;
                      }
                      showAppModal<void>(
                        context: context,
                        builder: (_) => LogFoodModal(
                          selectedDate: selectedDate,
                          initialTime: TimeOfDay(hour: hour, minute: 0),
                        ),
                      );
                    },
              onDelete: (item) => showAppConfirmationDialog(
                context: context,
                title: 'Delete Item',
                icon: Icons.delete,
                isDestructive: true,
                content: 'Are you sure you want to remove this logged food?',
                onConfirm: () => context
                    .read<MacroTrackingCubit>()
                    .deleteMealLogItem(item.id),
              ),
            ),
            SizedBox(height: sizes.buttonSize * 1.5),
          ],
        );
      },
    );
  }
}
