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
import '../../../../../utils/nullable.dart';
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

class PlanBlockOverview extends StatefulWidget {
  final WorkoutPlanWeekEditorData week;
  final bool advanced;
  final bool moving;
  final bool asSliver;
  final ValueChanged<WorkoutPlanWeekEditorData> onChanged;

  const PlanBlockOverview({
    super.key,
    required this.week,
    required this.advanced,
    required this.moving,
    this.asSliver = false,
    required this.onChanged,
  });

  @override
  State<PlanBlockOverview> createState() => _PlanBlockOverviewState();
}

class _PlanBlockOverviewState extends State<PlanBlockOverview> {
  late WorkoutPlanWeekEditorData _week;
  late final EditorRowsController<WorkoutPlanDayEditorData> _movingRows;
  final _settingsVersion = ValueNotifier<int>(0);

  static bool _isDayInvalid(WorkoutPlanDayEditorData? day) =>
      day != null &&
      !day.isRestDay &&
      (day.workouts.isEmpty || day.workouts.any((w) => w.workoutId == null));

  static bool _canSubmitDay(WorkoutPlanDayEditorData day) =>
      day.isRestDay ||
      (day.workouts.isNotEmpty &&
          day.workouts.every((w) => w.workoutId != null));

  @override
  void initState() {
    super.initState();
    _week = widget.week;
    _movingRows = EditorRowsController<WorkoutPlanDayEditorData>(
      isInvalid: (d) => _isDayInvalid(d),
      idOf: (d) => d.internalId,
    );
    if (widget.moving) {
      _movingRows.replaceAll(_orderedDays(_week.days), bumpVersion: false);
    }
  }

  @override
  void didUpdateWidget(covariant PlanBlockOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.asSliver && identical(widget.week, _week)) return;
    _week = widget.week;
    if (widget.moving) {
      _movingRows.replaceAll(_orderedDays(_week.days), bumpVersion: false);
    }
    _settingsVersion.value++;
  }

  @override
  void dispose() {
    _movingRows.dispose();
    _settingsVersion.dispose();
    super.dispose();
  }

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

  Color? _dayAccentColor(
    AppColorsExtension colors,
    WorkoutPlanDayEditorData? day,
    bool hasError,
  ) {
    if (day == null) return null;
    if (hasError) return colors.danger;
    return day.isRestDay ? colors.borderSubtle : colors.primary;
  }

  Widget _buildDayForm(
    BuildContext _,
    WorkoutPlanDayEditorData value,
    ValueChanged<WorkoutPlanDayEditorData> replace,
  ) {
    return WorkoutPlanDayEditor(
      advanced: widget.advanced,
      collapsible: false,
      isLoading: false,
      day: value,
      onChanged: replace,
    );
  }

  Widget _buildDayEditorItem(
    BuildContext context, {
    required int dayNumber,
    required WorkoutPlanDayEditorData? current,
    required bool hasError,
    required ValueChanged<WorkoutPlanDayEditorData> onCommit,
  }) {
    final colors = context.appColors;
    final title = widget.moving
        ? 'Day $dayNumber'
        : _weekdayNames[dayNumber - 1];

    return EditorItem<WorkoutPlanDayEditorData>(
      framed: false,
      showChevron: true,
      chevronIcon: current == null ? Icons.add : null,
      title: title,
      isMuted: current == null,
      trailingBadge: current != null && current.isRestDay
          ? AppBadge(label: 'Rest', color: colors.textSubtle, isCompact: true)
          : null,
      error: hasError ? 'Select a workout or mark as rest' : null,
      summary: _formatDaySummary(current),
      sheet: !widget.advanced,
      canSubmit: _canSubmitDay,
      copy: () => WorkoutPlanDayEditorData(
        day: dayNumber,
        id: current?.id,
        internalId: current?.internalId,
        isRestDay: current?.isRestDay ?? false,
        isOptional: current?.isOptional ?? false,
        initiallyExpanded: true,
        workouts: current == null
            ? []
            : [for (final w in current.workouts) w.copy()],
      ),
      form: _buildDayForm,
      commit: onCommit,
    );
  }

  Widget _buildFixedDayMenu(
    BuildContext context,
    WorkoutPlanDayEditorData current,
    List<WorkoutPlanDayEditorData> days,
    Map<int, WorkoutPlanDayEditorData> daysByNumber,
    ValueChanged<List<WorkoutPlanDayEditorData>> update,
  ) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return PopupMenuButton<_DayMenuAction>(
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
                  Expanded(child: Text('Copy to ${_weekdayNames[i - 1]}')),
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
              update([
                for (final d in days)
                  if (d.day != current.day) d,
              ]);
            }
          case _CopyToDayAction(:final targetDay):
            final next = [
              ...days,
              current.copy(clearIds: true)..day = targetDay,
            ]..sort((a, b) => a.day.compareTo(b.day));
            update(next);
        }
      },
    );
  }

  List<WorkoutPlanDayEditorData> _upsertFixedDay(
    List<WorkoutPlanDayEditorData> days,
    WorkoutPlanDayEditorData updated,
  ) {
    final existingIdx = days.indexWhere((d) => d.day == updated.day);
    if (existingIdx != -1) {
      return List<WorkoutPlanDayEditorData>.of(days)..[existingIdx] = updated;
    }
    final next = List<WorkoutPlanDayEditorData>.of(days)..add(updated);
    next.sort((a, b) => a.day.compareTo(b.day));
    return next;
  }

  Widget _buildFixedDayRow(
    BuildContext context,
    int dayNumber,
    WorkoutPlanDayEditorData? current,
    List<WorkoutPlanDayEditorData> days,
    Map<int, WorkoutPlanDayEditorData> daysByNumber,
    bool hasError,
    ValueChanged<List<WorkoutPlanDayEditorData>> update,
  ) {
    final colors = context.appColors;
    final item = _buildDayEditorItem(
      context,
      dayNumber: dayNumber,
      current: current,
      hasError: hasError,
      onCommit: (v) => update(_upsertFixedDay(days, v)),
    );

    final row = current == null
        ? item
        : Row(
            children: [
              Expanded(child: item),
              _buildFixedDayMenu(context, current, days, daysByNumber, update),
            ],
          );

    final accentColor = _dayAccentColor(colors, current, hasError);
    if (accentColor == null) return row;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: accentColor, width: 3)),
      ),
      child: row,
    );
  }

  void _emitWeek(
    WorkoutPlanWeekEditorData next, {
    bool updateSettings = false,
  }) {
    _week = next;
    widget.onChanged(next);
    if (updateSettings) {
      _settingsVersion.value++;
    } else if (!widget.asSliver) {
      setState(() {});
    }
  }

  int get _duration {
    final raw = _week.endWeek - _week.startWeek + 1;
    return raw < 1 ? 1 : raw;
  }

  int _cycleLimit(int duration) => widget.moving
      ? (duration * 7).clamp(1, WorkoutPlanScheduleUtils.maxMovingCycleDays)
      : 7;

  Widget _buildBlockSettingsCard() {
    final duration = _duration;
    final dayCount = widget.moving ? _movingRows.length : _week.days.length;
    final maxDurationOption = math.max(12, duration);
    final durationItems = [
      for (int i = 1; i <= maxDurationOption; i++)
        if (!widget.moving || dayCount <= i * 7 || i == duration) i,
    ];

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
                _emitWeek(
                  _week.copyWith(endWeek: _week.startWeek + i - 1),
                  updateSettings: true,
                );
              }
            },
          ),
          AppDropdown<WorkoutPhase>(
            filled: true,
            isLoading: false,
            value: _week.phase,
            emptyLabel: 'No phase',
            labelText: 'Phase',
            items: WorkoutPhase.values,
            labelBuilder: EnumDisplayNames.getWorkoutPhaseDisplayName,
            onChanged: (phase) => _emitWeek(
              _week.copyWith(phase: Nullable(phase)),
              updateSettings: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFixedWeekSchedule(BuildContext context) {
    final days = _orderedDays(_week.days);
    final daysByNumber = {for (final day in days) day.day: day};

    void update(List<WorkoutPlanDayEditorData> next) {
      _emitWeek(_week.copyWith(days: next));
      if (widget.asSliver) {
        setState(() {});
      }
    }

    return AppCard(
      fullWidth: true,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 1; i <= 7; i++) ...[
            if (i > 1) const AppDivider(height: 1),
            _buildFixedDayRow(
              context,
              i,
              daysByNumber[i],
              days,
              daysByNumber,
              _isDayInvalid(daysByNumber[i]),
              update,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _addMovingDay(BuildContext context, int limit) async {
    if (_movingRows.length >= limit) {
      AppSnackBar.showError(context, 'Cycle is full.');
      return;
    }
    final nextDay = _movingRows.length + 1;
    final initial = WorkoutPlanDayEditorData(
      day: nextDay,
      isRestDay: false,
      workouts: [],
    );
    final result = await openEditorForm<WorkoutPlanDayEditorData>(
      context,
      title: 'Day $nextDay',
      initialValue: initial,
      sheet: !widget.advanced,
      canSubmit: _canSubmitDay,
      builder: _buildDayForm,
    );
    if (result != null && context.mounted) {
      setState(() {
        _movingRows.add(result, bumpVersion: false);
      });
      _emitWeek(_week.copyWith(days: _movingRows.values), updateSettings: true);
    }
  }

  Widget _buildMovingCycleInput(BuildContext context, {required bool sliver}) {
    final colors = context.appColors;
    final limit = _cycleLimit(_duration);

    return AppDynamicListInput<EditorRowNotifier<WorkoutPlanDayEditorData>>(
      filled: true,
      asSliver: sliver,
      cardWrapped: true,
      itemListenable: (row) => row,
      itemBorderColor: (row) => _movingRows.isRowInvalid(row.value)
          ? colors.danger
          : colors.borderSubtle,
      itemAccentColor: (row) => _dayAccentColor(
        colors,
        row.value,
        _movingRows.isRowInvalid(row.value),
      ),
      items: _movingRows.rows,
      keyBuilder: (row) => ValueKey(row.value.internalId),
      addLabel: 'Add day',
      addEnabled: _movingRows.length < limit,
      onAdd: () => _addMovingDay(context, limit),
      onChanged: (next) {
        if (next.length > limit && next.length >= _movingRows.length) {
          AppSnackBar.showError(context, 'Cycle is full.');
          return;
        }
        final normalized = <WorkoutPlanDayEditorData>[];
        for (int i = 0; i < next.length; i++) {
          final current = next[i].value;
          final expectedDay = i + 1;
          final updated = current.day == expectedDay
              ? current
              : current.copyWith(day: expectedDay);
          if (!identical(updated, current)) {
            next[i].update(updated);
          }
          normalized.add(updated);
        }
        setState(() {
          _movingRows.replaceRows(next, bumpVersion: false);
        });
        _emitWeek(_week.copyWith(days: normalized), updateSettings: true);
      },
      duplicate: (row) => _movingRows.createRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) async =>
          await showAppConfirmationDialog(
            context: context,
            title: 'Delete day?',
            content: 'Remove this day from the cycle?',
            confirmLabel: 'Delete',
            isDestructive: true,
          ) ??
          false,
      itemBuilder: (ctx, i, row) => _buildDayEditorItem(
        ctx,
        dayNumber: row.value.day,
        current: row.value,
        hasError: _movingRows.isRowInvalid(row.value),
        onCommit: (updated) {
          _movingRows.updateRow(row, updated, bumpVersion: false);
          _emitWeek(_week.copyWith(days: _movingRows.values));
        },
      ),
    );
  }

  Widget _buildSectionTitle(AppSizes sizes, AppColorsExtension colors) {
    return Text(
      widget.moving ? 'Cycle Days' : 'Weekly Schedule',
      style: TextStyle(
        fontSize: sizes.subtitleFontSize,
        fontWeight: FontWeight.w600,
        color: colors.textMuted,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final settingsCard = ListenableBuilder(
      listenable: _settingsVersion,
      builder: (_, _) => _buildBlockSettingsCard(),
    );

    if (widget.asSliver) {
      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.all(sizes.viewPadding),
            sliver: SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(child: settingsCard),
                SliverToBoxAdapter(child: SizedBox(height: sizes.spacing)),
                SliverToBoxAdapter(child: _buildSectionTitle(sizes, colors)),
                SliverToBoxAdapter(child: SizedBox(height: sizes.halfSpacing)),
                if (!widget.moving)
                  SliverToBoxAdapter(child: _buildFixedWeekSchedule(context))
                else ...[
                  if (_movingRows.isEmpty) ...[
                    const SliverToBoxAdapter(
                      child: AppEmptyState(
                        icon: Icons.event_repeat,
                        title: 'No cycle days yet',
                        subtitle:
                            'Tap "Add day" below to build your moving cycle.',
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(height: sizes.halfSpacing),
                    ),
                  ],
                  ListenableBuilder(
                    listenable: _settingsVersion,
                    builder: (context, _) =>
                        _buildMovingCycleInput(context, sliver: true),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        settingsCard,
        SizedBox(height: sizes.spacing),
        _buildSectionTitle(sizes, colors),
        SizedBox(height: sizes.halfSpacing),
        if (!widget.moving)
          _buildFixedWeekSchedule(context)
        else ...[
          if (_movingRows.isEmpty) ...[
            const AppEmptyState(
              icon: Icons.event_repeat,
              title: 'No cycle days yet',
              subtitle: 'Tap "Add day" below to build your moving cycle.',
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          ListenableBuilder(
            listenable: _settingsVersion,
            builder: (context, _) =>
                _buildMovingCycleInput(context, sliver: false),
          ),
        ],
      ],
    );
  }
}
