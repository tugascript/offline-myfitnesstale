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
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../../../data/repositories/workouts/inputs/complex_set_exercise_input.dart';
import '../../../../../data/repositories/workouts/inputs/complex_set_input.dart';
import '../../../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../view_models/states/workout_state.dart';
import '../../../view_models/workout_cubit.dart';
import '../editors/exercise_target_editor_data.dart';
import '../editors/set_exercise_search_modal.dart';
import '../editors/workout_editor_workspace.dart';
import '../editors/workout_summary_formatters.dart';
import './advanced_set_editor.dart';
import './clone_exercise_mapping_modal.dart';
import './complex_set_editor_data.dart';
import './complex_set_editor_rules.dart';

enum _CloneSelectionMode { sameExercises, differentExercises }

class AdvancedEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final Map<String, Object?>? savedMetadata;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget header;
  final bool editingHeader;
  final bool autoResume;
  final String? draftScope;
  final bool startsDirty;
  final bool skipResume;
  final VoidCallback? onDraftDiscarded;
  final int workoutId;
  final List<WorkoutSetDto> initialSets;
  final List<ComplexSetEditorData>? initialEditorSets;
  final Units units;

  const AdvancedEditor({
    super.key,
    this.creation,
    this.savedMetadata,
    this.restoreMetadata,
    required this.header,
    this.editingHeader = false,
    this.autoResume = false,
    this.draftScope,
    this.startsDirty = false,
    this.skipResume = false,
    this.onDraftDiscarded,
    this.revision = 0,
    required this.workoutId,
    required this.initialSets,
    this.initialEditorSets,
    this.units = Units.metric,
  });

  @override
  State<AdvancedEditor> createState() => _AdvancedEditorState();
}

class _AdvancedEditorState extends State<AdvancedEditor>
    with EditorRowsHost<AdvancedEditor, ComplexSetEditorData> {
  final _workspaceController = EditorWorkspaceController();
  final _undoSnackBar = EditorUndoSnackBarController();
  late final _rows = EditorRowsController<ComplexSetEditorData>(
    isInvalid: _isGroupInvalid,
    idOf: (group) => group.internalId,
  );
  bool _isCompleting = false;
  bool _isBatchMutating = false;
  bool _selectionMode = false;
  final Set<int> _selectedIds = {};

  @override
  EditorRowsController<ComplexSetEditorData> get rows => _rows;

  @override
  void didUpdateWidget(covariant AdvancedEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.editingHeader && widget.editingHeader) {
      _undoSnackBar.dismiss();
      _exitSelectionMode();
    }
  }

  @override
  void dispose() {
    _undoSnackBar.dispose();
    _rows.dispose();
    super.dispose();
  }

  bool _canMutateAfterAwait() =>
      mounted &&
      !_isCompleting &&
      !widget.editingHeader &&
      !context.read<WorkoutCubit>().state.isLoading;

  void _toggleSelectionMode() {
    if (_isBatchMutating) return;
    _undoSnackBar.dismiss();
    setState(() {
      _selectionMode = !_selectionMode;
      if (!_selectionMode) {
        _selectedIds.clear();
      }
    });
  }

  void _exitSelectionMode() {
    if (!_selectionMode && _selectedIds.isEmpty) return;
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleRowSelected(int internalId) {
    setState(() {
      if (!_selectedIds.remove(internalId)) {
        _selectedIds.add(internalId);
      }
    });
  }

  void _toggleSelectAll() {
    if (_isBatchMutating || _rows.isEmpty) return;
    final allIds = {for (final row in _rows.rows) row.value.internalId};
    final allSelected =
        allIds.isNotEmpty && allIds.every(_selectedIds.contains);
    setState(() {
      if (allSelected) {
        _selectedIds.clear();
      } else {
        _selectedIds
          ..clear()
          ..addAll(allIds);
      }
    });
  }

  List<int> _selectedIndicesInOrder() {
    final result = <int>[];
    for (int i = 0; i < _rows.rows.length; i++) {
      if (_selectedIds.contains(_rows.rows[i].value.internalId)) {
        result.add(i);
      }
    }
    return result;
  }

  void _insertGroupsAfter(int insertAt, List<ComplexSetEditorData> groups) {
    var cursor = insertAt;
    mutateRows(() {
      for (final group in groups) {
        _rows.insertData(cursor++, group);
      }
      _normalizeSetPositions(_rows.values);
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _cloneSelected() async {
    if (_isBatchMutating || _isCompleting || widget.editingHeader) return;
    final indices = _selectedIndicesInOrder();
    if (indices.isEmpty || context.read<WorkoutCubit>().state.isLoading) {
      return;
    }
    setState(() => _isBatchMutating = true);
    _undoSnackBar.dismiss();
    try {
      final templates = [for (final i in indices) _rows.values[i].copy()];
      final anchorRow = _rows.rows[indices.last];
      final canMapDifferent = canCloneToDifferentExercises(templates);
      final groupLabel = templates.length == 1
          ? '1 group'
          : '${templates.length} groups';

      final mode = await showEditorChoiceModal<_CloneSelectionMode>(
        context,
        title: 'Clone $groupLabel',
        icon: Icons.copy_all,
        options: [
          const EditorChoiceOption(
            label: 'Same exercise(s)',
            subtitle: 'Keep current exercises and targets',
            value: _CloneSelectionMode.sameExercises,
            leading: Icon(Icons.copy),
          ),
          EditorChoiceOption(
            label: 'Different exercise(s)',
            subtitle: canMapDifferent
                ? 'Pick replacement exercises for the cloned copy'
                : 'Assign exercises to all selected groups first',
            value: _CloneSelectionMode.differentExercises,
            leading: const Icon(Icons.swap_horiz),
            enabled: canMapDifferent,
          ),
        ],
      );
      if (!mounted || !_canMutateAfterAwait() || mode == null) return;

      List<ComplexSetEditorData>? cloned;
      switch (mode) {
        case _CloneSelectionMode.sameExercises:
          cloned = cloneGroupsWithSameExercises(templates);
        case _CloneSelectionMode.differentExercises:
          final sources = extractCloneSourceExercises(templates);
          if (sources.isEmpty) return;
          final isLoading = context.read<WorkoutCubit>().state.isLoading;
          if (sources.length == 1) {
            final chosen = await showAppModal<List<ExerciseDto>>(
              context: context,
              builder: (dialogContext) => SetExerciseSearchModal(
                isLoading: isLoading || _isCompleting,
                capacity: 20,
                title: 'Clone to exercises',
                confirmLabel: 'Clone selected',
                onSelected: (exercises) =>
                    Navigator.of(dialogContext).pop(exercises),
                onExerciseSelected: (exercise) =>
                    Navigator.of(dialogContext).pop([exercise]),
              ),
            );
            if (!mounted ||
                !_canMutateAfterAwait() ||
                chosen == null ||
                chosen.isEmpty) {
              return;
            }
            cloned = cloneGroupsForExercises(
              templateGroups: templates,
              exercises: chosen,
            );
          } else {
            final replacements = await showAppModal<Map<int, ExerciseDto>>(
              context: context,
              builder: (_) => CloneExerciseMappingModal(
                sources: sources,
                isLoading: isLoading || _isCompleting,
              ),
            );
            if (!mounted ||
                !_canMutateAfterAwait() ||
                replacements == null ||
                replacements.isEmpty) {
              return;
            }
            cloned = cloneGroupsWithExerciseMapping(
              templateGroups: templates,
              replacementsBySourceId: replacements,
            );
          }
      }

      if (cloned.isEmpty) return;
      final anchorIdx = _rows.rows.indexOf(anchorRow);
      _insertGroupsAfter(anchorIdx >= 0 ? anchorIdx + 1 : _rows.length, cloned);
    } finally {
      if (mounted) {
        setState(() => _isBatchMutating = false);
      } else {
        _isBatchMutating = false;
      }
    }
  }

  Future<void> _deleteSelected() async {
    if (_isBatchMutating || _isCompleting || widget.editingHeader) return;
    final indices = _selectedIndicesInOrder();
    if (indices.isEmpty || context.read<WorkoutCubit>().state.isLoading) {
      return;
    }
    setState(() => _isBatchMutating = true);
    _undoSnackBar.dismiss();
    try {
      final selectedIdSet = Set<int>.of(_selectedIds);
      final count = indices.length;
      final confirmed = await confirmEditorItemDelete(
        context,
        title: count == 1 ? 'Delete set group?' : 'Delete $count set groups?',
        content: count == 1
            ? 'Remove this set group from the workout?'
            : 'Remove these $count set groups from the workout?',
      );
      if (!mounted || !_canMutateAfterAwait() || !confirmed) return;

      final removedEntries = <({int oldIndex, ComplexSetEditorData data})>[];
      final remaining = <EditorRowNotifier<ComplexSetEditorData>>[];
      final liveRows = _rows.rows;
      for (int i = 0; i < liveRows.length; i++) {
        final row = liveRows[i];
        if (selectedIdSet.contains(row.value.internalId)) {
          removedEntries.add((oldIndex: i, data: row.value.copy()));
        } else {
          remaining.add(row);
        }
      }
      if (removedEntries.isEmpty) return;

      mutateRows(() {
        _rows.replaceRows(remaining);
        _normalizeSetPositions(_rows.values);
        _selectionMode = false;
        _selectedIds.clear();
      });

      final removedCount = removedEntries.length;
      _undoSnackBar.show(
        context,
        message: removedCount == 1
            ? 'Set group removed'
            : '$removedCount set groups removed',
        onUndo: () {
          if (!mounted ||
              _isCompleting ||
              _isBatchMutating ||
              widget.editingHeader ||
              context.read<WorkoutCubit>().state.isLoading) {
            return;
          }
          final liveInternalIds = {for (final g in _rows.values) g.internalId};
          final liveDbIds = {
            for (final g in _rows.values)
              if (g.id != null) g.id!,
          };
          final toRestore =
              removedEntries
                  .where(
                    (entry) =>
                        !liveInternalIds.contains(entry.data.internalId) &&
                        (entry.data.id == null ||
                            !liveDbIds.contains(entry.data.id!)),
                  )
                  .toList()
                ..sort((a, b) => a.oldIndex.compareTo(b.oldIndex));
          if (toRestore.isEmpty) return;
          mutateRows(() {
            for (final entry in toRestore) {
              final insertAt = entry.oldIndex.clamp(0, _rows.length);
              _rows.insertData(insertAt, entry.data.copy());
            }
            _normalizeSetPositions(_rows.values);
          });
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isBatchMutating = false);
      } else {
        _isBatchMutating = false;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _rows.replaceAll(
      widget.initialEditorSets != null
          ? widget.initialEditorSets!.map((set) => set.copy()).toList()
          : _mapSets(widget.initialSets),
    );
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.strength,
    );
  }

  List<ComplexSetEditorData> _mapSets(List<WorkoutSetDto> sets) {
    return sets.map((set) {
      return ComplexSetEditorData(
        id: set.id,
        position: set.position,
        setType: set.setType,
        minSets: set.minSets,
        maxSets: set.maxSets,
        recommendedRestSecs: set.recommendedRestSecs,
        maxRestSecs: set.maxRestSecs,
        exercises: (set.exercises ?? []).map((exercise) {
          final mainTargets = extractMainExerciseTargets(
            exercise.targets,
            exercise.exerciseId,
          );
          return ComplexSetExerciseEditorData(
            id: exercise.id,
            position: exercise.position,
            minReps: exercise.minReps,
            maxReps: exercise.maxReps,
            toMaxReps: exercise.toMaxReps,
            difficulty: exercise.difficulty,
            exerciseId: exercise.exerciseId,
            exerciseName: exercise.exercise?.name,
            exerciseMuscleGroup: exercise.exercise
                ?.getDetails<StrengthExerciseDetails>()
                ?.muscleGroup,
            alternativeExercises: (exercise.options ?? [])
                .map(
                  (option) => AlternativeExerciseData(
                    id: option.exerciseId,
                    name: option.exercise?.name ?? 'Unknown',
                  ),
                )
                .toSet(),
            targets: mainTargets,
            targetsModified: false,
          );
        }).toList(),
      );
    }).toList();
  }

  List<ComplexSetEditorData> _normalizeSetPositions(
    List<ComplexSetEditorData> sets,
  ) {
    for (int i = 0; i < sets.length; i++) {
      sets[i].position = i + 1;
      for (int j = 0; j < sets[i].exercises.length; j++) {
        sets[i].exercises[j].position = j + 1;
      }
    }
    return sets;
  }

  bool _isGroupInvalid(ComplexSetEditorData group) =>
      group.exercises.isEmpty ||
      group.exercises.any(
        (exercise) =>
            exercise.exerciseId == null ||
            exercise.targets.any((target) => target.targetReps <= 0),
      );

  Future<bool> _onComplete() async {
    await _rows.revealFirstInvalid();
    if (!mounted) return false;
    if (widget.workoutId == 0 && _rows.isEmpty) {
      AppSnackBar.showError(context, 'Add an exercise before saving.');
      return false;
    }
    if (_isCompleting) return false;

    final values = _rows.values;
    if (values.isEmpty) {
      AppSnackBar.showError(context, 'Add at least one set before completing.');
      return false;
    }

    if (values.any((set) => set.exercises.isEmpty)) {
      AppSnackBar.showError(
        context,
        'All sets must include at least one exercise.',
      );
      return false;
    }

    if (values.any(
      (set) => set.exercises.any((exercise) => exercise.exerciseId == null),
    )) {
      AppSnackBar.showError(
        context,
        'Select a primary exercise for all set exercises.',
      );
      return false;
    }

    if (values.any(
      (set) => set.exercises.any(
        (exercise) => exercise.targets.any((target) => target.targetReps <= 0),
      ),
    )) {
      AppSnackBar.showError(context, 'Target reps must be greater than 0.');
      return false;
    }

    setState(() => _isCompleting = true);

    final normalizedSets = _normalizeSetPositions(values);
    for (final set in normalizedSets) {
      syncSharedExercise(set);
    }

    final workoutCubit = context.read<WorkoutCubit>();
    final success = await workoutCubit.batchUpsertComplexWorkoutSets(
      creation: widget.creation,
      workoutId: widget.workoutId,
      sets: normalizedSets.map((set) {
        return ComplexSetInput(
          id: set.id,
          setType: set.setType,
          position: set.position,
          minSets: set.minSets,
          maxSets: set.maxSets,
          recommendedRestSecs: set.recommendedRestSecs,
          maxRestSecs: set.maxRestSecs,
          exercises: set.exercises.map((exercise) {
            return ComplexSetExerciseInput(
              id: exercise.id,
              position: exercise.position,
              exerciseId: exercise.exerciseId!,
              minReps: exercise.minReps,
              maxReps: exercise.maxReps,
              toMaxReps: exercise.toMaxReps,
              difficulty: exercise.difficulty,
              alternativeExerciseIds: exercise.alternativeExercises
                  .map((option) => option.id)
                  .toSet(),
              targets: buildTargetsInput(
                targetsModified: exercise.targetsModified,
                mainTargets: exercise.targets,
                maxAllowedSets: effectiveMaxSets(set.minSets, set.maxSets),
              ),
              replacePrimaryTargetsOnly: exercise.targetsModified,
            );
          }).toList(),
        );
      }).toList(),
    );

    if (!mounted) return false;
    if (!success && widget.workoutId == 0) {
      AppSnackBar.showError(
        context,
        workoutCubit.state.error?.description ?? 'Could not save workout.',
      );
    }
    setState(() => _isCompleting = false);
    return success;
  }

  String _setTypeSubtitle(WorkoutSetType type) => switch (type) {
    WorkoutSetType.standard => 'Single exercise with straight sets',
    WorkoutSetType.drop => 'Reduce weight across consecutive drops',
    WorkoutSetType.superSet => 'Pair 2–3 exercises back to back',
    WorkoutSetType.giant => '4–6 exercises performed in sequence',
    WorkoutSetType.pyramid => 'Step reps and load up or down',
    WorkoutSetType.circuit => 'Up to 10 exercises in a timed/rep loop',
  };

  Future<ComplexSetEditorData?> _openGroupEditor({
    required ComplexSetEditorData initial,
    required bool isNew,
    required bool isLoading,
  }) async {
    var pageInitial = initial;
    var initialDirty = false;

    if (initial.setType == WorkoutSetType.standard) {
      ComplexSetEditorData? promoted;
      final sheetResult = await openEditorForm<ComplexSetEditorData>(
        context,
        title: EnumDisplayNames.getSetTypeDisplayName(initial.setType),
        initialValue: initial,
        style: EditorFormStyle.sheet,
        isNew: isNew,
        guardSheetDismiss: true,
        workspaceBridge: _workspaceController.bridge,
        builder: (sheetContext, draft, replace) => AdvancedSetEditor(
          setData: draft,
          units: widget.units,
          isLoading: isLoading,
          wrapInCard: false,
          onChanged: replace,
          onPromoteToPage: (nextSet) {
            if (promoted != null ||
                !sheetContext.mounted ||
                ModalRoute.of(sheetContext)?.isCurrent != true) {
              return;
            }
            promoted = nextSet;
            Navigator.of(sheetContext).pop();
          },
        ),
      );
      if (promoted == null) return sheetResult;
      if (!mounted) return null;
      pageInitial = promoted!;
      initialDirty = true;
    }

    return openEditorForm<ComplexSetEditorData>(
      context,
      title: EnumDisplayNames.getSetTypeDisplayName(pageInitial.setType),
      initialValue: pageInitial,
      style: EditorFormStyle.page,
      isNew: isNew,
      initialDirty: initialDirty,
      workspaceBridge: _workspaceController.bridge,
      builder: (_, draft, replace) => AdvancedSetEditor(
        setData: draft,
        units: widget.units,
        isLoading: isLoading,
        wrapInCard: true,
        onChanged: replace,
      ),
    );
  }

  Future<void> _addGroup() async {
    _undoSnackBar.dismiss();
    final type = await showEditorChoiceModal<WorkoutSetType>(
      context,
      title: 'Add group',
      icon: Icons.add_box_outlined,
      options: [
        for (final type in WorkoutSetType.values)
          EditorChoiceOption(
            label: EnumDisplayNames.getSetTypeDisplayName(type),
            value: type,
            leading: SetTypeBadge(setType: type),
            subtitle: _setTypeSubtitle(type),
            showLabel: false,
          ),
      ],
    );
    if (!mounted || type == null) return;

    final lastSet = _rows.lastOrNull;
    final initial = ComplexSetEditorData(
      id: null,
      setType: type,
      position: _rows.length + 1,
      minSets: lastSet?.minSets ?? 3,
      maxSets: lastSet?.maxSets,
      recommendedRestSecs: lastSet?.recommendedRestSecs ?? 90,
      maxRestSecs: lastSet?.maxRestSecs,
      exercises: [],
    );

    final result = await _openGroupEditor(
      initial: initial,
      isNew: true,
      isLoading: false,
    );
    if (mounted && result != null) {
      mutateRows(() => _rows.add(result));
    }
  }

  String _formatGroupSummary(ComplexSetEditorData setData) {
    final setsText = formatSetCountRange(setData.minSets, setData.maxSets);
    final restText = formatRestDurationRange(
      setData.recommendedRestSecs,
      setData.maxRestSecs,
    );
    final exercisesText = setData.exercises.isEmpty
        ? '\nChoose exercise'
        : setData.exercises.map((exercise) {
            final repsText = formatRepCountRange(
              exercise.minReps,
              exercise.maxReps,
              toMaxReps: exercise.toMaxReps,
            );
            return '\n${exercise.exerciseName ?? "Choose exercise"} · $repsText${formatDraftTargets(exercise.targets, widget.units)}';
          }).join();
    return '$setsText · $restText$exercisesText';
  }

  Widget _buildSelectionBottomBar(BuildContext context, bool disabled) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final indices = _selectedIndicesInOrder();
    final isBarDisabled = disabled || _isBatchMutating;
    final canAct = !isBarDisabled && indices.isNotEmpty;
    final allSelected = _rows.isNotEmpty && indices.length == _rows.length;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: sizes.viewPadding,
        vertical: sizes.halfPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.halfSpacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              Text(
                '${indices.length} selected',
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              AppTextButton(
                key: const ValueKey('advanced-editor-select-all'),
                label: allSelected ? 'Deselect all' : 'Select all',
                isDense: true,
                onPressed: (isBarDisabled || _rows.isEmpty)
                    ? null
                    : _toggleSelectAll,
              ),
              AppTextButton(
                label: 'Cancel',
                isDense: true,
                onPressed: isBarDisabled ? null : _exitSelectionMode,
              ),
            ],
          ),
          SizedBox(height: sizes.quarterSpacing),
          AppButtonRow(
            children: [
              AppElevatedButton(
                key: const ValueKey('advanced-editor-clone-selected'),
                label: 'Clone',
                icon: Icons.copy_all,
                isDense: true,
                onPressed: canAct ? _cloneSelected : null,
              ),
              AppOutlinedButton(
                key: const ValueKey('advanced-editor-delete-selected'),
                label: 'Delete',
                icon: Icons.delete_outline,
                isDense: true,
                isDestructive: true,
                onPressed: canAct ? _deleteSelected : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGroupsList(bool isBusy) {
    final colors = context.appColors;

    return AppDynamicListInput<EditorRowNotifier<ComplexSetEditorData>>(
      filled: true,
      asSliver: true,
      cardWrapped: true,
      selectionMode: _selectionMode,
      isSelected: (row) => _selectedIds.contains(row.value.internalId),
      onToggleSelected: (row) => _toggleRowSelected(row.value.internalId),
      itemListenable: (row) => row,
      itemBorderColor: (row) {
        if (_rows.isRowInvalid(row.value)) return colors.danger;
        if (_selectionMode && _selectedIds.contains(row.value.internalId)) {
          return colors.primary;
        }
        return colors.borderSubtle;
      },
      itemAccentColor: (row) => _rows.isRowInvalid(row.value)
          ? colors.danger
          : (row.value.setType != WorkoutSetType.standard
                ? colors.primary
                : null),
      items: _rows.rows,
      isLoading: isBusy || _isBatchMutating,
      addLabel: 'Add Set',
      keyBuilder: (row) => ValueKey(row.value.id ?? row.value.internalId),
      onAdd: _addGroup,
      showAdd: false,
      duplicate: (row) => _rows.createRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) => confirmEditorItemDelete(
        context,
        title: 'Delete set group?',
        content: 'Remove this set group from the workout?',
      ),
      onDeleted: (oldIndex, removedRow) {
        final snapshot = removedRow.value.copy();
        if (_rows.isEmpty && _selectionMode) {
          setState(() {
            _selectionMode = false;
            _selectedIds.clear();
          });
        }
        _undoSnackBar.show(
          context,
          message: 'Set group removed',
          onUndo: () {
            if (!mounted ||
                _isCompleting ||
                _isBatchMutating ||
                widget.editingHeader ||
                context.read<WorkoutCubit>().state.isLoading ||
                _rows.values.any(
                  (g) =>
                      g.internalId == snapshot.internalId ||
                      (snapshot.id != null && g.id == snapshot.id),
                )) {
              return;
            }
            mutateRows(() {
              _rows.insertData(oldIndex, snapshot.copy());
              _normalizeSetPositions(_rows.values);
            });
          },
        );
      },
      onReorder: (_, _) => _undoSnackBar.dismiss(),
      onDuplicated: _undoSnackBar.dismiss,
      onChanged: (items) {
        for (int i = 0; i < items.length; i++) {
          final nextPosition = i + 1;
          if (items[i].value.position != nextPosition) {
            items[i].value.position = nextPosition;
          }
        }
        mutateRows(() {
          _rows.replaceRows(items);
          final liveIds = {for (final r in _rows.rows) r.value.internalId};
          _selectedIds.removeWhere((id) => !liveIds.contains(id));
          if (_rows.isEmpty && _selectionMode) {
            _selectionMode = false;
          }
        });
      },
      itemBuilder: (context, index, row) {
        final setData = row.value;
        final title = EnumDisplayNames.getSetTypeDisplayName(setData.setType);
        return EditorItem<ComplexSetEditorData>.action(
          key: _rows.keyIfFirstInvalid(setData),
          index: index + 1,
          showChevron: !_selectionMode,
          error: _rows.isRowInvalid(setData)
              ? 'Check exercise and targets'
              : null,
          title: title,
          summary: _formatGroupSummary(setData),
          onTap: (_) async {
            if (_selectionMode) {
              _toggleRowSelected(setData.internalId);
              return;
            }
            _undoSnackBar.dismiss();
            final updated = await _openGroupEditor(
              initial: setData.copy(),
              isNew: false,
              isLoading: isBusy,
            );
            if (updated != null && mounted) {
              _rows.updateRow(row, updated);
            }
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<WorkoutCubit, WorkoutState, bool>(
      selector: (state) => state.isLoading,
      builder: (_, isLoading) {
        final isBusy = isLoading || _isCompleting;

        return WorkoutEditorWorkspace(
          controller: _workspaceController,
          workoutId: widget.workoutId,
          draftScope: widget.draftScope,
          revision: widget.revision,
          creation: widget.creation,
          savedMetadata: widget.savedMetadata,
          header: widget.header,
          editingHeader: widget.editingHeader,
          autoResume: widget.autoResume,
          startsDirty: widget.startsDirty,
          skipResume: widget.skipResume,
          onDraftDiscarded: widget.onDraftDiscarded,
          restoreMetadata: widget.restoreMetadata,
          scrollController: _rows.scrollController,
          sectionTitle: 'Set Groups',
          itemCount: _rows.length,
          sectionTrailingBuilder: (ctx, disabled) => _rows.isEmpty
              ? const SizedBox.shrink()
              : AppTextButton(
                  key: const ValueKey('advanced-editor-select-toggle'),
                  label: _selectionMode ? 'Done' : 'Select',
                  isDense: true,
                  onPressed: (disabled || _isBatchMutating)
                      ? null
                      : _toggleSelectionMode,
                ),
          bottomBarBuilder: _selectionMode ? _buildSelectionBottomBar : null,
          onBackOverride: _selectionMode ? _exitSelectionMode : null,
          onBeforeSave: () {
            _undoSnackBar.dismiss();
            if (_selectionMode) {
              _exitSelectionMode();
            }
          },
          addLabel: 'Add group',
          onAdd: _addGroup,
          onSave: _onComplete,
          busy: isBusy,
          dataVersion: _rows.dataVersion,
          buildItems: () => _rows.values.map((set) => set.toDraft()).toList(),
          buildBaselineItems: widget.initialEditorSets != null
              ? () =>
                    _mapSets(widget.initialSets)
                        .map((set) => set.toDraft())
                        .toList()
              : null,
          onRestore: (data) {
            _undoSnackBar.dismiss();
            mutateRows(() {
              _rows.replaceAll(
                data.map(ComplexSetEditorData.fromDraft).toList(),
              );
              _selectionMode = false;
              _selectedIds.clear();
            });
          },
          sliver: _rows.isEmpty
              ? const SliverToBoxAdapter(
                  child: AppEmptyState(
                    icon: Icons.fitness_center,
                    title: 'No set groups yet',
                    subtitle:
                        'Tap "Add group" below to add your first set group.',
                  ),
                )
              : _buildGroupsList(isBusy),
        );
      },
    );
  }
}
