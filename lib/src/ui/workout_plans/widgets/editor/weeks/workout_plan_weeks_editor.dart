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
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../common/editors/editor_draft_session.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/view_models/editor_draft_cubit.dart';
import '../../../../workouts/view_models/workout_cubit.dart';
import '../../../view_models/states/workout_plan_state.dart';
import '../../../view_models/workout_plan_cubit.dart';
import '../workout_plan_draft_metadata.dart';
import './plan_block_overview.dart';
import './workout_plan_editor_data.dart';
import './workout_plan_week_editor.dart';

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
  final ValueChanged<bool>? onHasWeeksChanged;

  const WorkoutPlanWeeksEditor({
    super.key,
    this.draftScope,
    this.creation,
    this.restoreMetadata,
    this.header,
    this.editingHeader = false,
    this.autoResume = false,
    required this.workoutPlanId,
    required this.currentVersion,
    this.scheduleType = WorkoutPlanScheduleType.fixed,
    required this.initialWeeks,
    this.onHasWeeksChanged,
  });

  @override
  State<WorkoutPlanWeeksEditor> createState() => _WorkoutPlanWeeksEditorState();
}

class _WorkoutPlanWeeksEditorState extends State<WorkoutPlanWeeksEditor> {
  List<WorkoutPlanWeekEditorData> _weeks = [];
  String _baselineFingerprint = '';
  String _baselineSeed = '';
  bool _isSaving = false;
  int _dataVersion = 0;

  late final EditorDraftSession _mode;
  late final String _resolvedDraftScope =
      widget.draftScope ??
      (widget.workoutPlanId == 0
          ? newUnpublishedPlanScope()
          : existingPlanScope(widget.workoutPlanId));
  bool _advanced = false;
  bool _managing = false;
  int _index = 0;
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
    _mode.dispose();
    super.dispose();
  }

  void _replace(List<WorkoutPlanWeekEditorData> blocks) {
    final hadWeeks = _weeks.isNotEmpty;
    int start = 1;
    for (final block in blocks) {
      final span = block.endWeek - block.startWeek;
      block.startWeek = start;
      block.endWeek = start + span;
      start = block.endWeek + 1;
    }
    setState(() {
      _weeks = blocks;
      _dataVersion++;
      _index = blocks.isEmpty ? 0 : _index.clamp(0, blocks.length - 1);
    });
    if (hadWeeks != blocks.isNotEmpty) {
      widget.onHasWeeksChanged?.call(blocks.isNotEmpty);
    }
  }

  String _formatBlockLabel(WorkoutPlanWeekEditorData week) =>
      week.startWeek == week.endWeek
      ? 'Week ${week.startWeek}'
      : 'Weeks ${week.startWeek}–${week.endWeek}';

  Future<bool> _savePlan(bool advanced) async {
    final issue = _validateWeeksWithIndex(_weeks);
    if (issue != null) {
      if (issue.blockIndex != null && issue.blockIndex != _index) {
        setState(() => _index = issue.blockIndex!);
      }
      _showError(issue.message);
      return false;
    }

    final cubit = context.read<WorkoutPlanCubit>();
    if (_buildEditorFingerprint(_weeks) == _baselineFingerprint) {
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
      weeks: _toBatchInputs(_weeks),
    );
    if (widget.workoutPlanId == 0 && cubit.state.error == null) {
      final id = cubit.state.selectedWorkoutPlan?.id;
      if (id != null && mounted) {
        final modeScope = 'plan-mode:$id';
        final shared = EditorDraftCubit.maybeOf(context);
        if (shared != null) {
          await shared.writeScope(modeScope, advanced ? 'advanced' : 'basic');
        } else {
          final fallback = EditorDraftCubit();
          try {
            await fallback.writeScope(
              modeScope,
              advanced ? 'advanced' : 'basic',
            );
          } finally {
            await fallback.close();
          }
        }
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

  Widget _buildAdvancedToggle(bool advanced, bool requiresAdvanced) {
    final sizes = context.appSizes;

    return AppCard(
      fullWidth: true,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.padding,
        vertical: sizes.quarterPadding,
      ),
      child: AppSwitchTile(
        title: 'Advanced',
        subtitle: requiresAdvanced
            ? 'Required by current plan schedule'
            : 'Multiple workouts per day and block tabs',
        value: advanced,
        enabled: !requiresAdvanced,
        contentPadding: EdgeInsets.zero,
        onChanged: (v) {
          if (requiresAdvanced) return;
          setState(() => _advanced = v);
          if (widget.workoutPlanId != 0) {
            _mode.flush(v ? 'advanced' : 'basic');
          }
        },
      ),
    );
  }

  Widget _buildBlockTabs() {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: sizes.halfSpacing,
          runSpacing: sizes.quarterSpacing,
          children: [
            Text(
              'Week Blocks',
              style: TextStyle(
                fontSize: sizes.subtitleFontSize,
                fontWeight: FontWeight.w600,
                color: colors.textMuted,
              ),
            ),
            AppTextButton(
              label: _managing ? 'Done managing blocks' : 'Manage blocks',
              icon: _managing ? Icons.check : Icons.tune,
              isDense: true,
              onPressed: () => setState(() => _managing = !_managing),
            ),
          ],
        ),
        SizedBox(height: sizes.halfSpacing),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, w) in _weeks.indexed)
                Padding(
                  padding: EdgeInsets.only(right: sizes.halfSpacing),
                  child: AppChip(
                    label: _formatBlockLabel(w),
                    selected: i == _index,
                    onSelected: (_) => setState(() => _index = i),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: sizes.spacing),
      ],
    );
  }

  Widget _buildManageBlocksList(
    bool busy,
    WorkoutPlanWeekEditorData? selected,
    VoidCallback addBlock,
  ) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDynamicListInput<WorkoutPlanWeekEditorData>(
          filled: true,
          cardWrapped: true,
          itemBorderColor: (w) =>
              identical(w, selected) ? colors.primary : colors.borderSubtle,
          itemAccentColor: (w) =>
              identical(w, selected) ? colors.primary : null,
          items: _weeks,
          showAdd: false,
          addLabel: 'Add block',
          onAdd: addBlock,
          keyBuilder: (w) => ValueKey(w.internalId),
          onChanged: _replace,
          isLoading: busy,
          duplicate: (w) => w.copy(clearIds: true),
          confirmDelete: (_) async =>
              await showAppConfirmationDialog(
                context: context,
                title: 'Delete block?',
                content: 'Remove the block and all scheduled days?',
                confirmLabel: 'Delete',
                isDestructive: true,
              ) ??
              false,
          itemBuilder: (ctx, i, w) {
            final trainingDays = w.days.where((day) => !day.isRestDay).length;
            final subtitleParts = [
              if (w.phase != null)
                EnumDisplayNames.getWorkoutPhaseDisplayName(w.phase!),
              if (w.days.isNotEmpty) '$trainingDays training days',
            ];
            return InkWell(
              onTap: () => setState(() => _index = i),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: sizes.halfPadding,
                  vertical: sizes.halfPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatBlockLabel(w),
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.w600,
                        color: i == _index
                            ? colors.primaryEmphasis
                            : colors.textPrimary,
                      ),
                    ),
                    if (subtitleParts.isNotEmpty) ...[
                      SizedBox(height: sizes.quarterSpacing),
                      Text(
                        subtitleParts.join(' · '),
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        SizedBox(height: sizes.spacing),
      ],
    );
  }

  Widget _overview(WorkoutPlanState state) {
    final requiresAdvanced = _computeRequiresAdvanced();
    final advanced = _advanced || requiresAdvanced;
    final busy = state.isLoading || _isSaving;
    final selected = _weeks.elementAtOrNull(_index);
    void add() {
      final start = (_weeks.lastOrNull?.endWeek ?? 0) + 1;
      _index = _weeks.length;
      _replace([
        ..._weeks,
        WorkoutPlanWeekEditorData(startWeek: start, endWeek: start, days: []),
      ]);
    }

    final details = widget.creation;
    final sizes = context.appSizes;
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
      header: widget.header!,
      dataVersion: _dataVersion,
      buildItems: () => _weeks.map((w) => w.toDraft()).toList(),
      restore: (rows) =>
          _replace(rows.map(WorkoutPlanWeekEditorData.fromDraft).toList()),
      add: add,
      addLabel: 'Add block',
      busy: busy,
      save: () => _savePlan(advanced),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildAdvancedToggle(advanced, requiresAdvanced),
          SizedBox(height: sizes.spacing),
          if (_weeks.isEmpty)
            const AppEmptyState(
              icon: Icons.calendar_month,
              title: 'No week blocks yet',
              subtitle:
                  'Tap "Add block" below to start building your schedule.',
            )
          else ...[
            if (advanced) _buildBlockTabs(),
            if (!advanced || _managing)
              _buildManageBlocksList(busy, selected, add),
            if (selected != null)
              PlanBlockOverview(
                key: ValueKey(selected.internalId),
                week: selected,
                advanced: advanced,
                moving: widget.scheduleType.isMoving,
                onChanged: (updated) =>
                    _replace([..._weeks]..[_index] = updated),
              ),
          ],
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _mode = EditorDraftSession(
      scope: 'plan-mode:${widget.workoutPlanId}',
      context: context,
    );
    _resetFromWidget();
    if (widget.header != null && widget.creation == null) {
      _mode.read().then((value) {
        if (mounted && value == 'advanced') setState(() => _advanced = true);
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
    _baselineFingerprint = _buildEditorFingerprint(_weeks);
    _baselineSeed = _seedFromWidget();
    _dataVersion++;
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
