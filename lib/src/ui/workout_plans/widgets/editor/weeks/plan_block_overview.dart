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
import '../../../../common/editor_item.dart';
import 'workout_plan_editor_data.dart';
import 'workout_plan_day_editor.dart';

class PlanBlockOverview extends StatelessWidget {
  final WorkoutPlanWeekEditorData week;
  final bool advanced, moving;
  final ValueChanged<WorkoutPlanWeekEditorData> onChanged;
  const PlanBlockOverview({
    super.key,
    required this.week,
    required this.advanced,
    required this.moving,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final duration = week.endWeek - week.startWeek + 1;
    final days = week.days.toList()..sort((a, b) => a.day.compareTo(b.day));
    final limit = moving
        ? (duration * 7).clamp(1, WorkoutPlanScheduleUtils.maxMovingCycleDays)
        : 7;
    void update(List<WorkoutPlanDayEditorData> next) {
      if (moving) {
        for (final (i, d) in next.indexed) {
          d.day = i + 1;
        }
      }
      onChanged(week.copy()..days = next);
    }

    Widget row(int n) {
      final current = days.where((d) => d.day == n).firstOrNull;
      final title = moving
          ? 'Day $n'
          : const [
              'Monday',
              'Tuesday',
              'Wednesday',
              'Thursday',
              'Friday',
              'Saturday',
              'Sunday',
            ][n - 1];
      return Row(
        children: [
          Expanded(
            child: EditorItem<WorkoutPlanDayEditorData>(
              title: title,
              error:
                  current != null &&
                      !current.isRestDay &&
                      (current.workouts.isEmpty ||
                          current.workouts.any((v) => v.workoutId == null))
                  ? 'Select a workout or mark as rest'
                  : null,
              summary: current == null
                  ? 'Unscheduled'
                  : current.isRestDay
                  ? 'Rest'
                  : current.workouts.isEmpty
                  ? 'Choose workout'
                  : current.workouts
                        .map(
                          (w) => [
                            w.workoutName ?? 'Choose workout',
                            if (w.timeOfDay != null)
                              EnumDisplayNames.getTimeOfDayDisplayName(
                                w.timeOfDay!,
                              ),
                            if (w.isOptional || current.isOptional) 'Optional',
                          ].join(' · '),
                        )
                        .join('\n'),
              sheet: true,
              copy: () => WorkoutPlanDayEditorData(
                day: n,
                id: current?.id,
                isRestDay: current?.isRestDay ?? false,
                isOptional: current?.isOptional ?? false,
                initiallyExpanded: true,
                workouts: current?.copy().workouts ?? [],
              ),
              form: (v, replace, refresh) => WorkoutPlanDayEditor(
                advanced: advanced,
                isLoading: false,
                day: v,
                onChanged: replace,
              ),
              commit: (v) {
                final next = [...days.where((d) => d.day != n), v]
                  ..sort((a, b) => a.day.compareTo(b.day));
                update(next);
              },
            ),
          ),
          if (current != null && !moving)
            PopupMenuButton<int>(
              tooltip: 'Day actions',
              itemBuilder: (_) => [
                for (int i = 1; i <= 7; i++)
                  if (!days.any((d) => d.day == i))
                    PopupMenuItem(value: i, child: Text('Copy to day $i')),
                const PopupMenuItem(value: 0, child: Text('Delete day')),
              ],
              onSelected: (i) async {
                if (i == 0) {
                  final yes = await showAppConfirmationDialog(
                    context: context,
                    title: 'Delete day?',
                    content: 'Remove this day from the schedule?',
                    onConfirm: () {},
                    isDestructive: true,
                  );
                  if (yes == true && context.mounted) {
                    update([...days]..remove(current));
                  }
                } else {
                  update([
                    ...days,
                    WorkoutPlanDayEditorData.fromDraft(
                      current.toDraft()..['id'] = null,
                    )..day = i,
                  ]);
                }
              },
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppResponsiveFields(
          children: [
            AppDropdown<int>(
              filled: true,
              isLoading: false,
              value: duration,
              showEmptyValue: false,
              emptyLabel: 'Duration',
              labelText: 'Duration',
              items: [
                for (int i = 1; i <= 12; i++)
                  if (!moving || days.length <= i * 7) i,
              ],
              labelBuilder: (i) => i == 1 ? '1 week' : '$i weeks',
              onChanged: (i) {
                if (i != null) {
                  onChanged(week.copy()..endWeek = week.startWeek + i - 1);
                }
              },
            ),
            AppDropdown<WorkoutPhase>(
              filled: true,
              isLoading: false,
              value: week.phase,
              emptyLabel: 'No phase',
              labelText: 'Phase',
              items: WorkoutPhase.values,
              labelBuilder: EnumDisplayNames.getWorkoutPhaseDisplayName,
              onChanged: (phase) => onChanged(week.copy()..phase = phase),
            ),
          ],
        ),
        if (!moving)
          for (int i = 1; i <= 7; i++) row(i)
        else
          AppDynamicListInput<WorkoutPlanDayEditorData>(
            items: days,
            keyBuilder: (v) => ValueKey(v.internalId),
            addLabel: 'Add day',
            addEnabled: days.length < limit,
            onAdd: () => update([
              ...days,
              WorkoutPlanDayEditorData(
                day: days.length + 1,
                isRestDay: false,
                workouts: [],
              ),
            ]),
            onChanged: (next) {
              if (next.length <= limit) {
                update(next);
              } else {
                AppSnackBar.showError(context, 'Cycle is full.');
              }
            },
            duplicate: (v) =>
                WorkoutPlanDayEditorData.fromDraft(v.toDraft()..['id'] = null),
            confirmDelete: (_) async =>
                await showAppConfirmationDialog(
                  context: context,
                  title: 'Delete day?',
                  content: 'Remove this day from the cycle?',
                  onConfirm: () {},
                  isDestructive: true,
                ) ??
                false,
            itemBuilder: (_, i, v) => row(v.day),
          ),
      ],
    );
  }
}
