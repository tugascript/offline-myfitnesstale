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
import '../../../../core/sizes/data_display_sizes.dart';
import '../../../../core/widgets/editors/expanding_dynamic_input_wrapper.dart';
import '../../../../core/widgets/layout/app_dropdown.dart';
import '../../../../core/widgets/layout/dynamic_list_input.dart';
import './weeks_input.dart';
import './workout_plan_day_editor.dart';
import './workout_plan_editor_data.dart';

class WorkoutPlanWeekEditor extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final bool isLoading;
  final int index;
  final WorkoutPlanScheduleType scheduleType;
  final WorkoutPlanWeekEditorData week;
  final ValueChanged<WorkoutPlanWeekEditorData> onChanged;

  const WorkoutPlanWeekEditor({
    super.key,
    required this.sizes,
    required this.isLoading,
    required this.index,
    this.scheduleType = WorkoutPlanScheduleType.fixed,
    required this.week,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMoving = scheduleType == WorkoutPlanScheduleType.moving;
    final maxDays = WorkoutPlanScheduleUtils.maxDaysForWeekBlock(
      scheduleMode: isMoving
          ? WorkoutPlanWeekScheduleMode.moving
          : WorkoutPlanWeekScheduleMode.manual,
      startWeek: week.startWeek,
      endWeek: week.endWeek,
    );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(sizes.padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: WeeksInput(
                    sizes: sizes,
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
                SizedBox(width: sizes.spacing / 2),
                Expanded(
                  child: AppDropdown<WorkoutPhase>(
                    isLoading: isLoading,
                    filled: true,
                    value: week.phase,
                    emptyLabel: 'No Phase',
                    labelText: 'Phase',
                    items: WorkoutPhase.values,
                    fontSize: sizes.fontSize,
                    padding: sizes.padding * 0.4,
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
            ExpandingDynamicInputWrapper(
              sizes: sizes,
              isLoading: isLoading,
              initiallyExpanded: week.initiallyExpanded,
              prefixIcon: Icon(
                Icons.calendar_today,
                color: theme.colorScheme.onSurface,
                size: sizes.fontSize * 1.2,
              ),
              title: week.days.isEmpty
                  ? "0"
                  : week.days.length > 1
                  ? "1 - ${week.days.length}"
                  : "1",
              labelText: isMoving ? 'Cycle Days' : 'Days',
              children: [
                Padding(
                  padding: EdgeInsets.all(sizes.spacing),
                  child: DynamicListInput<WorkoutPlanDayEditorData>(
                    filled: true,
                    items: week.days,
                    fontSize: sizes.smallFontSize,
                    padding: sizes.padding / 2,
                    spacing: sizes.spacing / 2,
                    handlesPadding: sizes.padding / 6,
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
                        sizes: sizes,
                        isLoading: isLoading,
                        day: day,
                        onChanged: (updatedDay) {
                          final updatedDays =
                              List<WorkoutPlanDayEditorData>.from(week.days);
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
      ),
    );
  }
}
