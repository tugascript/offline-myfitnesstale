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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_day_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_input.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_week_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_workout_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/view_models/editor_draft_cubit.dart';
import '../../../../workouts/view_models/workout_cubit.dart';
import '../../../../workouts/widgets/details/editors/workout_editor_helpers.dart';
import '../../../view_models/states/workout_plan_state.dart';
import '../../../view_models/workout_plan_cubit.dart';
import '../../workout_phase_badge.dart';
import '../workout_plan_draft_metadata.dart';
import './plan_block_overview.dart';
import './workout_plan_editor_data.dart';
import './workout_plan_week_editor.dart';

const List<String> _shortWeekdayNames = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

class WorkoutPlanWeeksEditor extends StatefulWidget {
  final WorkoutPlanInput? creation;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final Widget? header;
  final bool editingHeader;
  final bool autoResume;
  final int workoutPlanId;
  final int currentVersion;
  final WorkoutPlanScheduleType scheduleType;
  final List<WorkoutPlanWeekDto> initialWeeks;
  final String? draftScope;
  final bool? advanced;
  final ValueChanged<bool>? onHasWeeksChanged;
  final ValueChanged<bool>? onRequiresAdvancedChanged;

  const WorkoutPlanWeeksEditor({
    super.key,
    this.draftScope,
    this.creation,
    this.restoreMetadata,
    this.header,
    this.editingHeader = false,
    this.autoResume = false,
    this.advanced,
    required this.workoutPlanId,
    required this.currentVersion,
    this.scheduleType = WorkoutPlanScheduleType.fixed,
    required this.initialWeeks,
    this.onHasWeeksChanged,
    this.onRequiresAdvancedChanged,
  });

  @override
  State<WorkoutPlanWeeksEditor> createState() => _WorkoutPlanWeeksEditorState();
}

class _WorkoutPlanWeeksEditorState extends State<WorkoutPlanWeeksEditor> {
  List<WorkoutPlanWeekEditorData> _weeks = [];
  late final _rows = EditorRowsController<WorkoutPlanWeekEditorData>(
    isInvalid: _isBlockInvalid,
    idOf: (week) => week.internalId,
  );
  final _invalidKey = GlobalKey();
  final _scrollController = ScrollController();
  String _baselineFingerprint = '';
  String _baselineSeed = '';
  bool _isSaving = false;

  late final String _resolvedDraftScope =
      widget.draftScope ??
      (widget.workoutPlanId == 0
          ? newUnpublishedPlanScope()
          : existingPlanScope(widget.workoutPlanId));

  bool _isBlockInvalid(WorkoutPlanWeekEditorData week) =>
      week.days.isEmpty ||
      week.days.any(
        (d) =>
            !d.isRestDay &&
            (d.workouts.isEmpty || d.workouts.any((w) => w.workoutId == null)),
      );

  String _blockErrorMessage(WorkoutPlanWeekEditorData week) => week.days.isEmpty
      ? 'Add at least one day to this block'
      : 'Check days without a workout';

  bool _computeRequiresAdvanced() =>
      widget.scheduleType.isMoving ||
      _weeks.any(
        (w) => w.days.any(
          (d) =>
              d.workouts.length > 1 ||
              (!d.isOptional && d.workouts.any((v) => v.isOptional)),
        ),
      );

  @override
  void dispose() {
    _rows.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _resequenceBlocks(List<WorkoutPlanWeekEditorData> blocks) {
    int start = 1;
    for (final block in blocks) {
      final span = block.endWeek - block.startWeek;
      block.startWeek = start;
      block.endWeek = start + span;
      start = block.endWeek + 1;
    }
  }

  void _replace(List<WorkoutPlanWeekEditorData> blocks) {
    final hadWeeks = _weeks.isNotEmpty;
    _resequenceBlocks(blocks);
    setState(() {
      _weeks = blocks;
      _rows.replaceAll(blocks, bumpVersion: false);
    });
    _rows.bumpVersion();
    if (hadWeeks != blocks.isNotEmpty) {
      widget.onHasWeeksChanged?.call(blocks.isNotEmpty);
    }
    widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
  }

  String _formatBlockLabel(WorkoutPlanWeekEditorData week) =>
      week.startWeek == week.endWeek
      ? 'Week ${week.startWeek}'
      : 'Weeks ${week.startWeek}–${week.endWeek}';

  String _formatBlockSummary(WorkoutPlanWeekEditorData week) {
    if (week.days.isEmpty) return 'No days scheduled yet';
    final trainingDays = week.days.where((d) => !d.isRestDay).toList()
      ..sort((a, b) => a.day.compareTo(b.day));
    final restCount = week.days.length - trainingDays.length;
    final counts = [
      if (trainingDays.isNotEmpty)
        '${trainingDays.length} training ${trainingDays.length == 1 ? 'day' : 'days'}',
      if (restCount > 0)
        '$restCount ${restCount == 1 ? 'rest day' : 'rest days'}',
    ].join(' · ');
    if (trainingDays.isEmpty) return counts;

    final preview = trainingDays
        .take(3)
        .map((d) {
          final dayLabel = widget.scheduleType.isMoving
              ? 'Day ${d.day}'
              : _shortWeekdayNames[(d.day - 1).clamp(0, 6)];
          final workoutName =
              d.workouts.firstOrNull?.workoutName ?? 'Unselected';
          final extra = d.workouts.length > 1
              ? ' (+${d.workouts.length - 1})'
              : '';
          return '$dayLabel: $workoutName$extra';
        })
        .join(' · ');
    final more = trainingDays.length > 3
        ? ' · +${trainingDays.length - 3} more'
        : '';
    return '$counts\n$preview$more';
  }

  Future<bool> _savePlan(bool advanced) async {
    await scrollToInvalidItem(
      _invalidKey,
      scrollController: _scrollController,
      invalidIndex: _rows.firstInvalidIndex,
      itemCount: _rows.length,
    );
    if (!mounted) return false;

    final currentWeeks = widget.header != null ? _rows.values : _weeks;
    final issue = _validateWeeksWithIndex(currentWeeks);
    if (issue != null) {
      _showError(issue.message);
      return false;
    }

    final cubit = context.read<WorkoutPlanCubit>();
    if (_buildEditorFingerprint(currentWeeks) == _baselineFingerprint) {
      if (widget.creation == null) return true;
      if (widget.workoutPlanId != 0) {
        await cubit.updateWorkoutPlan(widget.workoutPlanId, widget.creation!);
        return cubit.state.error == null;
      }
    }

    setState(() => _isSaving = true);
    await cubit.createWorkoutPlanVersionWithWeeks(
      creation: widget.creation,
      workoutPlanId: widget.workoutPlanId,
      weeks: _toBatchInputs(currentWeeks),
    );
    if (widget.workoutPlanId == 0 && cubit.state.error == null) {
      final id = cubit.state.selectedWorkoutPlan?.id;
      if (id != null && mounted) {
        final modeScope = 'plan-mode:$id';
        await EditorDraftCubit.withContext(
          context,
          (cubit) =>
              cubit.writeScope(modeScope, advanced ? 'advanced' : 'basic'),
        );
      }
    } else if (widget.workoutPlanId == 0 && cubit.state.error != null) {
      _showError(
        cubit.state.error?.description ?? 'Could not save workout plan.',
      );
    }
    if (mounted) {
      setState(() => _isSaving = false);
    }
    return cubit.state.error == null;
  }

  Future<void> _openAddBlock(bool effectiveAdvanced) async {
    final start = (_rows.lastOrNull?.endWeek ?? 0) + 1;
    final initial = WorkoutPlanWeekEditorData(
      startWeek: start,
      endWeek: start,
      days: [],
    );
    final result = await openEditorForm<WorkoutPlanWeekEditorData>(
      context,
      title: _formatBlockLabel(initial),
      initialValue: initial,
      sheet: false,
      builder: (_, draft, replace) => PlanBlockOverview(
        week: draft,
        advanced: effectiveAdvanced,
        moving: widget.scheduleType.isMoving,
        onChanged: replace,
      ),
    );
    if (!mounted || result == null) return;

    final hadWeeks = _rows.isNotEmpty;
    final nextBlocks = [..._rows.values, result];
    _resequenceBlocks(nextBlocks);
    setState(() {
      _rows.add(nextBlocks.last, bumpVersion: false);
      _weeks = _rows.values;
    });
    _rows.bumpVersion();
    if (!hadWeeks) {
      widget.onHasWeeksChanged?.call(true);
    }
    widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
  }

  Widget _buildBlocksList(bool busy, bool effectiveAdvanced) {
    final colors = context.appColors;

    return AppDynamicListInput<EditorRowNotifier<WorkoutPlanWeekEditorData>>(
      filled: true,
      asSliver: true,
      cardWrapped: true,
      itemListenable: (row) => row,
      itemBorderColor: (row) =>
          _rows.isRowInvalid(row.value) ? colors.danger : colors.borderSubtle,
      itemAccentColor: (row) => _rows.isRowInvalid(row.value)
          ? colors.danger
          : (row.value.days.isNotEmpty ? colors.primary : null),
      items: _rows.rows,
      showAdd: false,
      addLabel: 'Add block',
      onAdd: () => _openAddBlock(effectiveAdvanced),
      keyBuilder: (row) => ValueKey(row.value.internalId),
      isLoading: busy,
      duplicate: (row) => _rows.createRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) async =>
          await showAppConfirmationDialog(
            context: context,
            title: 'Delete block?',
            content: 'Remove the block and all scheduled days?',
            confirmLabel: 'Delete',
            isDestructive: true,
          ) ??
          false,
      onChanged: (items) {
        final hadWeeks = _rows.isNotEmpty;
        final nextValues = items.map((r) => r.value.copy()).toList();
        _resequenceBlocks(nextValues);
        for (int i = 0; i < items.length; i++) {
          items[i].update(nextValues[i]);
        }
        setState(() {
          _rows.replaceRows(items, bumpVersion: false);
          _weeks = nextValues;
        });
        _rows.bumpVersion();
        if (hadWeeks != nextValues.isNotEmpty) {
          widget.onHasWeeksChanged?.call(nextValues.isNotEmpty);
        }
        widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
      },
      itemBuilder: (context, index, row) {
        final week = row.value;
        return EditorItem<WorkoutPlanWeekEditorData>(
          key: _rows.isFirstInvalid(week) ? _invalidKey : null,
          framed: false,
          showChevron: true,
          index: index + 1,
          title: _formatBlockLabel(week),
          trailingBadge: week.phase != null
              ? WorkoutPhaseBadge(phase: week.phase)
              : null,
          error: _rows.isRowInvalid(week) ? _blockErrorMessage(week) : null,
          summary: _formatBlockSummary(week),
          sheet: false,
          copy: () => week.copy(),
          form: (_, draft, replace) => PlanBlockOverview(
            week: draft,
            advanced: effectiveAdvanced,
            moving: widget.scheduleType.isMoving,
            onChanged: replace,
          ),
          commit: (updated) {
            final oldSpan = week.endWeek - week.startWeek;
            final newSpan = updated.endWeek - updated.startWeek;
            if (oldSpan == newSpan) {
              _rows.updateRow(row, updated);
              _weeks = _rows.values;
            } else {
              final allRows = _rows.rows;
              final rowIndex = allRows.indexOf(row);
              if (rowIndex != -1) {
                _rows.updateRow(row, updated);
                int start = updated.endWeek + 1;
                for (int i = rowIndex + 1; i < allRows.length; i++) {
                  final next = allRows[i].value.copy();
                  final span = next.endWeek - next.startWeek;
                  next.startWeek = start;
                  next.endWeek = start + span;
                  start = next.endWeek + 1;
                  allRows[i].update(next);
                }
                _weeks = _rows.values;
              }
            }
            widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
          },
        );
      },
    );
  }

  Widget _overview(WorkoutPlanState state) {
    final effectiveAdvanced =
        (widget.advanced ?? false) || _computeRequiresAdvanced();
    final busy = state.isLoading || _isSaving;
    final details = widget.creation;

    return EditorWorkspace(
      editingHeader: widget.editingHeader,
      autoResume: widget.autoResume,
      isUnpublished: widget.workoutPlanId == 0,
      revision: widget.currentVersion.toString(),
      metadata: planInputToDraftMetadata(details),
      restoreMetadata: widget.restoreMetadata,
      saveMetadata: widget.workoutPlanId == 0 || details == null
          ? null
          : () async {
              final cubit = context.read<WorkoutPlanCubit>();
              await cubit.updateWorkoutPlan(widget.workoutPlanId, details);
              return cubit.state.error == null;
            },
      scope: _resolvedDraftScope,
      title: widget.workoutPlanId == 0
          ? 'Create Workout Plan'
          : 'Edit Workout Plan',
      sectionTitle: 'Week Blocks',
      itemCount: _rows.length,
      scrollController: _scrollController,
      header: widget.header!,
      dataVersionListenable: _rows.dataVersion,
      buildItems: () => _rows.values.map((w) => w.toDraft()).toList(),
      restore: (rows) =>
          _replace(rows.map(WorkoutPlanWeekEditorData.fromDraft).toList()),
      add: () => _openAddBlock(effectiveAdvanced),
      addLabel: 'Add block',
      busy: busy,
      save: () => _savePlan(effectiveAdvanced),
      sliver: _rows.isEmpty ? null : _buildBlocksList(busy, effectiveAdvanced),
      child: _rows.isEmpty
          ? const AppEmptyState(
              icon: Icons.calendar_month,
              title: 'No week blocks yet',
              subtitle:
                  'Tap "Add block" below to start building your schedule.',
            )
          : null,
    );
  }

  @override
  void initState() {
    super.initState();
    _resetFromWidget();
    if (widget.header != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onHasWeeksChanged?.call(_rows.isNotEmpty);
        widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
      });
    }
    context.read<WorkoutCubit>().getSelectionWorkouts(
      type: ExerciseType.strength,
    );
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanWeeksEditor oldWidget) {
    super.didUpdateWidget(oldWidget);

    final seed = _seedFromWidget();
    if (seed != _baselineSeed && widget.header == null) {
      _resetFromWidget();
    }
  }

  String _seedFromWidget() {
    return '${widget.workoutPlanId}:${widget.currentVersion}:${widget.scheduleType.value}';
  }

  void _resetFromWidget() {
    _weeks = widget.initialWeeks
        .map(WorkoutPlanWeekEditorData.fromDto)
        .toList();
    _rows.replaceAll(_weeks, bumpVersion: false);
    _baselineFingerprint = _buildEditorFingerprint(_weeks);
    _baselineSeed = _seedFromWidget();
    _rows.bumpVersion();
  }

  String _buildEditorFingerprint(List<WorkoutPlanWeekEditorData> weeks) {
    final sortedWeeks = List<WorkoutPlanWeekEditorData>.of(weeks)
      ..sort((a, b) => a.startWeek.compareTo(b.startWeek));

    final weekParts = sortedWeeks
        .map((week) {
          final sortedDays = List<WorkoutPlanDayEditorData>.of(week.days)
            ..sort((a, b) => a.day.compareTo(b.day));

          final dayParts = sortedDays
              .map((day) {
                final workoutParts = day.workouts
                    .map(
                      (workout) =>
                          '${workout.workoutId ?? 0}:${workout.timeOfDay?.value ?? ''}:${workout.isOptional ? 1 : 0}',
                    )
                    .join(',');
                return '${day.day}|${day.isRestDay ? 1 : 0}|${day.isOptional ? 1 : 0}|$workoutParts';
              })
              .join(';');

          return '${week.startWeek}-${week.endWeek}|${week.phase?.value ?? ''}|$dayParts';
        })
        .join('||');

    return weekParts;
  }

  ({String message, int? blockIndex})? _validateWeeksWithIndex(
    List<WorkoutPlanWeekEditorData> weeks,
  ) {
    if (weeks.isEmpty) {
      return (message: 'At least one week block is required', blockIndex: null);
    }

    final indexedWeeks = [
      for (int i = 0; i < weeks.length; i++) (index: i, week: weeks[i]),
    ]..sort((a, b) => a.week.startWeek.compareTo(b.week.startWeek));

    for (int i = 0; i < indexedWeeks.length; i++) {
      final (:index, :week) = indexedWeeks[i];

      if (week.startWeek < 1 ||
          week.endWeek < week.startWeek ||
          week.endWeek > week.startWeek + 11) {
        return (
          message: 'Invalid week range. Each block must span 1 to 12 weeks',
          blockIndex: index,
        );
      }

      if (i > 0) {
        final previous = indexedWeeks[i - 1].week;
        if (week.startWeek != previous.endWeek + 1) {
          return (
            message: 'Week blocks must be contiguous and cannot overlap or leave gaps',
            blockIndex: index,
          );
        }
      }

      final isMoving = widget.scheduleType.isMoving;
      final maxDays = WorkoutPlanScheduleUtils.maxDaysForPlanBlock(
        scheduleType: widget.scheduleType,
        startWeek: week.startWeek,
        endWeek: week.endWeek,
      );

      if (isMoving && week.days.isEmpty) {
        return (
          message: 'A moving-days cycle must have at least 1 day',
          blockIndex: index,
        );
      }

      if (week.days.length > maxDays) {
        return (
          message:
              'A ${isMoving ? 'moving-days cycle' : 'week'} can have at most $maxDays days',
          blockIndex: index,
        );
      }

      final seenDays = <int>{};
      for (final day in week.days) {
        if (day.day < 1 || day.day > maxDays) {
          return (
            message: 'Day must be between 1 and $maxDays',
            blockIndex: index,
          );
        }
        if (!seenDays.add(day.day)) {
          return (
            message: 'Day numbers must be unique within a week',
            blockIndex: index,
          );
        }

        if (day.isRestDay && day.isOptional) {
          return (message: 'Rest days cannot be optional', blockIndex: index);
        }

        if (day.isRestDay && day.workouts.isNotEmpty) {
          return (message: 'Rest days cannot have workouts', blockIndex: index);
        }

        if (!day.isRestDay &&
            (day.workouts.isEmpty || day.workouts.length > 3)) {
          return (
            message: 'Workout days must include between 1 and 3 workouts',
            blockIndex: index,
          );
        }

        if (!day.isRestDay && day.workouts.any((w) => w.workoutId == null)) {
          return (
            message: 'All workouts must be selected before saving',
            blockIndex: index,
          );
        }
      }
    }

    return null;
  }

  WorkoutPlanWeekScheduleMode _resolveScheduleMode(
    WorkoutPlanWeekEditorData week,
  ) {
    if (widget.scheduleType.isMoving) {
      return WorkoutPlanWeekScheduleMode.moving;
    }
    if ((widget.header != null && week.days.isNotEmpty) ||
        week.days.length == WorkoutPlanScheduleUtils.maxFixedDaysPerWeek) {
      return WorkoutPlanWeekScheduleMode.manual;
    }
    if (week.days.any((d) => d.isRestDay)) {
      return WorkoutPlanWeekScheduleMode.hybrid;
    }
    return WorkoutPlanWeekScheduleMode.automatic;
  }

  List<WorkoutPlanWeekBatchCreateInput> _toBatchInputs(
    List<WorkoutPlanWeekEditorData> weeks,
  ) {
    final sortedWeeks = List<WorkoutPlanWeekEditorData>.of(weeks)
      ..sort((a, b) => a.startWeek.compareTo(b.startWeek));

    return sortedWeeks.map((week) {
      final sortedDays = List<WorkoutPlanDayEditorData>.of(week.days)
        ..sort((a, b) => a.day.compareTo(b.day));

      final List<WorkoutPlanDayBatchCreateInput> dayInputs;
      if (widget.header != null &&
          !widget.scheduleType.isMoving &&
          sortedDays.isNotEmpty) {
        final daysByNumber = {for (final d in sortedDays) d.day: d};
        dayInputs = [
          for (
            int d = 1;
            d <= WorkoutPlanScheduleUtils.maxFixedDaysPerWeek;
            d++
          )
            daysByNumber[d] != null
                ? _toDayBatchInput(daysByNumber[d]!)
                : WorkoutPlanDayBatchCreateInput(
                    day: d,
                    isRestDay: true,
                    isOptional: false,
                    workouts: const [],
                  ),
        ];
      } else {
        dayInputs = [for (final day in sortedDays) _toDayBatchInput(day)];
      }

      return WorkoutPlanWeekBatchCreateInput(
        startWeek: week.startWeek,
        endWeek: week.endWeek,
        phase: week.phase,
        scheduleMode: _resolveScheduleMode(week),
        days: dayInputs,
      );
    }).toList();
  }

  WorkoutPlanDayBatchCreateInput _toDayBatchInput(
    WorkoutPlanDayEditorData day,
  ) {
    return WorkoutPlanDayBatchCreateInput(
      day: day.day,
      isRestDay: day.isRestDay,
      isOptional: day.isRestDay ? false : day.isOptional,
      workouts: day.workouts
          .map(
            (workout) => WorkoutPlanWorkoutBatchCreateInput(
              workoutId: workout.workoutId!,
              timeOfDay: workout.timeOfDay,
              isOptional: WorkoutPlanScheduleUtils.effectiveOptional(
                isDayOptional: day.isOptional,
                isWorkoutOptional: workout.isOptional,
              ),
            ),
          )
          .toList(),
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    AppSnackBar.showError(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutPlanCubit, WorkoutPlanState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.error != current.error,
      listenWhen: (previous, current) =>
          previous.selectedWorkoutPlan != current.selectedWorkoutPlan ||
          previous.isLoading != current.isLoading,
      builder: (context, state) {
        if (widget.header != null) return _overview(state);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppDynamicListInput<WorkoutPlanWeekEditorData>(
              filled: true,
              stackControlsOnCompact: true,
              items: _weeks,
              isLoading: state.isLoading || _isSaving,
              addLabel: 'Add Week Block',
              keyBuilder: (item) => ValueKey(item.internalId),
              onAdd: () {
                final previous = _weeks.lastOrNull;
                final int start = previous != null ? previous.endWeek + 1 : 1;
                final created = WorkoutPlanWeekEditorData(
                  startWeek: start,
                  endWeek: start,
                  initiallyExpanded: true,
                  days: [
                    WorkoutPlanDayEditorData(
                      day: 1,
                      isRestDay: false,
                      initiallyExpanded: true,
                      workouts: [],
                    ),
                  ],
                );
                setState(() {
                  _weeks.add(created);
                });
              },
              onChanged: (items) {
                final reorderedWeeks = <WorkoutPlanWeekEditorData>[];
                int currentStart = 1;
                for (final week in items) {
                  final span = week.endWeek - week.startWeek;
                  final updated = week.copy()
                    ..startWeek = currentStart
                    ..endWeek = currentStart + span;
                  reorderedWeeks.add(updated);
                  currentStart = updated.endWeek + 1;
                }
                setState(() {
                  _weeks = reorderedWeeks;
                });
              },
              itemBuilder: (context, index, week) {
                return WorkoutPlanWeekEditor(
                  isLoading: state.isLoading || _isSaving,
                  index: index,
                  scheduleType: widget.scheduleType,
                  week: week,
                  onChanged: (updatedWeek) {
                    final updatedWeeks = List<WorkoutPlanWeekEditorData>.from(
                      _weeks,
                    );
                    updatedWeeks[index] = updatedWeek;

                    // Cascade the week changes forward to maintain contiguous blocks
                    int currentStart = updatedWeek.endWeek + 1;
                    for (int i = index + 1; i < updatedWeeks.length; i++) {
                      final nextWeek = updatedWeeks[i];
                      final span = nextWeek.endWeek - nextWeek.startWeek;
                      updatedWeeks[i] = nextWeek.copy()
                        ..startWeek = currentStart
                        ..endWeek = currentStart + span;
                      currentStart = updatedWeeks[i].endWeek + 1;
                    }

                    setState(() {
                      _weeks = updatedWeeks;
                    });
                  },
                );
              },
            ),
            SizedBox(height: sizes.halfSpacing),
            AppSaveButtons(
              isLoading: state.isLoading || _isSaving,
              onCancel: () {
                if (_isSaving || state.isLoading) {
                  return;
                }

                if (context.canPop()) {
                  context.pop();
                  return;
                }

                context.go('/workout-plans/${widget.workoutPlanId}');
              },
              onSave: () async {
                if (_isSaving || state.isLoading) {
                  return;
                }

                final validationError = _validateWeeksWithIndex(_weeks)
                    ?.message;
                if (validationError != null) {
                  _showError(validationError);
                  return;
                }

                final currentFingerprint = _buildEditorFingerprint(_weeks);
                if (currentFingerprint == _baselineFingerprint) {
                  if (context.canPop()) {
                    context.pop();
                    return;
                  }

                  context.go('/workout-plans/${widget.workoutPlanId}');
                  return;
                }

                setState(() {
                  _isSaving = true;
                });

                await context
                    .read<WorkoutPlanCubit>()
                    .createWorkoutPlanVersionWithWeeks(
                      workoutPlanId: widget.workoutPlanId,
                      weeks: _toBatchInputs(_weeks),
                    );

                if (context.mounted) {
                  if (context.read<WorkoutPlanCubit>().state.error != null) {
                    setState(() {
                      _isSaving = false;
                    });
                    return;
                  }

                  if (context.canPop()) {
                    context.pop();
                    return;
                  }

                  context.go('/workout-plans/${widget.workoutPlanId}');
                }
              },
            ),
          ],
        );
      },
      listener: (context, state) {
        if (widget.header != null || state.isLoading) {
          return;
        }

        if (state.error != null) {
          _showError(state.error!.description);
        }
      },
    );
  }
}
