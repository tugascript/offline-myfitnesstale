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

import '../../../data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import '../../core/design_system/design_system.dart';
import './workout_phase_badge.dart';

class WorkoutPlanWeekGroupSelector extends StatelessWidget {
  final List<WorkoutPlanWeekDto> weekGroups;
  final int selectedGroupIndex;
  final ValueChanged<int> onSelectGroup;

  const WorkoutPlanWeekGroupSelector({
    super.key,
    required this.weekGroups,
    required this.selectedGroupIndex,
    required this.onSelectGroup,
  });

  String _groupLabel(WorkoutPlanWeekDto group) {
    return group.endWeek > group.startWeek
        ? 'Weeks ${group.startWeek} - ${group.endWeek}'
        : 'Week ${group.startWeek}';
  }

  @override
  Widget build(BuildContext context) {
    if (weekGroups.isEmpty) return const SizedBox.shrink();

    final sizes = context.appSizes;
    final safeIndex = selectedGroupIndex.clamp(0, weekGroups.length - 1);
    final currentGroup = weekGroups[safeIndex];
    final metaColor = context.appTheme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (weekGroups.length == 1)
          Text(
            _groupLabel(currentGroup),
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.bold,
            ),
          )
        else
          AppDropdown<int>(
            isLoading: false,
            filled: true,
            value: safeIndex,
            emptyLabel: 'Select weeks',
            showEmptyValue: false,
            items: List.generate(weekGroups.length, (index) => index),
            labelBuilder: (index) => _groupLabel(weekGroups[index]),
            onChanged: (newIndex) {
              if (newIndex != null) onSelectGroup(newIndex);
            },
            onSaved: (_) {},
          ),
        SizedBox(height: sizes.halfSpacing),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: WorkoutPhaseBadge(phase: currentGroup.phase),
              ),
            ),
            AppMetricTile(
              icon: Icons.calendar_today,
              iconColor: metaColor,
              value: currentGroup.totalDays.toString(),
              valueColor: metaColor,
              compact: true,
            ),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: AppMetricTile(
                  icon: Icons.fitness_center,
                  iconColor: metaColor,
                  value: currentGroup.totalWorkouts.toString(),
                  valueColor: metaColor,
                  compact: true,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
