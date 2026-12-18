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

import '../../../../data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import '../../../core/design_system/design_system.dart';
import '../workout_phase_badge.dart';

class ActivePlanScheduleHeader extends StatelessWidget {
  final List<WorkoutPlanWeekDto> weekGroups;
  final int selectedGroupIndex;
  final ValueChanged<int> onSelectGroup;
  final bool showJumpToToday;
  final VoidCallback? onJumpToToday;

  const ActivePlanScheduleHeader({
    super.key,
    required this.weekGroups,
    required this.selectedGroupIndex,
    required this.onSelectGroup,
    this.showJumpToToday = false,
    this.onJumpToToday,
  });

  String _groupLabel(WorkoutPlanWeekDto group) {
    return group.endWeek > group.startWeek
        ? 'Weeks ${group.startWeek}–${group.endWeek}'
        : 'Week ${group.startWeek}';
  }

  Future<void> _openGroupPicker(BuildContext context, int safeIndex) async {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final picked = await showAppBottomSheet<int>(
      context: context,
      builder: (sheetContext) => AppBottomSheet(
        title: 'Week Block',
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: weekGroups.length,
          separatorBuilder: (_, _) => const AppDivider(),
          itemBuilder: (_, index) {
            final group = weekGroups[index];
            final isSelected = index == safeIndex;
            return InkWell(
              borderRadius: BorderRadius.zero,
              onTap: () => Navigator.of(sheetContext).pop(index),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: sizes.halfPadding,
                  vertical: sizes.halfPadding,
                ),
                color: isSelected
                    ? colors.primaryEmphasis.withValues(alpha: 0.08)
                    : Colors.transparent,
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: sizes.halfSpacing,
                        runSpacing: sizes.quarterSpacing,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _groupLabel(group),
                            style: TextStyle(
                              fontSize: sizes.fontSize,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: isSelected
                                  ? colors.primaryEmphasis
                                  : colors.textPrimary,
                            ),
                          ),
                          WorkoutPhaseBadge(phase: group.phase),
                        ],
                      ),
                    ),
                    Text(
                      '${group.totalWorkouts} workouts',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    if (picked != null && picked != safeIndex) {
      onSelectGroup(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (weekGroups.isEmpty) return const SizedBox.shrink();

    final sizes = context.appSizes;
    final colors = context.appColors;
    final safeIndex = selectedGroupIndex.clamp(0, weekGroups.length - 1);
    final currentGroup = weekGroups[safeIndex];
    final hasMultipleGroups = weekGroups.length > 1;

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: sizes.halfSpacing,
      runSpacing: sizes.quarterSpacing,
      children: [
        Wrap(
          spacing: sizes.halfSpacing,
          runSpacing: sizes.quarterSpacing,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (hasMultipleGroups)
              InkWell(
                key: const ValueKey('active-plan-block-selector'),
                borderRadius: BorderRadius.zero,
                onTap: () => _openGroupPicker(context, safeIndex),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant,
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: sizes.halfPadding,
                      vertical: sizes.quarterPadding,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _groupLabel(currentGroup),
                          style: TextStyle(
                            fontSize: sizes.fontSize,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        SizedBox(width: sizes.quarterSpacing),
                        Icon(
                          Icons.keyboard_arrow_down,
                          size: sizes.iconSm,
                          color: colors.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Text(
                _groupLabel(currentGroup),
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            WorkoutPhaseBadge(phase: currentGroup.phase),
          ],
        ),
        if (showJumpToToday && onJumpToToday != null)
          AppTextButton(
            key: const ValueKey('active-plan-jump-today'),
            isDense: true,
            icon: Icons.today,
            label: 'Today',
            onPressed: onJumpToToday,
          ),
      ],
    );
  }
}
