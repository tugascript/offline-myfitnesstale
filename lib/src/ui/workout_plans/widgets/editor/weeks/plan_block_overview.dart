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
import 'plan_block_fixed_schedule.dart';
import 'plan_block_moving_cycle.dart';
import 'workout_plan_day_editor.dart';
import 'workout_plan_editor_data.dart';
import 'workout_plan_editor_rules.dart';

class PlanBlockOverview extends StatefulWidget {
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

  @override
  State<PlanBlockOverview> createState() => _PlanBlockOverviewState();
}

class _PlanBlockOverviewState extends State<PlanBlockOverview> {
  late WorkoutPlanWeekEditorData _week;
  final ValueNotifier<int> _settingsVersion = ValueNotifier<int>(0);
  late final ValueNotifier<int> _cycleLimit = ValueNotifier<int>(
    _cycleLimitFor(_duration),
  );
  late final EditorRowsController<WorkoutPlanDayEditorData> _movingRows =
      EditorRowsController<WorkoutPlanDayEditorData>(
        isInvalid: (day) => day.isIncomplete,
        idOf: (day) => day.internalId,
      );

  @override
  void initState() {
    super.initState();
    _week = widget.week;
    if (widget.moving) {
      _movingRows.replaceAll(_orderedDays(_week.days));
    }
  }

  @override
  void didUpdateWidget(covariant PlanBlockOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.week, widget.week) && widget.week != _week) {
      _week = widget.week;
      if (widget.moving) {
        _movingRows.replaceAll(_orderedDays(_week.days));
      }
      _cycleLimit.value = _cycleLimitFor(_duration);
      _settingsVersion.value++;
    } else if (oldWidget.moving != widget.moving && widget.moving) {
      _movingRows.replaceAll(_orderedDays(_week.days));
      _cycleLimit.value = _cycleLimitFor(_duration);
    }
  }

  @override
  void dispose() {
    _settingsVersion.dispose();
    _cycleLimit.dispose();
    _movingRows.dispose();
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

  void _emitWeek(
    WorkoutPlanWeekEditorData next, {
    bool updateSettings = false,
  }) {
    _week = next;
    widget.onChanged(next);
    _cycleLimit.value = _cycleLimitFor(_duration);
    if (updateSettings) {
      _settingsVersion.value++;
    }
  }

  int get _duration {
    final raw = _week.endWeek - _week.startWeek + 1;
    return raw < 1 ? 1 : raw;
  }

  int _cycleLimitFor(int duration) => widget.moving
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

    return AppFormSection(
      title: 'Block Settings',
      icon: Icons.tune,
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

  Future<void> _addMovingDay(BuildContext context, int limit) async {
    if (_movingRows.length >= limit) {
      AppSnackBar.showError(context, 'Cycle is full.');
      return;
    }
    final nextDay = _movingRows.length + 1;
    final initial = WorkoutPlanDayEditorData(
      day: nextDay,
      isRestDay: false,
      workouts: const [],
    );
    final result = await openEditorForm<WorkoutPlanDayEditorData>(
      context,
      title: 'Day $nextDay',
      initialValue: initial,
      style: widget.advanced ? EditorFormStyle.page : EditorFormStyle.sheet,
      canSubmit: (v) => v.isValidForSubmit,
      builder: (_, value, replace) => WorkoutPlanDayEditor(
        advanced: widget.advanced,
        isLoading: false,
        day: value,
        onChanged: replace,
      ),
    );
    if (result != null && context.mounted) {
      setState(() {
        _movingRows.add(result);
      });
      _emitWeek(_week.copyWith(days: _movingRows.values), updateSettings: true);
    }
  }

  void _reorderMovingDays(
    BuildContext context,
    int limit,
    List<EditorRowNotifier<WorkoutPlanDayEditorData>> next,
  ) {
    if (next.length > limit && next.length > _movingRows.length) {
      final existingSet = _movingRows.rows.toSet();
      for (final row in next) {
        if (!existingSet.contains(row)) {
          _movingRows.discardRow(row);
        }
      }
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
      _movingRows.replaceRows(next);
    });
    _emitWeek(_week.copyWith(days: normalized), updateSettings: true);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.all(sizes.viewPadding),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: ListenableBuilder(
                  listenable: _settingsVersion,
                  builder: (_, _) => _buildBlockSettingsCard(),
                ),
              ),
              SliverToBoxAdapter(child: SizedBox(height: sizes.spacing)),
              if (!widget.moving)
                SliverToBoxAdapter(
                  child: AppFormSection(
                    wrapInCard: false,
                    title: 'Weekly Schedule',
                    icon: Icons.calendar_month,
                    subtitle: 'Days 1–7 repeat weekly from the day you start the plan.',
                    child: PlanBlockFixedSchedule(
                      days: _orderedDays(_week.days),
                      advanced: widget.advanced,
                      onDaysChanged: (next) {
                        _emitWeek(_week.copyWith(days: next));
                        setState(() {});
                      },
                    ),
                  ),
                )
              else ...[
                const SliverToBoxAdapter(
                  child: AppFormSectionHeader(
                    title: 'Cycle Days',
                    icon: Icons.calendar_month,
                  ),
                ),
                SliverToBoxAdapter(child: SizedBox(height: sizes.halfSpacing)),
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
                  listenable: _cycleLimit,
                  builder: (context, _) {
                    final limit = _cycleLimit.value;
                    return PlanBlockMovingCycle(
                      rows: _movingRows,
                      maxDays: limit,
                      advanced: widget.advanced,
                      onAddDay: () => _addMovingDay(context, limit),
                      onReorder: (next) =>
                          _reorderMovingDays(context, limit, next),
                      onCommitDay: (row, updated) {
                        _movingRows.updateRow(row, updated, bumpVersion: false);
                        _emitWeek(_week.copyWith(days: _movingRows.values));
                      },
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
