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

import '../../../../core/design_system/design_system.dart';
import './workout_plan_editor_data.dart';
import './workout_plan_workout_row_editor.dart';

class WorkoutPlanDayEditor extends StatelessWidget {
  final bool advanced;
  final bool isLoading;
  final WorkoutPlanDayEditorData day;
  final ValueChanged<WorkoutPlanDayEditorData> onChanged;

  const WorkoutPlanDayEditor({
    super.key,
    this.advanced = true,
    required this.isLoading,
    required this.day,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    return Padding(
      padding: EdgeInsets.all(sizes.halfPadding),
      child: AppExpandingInputSection(
        isLoading: isLoading,
        initiallyExpanded: day.initiallyExpanded,
        title: day.isRestDay
            ? '${day.day} - REST DAY'
            : '${day.day} - ${day.workouts.length} Workout${day.workouts.length == 1 ? '' : 's'}${day.isOptional ? ' (Optional)' : ''}',
        labelText: 'Day',
        prefixIcon: Icon(
          Icons.calendar_view_day,
          color: theme.colorScheme.onSurface,
          size: sizes.iconSm,
        ),
        children: [
          _buildDayToggle(
            context: context,
            icon: Icons.snooze,
            title: 'REST DAY',
            value: day.isRestDay,
            onChanged: (value) async {
              if (value && day.workouts.isNotEmpty) {
                final yes = await showAppConfirmationDialog(
                  context: context,
                  title: 'Make this a rest day?',
                  content: 'This removes all workouts on this day.',
                  isDestructive: true,
                  onConfirm: () {},
                );
                if (yes != true || !context.mounted) return;
              }
              final updated = day.copy()
                ..isRestDay = value
                ..isOptional = value ? false : day.isOptional
                ..workouts = value ? [] : day.workouts;
              onChanged(updated);
            },
          ),
          if (!day.isRestDay) ...[
            _buildDayToggle(
              context: context,
              icon: Icons.event_available_outlined,
              title: 'OPTIONAL DAY',
              value: day.isOptional,
              onChanged: (value) {
                final updated = day.copy()
                  ..isOptional = value
                  ..workouts = day.workouts
                      .map((w) => w.copy()..isOptional = value)
                      .toList();
                onChanged(updated);
              },
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: sizes.halfPadding,
                vertical: sizes.quarterPadding,
              ),
              child: AppDynamicListInput<WorkoutPlanWorkoutEditorData>(
                filled: true,
                stackControlsOnCompact: true,
                items: day.workouts,
                addButtonHeight: sizes.fontSize * 3,
                isLoading: isLoading,
                addLabel: 'Add Workout',
                keyBuilder: (item) => ValueKey(item.internalId),
                addEnabled: day.workouts.length < (advanced ? 3 : 1),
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
                    advanced: advanced,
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

  Widget _buildDayToggle({
    required BuildContext context,
    required IconData icon,
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: sizes.halfPadding,
        vertical: sizes.quarterPadding,
      ),
      child: AppSwitchTile(
        title: title,
        value: value,
        enabled: !isLoading,
        leading: Icon(
          icon,
          color: theme.colorScheme.onSurface,
          size: sizes.iconSm,
        ),
        contentPadding: EdgeInsets.symmetric(vertical: sizes.halfPadding),
        titleStyle: TextStyle(
          fontSize: sizes.fontSize,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.onSurface,
        ),
        thumbSize: sizes.fontSize * 1.75,
        onChanged: onChanged,
      ),
    );
  }
}
