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

import '../../../../../data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import '../../../../../data/repositories/workouts/inputs/workout_cardio_set_exercise_upsert_input.dart';
import '../../../../../data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import '../../../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../view_models/states/workout_state.dart';
import '../../../view_models/workout_cubit.dart';
import '../editors/workout_editor_workspace.dart';
import './cardio_set_editor.dart';
import './cardio_set_editor_data.dart';

class CardioEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final Map<String, Object?>? savedMetadata;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget header;
  final bool editingHeader;
  final bool autoResume;
  final String? draftScope;
  final int workoutId;
  final List<WorkoutCardioSetDto> initialSets;

  const CardioEditor({
    super.key,
    this.creation,
    this.savedMetadata,
    this.restoreMetadata,
    required this.header,
    this.editingHeader = false,
    this.autoResume = false,
    this.draftScope,
    this.revision = 0,
    required this.workoutId,
    required this.initialSets,
  });

  @override
  State<CardioEditor> createState() => _CardioEditorState();
}

class _CardioEditorState extends State<CardioEditor>
    with EditorRowsHost<CardioEditor, CardioSetEditorData> {
  final _workspaceController = EditorWorkspaceController();
  final _undoSnackBar = EditorUndoSnackBarController();
  late final _rows = EditorRowsController<CardioSetEditorData>(
    isInvalid: _isActivityInvalid,
    idOf: (activity) => activity.internalId,
  );
  bool _isCompleting = false;

  @override
  EditorRowsController<CardioSetEditorData> get rows => _rows;

  @override
  void didUpdateWidget(covariant CardioEditor oldWidget) {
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

  @override
  void initState() {
    super.initState();
    _rows.replaceAll(_mapSets(widget.initialSets));
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.cardio,
    );
  }

  List<CardioSetEditorData> _mapSets(List<WorkoutCardioSetDto> sets) {
    return sets.map((set) {
      return CardioSetEditorData(
        id: set.id,
        position: set.position,
        setType: set.setType,
        restSecs: set.restSecs,
        rounds: set.rounds,
        exercises: (set.exercises ?? []).map((exercise) {
          final details = exercise.exercise
              ?.getDetails<CardioExerciseDetails>();
          return CardioSetExerciseEditorData(
            id: exercise.id,
            position: exercise.position,
            exerciseId: exercise.exerciseId,
            exerciseName: exercise.exercise?.name,
            exerciseDefaultMode: details?.defaultMode,
            exerciseUnitType: details?.unitType,
            exerciseUnit: details?.unit,
            mode: exercise.mode,
            quantity: exercise.quantity,
            restSecs: exercise.restSecs,
          );
        }).toList(),
      );
    }).toList();
  }

  List<CardioSetEditorData> _normalizeSetPositions(
    List<CardioSetEditorData> sets,
  ) {
    for (int i = 0; i < sets.length; i++) {
      sets[i].position = i + 1;
      for (int j = 0; j < sets[i].exercises.length; j++) {
        sets[i].exercises[j].position = j + 1;
      }
    }
    return sets;
  }

  void _showValidationError(String message) {
    AppSnackBar.showError(context, message);
  }

  bool _isActivityInvalid(CardioSetEditorData activity) =>
      activity.exercises.isEmpty ||
      activity.exercises.any(
        (exercise) => exercise.exerciseId == null || exercise.quantity <= 0,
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
      _showValidationError('Add at least one set before completing.');
      return false;
    }

    if (values.any((set) => set.exercises.isEmpty)) {
      _showValidationError('All sets must include at least one exercise.');
      return false;
    }

    if (values.any(
      (set) => set.exercises.any((exercise) => exercise.exerciseId == null),
    )) {
      _showValidationError('Select a cardio exercise for all set exercises.');
      return false;
    }

    if (values.any(
      (set) => set.exercises.any((exercise) => exercise.quantity <= 0),
    )) {
      _showValidationError('All exercises must have a quantity above 0.');
      return false;
    }

    setState(() => _isCompleting = true);

    final normalizedSets = _normalizeSetPositions(values);

    final workoutCubit = context.read<WorkoutCubit>();
    final success = await workoutCubit.batchUpsertCardioWorkoutSets(
      creation: widget.creation,
      workoutId: widget.workoutId,
      sets: normalizedSets.map((set) {
        final isConstant = set.setType == CardioSetType.constant;
        return WorkoutCardioSetUpsertInput(
          id: set.id,
          setType: set.setType,
          position: set.position,
          restSecs: set.restSecs,
          rounds: isConstant ? 1 : set.rounds,
          exercises: set.exercises.map((exercise) {
            return WorkoutCardioSetExerciseUpsertInput(
              id: exercise.id,
              position: exercise.position,
              exerciseId: exercise.exerciseId!,
              restSecs: isConstant ? 0 : exercise.restSecs,
              mode: exercise.mode,
              quantity: exercise.quantity,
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
    if (success && !context.canPop()) {
      final updated = workoutCubit.state.selectedWorkout;
      if (updated != null && updated.id == widget.workoutId) {
        _undoSnackBar.dismiss();
        _rows.replaceAll(_mapSets(updated.cardioSets ?? const []));
        _rows.bumpVersion();
      }
    }
    setState(() => _isCompleting = false);
    return success;
  }

  String _cardioTypeSubtitle(CardioSetType type) => switch (type) {
    CardioSetType.constant => 'Steady-state single cardio activity',
    CardioSetType.interval => 'Multiple activities across timed rounds',
  };

  Future<CardioSetEditorData?> _openActivityEditor({
    required CardioSetEditorData initial,
    required bool isNew,
    required bool isLoading,
  }) async {
    var pageInitial = initial;
    var initialDirty = false;

    if (initial.setType == CardioSetType.constant) {
      CardioSetEditorData? promoted;
      final sheetResult = await openEditorForm<CardioSetEditorData>(
        context,
        title: EnumDisplayNames.getCardioSetTypeDisplayName(initial.setType),
        initialValue: initial,
        style: EditorFormStyle.sheet,
        isNew: isNew,
        guardSheetDismiss: true,
        workspaceBridge: _workspaceController.bridge,
        builder: (sheetContext, draft, replace) => CardioSetEditor(
          setData: draft,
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

    return openEditorForm<CardioSetEditorData>(
      context,
      title: EnumDisplayNames.getCardioSetTypeDisplayName(pageInitial.setType),
      initialValue: pageInitial,
      style: EditorFormStyle.page,
      isNew: isNew,
      initialDirty: initialDirty,
      workspaceBridge: _workspaceController.bridge,
      builder: (_, draft, replace) => CardioSetEditor(
        setData: draft,
        isLoading: isLoading,
        wrapInCard: true,
        onChanged: replace,
      ),
    );
  }

  Future<void> _addActivity() async {
    _undoSnackBar.dismiss();
    final type = await showEditorChoiceModal<CardioSetType>(
      context,
      title: 'Add activity',
      icon: Icons.directions_run,
      options: [
        for (final type in CardioSetType.values)
          EditorChoiceOption(
            label: EnumDisplayNames.getCardioSetTypeDisplayName(type),
            value: type,
            leading: CardioSetTypeBadge(setType: type),
            subtitle: _cardioTypeSubtitle(type),
            showLabel: false,
          ),
      ],
    );
    if (!mounted || type == null) return;

    final lastSet = _rows.lastOrNull;
    final initial = CardioSetEditorData(
      id: null,
      position: _rows.length + 1,
      setType: type,
      restSecs: lastSet?.restSecs ?? 60,
      rounds: lastSet?.setType == CardioSetType.interval ? lastSet!.rounds : 1,
      exercises: [],
    );

    final result = await _openActivityEditor(
      initial: initial,
      isNew: true,
      isLoading: false,
    );
    if (mounted && result != null) {
      mutateRows(() => _rows.add(result));
    }
  }

  String _formatActivitySummary(CardioSetEditorData setData) {
    final restStr = '${Converters.formatDuration(setData.restSecs)} rest';
    final prefix = setData.setType == CardioSetType.constant
        ? restStr
        : '${setData.rounds} ${setData.rounds == 1 ? 'round' : 'rounds'} · $restStr';
    final exercisesStr = setData.exercises.isEmpty
        ? '\nChoose exercise'
        : setData.exercises.map((exercise) {
            final qtyStr = exercise.mode == CardioBaseMode.time
                ? Converters.formatDuration(exercise.quantity)
                : '${exercise.quantity} ${exercise.exerciseUnit ?? exercise.mode.name}';
            return '\n${exercise.exerciseName ?? "Choose exercise"} · $qtyStr';
          }).join();
    return '$prefix$exercisesStr';
  }

  Widget _buildActivitiesList(bool isBusy) {
    final colors = context.appColors;

    return AppDynamicListInput<EditorRowNotifier<CardioSetEditorData>>(
      filled: true,
      asSliver: true,
      cardWrapped: true,
      itemListenable: (row) => row,
      itemBorderColor: (row) =>
          _rows.isRowInvalid(row.value) ? colors.danger : colors.borderSubtle,
      itemAccentColor: (row) => _rows.isRowInvalid(row.value)
          ? colors.danger
          : (row.value.setType == CardioSetType.interval
                ? colors.primary
                : null),
      items: _rows.rows,
      isLoading: isBusy,
      addLabel: 'Add Set',
      keyBuilder: (row) => ValueKey(row.value.id ?? row.value.internalId),
      onAdd: _addActivity,
      showAdd: false,
      duplicate: (row) => _rows.createRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) => confirmEditorItemDelete(
        context,
        title: 'Delete activity?',
        content: 'Remove this activity from the workout?',
      ),
      onDeleted: (oldIndex, removedRow) {
        _undoSnackBar.showRowsUndo<CardioSetEditorData>(
          context,
          message: 'Activity removed',
          removedEntries: [(oldIndex: oldIndex, data: removedRow.value.copy())],
          rows: _rows,
          dbIdOf: (activity) => activity.id,
          copy: (activity) => activity.copy(),
          canRestore: () =>
              mounted &&
              !_isCompleting &&
              !widget.editingHeader &&
              (_workspaceController.bridge?.isInteractive ?? true) &&
              !context.read<WorkoutCubit>().state.isLoading,
          mutateRows: mutateRows,
          onAfterInsert: () => _normalizeSetPositions(_rows.values),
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
        mutateRows(() => _rows.replaceRows(items));
      },
      itemBuilder: (context, index, row) {
        final setData = row.value;
        final title = EnumDisplayNames.getCardioSetTypeDisplayName(
          setData.setType,
        );
        return EditorItem<CardioSetEditorData>.action(
          key: _rows.keyIfFirstInvalid(setData),
          index: index + 1,
          error: _rows.isRowInvalid(setData)
              ? 'Check exercise and duration/distance'
              : null,
          title: title,
          summary: _formatActivitySummary(setData),
          onTap: (_) async {
            _undoSnackBar.dismiss();
            final updated = await _openActivityEditor(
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
      builder: (context, stateLoading) {
        final isBusy = stateLoading || _isCompleting;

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
          restoreMetadata: widget.restoreMetadata,
          scrollController: _rows.scrollController,
          sectionTitle: 'Activities',
          itemCount: _rows.length,
          addLabel: 'Add activity',
          onAdd: _addActivity,
          onBeforeSave: _undoSnackBar.dismiss,
          onBeforeLeave: _undoSnackBar.dismiss,
          onSave: _onComplete,
          busy: isBusy,
          dataVersion: _rows.dataVersion,
          buildItems: () => _rows.values.map((set) => set.toDraft()).toList(),
          onRestore: (data) {
            _undoSnackBar.dismiss();
            mutateRows(
              () => _rows.replaceAll(
                data.map(CardioSetEditorData.fromDraft).toList(),
              ),
            );
          },
          sliver: _rows.isEmpty
              ? const SliverToBoxAdapter(
                  child: AppEmptyState(
                    icon: Icons.directions_run,
                    title: 'No activities yet',
                    subtitle:
                        'Tap "Add activity" below to add your first activity.',
                  ),
                )
              : _buildActivitiesList(isBusy),
        );
      },
    );
  }
}
