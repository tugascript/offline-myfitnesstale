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

import '../../../../core/sizes/data_display_sizes.dart';
import '../../../../core/widgets/editors/expanding_dynamic_input_wrapper.dart';
import '../../../../core/widgets/layout/dynamic_list_input.dart';
import '../../../../core/widgets/layout/sharp_switch_title.dart';
import './workout_plan_editor_data.dart';
import './workout_plan_workout_row_editor.dart';

class WorkoutPlanDayEditor extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final bool isLoading;
  final WorkoutPlanDayEditorData day;
  final ValueChanged<WorkoutPlanDayEditorData> onChanged;

  const WorkoutPlanDayEditor({
    super.key,
    required this.sizes,
    required this.isLoading,
    required this.day,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.all(sizes.padding / 2),
      child: ExpandingDynamicInputWrapper(
        sizes: sizes,
        isLoading: isLoading,
        initiallyExpanded: day.initiallyExpanded,
        title: day.isRestDay
            ? "${day.day} - REST DAY"
            : "${day.day} - ${day.workouts.length} Workout${day.workouts.length == 1 ? '' : 's'}${day.isOptional ? ' (Optional)' : ''}",
        labelText: 'Day',
        prefixIcon: Icon(
          Icons.calendar_view_day,
          color: theme.colorScheme.onSurface,
          size: sizes.fontSize * 1.2,
        ),
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: sizes.halfPadding,
              vertical: sizes.quarterPadding,
            ),
            child: SharpSwitchTitle(
              title: 'REST DAY',
              value: day.isRestDay,
              enabled: !isLoading,
              leading: Icon(
                Icons.snooze,
                color: theme.colorScheme.onSurface,
                size: sizes.fontSize * 1.2,
              ),
              leadingSpacing: sizes.halfSpacing,
              contentPadding: EdgeInsets.symmetric(vertical: sizes.halfPadding),
              titleStyle: TextStyle(
                fontSize: sizes.fontSize,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
              switchPadding: EdgeInsets.all(sizes.spacing / 3),
              thumbSize: sizes.fontSize * 1.75,
              onChanged: (value) {
                final updated = day.copy()
                  ..isRestDay = value
                  ..isOptional = value ? false : day.isOptional
                  ..workouts = value ? [] : day.workouts;
                onChanged(updated);
              },
            ),
          ),
          if (!day.isRestDay) ...[
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: sizes.halfPadding,
                vertical: sizes.quarterPadding,
              ),
              child: SharpSwitchTitle(
                title: 'OPTIONAL DAY',
                value: day.isOptional,
                enabled: !isLoading,
                leading: Icon(
                  Icons.event_available_outlined,
                  color: theme.colorScheme.onSurface,
                  size: sizes.fontSize * 1.2,
                ),
                leadingSpacing: sizes.halfSpacing,
                contentPadding: EdgeInsets.symmetric(
                  vertical: sizes.halfPadding,
                ),
                titleStyle: TextStyle(
                  fontSize: sizes.fontSize,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface,
                ),
                switchPadding: EdgeInsets.all(sizes.spacing / 3),
                thumbSize: sizes.fontSize * 1.75,
                onChanged: (value) {
                  final updated = day.copy()
                    ..isOptional = value
                    ..workouts = day.workouts
                        .map((w) => w.copy()..isOptional = value)
                        .toList();
                  onChanged(updated);
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: sizes.halfPadding,
                vertical: sizes.quarterPadding,
              ),
              child: DynamicListInput<WorkoutPlanWorkoutEditorData>(
                filled: true,
                items: day.workouts,
                fontSize: sizes.smallFontSize,
                padding: sizes.halfPadding,
                spacing: sizes.quarterSpacing,
                handlesPadding: sizes.padding / 6,
                addButtonHeight: sizes.fontSize * 3,
                isLoading: isLoading,
                addLabel: 'Add Workout',
                keyBuilder: (item) => ValueKey(item.internalId),
                addEnabled: day.workouts.length < 3,
                onAdd: () {
                  final updated = day.copy()
                    ..workouts = [
                      ...day.workouts,
                      WorkoutPlanWorkoutEditorData(isOptional: day.isOptional),
                    ];
                  onChanged(updated);
                },
                onChanged: (items) {
                  final updated = day.copy()..workouts = List.from(items);
                  onChanged(updated);
                },
                itemBuilder: (context, index, item) {
                  return WorkoutPlanWorkoutRowEditor(
                    sizes: sizes,
                    isLoading: isLoading,
                    isDayOptional: day.isOptional,
                    workout: item,
                    onChanged: (updatedWorkout) {
                      final workouts = List<WorkoutPlanWorkoutEditorData>.from(
                        day.workouts,
                      );
                      workouts[index] = updatedWorkout;
                      final updated = day.copy()..workouts = workouts;
                      onChanged(updated);
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
