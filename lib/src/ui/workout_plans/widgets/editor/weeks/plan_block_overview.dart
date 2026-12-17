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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import 'workout_plan_day_editor.dart';
import 'workout_plan_editor_data.dart';

const List<String> _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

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

class PlanBlockOverview extends StatelessWidget {
  final WorkoutPlanWeekEditorData week;
  final bool advanced;
  final bool moving;
  final ValueChanged<WorkoutPlanWeekEditorData> onChanged;

  const PlanBlockOverview({
    super.key,
    required this.week,
    required this.advanced,
    required this.moving,
    required this.onChanged,
  });

  String _formatDaySummary(WorkoutPlanDayEditorData? current) {
    if (current == null) return 'Unscheduled';
    if (current.isRestDay) return 'Recovery day';
    if (current.workouts.isEmpty) return 'Choose workout';
    return current.workouts
        .map(
          (w) => [
            w.workoutName ?? 'Choose workout',
            if (w.timeOfDay != null)
              EnumDisplayNames.getTimeOfDayDisplayName(w.timeOfDay!),
            if (w.isOptional || current.isOptional) 'Optional',
          ].join(' · '),
        )
        .join('\n');
  }

  bool _isDayInvalid(WorkoutPlanDayEditorData? day) =>
      day != null &&
      !day.isRestDay &&
      (day.workouts.isEmpty || day.workouts.any((w) => w.workoutId == null));

  List<WorkoutPlanDayEditorData> _orderedDays(
    List<WorkoutPlanDayEditorData> rawDays,
  ) {
    for (int i = 1; i < rawDays.length; i++) {
      if (rawDays[i - 1].day > rawDays[i].day) {
        return List<WorkoutPlanDayEditorData>.of(rawDays)
          ..sort((a, b) => a.day.compareTo(b.day));
      }
    }
    return rawDays;
  }

  Widget _buildDayRow(
    BuildContext context,
    int n,
    WorkoutPlanDayEditorData? current,
    List<WorkoutPlanDayEditorData> days,
    Map<int, WorkoutPlanDayEditorData> daysByNumber,
    bool hasError,
    ValueChanged<List<WorkoutPlanDayEditorData>> update, {
    required bool framed,
  }) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final title = moving ? 'Day $n' : _weekdayNames[n - 1];

    final item = EditorItem<WorkoutPlanDayEditorData>(
      framed: framed,
      showChevron: true,
      title: title,
      isMuted: current == null,
      trailingBadge: current != null && current.isRestDay
          ? AppBadge(label: 'Rest', color: colors.textSubtle, isCompact: true)
          : null,
      error: hasError ? 'Select a workout or mark as rest' : null,
      summary: _formatDaySummary(current),
      sheet: !advanced,
      copy: () => WorkoutPlanDayEditorData(
        day: n,
        id: current?.id,
        internalId: current?.internalId,
        isRestDay: current?.isRestDay ?? false,
        isOptional: current?.isOptional ?? false,
        initiallyExpanded: true,
        workouts: current?.copy().workouts ?? [],
      ),
      form: (_, v, replace) => WorkoutPlanDayEditor(
        advanced: advanced,
        collapsible: false,
        isLoading: false,
        day: v,
        onChanged: replace,
      ),
      commit: (v) {
        final next = [...days.where((d) => d.day != n), v]
          ..sort((a, b) => a.day.compareTo(b.day));
        update(next);
      },
    );

    if (moving) return item;

    final row = Row(
      children: [
        Expanded(child: item),
        if (current != null)
          PopupMenuButton<_DayMenuAction>(
            tooltip: 'Day actions',
            iconSize: sizes.iconSm,
            iconColor: colors.textMuted,
            itemBuilder: (_) => [
              for (int i = 1; i <= 7; i++)
                if (!daysByNumber.containsKey(i))
                  PopupMenuItem<_DayMenuAction>(
                    value: _CopyToDayAction(i),
                    child: Row(
                      children: [
                        Icon(Icons.copy, size: sizes.iconSm),
                        SizedBox(width: sizes.halfSpacing),
                        Expanded(
                          child: Text('Copy to ${_weekdayNames[i - 1]}'),
                        ),
                      ],
                    ),
                  ),
              PopupMenuItem<_DayMenuAction>(
                value: const _DeleteDayAction(),
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline,
                      size: sizes.iconSm,
                      color: colors.danger,
                    ),
                    SizedBox(width: sizes.halfSpacing),
                    Expanded(
                      child: Text(
                        'Delete day',
                        style: TextStyle(color: colors.danger),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            onSelected: (action) async {
              switch (action) {
                case _DeleteDayAction():
                  final yes = await showAppConfirmationDialog(
                    context: context,
                    title: 'Delete day?',
                    content: 'Remove this day from the schedule?',
                    confirmLabel: 'Delete',
                    isDestructive: true,
                  );
                  if (yes == true && context.mounted) {
                    update([...days]..remove(current));
                  }
                case _CopyToDayAction(:final targetDay):
                  update([
                    ...days,
                    current.copy(clearIds: true)..day = targetDay,
                  ]);
              }
            },
          )
        else
          SizedBox(
            width: sizes.minTapTarget,
            height: sizes.minTapTarget,
            child: Center(
              child: Icon(
                Icons.add,
                size: sizes.iconSm,
                color: colors.textSubtle,
              ),
            ),
          ),
      ],
    );

    final Color? accentColor;
    if (current == null) {
      accentColor = null;
    } else if (hasError) {
      accentColor = colors.danger;
    } else if (current.isRestDay) {
      accentColor = colors.borderSubtle;
    } else {
      accentColor = colors.primary;
    }

    if (accentColor == null) return row;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: accentColor, width: 3)),
      ),
      child: row,
    );
  }

  Widget _buildBlockSettingsCard(int duration, List<int> durationItems) {
    return AppCard(
      fullWidth: true,
      child: AppResponsiveFields(
        children: [
          AppDropdown<int>(
            filled: true,
            isLoading: false,
            value: duration,
            showEmptyValue: false,
            emptyLabel: 'Duration',
            labelText: 'Duration',
            items: durationItems,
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
    );
  }

  Widget _buildFixedWeekSchedule(
    BuildContext context,
    List<WorkoutPlanDayEditorData> days,
    Map<int, WorkoutPlanDayEditorData> daysByNumber,
    Set<int> invalidDays,
    ValueChanged<List<WorkoutPlanDayEditorData>> update,
  ) {
    return AppCard(
      fullWidth: true,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 1; i <= 7; i++) ...[
            if (i > 1) const AppDivider(height: 1),
            _buildDayRow(
              context,
              i,
              daysByNumber[i],
              days,
              daysByNumber,
              invalidDays.contains(i),
              update,
              framed: false,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMovingCycleList(
    BuildContext context,
    List<WorkoutPlanDayEditorData> days,
    Map<int, WorkoutPlanDayEditorData> daysByNumber,
    Set<int> invalidDays,
    int limit,
    ValueChanged<List<WorkoutPlanDayEditorData>> update,
  ) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (days.isEmpty) ...[
          const AppEmptyState(
            icon: Icons.event_repeat,
            title: 'No cycle days yet',
            subtitle: 'Tap "Add day" below to build your moving cycle.',
          ),
          SizedBox(height: sizes.halfSpacing),
        ],
        AppDynamicListInput<WorkoutPlanDayEditorData>(
          filled: true,
          cardWrapped: true,
          itemBorderColor: (v) =>
              invalidDays.contains(v.day) ? colors.danger : colors.borderSubtle,
          itemAccentColor: (v) {
            if (invalidDays.contains(v.day)) return colors.danger;
            return v.isRestDay ? colors.borderSubtle : colors.primary;
          },
          items: days,
          keyBuilder: (v) => ValueKey(v.internalId),
          addLabel: 'Add day',
          addEnabled: days.length < limit,
          onAdd: () async {
            final initial = WorkoutPlanDayEditorData(
              day: days.length + 1,
              isRestDay: false,
              workouts: [],
            );
            final result = await openEditorForm<WorkoutPlanDayEditorData>(
              context,
              title: 'Day ${initial.day}',
              initialValue: initial,
              sheet: !advanced,
              builder: (_, v, replace) => WorkoutPlanDayEditor(
                advanced: advanced,
                collapsible: false,
                isLoading: false,
                day: v,
                onChanged: replace,
              ),
            );
            if (result != null && context.mounted) {
              update([...days, result]);
            }
          },
          onChanged: (next) {
            if (next.length <= limit) {
              update(next);
            } else {
              AppSnackBar.showError(context, 'Cycle is full.');
            }
          },
          duplicate: (v) => v.copy(clearIds: true),
          confirmDelete: (_) async =>
              await showAppConfirmationDialog(
                context: context,
                title: 'Delete day?',
                content: 'Remove this day from the cycle?',
                confirmLabel: 'Delete',
                isDestructive: true,
              ) ??
              false,
          itemBuilder: (ctx, i, v) => _buildDayRow(
            ctx,
            v.day,
            v,
            days,
            daysByNumber,
            invalidDays.contains(v.day),
            update,
            framed: false,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final rawDuration = week.endWeek - week.startWeek + 1;
    final duration = rawDuration < 1 ? 1 : rawDuration;
    final days = _orderedDays(week.days);
    final daysByNumber = {for (final day in days) day.day: day};
    final invalidDays = {
      for (final day in days)
        if (_isDayInvalid(day)) day.day,
    };
    final limit = moving
        ? (duration * 7).clamp(1, WorkoutPlanScheduleUtils.maxMovingCycleDays)
        : 7;
    final maxDurationOption = math.max(12, duration);
    final durationItems = [
      for (int i = 1; i <= maxDurationOption; i++)
        if (!moving || days.length <= i * 7 || i == duration) i,
    ];

    void update(List<WorkoutPlanDayEditorData> next) {
      final normalized = moving
          ? [
              for (final (i, d) in next.indexed)
                d.day == i + 1 ? d : (d.copy()..day = i + 1),
            ]
          : next;
      onChanged(week.copy()..days = normalized);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildBlockSettingsCard(duration, durationItems),
        SizedBox(height: sizes.spacing),
        Text(
          moving ? 'Cycle Days' : 'Weekly Schedule',
          style: TextStyle(
            fontSize: sizes.subtitleFontSize,
            fontWeight: FontWeight.w600,
            color: colors.textMuted,
          ),
        ),
        SizedBox(height: sizes.halfSpacing),
        if (!moving)
          _buildFixedWeekSchedule(
            context,
            days,
            daysByNumber,
            invalidDays,
            update,
          )
        else
          _buildMovingCycleList(
            context,
            days,
            daysByNumber,
            invalidDays,
            limit,
            update,
          ),
      ],
    );
  }
}
