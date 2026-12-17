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
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/view_models/editor_draft_cubit.dart';
import '../../../../workouts/view_models/workout_cubit.dart';
import '../../../view_models/states/workout_plan_state.dart';
import '../../../view_models/workout_plan_cubit.dart';
import '../../workout_phase_badge.dart';
import '../workout_plan_draft_metadata.dart';
import './plan_block_overview.dart';
import './workout_plan_editor_data.dart';
import './workout_plan_editor_rules.dart';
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
  final bool advanced;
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
    this.advanced = false,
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
  late final _rows = EditorRowsController<WorkoutPlanWeekEditorData>(
    isInvalid: (week) => week.isIncompleteFor(widget.scheduleType.isMoving),
    idOf: (week) => week.internalId,
  );
  final Set<String> _advancedBlockIds = {};
  final _invalidKey = GlobalKey();
  final _scrollController = ScrollController();
  String? _baselineFingerprint;
  String _baselineSeed = '';
  bool _isSaving = false;

  late final String _resolvedDraftScope =
      widget.draftScope ??
      (widget.workoutPlanId == 0
          ? newUnpublishedPlanScope()
          : existingPlanScope(widget.workoutPlanId));

  bool _computeRequiresAdvanced() =>
      widget.scheduleType.isMoving || _advancedBlockIds.isNotEmpty;

  void _rebuildAdvancedBlockIds() {
    _advancedBlockIds.clear();
    for (final row in _rows.rows) {
      final week = row.value;
      if (week.requiresAdvanced) {
        _advancedBlockIds.add(week.internalId);
      }
    }
  }

  void _updateAdvancedBlockId(WorkoutPlanWeekEditorData week) {
    if (week.requiresAdvanced) {
      _advancedBlockIds.add(week.internalId);
    } else {
      _advancedBlockIds.remove(week.internalId);
    }
  }

  void _notifyMetaChanges({required bool hadWeeks}) {
    final hasWeeks = _rows.isNotEmpty;
    if (hadWeeks != hasWeeks) {
      widget.onHasWeeksChanged?.call(hasWeeks);
    }
    widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
  }

  @override
  void dispose() {
    _rows.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _replace(List<WorkoutPlanWeekEditorData> blocks) {
    final hadWeeks = _rows.isNotEmpty;
    int start = 1;
    final normalized = <WorkoutPlanWeekEditorData>[];
    for (final block in blocks) {
      final span = block.endWeek - block.startWeek;
      final end = start + span;
      normalized.add(
        block.startWeek == start && block.endWeek == end
            ? block
            : block.copyWith(startWeek: start, endWeek: end),
      );
      start = end + 1;
    }
    setState(() {
      _rows.replaceAll(normalized, bumpVersion: false);
      _rebuildAdvancedBlockIds();
    });
    _rows.bumpVersion();
    _notifyMetaChanges(hadWeeks: hadWeeks);
  }

  String get _resolvedBaselineFingerprint =>
      _baselineFingerprint ??= fingerprintOfPlanWeeks(
        widget.initialWeeks.map(WorkoutPlanWeekEditorData.fromDto),
      );

  Future<bool> _savePlan(bool advanced) async {
    await scrollToInvalidItem(
      _invalidKey,
      scrollController: _scrollController,
      invalidIndex: _rows.firstInvalidIndex,
      itemCount: _rows.length,
    );
    if (!mounted) return false;

    final currentWeeks = _rows.values;
    final issue = validatePlanWeeks(currentWeeks, widget.scheduleType);
    if (issue != null) {
      _showError(issue);
      return false;
    }

    final cubit = context.read<WorkoutPlanCubit>();
    if (fingerprintOfPlanWeeks(currentWeeks) == _resolvedBaselineFingerprint) {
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
      weeks: toPlanWeekBatchInputs(
        currentWeeks,
        scheduleType: widget.scheduleType,
        fillFixedRestDays: widget.header != null,
      ),
    );
    if (widget.workoutPlanId == 0) {
      final error = cubit.state.error;
      if (error == null) {
        final id = cubit.state.selectedWorkoutPlan?.id;
        if (id != null && mounted) {
          await EditorDraftCubit.withContext(
            context,
            (draftCubit) => draftCubit.writeScope(
              planModeScope(id),
              advanced ? 'advanced' : 'basic',
            ),
          );
        }
      } else {
        _showError(error.description);
      }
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
      title: initial.label,
      initialValue: initial,
      sheet: false,
      scrollable: false,
      rebuildOnChange: false,
      builder: (_, draft, replace) => PlanBlockOverview(
        week: draft,
        advanced: effectiveAdvanced,
        moving: widget.scheduleType.isMoving,
        asSliver: true,
        onChanged: replace,
      ),
    );
    if (!mounted || result == null) return;

    final hadWeeks = _rows.isNotEmpty;
    final span = result.endWeek - result.startWeek;
    final normalized =
        result.startWeek == start && result.endWeek == start + span
        ? result
        : result.copyWith(startWeek: start, endWeek: start + span);
    setState(() {
      _rows.add(normalized, bumpVersion: false);
      _updateAdvancedBlockId(normalized);
    });
    _rows.bumpVersion();
    _notifyMetaChanges(hadWeeks: hadWeeks);
  }

  void _commitBlock(
    EditorRowNotifier<WorkoutPlanWeekEditorData> row,
    WorkoutPlanWeekEditorData updated,
  ) {
    final oldWeek = row.value;
    final oldSpan = oldWeek.endWeek - oldWeek.startWeek;
    final newSpan = updated.endWeek - updated.startWeek;
    if (oldSpan == newSpan) {
      _rows.updateRow(row, updated);
    } else {
      final allRows = _rows.rows;
      final rowIndex = allRows.indexOf(row);
      if (rowIndex != -1) {
        _rows.updateRow(row, updated, bumpVersion: false);
        int start = updated.endWeek + 1;
        for (int i = rowIndex + 1; i < allRows.length; i++) {
          final nextRow = allRows[i];
          final current = nextRow.value;
          final span = current.endWeek - current.startWeek;
          final end = start + span;
          if (current.startWeek != start || current.endWeek != end) {
            nextRow.update(current.copyWith(startWeek: start, endWeek: end));
          }
          start = end + 1;
        }
        _rows.bumpVersion();
      }
    }
    _updateAdvancedBlockId(updated);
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
        int start = 1;
        for (final row in items) {
          final current = row.value;
          final span = current.endWeek - current.startWeek;
          final end = start + span;
          if (current.startWeek != start || current.endWeek != end) {
            row.update(current.copyWith(startWeek: start, endWeek: end));
          }
          start = end + 1;
        }
        setState(() {
          _rows.replaceRows(items, bumpVersion: false);
          _rebuildAdvancedBlockIds();
        });
        _rows.bumpVersion();
        _notifyMetaChanges(hadWeeks: hadWeeks);
      },
      itemBuilder: (context, index, row) {
        final week = row.value;
        return EditorItem<WorkoutPlanWeekEditorData>(
          key: _rows.isFirstInvalid(week) ? _invalidKey : null,
          index: index + 1,
          title: week.label,
          trailingBadge: week.phase != null
              ? WorkoutPhaseBadge(phase: week.phase)
              : null,
          error: _rows.isRowInvalid(week) ? week.errorMessage : null,
          summary: week.summary(isMoving: widget.scheduleType.isMoving),
          sheet: false,
          scrollable: false,
          rebuildOnChange: false,
          copy: () => week.copy(),
          form: (_, draft, replace) => PlanBlockOverview(
            week: draft,
            advanced: effectiveAdvanced,
            moving: widget.scheduleType.isMoving,
            asSliver: true,
            onChanged: replace,
          ),
          commit: (updated) => _commitBlock(row, updated),
        );
      },
    );
  }

  Widget _overview(WorkoutPlanState state) {
    final effectiveAdvanced = widget.advanced || _computeRequiresAdvanced();
    final busy = state.isLoading || _isSaving;
    final details = widget.creation;

    return EditorWorkspace(
      editingHeader: widget.editingHeader,
      autoResume: widget.autoResume,
      isUnpublished: widget.workoutPlanId == 0,
      revision: widget.currentVersion.toString(),
      metadata: planInputToDraftMetadata(
        details,
        advanced: widget.workoutPlanId == 0 ? effectiveAdvanced : null,
      ),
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
      dataVersion: _rows.dataVersion,
      buildItems: () => [for (final row in _rows.rows) row.value.toDraft()],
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
    } else if (oldWidget.scheduleType != widget.scheduleType &&
        widget.header != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
        }
      });
    }
  }

  String _seedFromWidget() {
    return '${widget.workoutPlanId}:${widget.currentVersion}:${widget.scheduleType.value}';
  }

  void _resetFromWidget() {
    final initial = widget.initialWeeks
        .map(WorkoutPlanWeekEditorData.fromDto)
        .toList();
    _rows.replaceAll(initial, bumpVersion: false);
    _rebuildAdvancedBlockIds();
    _baselineFingerprint = null;
    _baselineSeed = _seedFromWidget();
    _rows.bumpVersion();
  }

  void _showError(String message) {
    if (!mounted) return;
    AppSnackBar.showError(context, message);
  }

  void _exitLegacyEditor(BuildContext context) {
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go('/workout-plans/${widget.workoutPlanId}');
  }

  Widget _buildLegacyInlineEditor(
    BuildContext context,
    WorkoutPlanState state,
  ) {
    final sizes = context.appSizes;
    final weeks = _rows.values;
    final isBusy = state.isLoading || _isSaving;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDynamicListInput<WorkoutPlanWeekEditorData>(
          filled: true,
          stackControlsOnCompact: true,
          items: weeks,
          isLoading: isBusy,
          addLabel: 'Add Week Block',
          keyBuilder: (item) => ValueKey(item.internalId),
          onAdd: () {
            final previous = weeks.lastOrNull;
            final start = previous != null ? previous.endWeek + 1 : 1;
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
              _rows.add(created, bumpVersion: false);
            });
          },
          onChanged: (items) {
            final reorderedWeeks = <WorkoutPlanWeekEditorData>[];
            int currentStart = 1;
            for (final week in items) {
              final span = week.endWeek - week.startWeek;
              reorderedWeeks.add(
                week.copyWith(
                  startWeek: currentStart,
                  endWeek: currentStart + span,
                ),
              );
              currentStart += span + 1;
            }
            setState(() {
              _rows.replaceAll(reorderedWeeks, bumpVersion: false);
            });
          },
          itemBuilder: (context, index, week) {
            return WorkoutPlanWeekEditor(
              isLoading: isBusy,
              index: index,
              scheduleType: widget.scheduleType,
              week: week,
              onChanged: (updatedWeek) {
                final updatedWeeks = List<WorkoutPlanWeekEditorData>.from(
                  weeks,
                );
                updatedWeeks[index] = updatedWeek;
                int currentStart = updatedWeek.endWeek + 1;
                for (int i = index + 1; i < updatedWeeks.length; i++) {
                  final nextWeek = updatedWeeks[i];
                  final span = nextWeek.endWeek - nextWeek.startWeek;
                  updatedWeeks[i] = nextWeek.copyWith(
                    startWeek: currentStart,
                    endWeek: currentStart + span,
                  );
                  currentStart += span + 1;
                }
                setState(() {
                  _rows.replaceAll(updatedWeeks, bumpVersion: false);
                });
              },
            );
          },
        ),
        SizedBox(height: sizes.halfSpacing),
        AppSaveButtons(
          isLoading: isBusy,
          onCancel: () {
            if (!isBusy) _exitLegacyEditor(context);
          },
          onSave: () async {
            if (isBusy) return;
            final currentWeeks = _rows.values;
            final validationError = validatePlanWeeks(
              currentWeeks,
              widget.scheduleType,
            );
            if (validationError != null) {
              _showError(validationError);
              return;
            }
            if (fingerprintOfPlanWeeks(currentWeeks) ==
                _resolvedBaselineFingerprint) {
              _exitLegacyEditor(context);
              return;
            }
            setState(() => _isSaving = true);
            await context
                .read<WorkoutPlanCubit>()
                .createWorkoutPlanVersionWithWeeks(
                  workoutPlanId: widget.workoutPlanId,
                  weeks: toPlanWeekBatchInputs(
                    currentWeeks,
                    scheduleType: widget.scheduleType,
                    fillFixedRestDays: widget.header != null,
                  ),
                );
            if (!context.mounted) return;
            if (context.read<WorkoutPlanCubit>().state.error != null) {
              setState(() => _isSaving = false);
              return;
            }
            _exitLegacyEditor(context);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WorkoutPlanCubit, WorkoutPlanState>(
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.error != current.error,
      listenWhen: (previous, current) =>
          previous.selectedWorkoutPlan != current.selectedWorkoutPlan ||
          previous.isLoading != current.isLoading,
      builder: (context, state) => widget.header != null
          ? _overview(state)
          : _buildLegacyInlineEditor(context, state),
      listener: (context, state) {
        if (widget.header != null || state.isLoading) return;
        if (state.error != null) {
          _showError(state.error!.description);
        }
      },
    );
  }
}
