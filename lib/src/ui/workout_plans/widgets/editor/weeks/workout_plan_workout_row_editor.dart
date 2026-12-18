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
import '../../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../workout_search/workout_plan_workout_search_modal.dart';
import '../workout_selection_button.dart';
import './workout_plan_editor_data.dart';

class WorkoutPlanWorkoutRowEditor extends StatefulWidget {
  final bool advanced;
  final bool isLoading;
  final bool isDayOptional;
  final bool autoOpenPicker;
  final WorkoutPlanWorkoutEditorData workout;
  final ValueChanged<WorkoutPlanWorkoutEditorData> onChanged;

  const WorkoutPlanWorkoutRowEditor({
    super.key,
    this.advanced = true,
    required this.isLoading,
    this.isDayOptional = false,
    this.autoOpenPicker = true,
    required this.workout,
    required this.onChanged,
  });

  @override
  State<WorkoutPlanWorkoutRowEditor> createState() =>
      _WorkoutPlanWorkoutRowEditorState();
}

class _WorkoutPlanWorkoutRowEditorState
    extends State<WorkoutPlanWorkoutRowEditor> {
  @override
  void initState() {
    super.initState();
    if (widget.autoOpenPicker &&
        widget.workout.workoutName == null &&
        !widget.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future.delayed(const Duration(milliseconds: 50));
        if (mounted) {
          await _openWorkoutPicker(context);
        }
      });
    }
  }

  Future<void> _openWorkoutPicker(BuildContext context) async {
    final selected = await showAppModal<WorkoutDto>(
      context: context,
      builder: (dialogContext) {
        return WorkoutPlanWorkoutSearchModal(
          isLoading: widget.isLoading,
          initialType: widget.workout.isCardio
              ? ExerciseType.cardio
              : ExerciseType.strength,
          onWorkoutSelected: (workoutDto) {
            Navigator.of(dialogContext).pop(workoutDto);
          },
        );
      },
    );

    if (!mounted || selected == null) {
      return;
    }

    final updated = widget.workout.copy()
      ..workoutId = selected.id
      ..workoutName = selected.name
      ..isCardio = selected.isCardio;
    widget.onChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final effectiveOptional = WorkoutPlanScheduleUtils.effectiveOptional(
      isDayOptional: widget.isDayOptional,
      isWorkoutOptional: widget.workout.isOptional,
    );
    final canToggleOptional = !widget.isLoading && !widget.isDayOptional;

    return Padding(
      padding: EdgeInsets.all(sizes.halfPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WorkoutSelectionButton(
            onPressed: () {
              if (widget.isLoading) {
                return;
              }

              _openWorkoutPicker(context);
            },
            workoutName: widget.workout.workoutName,
            isCardio: widget.workout.isCardio,
          ),
          SizedBox(height: sizes.halfSpacing),
          AppDropdown<WorkoutTimeOfDay>(
            isLoading: widget.isLoading,
            filled: true,
            value: widget.workout.timeOfDay,
            emptyLabel: 'Anytime',
            labelText: 'Time Of Day',
            items: WorkoutTimeOfDay.values,
            labelBuilder: EnumDisplayNames.getTimeOfDayDisplayName,
            onChanged: widget.isLoading
                ? (_) {}
                : (value) {
                    final updated = widget.workout.copy()..timeOfDay = value;
                    widget.onChanged(updated);
                  },
          ),
          if (widget.advanced) ...[
            SizedBox(height: sizes.halfSpacing),
            AppSwitchTile(
              title: widget.isDayOptional
                  ? 'Optional (inherited from day)'
                  : 'Optional Workout',
              titleStyle: TextStyle(
                fontSize: sizes.smallFontSize,
                fontWeight: FontWeight.w500,
                color: canToggleOptional
                    ? theme.colorScheme.onSurface
                    : colors.textMuted,
              ),
              value: effectiveOptional,
              enabled: canToggleOptional,
              contentPadding: EdgeInsets.symmetric(
                vertical: sizes.quarterPadding,
              ),
              onChanged: (value) {
                final updated = widget.workout.copy()..isOptional = value;
                widget.onChanged(updated);
              },
            ),
          ],
        ],
      ),
    );
  }
}
