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
import '../editors/workout_editor_helpers.dart';
import '../editors/workout_editor_workspace.dart';
import '../editors/workout_summary_formatters.dart';
import './advanced_set_editor.dart';
import './complex_set_editor_data.dart';

class AdvancedEditor extends StatefulWidget {
  final WorkoutInput? creation;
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
  late final _rows = EditorRowsController<ComplexSetEditorData>(
    isInvalid: _isGroupInvalid,
    idOf: (group) => group.internalId,
  );
  bool _isCompleting = false;

  @override
  EditorRowsController<ComplexSetEditorData> get rows => _rows;

  @override
  void dispose() {
    _rows.dispose();
    super.dispose();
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
      if (set.setType.sharesSingleExercise && set.exercises.length > 1) {
        final first = set.exercises.first;
        for (int i = 1; i < set.exercises.length; i++) {
          final step = set.exercises[i];
          if (step.exerciseId != null &&
              step.exerciseId != first.exerciseId &&
              step.targets.isNotEmpty) {
            step.targets = [];
            step.targetsModified = true;
          }
          step.exerciseId = first.exerciseId;
          step.exerciseName = first.exerciseName;
          step.exerciseMuscleGroup = first.exerciseMuscleGroup;
          step.alternativeExercises = Set<AlternativeExerciseData>.from(
            first.alternativeExercises,
          );
        }
      }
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

  Future<void> _addGroup() async {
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

    final result = await openEditorForm<ComplexSetEditorData>(
      context,
      title: EnumDisplayNames.getSetTypeDisplayName(type),
      initialValue: initial,
      style: EditorFormStyle.page,
      builder: (_, draft, replace) => AdvancedSetEditor(
        setData: draft,
        units: widget.units,
        isLoading: false,
        onChanged: replace,
      ),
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

  Widget _buildGroupsList(bool isBusy) {
    final colors = context.appColors;

    return AppDynamicListInput<EditorRowNotifier<ComplexSetEditorData>>(
      filled: true,
      asSliver: true,
      cardWrapped: true,
      itemListenable: (row) => row,
      itemBorderColor: (row) =>
          _rows.isRowInvalid(row.value) ? colors.danger : colors.borderSubtle,
      itemAccentColor: (row) => _rows.isRowInvalid(row.value)
          ? colors.danger
          : (row.value.setType != WorkoutSetType.standard
                ? colors.primary
                : null),
      stackControlsOnCompact: true,
      items: _rows.rows,
      isLoading: isBusy,
      addLabel: 'Add Set',
      keyBuilder: (row) => ValueKey(row.value.id ?? row.value.internalId),
      onAdd: _addGroup,
      showAdd: false,
      duplicate: (row) => _rows.createRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) => confirmDeleteWorkoutItem(context),
      onChanged: (items) {
        final normalized = _normalizeSetPositions(
          items.map((row) => row.value).toList(),
        );
        for (int i = 0; i < items.length; i++) {
          if (items[i].value.position != normalized[i].position) {
            items[i].update(normalized[i]);
          }
        }
        mutateRows(() => _rows.replaceRows(items));
      },
      itemBuilder: (context, index, row) {
        final setData = row.value;
        Widget form(
          BuildContext _,
          ComplexSetEditorData currentSet,
          ValueChanged<ComplexSetEditorData> replace,
        ) {
          return AdvancedSetEditor(
            setData: currentSet,
            units: widget.units,
            isLoading: isBusy,
            onChanged: replace,
          );
        }

        void commit(ComplexSetEditorData updated) {
          _rows.updateRow(row, updated);
        }

        final title = EnumDisplayNames.getSetTypeDisplayName(setData.setType);
        return EditorItem<ComplexSetEditorData>(
          key: _rows.keyIfFirstInvalid(setData),
          index: index + 1,
          error: _rows.isRowInvalid(setData)
              ? 'Check exercise and targets'
              : null,
          title: title,
          summary: _formatGroupSummary(setData),
          style: EditorFormStyle.page,
          copy: () => setData.copy(),
          form: form,
          commit: commit,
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
        final list = _buildGroupsList(isBusy);

        return WorkoutEditorWorkspace(
          workoutId: widget.workoutId,
          draftScope: widget.draftScope,
          revision: widget.revision,
          creation: widget.creation,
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
          addLabel: 'Add group',
          onAdd: _addGroup,
          onSave: _onComplete,
          busy: isBusy,
          dataVersion: _rows.dataVersion,
          buildItems: () => _rows.values.map((set) => set.toDraft()).toList(),
          onRestore: (data) => mutateRows(
            () => _rows.replaceAll(
              data.map(ComplexSetEditorData.fromDraft).toList(),
            ),
          ),
          sliver: _rows.isEmpty
              ? const SliverToBoxAdapter(
                  child: AppEmptyState(
                    icon: Icons.fitness_center,
                    title: 'No set groups yet',
                    subtitle:
                        'Tap "Add group" below to add your first set group.',
                  ),
                )
              : list,
        );
      },
    );
  }
}
