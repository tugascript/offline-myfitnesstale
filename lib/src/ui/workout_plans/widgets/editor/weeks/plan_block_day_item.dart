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

import '../../../../../data/utils/display_names.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import 'workout_plan_day_editor.dart';
import 'workout_plan_editor_data.dart';
import 'workout_plan_editor_rules.dart';

Color? planDayAccentColor(
  AppColorsExtension colors,
  WorkoutPlanDayEditorData? day,
  bool hasError,
) {
  if (day == null) return null;
  if (hasError) return colors.danger;
  return day.isRestDay ? colors.borderSubtle : colors.primary;
}

sealed class _DayMenuAction {
  const _DayMenuAction();
}

final class _DeleteDayAction extends _DayMenuAction {
  const _DeleteDayAction();
}

final class _CopyToDayAction extends _DayMenuAction {
  final int targetDay;

  const _CopyToDayAction(this.targetDay);
}

class PlanBlockDayItem extends StatelessWidget {
  final int dayNumber;
  final WorkoutPlanDayEditorData? current;
  final bool advanced;
  final bool moving;
  final bool hasError;
  final ValueChanged<WorkoutPlanDayEditorData> onCommit;
  final VoidCallback? onBeforeOpen;
  final Map<int, WorkoutPlanDayEditorData>? fixedDaysByNumber;
  final ValueChanged<int>? onCopyToDay;
  final VoidCallback? onDeleteFixedDay;

  const PlanBlockDayItem({
    super.key,
    required this.dayNumber,
    required this.current,
    required this.advanced,
    required this.moving,
    required this.hasError,
    required this.onCommit,
    this.onBeforeOpen,
    this.fixedDaysByNumber,
    this.onCopyToDay,
    this.onDeleteFixedDay,
  });

  String _formatDaySummary(WorkoutPlanDayEditorData? day) {
    if (day == null) return 'Unscheduled';
    if (day.isRestDay) return 'Recovery day';
    if (day.workouts.isEmpty) return 'Choose workout';
    return day.workouts
        .map(
          (w) => [
            w.workoutName ?? 'Choose workout',
            if (w.timeOfDay != null)
              EnumDisplayNames.getTimeOfDayDisplayName(w.timeOfDay!),
            if (w.isOptional || day.isOptional) 'Optional',
          ].join(' · '),
        )
        .join('\n');
  }

  Widget _buildFixedDayMenu(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final daysByNumber = fixedDaysByNumber!;

    return PopupMenuButton<_DayMenuAction>(
      icon: Icon(Icons.more_vert, size: sizes.iconSm, color: colors.textMuted),
      tooltip: 'Day actions',
      onSelected: (action) {
        switch (action) {
          case _CopyToDayAction(:final targetDay):
            onCopyToDay?.call(targetDay);
          case _DeleteDayAction():
            onDeleteFixedDay?.call();
        }
      },
      itemBuilder: (_) => [
        for (int target = 1; target <= 7; target++)
          if (target != dayNumber)
            PopupMenuItem(
              value: _CopyToDayAction(target),
              child: Text(
                daysByNumber.containsKey(target)
                    ? 'Replace Day $target'
                    : 'Copy to Day $target',
              ),
            ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: const _DeleteDayAction(),
          child: Text('Clear day', style: TextStyle(color: colors.danger)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dayLabel = 'Day $dayNumber';
    final Widget? badge;
    if (current != null && current!.isRestDay) {
      badge = AppBadge(label: 'Rest', color: colors.textMuted, isCompact: true);
    } else if (current != null && current!.isOptional) {
      badge = const OptionalBadge(isCompact: true);
    } else {
      badge = null;
    }

    final item = EditorItem<WorkoutPlanDayEditorData>.action(
      index: moving ? dayNumber : null,
      title: dayLabel,
      trailingBadge: badge,
      summary: _formatDaySummary(current),
      isMuted: current == null,
      error: hasError
          ? (current?.validationError ?? 'Choose a workout or mark as Rest Day')
          : null,
      chevronIcon: current == null ? Icons.add : null,
      onTap: (tapContext) async {
        onBeforeOpen?.call();
        final result = await openEditorForm<WorkoutPlanDayEditorData>(
          tapContext,
          title: dayLabel,
          initialValue:
              current?.copy() ??
              WorkoutPlanDayEditorData(
                day: dayNumber,
                isRestDay: false,
                workouts: const [],
              ),
          style: advanced ? EditorFormStyle.page : EditorFormStyle.sheet,
          canSubmit: (v) => v.isValidForSubmit,
          builder: (_, value, replace) => WorkoutPlanDayEditor(
            advanced: advanced,
            isLoading: false,
            day: value,
            onChanged: replace,
          ),
        );
        if (result != null && tapContext.mounted) {
          onCommit(result);
        }
      },
    );

    if (moving || current == null || fixedDaysByNumber == null) {
      return item;
    }

    final row = Row(
      children: [
        Expanded(child: item),
        _buildFixedDayMenu(context),
      ],
    );

    final accentColor = planDayAccentColor(colors, current, hasError);
    if (accentColor == null) return row;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(color: accentColor, width: 3),
        ),
      ),
      child: row,
    );
  }
}
