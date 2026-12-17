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
  final Widget? header;
  final bool editingHeader;
  final bool autoResume;
  final String? draftScope;
  final bool initiallyDirty;
  final bool forceFullSave;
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
    this.header,
    this.editingHeader = false,
    this.autoResume = false,
    this.draftScope,
    this.initiallyDirty = false,
    this.forceFullSave = false,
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

class _AdvancedEditorState extends State<AdvancedEditor> {
  late List<EditorRowNotifier<ComplexSetEditorData>> _rows;
  final List<EditorRowNotifier<ComplexSetEditorData>> _ownedNotifiers = [];
  bool _isCompleting = false;
  final _dataVersion = ValueNotifier<int>(0);
  final Set<int> _invalidIds = {};
  int? _firstInvalidId;
  final _invalidKey = GlobalKey();
  final _scrollController = ScrollController();

  EditorRowNotifier<ComplexSetEditorData> _newRow(
    ComplexSetEditorData data,
  ) {
    final notifier = EditorRowNotifier<ComplexSetEditorData>(data);
    _ownedNotifiers.add(notifier);
    return notifier;
  }

  void _recomputeInvalid() {
    _invalidIds.clear();
    _firstInvalidId = null;
    for (final row in _rows) {
      if (_isGroupInvalid(row.value)) {
        _invalidIds.add(row.value.internalId);
        _firstInvalidId ??= row.value.internalId;
      }
    }
  }

  void _updateRowInvalidity(ComplexSetEditorData item) {
    final isInvalid = _isGroupInvalid(item);
    final wasInvalid = _invalidIds.contains(item.internalId);
    if (isInvalid == wasInvalid) return;
    if (isInvalid) {
      _invalidIds.add(item.internalId);
      _firstInvalidId ??= item.internalId;
    } else {
      _invalidIds.remove(item.internalId);
      if (_firstInvalidId == item.internalId) {
        _firstInvalidId = _rows
            .where((r) => _invalidIds.contains(r.value.internalId))
            .map((r) => r.value.internalId)
            .firstOrNull;
      }
    }
  }

  void _replaceRows(List<ComplexSetEditorData> items) {
    _rows = items.map(_newRow).toList();
    _recomputeInvalid();
  }

  @override
  void dispose() {
    for (final notifier in _ownedNotifiers) {
      notifier.dispose();
    }
    _dataVersion.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _replaceRows(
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
    final firstInvalidIndex = _rows.indexWhere((r) => _isGroupInvalid(r.value));
    await scrollToInvalidItem(
      _invalidKey,
      scrollController: _scrollController,
      invalidIndex: firstInvalidIndex == -1 ? null : firstInvalidIndex,
      itemCount: _rows.length,
    );
    if (!mounted) return false;
    if (widget.workoutId == 0 && _rows.isEmpty) {
      AppSnackBar.showError(context, 'Add an exercise before saving.');
      return false;
    }
    if (_isCompleting) return false;

    if (_rows.isEmpty) {
      AppSnackBar.showError(context, 'Add at least one set before completing.');
      return false;
    }

    if (_rows.any((r) => r.value.exercises.isEmpty)) {
      AppSnackBar.showError(
        context,
        'All sets must include at least one exercise.',
      );
      return false;
    }

    if (_rows.any(
      (r) => r.value.exercises.any((exercise) => exercise.exerciseId == null),
    )) {
      AppSnackBar.showError(
        context,
        'Select a primary exercise for all set exercises.',
      );
      return false;
    }

    if (_rows.any(
      (r) => r.value.exercises.any(
        (exercise) => exercise.targets.any((target) => target.targetReps <= 0),
      ),
    )) {
      AppSnackBar.showError(context, 'Target reps must be greater than 0.');
      return false;
    }

    setState(() => _isCompleting = true);

    final normalizedSets = _normalizeSetPositions(
      _rows.map((r) => r.value).toList(),
    );

    final workoutCubit = context.read<WorkoutCubit>();
    await workoutCubit.batchUpsertComplexWorkoutSets(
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
    final success = workoutCubit.state.error == null;
    if (!success && widget.workoutId == 0) {
      AppSnackBar.showError(
        context,
        workoutCubit.state.error?.description ?? 'Could not save workout.',
      );
    }
    setState(() => _isCompleting = false);
    if (success && widget.header == null && context.canPop()) context.pop();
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
    final type = widget.header == null
        ? WorkoutSetType.values.first
        : await showEditorChoiceModal<WorkoutSetType>(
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
                ),
            ],
          );
    if (!mounted || type == null) return;

    final lastSet = _rows.lastOrNull?.value;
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
    if (widget.header == null) {
      setState(() {
        _rows.add(_newRow(initial));
        _recomputeInvalid();
      });
      _dataVersion.value++;
      return;
    }

    final result = await openEditorForm<ComplexSetEditorData>(
      context,
      title: EnumDisplayNames.getSetTypeDisplayName(type),
      initialValue: initial,
      sheet: false,
      builder: (_, draft, replace) => AdvancedSetEditor(
        setData: draft,
        compact: true,
        units: widget.units,
        isLoading: false,
        onChanged: replace,
      ),
    );
    if (mounted && result != null) {
      setState(() {
        _rows.add(_newRow(result));
        _recomputeInvalid();
      });
      _dataVersion.value++;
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
      asSliver: widget.header != null,
      cardWrapped: widget.header != null,
      itemListenable: (row) => row,
      itemBorderColor: widget.header != null
          ? (row) => _invalidIds.contains(row.value.internalId)
                ? colors.danger
                : colors.borderSubtle
          : null,
      itemAccentColor: widget.header != null
          ? (row) => _invalidIds.contains(row.value.internalId)
                ? colors.danger
                : (row.value.setType != WorkoutSetType.standard
                      ? colors.primary
                      : null)
          : null,
      stackControlsOnCompact: true,
      items: _rows,
      isLoading: isBusy,
      addLabel: 'Add Set',
      keyBuilder: (row) => ValueKey(row.value.id ?? row.value.internalId),
      onAdd: _addGroup,
      showAdd: widget.header == null,
      duplicate: widget.header == null
          ? null
          : (row) => _newRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) => confirmDeleteWorkoutItem(context),
      onChanged: (items) {
        final normalized = _normalizeSetPositions(
          items.map((row) => row.value).toList(),
        );
        for (int i = 0; i < items.length; i++) {
          items[i].update(normalized[i]);
        }
        setState(() {
          _rows = List<EditorRowNotifier<ComplexSetEditorData>>.from(items);
          _recomputeInvalid();
        });
        _dataVersion.value++;
      },
      itemBuilder: (context, index, row) {
        final setData = row.value;
        Widget form(
          BuildContext _,
          ComplexSetEditorData currentSet,
          ValueChanged<ComplexSetEditorData> replace,
        ) {
          return AdvancedSetEditor(
            compact: widget.header != null,
            setData: currentSet,
            units: widget.units,
            isLoading: isBusy,
            onChanged: replace,
          );
        }

        void commit(ComplexSetEditorData updated) {
          row.update(updated);
          _updateRowInvalidity(updated);
          _dataVersion.value++;
        }

        if (widget.header == null) return form(context, setData, commit);
        final title = EnumDisplayNames.getSetTypeDisplayName(setData.setType);
        return EditorItem<ComplexSetEditorData>(
          key: setData.internalId == _firstInvalidId ? _invalidKey : null,
          framed: false,
          showChevron: true,
          index: index + 1,
          error: _invalidIds.contains(setData.internalId)
              ? 'Check exercise and targets'
              : null,
          title: title,
          summary: _formatGroupSummary(setData),
          sheet: false,
          copy: () => setData.copy(),
          form: form,
          commit: commit,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          widget.header == null &&
          (previous.selectedWorkout != current.selectedWorkout ||
              previous.isLoading != current.isLoading),
      buildWhen: (previous, current) =>
          widget.header == null || previous.isLoading != current.isLoading,
      listener: (context, state) {
        if (widget.header != null || state.isLoading) return;

        if (state.error != null) {
          AppSnackBar.showError(
            context,
            state.error?.description ?? 'Something went wrong',
          );
          return;
        }

        final selectedWorkout = state.selectedWorkout;
        if (selectedWorkout != null &&
            selectedWorkout.id == widget.workoutId &&
            !_isCompleting) {
          setState(() {
            _replaceRows(_mapSets(selectedWorkout.sets ?? []));
          });
          _dataVersion.value++;
        }
      },
      builder: (context, state) {
        final isBusy = state.isLoading || _isCompleting;
        final list = _buildGroupsList(isBusy);

        if (widget.header == null) {
          return Column(
            children: [
              list,
              SizedBox(height: sizes.halfSpacing),
              AppSaveButtons(
                isLoading: isBusy,
                onCancel: () => context.pop(),
                onSave: _onComplete,
              ),
            ],
          );
        }

        return WorkoutEditorWorkspace(
          workoutId: widget.workoutId,
          draftScope: widget.draftScope,
          revision: widget.revision,
          creation: widget.creation,
          header: widget.header!,
          editingHeader: widget.editingHeader,
          autoResume: widget.autoResume,
          initiallyDirty: widget.initiallyDirty,
          forceFullSave: widget.forceFullSave,
          skipResume: widget.skipResume,
          onDraftDiscarded: widget.onDraftDiscarded,
          restoreMetadata: widget.restoreMetadata,
          scrollController: _scrollController,
          sectionTitle: 'Set Groups',
          itemCount: _rows.length,
          addLabel: 'Add group',
          onAdd: _addGroup,
          onSave: _onComplete,
          busy: isBusy,
          dataVersionListenable: _dataVersion,
          buildItems: () => _rows.map((r) => r.value.toDraft()).toList(),
          onRestore: (data) {
            setState(() {
              _replaceRows(data.map(ComplexSetEditorData.fromDraft).toList());
            });
            _dataVersion.value++;
          },
          sliver: _rows.isEmpty ? null : list,
          child: _rows.isEmpty
              ? const AppEmptyState(
                  icon: Icons.fitness_center,
                  title: 'No set groups yet',
                  subtitle:
                      'Tap "Add group" below to add your first set group.',
                )
              : null,
        );
      },
    );
  }
}
