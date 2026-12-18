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

  Future<void> _handleRestDayChanged(BuildContext context, bool value) async {
    if (value && day.workouts.any((w) => w.workoutId != null)) {
      final yes = await showAppConfirmationDialog(
        context: context,
        title: 'Make this a rest day?',
        content: 'This removes all workouts on this day.',
        confirmLabel: 'Make Rest Day',
        isDestructive: true,
      );
      if (yes != true || !context.mounted) return;
    }
    onChanged(
      day.copyWith(
        isRestDay: value,
        isOptional: value ? false : day.isOptional,
        workouts: value ? const [] : day.workouts,
      ),
    );
  }

  Widget _buildWorkoutsSection(AppSizes sizes) {
    if (!advanced) {
      return AppCard(
        fullWidth: true,
        padding: EdgeInsets.zero,
        child: WorkoutPlanWorkoutRowEditor(
          advanced: false,
          autoOpenPicker: false,
          isLoading: isLoading,
          isDayOptional: day.isOptional,
          workout:
              day.workouts.firstOrNull ??
              WorkoutPlanWorkoutEditorData(isOptional: day.isOptional),
          onChanged: (updatedWorkout) =>
              onChanged(day.copyWith(workouts: [updatedWorkout])),
        ),
      );
    }

    return AppDynamicListInput<WorkoutPlanWorkoutEditorData>(
      filled: true,
      stackControlsOnCompact: true,
      items: day.workouts,
      isLoading: isLoading,
      addLabel: 'Add Workout',
      keyBuilder: (item) => ValueKey(item.internalId),
      addEnabled: day.workouts.length < (advanced ? 3 : 1),
      onAdd: () => onChanged(
        day.copyWith(
          workouts: [
            ...day.workouts,
            WorkoutPlanWorkoutEditorData(isOptional: day.isOptional),
          ],
        ),
      ),
      onChanged: (items) => onChanged(day.copyWith(workouts: List.from(items))),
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
            onChanged(day.copyWith(workouts: workouts));
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDayToggle(
          context: context,
          icon: Icons.snooze,
          title: 'Rest day',
          value: day.isRestDay,
          onChanged: (value) => _handleRestDayChanged(context, value),
        ),
        if (!day.isRestDay) ...[
          _buildDayToggle(
            context: context,
            icon: Icons.event_available_outlined,
            title: 'Optional day',
            value: day.isOptional,
            onChanged: (value) => onChanged(
              day.copyWith(
                isOptional: value,
                workouts: day.workouts
                    .map((w) => w.copy()..isOptional = value)
                    .toList(),
              ),
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          _buildWorkoutsSection(sizes),
        ],
      ],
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

    return AppSwitchTile(
      title: title,
      value: value,
      enabled: !isLoading,
      leading: Icon(
        icon,
        color: theme.colorScheme.onSurface,
        size: sizes.iconSm,
      ),
      contentPadding: EdgeInsets.symmetric(vertical: sizes.quarterPadding),
      titleStyle: TextStyle(
        fontSize: sizes.fontSize,
        fontWeight: FontWeight.w500,
        color: theme.colorScheme.onSurface,
      ),
      onChanged: onChanged,
    );
  }
}
