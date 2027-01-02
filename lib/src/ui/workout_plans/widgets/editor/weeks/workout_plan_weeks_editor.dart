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
import 'package:logging/logging.dart';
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

class WorkoutPlanWeeksEditor extends StatefulWidget {
  final WorkoutPlanInput? creation;
  final Map<String, Object?>? savedMetadata;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final Widget header;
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
    this.savedMetadata,
    this.restoreMetadata,
    required this.header,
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

class _WorkoutPlanWeeksEditorState extends State<WorkoutPlanWeeksEditor>
    with EditorRowsHost<WorkoutPlanWeeksEditor, WorkoutPlanWeekEditorData> {
  static final Logger _logger = Logger('WorkoutPlanWeeksEditor');
  final _workspaceController = EditorWorkspaceController();
  final _undoSnackBar = EditorUndoSnackBarController();
  late final _rows = EditorRowsController<WorkoutPlanWeekEditorData>(
    isInvalid: (week) => week.isIncompleteFor(widget.scheduleType.isMoving),
    idOf: (week) => week.internalId,
  );
  String? _baselineFingerprint;
  bool _isSaving = false;

  @override
  EditorRowsController<WorkoutPlanWeekEditorData> get rows => _rows;

  late final String _resolvedDraftScope =
      widget.draftScope ??
      (widget.workoutPlanId == 0
          ? newUnpublishedPlanScope()
          : existingPlanScope(widget.workoutPlanId));

  bool _computeRequiresAdvanced() =>
      widget.scheduleType.isMoving ||
      _rows.rows.any((row) => row.value.requiresAdvanced);

  void _notifyMetaChanges({required bool hadWeeks}) {
    final hasWeeks = _rows.isNotEmpty;
    if (hadWeeks != hasWeeks) {
      widget.onHasWeeksChanged?.call(hasWeeks);
    }
    widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
  }

  @override
  void dispose() {
    _undoSnackBar.dispose();
    _rows.dispose();
    super.dispose();
  }

  void _renumberFrom(int index) {
    var start = index == 0 ? 1 : _rows.rows[index - 1].value.endWeek + 1;
    for (final row in _rows.rows.skip(index)) {
      final current = row.value;
      final end = start + (current.endWeek - current.startWeek);
      if (current.startWeek != start || current.endWeek != end) {
        row.update(current.copyWith(startWeek: start, endWeek: end));
      }
      start = end + 1;
    }
  }

  void _replace(List<WorkoutPlanWeekEditorData> blocks) {
    final hadWeeks = _rows.isNotEmpty;
    mutateRows(() {
      _rows.replaceAll(blocks);
      _renumberFrom(0);
    });
    _notifyMetaChanges(hadWeeks: hadWeeks);
  }

  String get _resolvedBaselineFingerprint =>
      _baselineFingerprint ??= fingerprintOfPlanWeeks(
        widget.initialWeeks.map(WorkoutPlanWeekEditorData.fromDto),
      );

  Future<bool> _savePlan(bool advanced) async {
    await _rows.revealFirstInvalid();
    if (!mounted) return false;

    final currentWeeks = _rows.values;
    final issue = validatePlanWeeks(currentWeeks, widget.scheduleType);
    if (issue != null) {
      _showError(issue);
      return false;
    }

    final cubit = context.read<WorkoutPlanCubit>();
    final currentFingerprint = fingerprintOfPlanWeeks(currentWeeks);
    if (currentFingerprint == _resolvedBaselineFingerprint) {
      if (widget.creation == null) return true;
      if (widget.workoutPlanId != 0) {
        await cubit.updateWorkoutPlan(widget.workoutPlanId, widget.creation!);
        return cubit.state.error == null;
      }
    }

    setState(() => _isSaving = true);
    final success = await cubit.createWorkoutPlanVersionWithWeeks(
      creation: widget.creation,
      workoutPlanId: widget.workoutPlanId,
      weeks: toPlanWeekBatchInputs(
        currentWeeks,
        scheduleType: widget.scheduleType,
      ),
    );
    if (success) {
      _baselineFingerprint = currentFingerprint;
    }
    if (widget.workoutPlanId == 0) {
      if (success) {
        final id = cubit.state.selectedWorkoutPlan?.id;
        if (id != null && mounted) {
          final wroteMode = await EditorDraftCubit.withContext(
            context,
            (draftCubit) => draftCubit.writeScope(
              planModeScope(id),
              advanced ? 'advanced' : 'basic',
            ),
          );
          if (!wroteMode) {
            _logger.warning('Failed to persist plan mode scope for plan $id');
          }
        }
      } else {
        _showError(cubit.state.error?.description ?? 'Could not save plan.');
      }
    }
    if (mounted) {
      setState(() => _isSaving = false);
    }
    return success;
  }

  Future<void> _openAddBlock(bool effectiveAdvanced) async {
    _undoSnackBar.dismiss();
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
      style: EditorFormStyle.ownedPage,
      isNew: true,
      workspaceBridge: _workspaceController.bridge,
      stageForHome: _stageNewBlockForHome,
      builder: (_, draft, replace) => PlanBlockOverview(
        week: draft,
        advanced: effectiveAdvanced,
        moving: widget.scheduleType.isMoving,
        onChanged: replace,
      ),
    );
    if (!mounted || result == null) return;

    final hadWeeks = _rows.isNotEmpty;
    mutateRows(() {
      _rows.add(result);
      _renumberFrom(_rows.length - 1);
    });
    _notifyMetaChanges(hadWeeks: hadWeeks);
  }

  VoidCallback? _stageNewBlockForHome(WorkoutPlanWeekEditorData draft) {
    if (!mounted) return null;
    final previousRows = List<EditorRowNotifier<WorkoutPlanWeekEditorData>>.of(
      _rows.rows,
    );
    final hadWeeks = _rows.isNotEmpty;
    mutateRows(() {
      _rows.add(draft);
      _renumberFrom(_rows.length - 1);
    });
    _notifyMetaChanges(hadWeeks: hadWeeks);
    return () {
      if (!mounted) return;
      final nowHadWeeks = _rows.isNotEmpty;
      mutateRows(() {
        _rows.replaceRows(previousRows);
      });
      _notifyMetaChanges(hadWeeks: nowHadWeeks);
    };
  }

  VoidCallback? _stageBlockUpdateForHome(
    EditorRowNotifier<WorkoutPlanWeekEditorData> row,
    WorkoutPlanWeekEditorData updated,
  ) {
    if (!mounted) return null;
    final previous = [
      for (final existing in _rows.rows) (existing, existing.value),
    ];
    _commitBlock(row, updated);
    return () {
      if (!mounted) return;
      for (final (existing, value) in previous) {
        if (existing.value != value) {
          _rows.updateRow(existing, value, bumpVersion: false);
        }
      }
      _rows.bumpVersion();
      widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
    };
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
      final rowIndex = _rows.rows.indexOf(row);
      if (rowIndex != -1) {
        _rows.updateRow(row, updated, bumpVersion: false);
        _renumberFrom(rowIndex + 1);
        _rows.bumpVersion();
      }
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
      confirmDelete: (_) => confirmEditorItemDelete(
        context,
        title: 'Delete block?',
        content: 'Remove the block and all scheduled days?',
      ),
      onDeleted: (oldIndex, removedRow) {
        final snapshot = removedRow.value.copy();
        final capturedScheduleType = widget.scheduleType;
        _undoSnackBar.show(
          context,
          message: 'Block removed',
          onUndo: () {
            if (!mounted ||
                _isSaving ||
                widget.editingHeader ||
                !(_workspaceController.bridge?.isInteractive ?? true) ||
                context.read<WorkoutPlanCubit>().state.isLoading ||
                widget.scheduleType != capturedScheduleType ||
                _rows.values.any(
                  (w) =>
                      w.internalId == snapshot.internalId ||
                      (snapshot.id != null && w.id == snapshot.id),
                )) {
              return;
            }
            final hadWeeks = _rows.isNotEmpty;
            mutateRows(() {
              _rows.insertData(oldIndex, snapshot.copy());
              _renumberFrom(0);
            });
            _notifyMetaChanges(hadWeeks: hadWeeks);
          },
        );
      },
      onReorder: (_, _) => _undoSnackBar.dismiss(),
      onDuplicated: _undoSnackBar.dismiss,
      onChanged: (items) {
        final hadWeeks = _rows.isNotEmpty;
        mutateRows(() {
          _rows.replaceRows(items);
          _renumberFrom(0);
        });
        _notifyMetaChanges(hadWeeks: hadWeeks);
      },
      itemBuilder: (context, index, row) {
        final week = row.value;
        return EditorItem<WorkoutPlanWeekEditorData>.action(
          key: _rows.keyIfFirstInvalid(week),
          index: index + 1,
          title: week.label,
          trailingBadge: week.phase != null
              ? WorkoutPhaseBadge(phase: week.phase)
              : null,
          error: _rows.isRowInvalid(week) ? week.errorMessage : null,
          summary: week.summary(),
          onTap: (_) async {
            _undoSnackBar.dismiss();
            final updated = await openEditorForm<WorkoutPlanWeekEditorData>(
              context,
              title: week.label,
              initialValue: week.copy(),
              style: EditorFormStyle.ownedPage,
              workspaceBridge: _workspaceController.bridge,
              stageForHome: (draft) => _stageBlockUpdateForHome(row, draft),
              builder: (_, draft, replace) => PlanBlockOverview(
                week: draft,
                advanced: effectiveAdvanced,
                moving: widget.scheduleType.isMoving,
                onChanged: replace,
              ),
            );
            if (updated != null && mounted) {
              _commitBlock(row, updated);
            }
          },
        );
      },
    );
  }

  Widget _overview(bool isLoading) {
    final effectiveAdvanced = widget.advanced || _computeRequiresAdvanced();
    final busy = isLoading || _isSaving;
    final details = widget.creation;

    return EditorWorkspace(
      controller: _workspaceController,
      editingHeader: widget.editingHeader,
      onBeforeLeave: _undoSnackBar.dismiss,
      autoResume: widget.autoResume,
      isUnpublished: widget.workoutPlanId == 0,
      revision: widget.currentVersion.toString(),
      metadata: planInputToDraftMetadata(
        details,
        advanced: widget.workoutPlanId == 0 ? effectiveAdvanced : null,
      ),
      baselineMetadata: widget.savedMetadata,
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
      scrollController: _rows.scrollController,
      header: widget.header,
      dataVersion: _rows.dataVersion,
      buildItems: () => [for (final row in _rows.rows) row.value.toDraft()],
      restore: (rows) {
        _undoSnackBar.dismiss();
        _replace(rows.map(WorkoutPlanWeekEditorData.fromDraft).toList());
      },
      add: () => _openAddBlock(effectiveAdvanced),
      addLabel: 'Add block',
      busy: busy,
      onBeforeSave: _undoSnackBar.dismiss,
      save: () => _savePlan(effectiveAdvanced),
      sliver: _rows.isEmpty
          ? const SliverToBoxAdapter(
              child: AppEmptyState(
                icon: Icons.calendar_month,
                title: 'No week blocks yet',
                subtitle:
                    'Tap "Add block" below to start building your schedule.',
              ),
            )
          : _buildBlocksList(busy, effectiveAdvanced),
    );
  }

  @override
  void initState() {
    super.initState();
    _rows.replaceAll(
      widget.initialWeeks.map(WorkoutPlanWeekEditorData.fromDto).toList(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onHasWeeksChanged?.call(_rows.isNotEmpty);
      widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
    });
    context.read<WorkoutCubit>().getSelectionWorkouts(
      type: ExerciseType.strength,
    );
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanWeeksEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.editingHeader && widget.editingHeader) {
      _undoSnackBar.dismiss();
    }
    if (oldWidget.scheduleType != widget.scheduleType) {
      _undoSnackBar.dismiss();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onRequiresAdvancedChanged?.call(_computeRequiresAdvanced());
        }
      });
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    AppSnackBar.showError(context, message);
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<WorkoutPlanCubit, WorkoutPlanState, bool>(
      selector: (state) => state.isLoading,
      builder: (_, isLoading) => _overview(isLoading),
    );
  }
}
