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

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/utils/dates.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../screens/log_nutrition_screen.dart';
import '../../utils/macro_entry_helpers.dart';
import '../../view_models/macro_tracking_cubit.dart';
import '../../view_models/states/macro_tracking_state.dart';
import '../nutrition_hour_row.dart';
import 'edit_meal_log_item_sheet.dart';
import 'macro_progress_bar.dart';
import 'water_intake_modal.dart';
import 'water_level_gauge.dart';

class MacroTrackerDayWidget extends StatefulWidget {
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
  State<MacroTrackerDayWidget> createState() => _MacroTrackerDayWidgetState();
}

class _MacroTrackerDayWidgetState extends State<MacroTrackerDayWidget> {
  bool _showAllHours = false;
  List<MealLogDto>? _cachedMealsRef;
  List<List<MealLogDto>> _cachedHours = List.generate(
    24,
    (_) => const <MealLogDto>[],
  );

  @override
  void didUpdateWidget(MacroTrackerDayWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!DateUtils.isSameDay(oldWidget.selectedDate, widget.selectedDate)) {
      _showAllHours = false;
    }
  }

  List<List<MealLogDto>> _bucketMeals(List<MealLogDto> meals) {
    if (identical(_cachedMealsRef, meals)) {
      return _cachedHours;
    }
    _cachedMealsRef = meals;
    _cachedHours = bucketNutritionMeals(meals);
    return _cachedHours;
  }

  DailyNutritionLogDto? _syncedLog(
    MacroTrackingState state,
    int selectedNumericDate,
  ) {
    final raw = state.selectedDailyLog;
    return raw != null && raw.date == selectedNumericDate ? raw : null;
  }

  void _handleAddHour(BuildContext context, int hour) {
    if (widget.onAddHour != null) {
      widget.onAddHour!(hour);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LogNutritionScreen(
          selectedDate: widget.selectedDate,
          initialTime: TimeOfDay(hour: hour, minute: 0),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final selectedNumericDate = DateUtilities.getNumericDate(
      widget.selectedDate,
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: SizedBox(height: sizes.halfSpacing)),
        // 1. Calorie & Macro Summary Card (rebuilds only on macro/goal change)
        SliverToBoxAdapter(
          child: BlocBuilder<MacroTrackingCubit, MacroTrackingState>(
            buildWhen: (previous, current) {
              final prevLog = _syncedLog(previous, selectedNumericDate);
              final currLog = _syncedLog(current, selectedNumericDate);
              return prevLog?.totalCalories != currLog?.totalCalories ||
                  prevLog?.totalProtein != currLog?.totalProtein ||
                  prevLog?.totalCarbs != currLog?.totalCarbs ||
                  prevLog?.totalFat != currLog?.totalFat ||
                  previous.activeGoal != current.activeGoal;
            },
            builder: (context, state) {
              final dailyLog = _syncedLog(state, selectedNumericDate);
              final dayGoal = state.activeGoal?.effectiveGoalForDate(
                widget.selectedDate,
              );

              final currentCal = dailyLog?.totalCalories ?? 0;
              final targetCal = dayGoal?.targetCalories ?? 2000;
              final rawCalProgress = targetCal > 0
                  ? currentCal / targetCal
                  : 0.0;
              final isCalOverfilled = targetCal > 0 && currentCal > targetCal;

              final currentProtein = dailyLog?.totalProtein ?? 0;
              final targetProtein = dayGoal?.targetProtein ?? 150;
              final currentCarbs = dailyLog?.totalCarbs ?? 0;
              final targetCarbs = dayGoal?.targetCarbs ?? 200;
              final currentFat = dailyLog?.totalFat ?? 0;
              final targetFat = dayGoal?.targetFat ?? 65;

              return AppCard(
                child: Column(
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: sizes.halfSpacing,
                      runSpacing: sizes.quarterSpacing,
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
                        if (isCalOverfilled)
                          AppBadge(
                            label: '+${currentCal - targetCal} kcal',
                            color: colors.warning,
                            isCompact: true,
                          ),
                      ],
                    ),
                    SizedBox(height: sizes.spacing),
                    AppSegmentedGauge(
                      value: rawCalProgress,
                      segments: 14,
                      color: colors.primaryEmphasis,
                      trackColor: colors.surfaceVariant,
                      overfillColor: colors.warning,
                      semanticsLabel: 'Calories',
                      semanticsValue: '$currentCal of $targetCal kcal',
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
                            color: MacroColors.protein(colors),
                          ),
                          MacroProgressBar(
                            label: 'Carbs',
                            current: currentCarbs,
                            target: targetCarbs,
                            unit: 'g',
                            color: MacroColors.carbs(colors),
                          ),
                          MacroProgressBar(
                            label: 'Fat',
                            current: currentFat,
                            target: targetFat,
                            unit: 'g',
                            color: MacroColors.fat(colors),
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
                    SizedBox(height: sizes.spacing),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Logged Macro Split',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          fontWeight: FontWeight.w600,
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                    SizedBox(height: sizes.quarterSpacing),
                    MacroRatioStrip(
                      protein: currentProtein,
                      carbs: currentCarbs,
                      fat: currentFat,
                      showLegend: true,
                      emptyLabel: 'No macros logged yet',
                      semanticsLabel: 'Logged macro split',
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: sizes.spacing)),
        // 2. Water Intake Card (rebuilds only on water/sync/target change)
        SliverToBoxAdapter(
          child: BlocBuilder<MacroTrackingCubit, MacroTrackingState>(
            buildWhen: (previous, current) {
              final prevLog = _syncedLog(previous, selectedNumericDate);
              final currLog = _syncedLog(current, selectedNumericDate);
              if ((prevLog != null) != (currLog != null) ||
                  prevLog?.waterIntakeMl != currLog?.waterIntakeMl) {
                return true;
              }
              if (previous.activeGoal == current.activeGoal) return false;
              final prevTarget = previous.activeGoal
                  ?.effectiveGoalForDate(widget.selectedDate)
                  .targetWaterIntakeMl;
              final currTarget = current.activeGoal
                  ?.effectiveGoalForDate(widget.selectedDate)
                  .targetWaterIntakeMl;
              return prevTarget != currTarget;
            },
            builder: (context, state) {
              final dailyLog = _syncedLog(state, selectedNumericDate);
              final isLogSynced = dailyLog != null;
              final dayGoal = state.activeGoal?.effectiveGoalForDate(
                widget.selectedDate,
              );
              final currentWater = dailyLog?.waterIntakeMl ?? 0;
              final targetWater = dayGoal?.targetWaterIntakeMl ?? 2500;
              void updateWaterBy(int delta) {
                context.read<MacroTrackingCubit>().adjustWaterIntake(
                  delta,
                  date: widget.selectedDate,
                );
              }

              return AppCard(
                onTap: isLogSynced
                    ? () => WaterIntakeModal.show(
                        context,
                        currentWaterMl: currentWater,
                        targetWaterMl: targetWater,
                        selectedDate: widget.selectedDate,
                      )
                    : null,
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
                          key: const ValueKey('water-intake-custom-btn'),
                          icon: Icons.edit_outlined,
                          tooltip: 'Custom water intake',
                          iconSize: sizes.compactIconSize,
                          onPressed: isLogSynced
                              ? () => WaterIntakeModal.show(
                                  context,
                                  currentWaterMl: currentWater,
                                  targetWaterMl: targetWater,
                                  selectedDate: widget.selectedDate,
                                )
                              : null,
                        ),
                        AppIconButton(
                          icon: Icons.remove,
                          tooltip: 'Decrease water intake',
                          iconSize: sizes.compactIconSize,
                          onPressed: isLogSynced
                              ? () => updateWaterBy(-250)
                              : null,
                        ),
                        AppIconButton(
                          icon: Icons.add,
                          tooltip: 'Increase water intake',
                          iconSize: sizes.compactIconSize,
                          onPressed: isLogSynced
                              ? () => updateWaterBy(250)
                              : null,
                        ),
                      ],
                    ),
                    SizedBox(height: sizes.halfSpacing),
                    WaterLevelGauge(
                      currentMl: currentWater,
                      targetMl: targetWater,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        SliverToBoxAdapter(child: SizedBox(height: sizes.betweenSpacing)),
        // 3. Timeline header
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: sizes.spacing),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: sizes.halfSpacing,
              runSpacing: sizes.quarterSpacing,
              children: [
                Text(
                  'FOOD TIMELINE',
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                AppTextButton(
                  key: const ValueKey('nutrition-timeline-toggle-hours'),
                  isDense: true,
                  uppercase: false,
                  icon: _showAllHours ? Icons.unfold_less : Icons.unfold_more,
                  label: _showAllHours ? 'Hide empty' : 'Show all 24h',
                  onPressed: () {
                    setState(() {
                      _showAllHours = !_showAllHours;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
        // 4. Lazy Timeline hour rows (rebuilds only when meals reference changes)
        BlocBuilder<MacroTrackingCubit, MacroTrackingState>(
          buildWhen: (previous, current) {
            final prevMeals = _syncedLog(previous, selectedNumericDate)?.meals;
            final currMeals = _syncedLog(current, selectedNumericDate)?.meals;
            return !identical(prevMeals, currMeals);
          },
          builder: (context, state) {
            final meals =
                _syncedLog(state, selectedNumericDate)?.meals ?? const [];
            final hours = _bucketMeals(meals);
            final currentNow = DateTime.now();
            final isToday = DateUtils.isSameDay(
              widget.selectedDate,
              currentNow,
            );
            final visibleHours = computeVisibleNutritionHours(
              hours: hours,
              isToday: isToday,
              currentHour: currentNow.hour,
              showAllHours: _showAllHours,
            );

            if (!_showAllHours && visibleHours.isEmpty) {
              return SliverToBoxAdapter(
                child: AppEmptyState.list(
                  illustration: const AppIllustration.emptyState(
                    assetPath: 'assets/svgs/empty_states/empty_meals.svg',
                    excludeFromSemantics: true,
                  ),
                  message: 'No meals logged for this day',
                ),
              );
            }

            return SliverList.builder(
              itemCount: visibleHours.length,
              itemBuilder: (context, index) {
                final hour = visibleHours[index];
                return NutritionHourRow(
                  key: ValueKey('nutrition-hour-$hour'),
                  hour: hour,
                  meals: hours[hour],
                  isCurrentHour: isToday && currentNow.hour == hour,
                  onAdd: widget.isLoading
                      ? null
                      : () => _handleAddHour(context, hour),
                  onEdit: widget.isLoading
                      ? null
                      : (meal, item) => EditMealLogItemSheet.show(
                          context,
                          meal: meal,
                          item: item,
                        ),
                  onDelete: (item) => showAppConfirmationDialog(
                    context: context,
                    title: 'Delete Item',
                    icon: Icons.delete,
                    isDestructive: true,
                    content:
                        'Are you sure you want to remove this logged food?',
                    onConfirm: () => context
                        .read<MacroTrackingCubit>()
                        .deleteMealLogItem(item.id),
                  ),
                );
              },
            );
          },
        ),
        SliverToBoxAdapter(child: SizedBox(height: sizes.buttonSize * 1.5)),
      ],
    );
  }
}
