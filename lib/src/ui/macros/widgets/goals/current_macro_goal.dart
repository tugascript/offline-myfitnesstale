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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../routing/routes.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../screens/macro_goal_edit_screen.dart';
import '../../view_models/macro_tracking_cubit.dart';
import './macro_goal_chip.dart';
import './macro_goal_type_badge.dart';

const _skeletonMacroGoal = MacroGoalDto(
  id: 0,
  name: 'Daily Macro Target',
  targetCalories: 2000,
  targetProtein: 150,
  targetCarbs: 200,
  targetFat: 65,
  targetWaterIntakeMl: 2500,
  isActive: true,
  phase: WeightGoalPhase.maintain,
);

class CurrentMacroGoal extends StatelessWidget {
  final MacroGoalDto? goal;
  final bool isLoading;
  final ValueChanged<MacroGoalDto>? onEditGoal;

  const CurrentMacroGoal({
    super.key,
    required this.goal,
    this.isLoading = false,
    this.onEditGoal,
  });

  static const Map<DayOfWeek, String> _dayLabels = {
    DayOfWeek.monday: 'Mon',
    DayOfWeek.tuesday: 'Tue',
    DayOfWeek.wednesday: 'Wed',
    DayOfWeek.thursday: 'Thu',
    DayOfWeek.friday: 'Fri',
    DayOfWeek.saturday: 'Sat',
    DayOfWeek.sunday: 'Sun',
  };

  String _formatDays(List<DayOfWeek> days) {
    final sorted = List<DayOfWeek>.from(days)
      ..sort((a, b) => a.value.compareTo(b.value));
    return sorted.map((d) => _dayLabels[d] ?? '').join(', ');
  }

  Widget _buildCyclingSchedule(BuildContext context, MacroGoalDto displayGoal) {
    final sizes = context.appSizes;
    if (displayGoal.goalType != MacroGoalType.calorieCycling ||
        displayGoal.days.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(top: sizes.spacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Weekly Schedule (${displayGoal.totalTargetCalories} kcal / week)',
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          for (final dayGroup in displayGoal.days)
            Padding(
              padding: EdgeInsets.only(bottom: sizes.halfSpacing),
              child: AppCallout(
                tone: AppCalloutTone.neutral,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatDays(dayGroup.days),
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: sizes.quarterSpacing),
                    Text(
                      '${dayGroup.targetCalories} kcal • P: ${dayGroup.targetProtein}g C: ${dayGroup.targetCarbs}g F: ${dayGroup.targetFat}g'
                      '${dayGroup.targetWaterIntakeMl != null ? ' • Water: ${dayGroup.targetWaterIntakeMl}ml' : ''}',
                      style: TextStyle(fontSize: sizes.smallFontSize),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isSkeleton = isLoading || goal == null;
    final activeGoal = goal;
    final displayGoal = activeGoal ?? _skeletonMacroGoal;

    return ActiveGoalCard(
      title: 'Current Macro Goal',
      isLoading: isSkeleton,
      trailing: AppEditIconButton(
        key: const ValueKey('macro-goal-edit-btn'),
        tooltip: 'Edit Macro Goal',
        isLoading: isSkeleton,
        onEdit: activeGoal == null
            ? null
            : () {
                if (onEditGoal != null) {
                  onEditGoal!(activeGoal);
                  return;
                }
                final router = GoRouter.maybeOf(context);
                if (router != null) {
                  router.push(
                    Routes.macroGoalEdit.name.replaceFirst(
                      ':id',
                      activeGoal.id.toString(),
                    ),
                  );
                } else {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          MacroGoalEditScreen.edit(goalId: activeGoal.id),
                    ),
                  );
                }
              },
      ),
      child: Column(
        children: [
          Text(
            displayGoal.name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.fontSize,
              color: colors.textSubtle,
            ),
          ),
          SizedBox(height: sizes.quarterSpacing),
          Text(
            displayGoal.goalType == MacroGoalType.calorieCycling
                ? 'Daily Average: ${displayGoal.targetCalories} kcal / day'
                : '${displayGoal.targetCalories} kcal / day',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: sizes.spacing),
          Row(
            children: [
              Expanded(
                child: GoalPhaseBadge(
                  phase: displayGoal.phase,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(width: sizes.spacing),
              Expanded(
                child: MacroGoalTypeBadge(
                  goalType: displayGoal.goalType,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.halfSpacing,
            children: [
              MacroGoalChip(
                label: 'Protein',
                value: '${displayGoal.targetProtein}g',
                color: MacroColors.protein(colors),
              ),
              MacroGoalChip(
                label: 'Carbs',
                value: '${displayGoal.targetCarbs}g',
                color: MacroColors.carbs(colors),
              ),
              MacroGoalChip(
                label: 'Fat',
                value: '${displayGoal.targetFat}g',
                color: MacroColors.fat(colors),
              ),
              if (displayGoal.targetWaterIntakeMl != null)
                MacroGoalChip(
                  label: 'Water',
                  value: '${displayGoal.targetWaterIntakeMl}ml',
                  color: colors.water,
                ),
            ],
          ),
          _buildCyclingSchedule(context, displayGoal),
          SizedBox(height: sizes.spacing),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AppTextButton(
                    key: const ValueKey('macro-goal-deactivate-btn'),
                    icon: Icons.stop_circle_outlined,
                    label: 'Deactivate',
                    color: colors.warning,
                    isDense: true,
                    uppercase: false,
                    isLoading: isSkeleton,
                    onPressed: activeGoal == null
                        ? null
                        : () {
                            context
                                .read<MacroTrackingCubit>()
                                .completeMacroGoal(activeGoal.id);
                          },
                  ),
                ),
              ),
              SizedBox(width: sizes.spacing),
              AppDeleteIconButton(
                key: const ValueKey('macro-goal-delete-btn'),
                tooltip: 'Delete Macro Goal',
                isLoading: isSkeleton,
                onDelete: activeGoal == null
                    ? null
                    : () {
                        showAppConfirmationDialog(
                          context: context,
                          title: 'Delete Macro Goal',
                          icon: Icons.delete,
                          isDestructive: true,
                          content: 'Are you sure you want to delete this macro goal? This action cannot be undone.',
                          onConfirm: () {
                            context.read<MacroTrackingCubit>().deleteMacroGoal(
                              activeGoal.id,
                            );
                          },
                        );
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
