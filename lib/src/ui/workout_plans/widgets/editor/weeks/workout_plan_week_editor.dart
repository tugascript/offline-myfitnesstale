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

import '../../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import './weeks_input.dart';
import './workout_plan_day_editor.dart';
import './workout_plan_editor_data.dart';

class WorkoutPlanWeekEditor extends StatelessWidget {
  final bool isLoading;
  final int index;
  final WorkoutPlanScheduleType scheduleType;
  final WorkoutPlanWeekEditorData week;
  final ValueChanged<WorkoutPlanWeekEditorData> onChanged;

  const WorkoutPlanWeekEditor({
    super.key,
    required this.isLoading,
    required this.index,
    this.scheduleType = WorkoutPlanScheduleType.fixed,
    required this.week,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final isMoving = scheduleType.isMoving;
    final maxDays = WorkoutPlanScheduleUtils.maxDaysForPlanBlock(
      scheduleType: scheduleType,
      startWeek: week.startWeek,
      endWeek: week.endWeek,
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: WeeksInput(
                  currentWeek: week.startWeek,
                  initialEndWeek: week.endWeek,
                  startWeekOnChanged: (value) {
                    final int parsed = int.tryParse(value) ?? week.startWeek;
                    final updated = week.copy()..startWeek = parsed;
                    onChanged(updated);
                  },
                  endWeekOnChanged: (value) {
                    final int parsed = int.tryParse(value) ?? week.endWeek;
                    final updated = week.copy()..endWeek = parsed;
                    onChanged(updated);
                  },
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: AppDropdown<WorkoutPhase>(
                  isLoading: isLoading,
                  filled: true,
                  value: week.phase,
                  emptyLabel: 'No Phase',
                  labelText: 'Phase',
                  items: WorkoutPhase.values,
                  labelBuilder: EnumDisplayNames.getWorkoutPhaseDisplayName,
                  onChanged: isLoading
                      ? (_) {}
                      : (value) {
                          final updated = week.copy()..phase = value;
                          onChanged(updated);
                        },
                  onSaved: (_) {},
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          AppExpandingInputSection(
            isLoading: isLoading,
            initiallyExpanded: week.initiallyExpanded,
            prefixIcon: Icon(
              Icons.calendar_today,
              color: theme.colorScheme.onSurface,
              size: sizes.iconSm,
            ),
            title: week.days.isEmpty
                ? '0'
                : week.days.length > 1
                ? '1 - ${week.days.length}'
                : '1',
            labelText: isMoving ? 'Cycle Days' : 'Days',
            children: [
              Padding(
                padding: EdgeInsets.all(sizes.spacing),
                child: AppDynamicListInput<WorkoutPlanDayEditorData>(
                  filled: true,
                  items: week.days,
                  addButtonHeight: sizes.fontSize * 3,
                  isLoading: isLoading,
                  addLabel: 'Add Day',
                  keyBuilder: (item) => ValueKey(item.internalId),
                  addEnabled: week.days.length < maxDays,
                  onAdd: () {
                    final usedDays = week.days.map((d) => d.day).toSet();
                    final nextDay = ([for (int i = 1; i <= maxDays; i++) i]
                        .where((day) => !usedDays.contains(day))
                        .firstOrNull);
                    if (nextDay == null) {
                      return;
                    }

                    final updated = week.copy()
                      ..days = [
                        ...week.days,
                        WorkoutPlanDayEditorData(
                          day: nextDay,
                          isRestDay: false,
                          initiallyExpanded: true,
                          workouts: [],
                        ),
                      ];
                    onChanged(updated);
                  },
                  onChanged: (items) {
                    final updatedDays = <WorkoutPlanDayEditorData>[];
                    for (int i = 0; i < items.length; i++) {
                      final dayData = items[i].copy()..day = i + 1;
                      updatedDays.add(dayData);
                    }
                    final updated = week.copy()..days = updatedDays;
                    onChanged(updated);
                  },
                  itemBuilder: (context, dayIndex, day) {
                    return WorkoutPlanDayEditor(
                      isLoading: isLoading,
                      day: day,
                      onChanged: (updatedDay) {
                        final updatedDays = List<WorkoutPlanDayEditorData>.from(
                          week.days,
                        );
                        updatedDays[dayIndex] = updatedDay;
                        final updated = week.copy()..days = updatedDays;
                        onChanged(updated);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
