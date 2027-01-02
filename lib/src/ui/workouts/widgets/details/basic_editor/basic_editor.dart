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

import '../../../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../../../data/repositories/workouts/inputs/standard_set_input.dart';
import '../../../../../data/repositories/workouts/inputs/workout_input.dart';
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
import './basic_set_editor.dart';
import './set_editor_data.dart';

class BasicEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final Map<String, Object?>? savedMetadata;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget header;
  final bool editingHeader;
  final bool autoResume;
  final String? draftScope;
  final bool startsDirty;
  final int workoutId;
  final List<WorkoutSetDto> initialSets;
  final Units units;
  final ValueChanged<List<SetEditorData>>? onDraftSetsChanged;

  const BasicEditor({
    super.key,
    this.creation,
    this.savedMetadata,
    this.restoreMetadata,
    required this.header,
    this.editingHeader = false,
    this.autoResume = false,
    this.draftScope,
    this.startsDirty = false,
    this.revision = 0,
    required this.workoutId,
    required this.initialSets,
    this.units = Units.metric,
    this.onDraftSetsChanged,
  });

  @override
  State<BasicEditor> createState() => _BasicEditorState();
}

class _BasicEditorState extends State<BasicEditor>
    with EditorRowsHost<BasicEditor, SetEditorData> {
  final _workspaceController = EditorWorkspaceController();
  final _undoSnackBar = EditorUndoSnackBarController();
  late final _rows = EditorRowsController<SetEditorData>(
    isInvalid: _isSetInvalid,
    idOf: (set) => set.internalId,
  );
  bool _isCompleting = false;

  @override
  EditorRowsController<SetEditorData> get rows => _rows;

  @override
  void didUpdateWidget(covariant BasicEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.editingHeader && widget.editingHeader) {
      _undoSnackBar.dismiss();
    }
  }

  @override
  void dispose() {
    _undoSnackBar.dispose();
    _rows.dispose();
    super.dispose();
  }

  SetEditorData _mapSetDto(WorkoutSetDto dto) {
    final exercise = dto.exercises?.firstOrNull;
    final mainTargets = extractMainExerciseTargets(
      exercise?.targets,
      exercise?.exerciseId,
    );
    return SetEditorData(
      id: dto.id,
      position: dto.position,
      minSets: dto.minSets,
      maxSets: dto.maxSets ?? 0,
      minReps: exercise?.minReps ?? 0,
      maxReps: exercise?.maxReps ?? 0,
      recommendedRestSecs: dto.recommendedRestSecs,
      maxRestSecs: dto.maxRestSecs ?? 0,
      toMaxReps: exercise?.toMaxReps ?? false,
      exerciseId: exercise?.exerciseId,
      exerciseName: exercise?.exercise?.name,
      exerciseMuscleGroup: exercise?.exercise
          ?.getDetails<StrengthExerciseDetails>()
          ?.muscleGroup,
      status: SetEditorDataStatus.created,
      setExerciseId: exercise?.id,
      targets: mainTargets,
      targetsModified: false,
    );
  }

  void _notifyDraftSetsChanged() {
    widget.onDraftSetsChanged?.call(_rows.values);
  }

  @override
  void initState() {
    super.initState();
    _rows.replaceAll(widget.initialSets.map(_mapSetDto).toList());
    if (_rows.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyDraftSetsChanged();
      });
    }
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.strength,
    );
  }

  Future<bool> _saveSets() async {
    final setsToSave = _rows.values;
    final workoutCubit = context.read<WorkoutCubit>();
    return workoutCubit.batchUpsertBasicWorkoutSets(
      creation: widget.creation,
      workoutId: widget.workoutId,
      sets: setsToSave.map((set) {
        return StandardSetInput(
          id: set.id,
          minSets: set.minSets,
          maxSets: set.maxSets,
          minReps: set.minReps,
          maxReps: set.maxReps,
          toMaxReps: set.toMaxReps,
          recommendedRestSecs: set.recommendedRestSecs,
          maxRestSecs: set.maxRestSecs,
          exerciseId: set.exerciseId!,
          setExerciseId: set.setExerciseId,
          targets: buildTargetsInput(
            targetsModified: set.targetsModified,
            mainTargets: set.targets,
            maxAllowedSets: effectiveMaxSets(set.minSets, set.maxSets),
          ),
        );
      }).toList(),
    );
  }

  bool _isSetInvalid(SetEditorData set) =>
      set.exerciseId == null ||
      set.targets.any((target) => target.targetReps <= 0);

  Future<bool> _onComplete() async {
    await _rows.revealFirstInvalid();
    if (!mounted) return false;
    if (widget.workoutId == 0 && _rows.isEmpty) {
      AppSnackBar.showError(context, 'Add an exercise before saving.');
      return false;
    }
    if (_isCompleting) return false;

    final values = _rows.values;
    if (values.any((set) => set.exerciseId == null)) {
      AppSnackBar.showError(
        context,
        'Select an exercise for all sets before completing.',
      );
      return false;
    }

    if (values.any(
      (set) => set.targets.any((target) => target.targetReps <= 0),
    )) {
      AppSnackBar.showError(context, 'Target reps must be greater than 0.');
      return false;
    }

    setState(() => _isCompleting = true);

    final workoutCubit = context.read<WorkoutCubit>();
    final success = await _saveSets();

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

  Future<void> _addSet(bool isLoading) async {
    _undoSnackBar.dismiss();
    final lastSet = _rows.lastOrNull;
    final item = SetEditorData(
      id: null,
      position: _rows.length + 1,
      minSets: lastSet?.minSets ?? 3,
      maxSets: lastSet?.maxSets ?? 0,
      minReps: lastSet?.minReps ?? 8,
      maxReps: lastSet == null ? 12 : lastSet.maxReps,
      recommendedRestSecs: lastSet?.recommendedRestSecs ?? 90,
      maxRestSecs: lastSet?.maxRestSecs ?? 0,
      toMaxReps: lastSet?.toMaxReps ?? false,
      exerciseName: null,
      exerciseId: null,
      status: SetEditorDataStatus.initial,
      setExerciseId: null,
    );
    await showAppModal<void>(
      context: context,
      builder: (dialogContext) => SetExerciseSearchModal(
        isLoading: isLoading,
        onExerciseSelected: (exercise) {
          if (!mounted || ModalRoute.of(dialogContext)?.isCurrent != true) {
            return;
          }
          mutateRows(() {
            item.exerciseId = exercise.id;
            item.exerciseName = exercise.name;
            item.exerciseMuscleGroup = exercise
                .getDetails<StrengthExerciseDetails>()
                ?.muscleGroup;
            item.status = SetEditorDataStatus.pending;
            _rows.add(item);
          });
          _notifyDraftSetsChanged();
          Navigator.of(dialogContext).pop();
        },
      ),
    );
  }

  Widget _buildSetForm(
    BuildContext formContext,
    SetEditorData item,
    VoidCallback Function(VoidCallback) wrapMutate,
    bool isLoading,
  ) {
    void mutate(VoidCallback apply) {
      wrapMutate(() {
        if (item.status != SetEditorDataStatus.pending) {
          item.status = SetEditorDataStatus.pending;
        }
        apply();
      })();
    }

    void mutateInt(String raw, ValueChanged<int> apply) {
      final parsed = int.tryParse(raw);
      if (parsed == null) return;
      mutate(() => apply(parsed));
    }

    return BasicSetEditor(
      setData: item,
      units: widget.units,
      isLoading: _isCompleting || isLoading,
      onExerciseChanged: (exercise) {
        mutate(() {
          if (item.exerciseId != null &&
              item.exerciseId != exercise.id &&
              item.targets.isNotEmpty) {
            item.targets = [];
            item.targetsModified = true;
          }
          item.exerciseId = exercise.id;
          item.exerciseName = exercise.name;
          item.exerciseMuscleGroup = exercise
              .getDetails<StrengthExerciseDetails>()
              ?.muscleGroup;
        });
      },
      onSetsChanged: (minSets, maxSets) async {
        final maxAllowed = effectiveMaxSets(minSets, maxSets);
        if (pruneTargetsToMaxSets(item.targets, maxAllowed).pruned) {
          final confirmed = await showAppConfirmationDialog(
            context: formContext,
            title: 'Reduce sets?',
            content:
                'Individual targets beyond the new set count will be removed.',
            confirmLabel: 'Reduce',
            isDestructive: true,
          );
          if (confirmed != true || !formContext.mounted) return;
        }
        mutate(() {
          item.minSets = minSets;
          item.maxSets = maxSets;
          final pruned = pruneTargetsToMaxSets(item.targets, maxAllowed);
          if (pruned.pruned) {
            item.targets = pruned.targets;
          }
        });
      },
      onTargetsChanged: (updatedTargets) {
        mutate(() {
          item.targets = updatedTargets;
          item.targetsModified = true;
        });
      },
      onRepsChanged: (minReps, maxReps, toMaxReps) {
        mutate(() {
          item.minReps = minReps;
          item.toMaxReps = toMaxReps;
          item.maxReps = toMaxReps ? 0 : (maxReps ?? 0);
        });
      },
      onMinRepsChanged: (raw) => mutateInt(raw, (n) => item.minReps = n),
      onMaxRepsChanged: (raw) => mutateInt(raw, (n) => item.maxReps = n),
      onRestChanged: (raw) =>
          mutateInt(raw, (n) => item.recommendedRestSecs = n),
      onMaxRestChanged: (raw) => mutateInt(raw, (n) => item.maxRestSecs = n),
      onToMaxRepsChanged: (value) =>
          mutate(() => item.toMaxReps = value ?? false),
    );
  }

  String _formatSetSummary(SetEditorData item) {
    final setsText = formatSetCountRange(item.minSets, item.maxSets);
    final repsText = formatRepCountRange(
      item.minReps,
      item.maxReps,
      toMaxReps: item.toMaxReps,
    );
    final restText = formatRestDurationRange(
      item.recommendedRestSecs,
      item.maxRestSecs,
    );
    return '$setsText × $repsText · $restText${formatDraftTargets(item.targets, widget.units)}';
  }

  Widget _buildSetsList(bool isLoading, bool isBusy) {
    final colors = context.appColors;

    return AppDynamicListInput<EditorRowNotifier<SetEditorData>>(
      filled: true,
      asSliver: true,
      cardWrapped: true,
      itemListenable: (row) => row,
      itemBorderColor: (row) =>
          _rows.isRowInvalid(row.value) ? colors.danger : colors.borderSubtle,
      itemAccentColor: (row) =>
          _rows.isRowInvalid(row.value) ? colors.danger : null,
      items: _rows.rows,
      isLoading: isBusy,
      addLabel: 'Add Set',
      onAdd: () => _addSet(isLoading),
      showAdd: false,
      duplicate: (row) => _rows.createRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) => confirmEditorItemDelete(
        context,
        title: 'Delete exercise?',
        content: 'Remove this exercise from the workout?',
      ),
      onDeleted: (oldIndex, removedRow) {
        _undoSnackBar.showRowsUndo<SetEditorData>(
          context,
          message: 'Exercise removed',
          removedEntries: [(oldIndex: oldIndex, data: removedRow.value.copy())],
          rows: _rows,
          dbIdOf: (set) => set.id,
          copy: (set) => set.copy(),
          canRestore: () =>
              mounted &&
              !_isCompleting &&
              !widget.editingHeader &&
              (_workspaceController.bridge?.isInteractive ?? true) &&
              !context.read<WorkoutCubit>().state.isLoading,
          mutateRows: mutateRows,
          onAfterRestore: _notifyDraftSetsChanged,
        );
      },
      onReorder: (_, _) => _undoSnackBar.dismiss(),
      onDuplicated: _undoSnackBar.dismiss,
      keyBuilder: (row) => ValueKey(row.value.id ?? row.value.internalId),
      itemBuilder: (context, index, row) {
        final item = row.value;
        void commit(SetEditorData updated) {
          _rows.updateRow(row, updated);
          _notifyDraftSetsChanged();
        }

        return EditorItem<SetEditorData>(
          key: _rows.keyIfFirstInvalid(item),
          index: index + 1,
          error: _rows.isRowInvalid(item) ? 'Check exercise and targets' : null,
          title: item.exerciseName ?? 'Choose exercise',
          summary: _formatSetSummary(item),
          style: EditorFormStyle.sheet,
          copy: () => item.copy(),
          form: (sheetContext, current, replace) => _buildSetForm(
            sheetContext,
            current,
            (apply) => () {
              apply();
              replace(current);
            },
            isLoading,
          ),
          commit: commit,
        );
      },
      onChanged: (items) {
        if (_isCompleting || context.read<WorkoutCubit>().state.isLoading) {
          return;
        }
        mutateRows(() => _rows.replaceRows(items));
        _notifyDraftSetsChanged();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<WorkoutCubit, WorkoutState, bool>(
      selector: (state) => state.isLoading,
      builder: (_, isLoading) {
        final isBusy = _isCompleting || isLoading;
        final list = _buildSetsList(isLoading, isBusy);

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
          restoreMetadata: widget.restoreMetadata,
          scrollController: _rows.scrollController,
          sectionTitle: 'Exercises',
          itemCount: _rows.length,
          addLabel: 'Add exercise',
          onAdd: () => _addSet(isLoading),
          onBeforeSave: _undoSnackBar.dismiss,
          onBeforeLeave: _undoSnackBar.dismiss,
          onSave: _onComplete,
          busy: isBusy,
          dataVersion: _rows.dataVersion,
          buildItems: () => _rows.values.map((set) => set.toDraft()).toList(),
          onRestore: (data) {
            _undoSnackBar.dismiss();
            mutateRows(
              () =>
                  _rows.replaceAll(data.map(SetEditorData.fromDraft).toList()),
            );
            _notifyDraftSetsChanged();
          },
          sliver: _rows.isEmpty
              ? const SliverToBoxAdapter(
                  child: AppEmptyState(
                    icon: Icons.fitness_center,
                    title: 'No exercises yet',
                    subtitle:
                        'Tap "Add exercise" below to add your first exercise.',
                  ),
                )
              : list,
        );
      },
    );
  }
}
