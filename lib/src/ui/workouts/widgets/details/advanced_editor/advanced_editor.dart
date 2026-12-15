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

import '../../../../../data/repositories/workouts/inputs/workout_input.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../../../data/repositories/workouts/inputs/complex_set_exercise_input.dart';
import '../../../../../data/repositories/workouts/inputs/complex_set_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../view_models/states/workout_state.dart';
import '../../../view_models/workout_cubit.dart';
import '../editors/exercise_target_editor_data.dart';
import './advanced_set_editor.dart';
import './complex_set_editor_data.dart';

import '../../../../common/editor_item.dart';
import '../../../../common/editor_workspace.dart';

class AdvancedEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget? header;
  final bool editingHeader;
  final int workoutId;
  final List<WorkoutSetDto> initialSets;
  final Units units;

  const AdvancedEditor({
    super.key,
    this.creation,
    this.restoreMetadata,
    this.header,
    this.editingHeader = false,
    this.revision = 0,
    required this.workoutId,
    required this.initialSets,
    this.units = Units.metric,
  });

  @override
  State<AdvancedEditor> createState() => _AdvancedEditorState();
}

class _AdvancedEditorState extends State<AdvancedEditor> {
  late List<ComplexSetEditorData> _displayedSets;
  bool _isCompleting = false;

  @override
  void initState() {
    super.initState();
    _displayedSets = _mapSets(widget.initialSets);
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
                    name: option.exercise?.name ?? "Unknown",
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

  final _invalidKey = GlobalKey();
  bool _invalid(ComplexSetEditorData v) =>
      v.exercises.isEmpty ||
      v.exercises.any(
        (e) => e.exerciseId == null || e.targets.any((t) => t.targetReps <= 0),
      );
  Future<bool> _onComplete() async {
    final invalid = _invalidKey.currentContext;
    if (invalid != null) {
      await Scrollable.ensureVisible(invalid, alignment: 0.5);
      if (!mounted) return false;
    }
    if (widget.workoutId == 0 && _displayedSets.isEmpty) {
      AppSnackBar.showError(context, 'Add an exercise before saving.');
      return false;
    }
    if (_isCompleting) {
      return false;
    }

    if (_displayedSets.isEmpty) {
      AppSnackBar.showError(context, 'Add at least one set before completing.');
      return false;
    }

    if (_displayedSets.any((set) => set.exercises.isEmpty)) {
      AppSnackBar.showError(
        context,
        'All sets must include at least one exercise.',
      );
      return false;
    }

    if (_displayedSets.any(
      (set) => set.exercises.any((exercise) => exercise.exerciseId == null),
    )) {
      AppSnackBar.showError(
        context,
        'Select a primary exercise for all set exercises.',
      );
      return false;
    }

    if (_displayedSets.any(
      (set) => set.exercises.any(
        (exercise) => exercise.targets.any((target) => target.targetReps <= 0),
      ),
    )) {
      AppSnackBar.showError(context, 'Target reps must be greater than 0.');
      return false;
    }

    setState(() {
      _isCompleting = true;
    });

    final normalizedSets = _normalizeSetPositions(
      List<ComplexSetEditorData>.from(_displayedSets),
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
                  .map((e) => e.id)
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

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          previous.selectedWorkout != current.selectedWorkout ||
          previous.isLoading != current.isLoading,
      listener: (context, state) {
        if (widget.header != null) return;
        if (state.isLoading) {
          return;
        }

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
            _displayedSets = _mapSets(selectedWorkout.sets ?? []);
          });
        }
      },
      builder: (context, state) {
        Future<void> add() async {
          final type = widget.header == null
              ? WorkoutSetType.values.first
              : await showAppBottomSheet<WorkoutSetType>(
                  context: context,
                  builder: (ctx) => AppBottomSheet(
                    title: 'Add group',
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          for (final type in WorkoutSetType.values)
                            AppTextButton(
                              label: type.name,
                              onPressed: () => Navigator.of(ctx).pop(type),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
          if (!context.mounted || !mounted || type == null) return;

          final lastSet = _displayedSets.lastOrNull;
          final initial = ComplexSetEditorData(
            id: null,
            setType: type,
            position: _displayedSets.length + 1,
            minSets: lastSet?.minSets ?? 3,
            maxSets: lastSet?.maxSets,
            recommendedRestSecs: lastSet?.recommendedRestSecs ?? 90,
            maxRestSecs: lastSet?.maxRestSecs,
            exercises: [],
          );
          if (widget.header == null) {
            setState(() => _displayedSets.add(initial));
            return;
          }
          var draft = initial;
          Widget builder(BuildContext ctx) => StatefulBuilder(
            builder: (ctx, refresh) {
              final done = AppTextButton(
                label: 'Done',
                onPressed: () => Navigator.of(ctx).pop(draft),
              );
              final form = SingleChildScrollView(
                child: AdvancedSetEditor(
                  setData: draft,
                  compact: true,
                  units: widget.units,
                  isLoading: false,
                  onChanged: (value) => refresh(() => draft = value),
                ),
              );

              return AppScaffold(
                title: type.name.toUpperCase(),
                showBackButton: true,
                onBack: () => Navigator.of(ctx).pop(),
                actions: [done],
                body: form,
              );
            },
          );
          final result = await Navigator.of(context)
              .push<ComplexSetEditorData>(MaterialPageRoute(builder: builder));
          if (mounted && result != null) {
            setState(() => _displayedSets.add(result));
          }
        }

        final list = AppDynamicListInput<ComplexSetEditorData>(
          filled: true,
          stackControlsOnCompact: true,
          items: _displayedSets,
          isLoading: state.isLoading || _isCompleting,
          addLabel: "Add Set",
          keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
          onAdd: add,
          showAdd: widget.header == null,
          duplicate: widget.header == null
              ? null
              : (value) {
                  final copy = ComplexSetEditorData.fromDraft(value.toDraft())
                    ..id = null;
                  for (final e in copy.exercises) {
                    e.id = null;
                    e.targetsModified = true;
                  }
                  return copy;
                },
          confirmDelete: (_) async =>
              await showAppConfirmationDialog(
                context: context,
                title: 'Delete item?',
                content: 'Remove this item from the workout?',
                onConfirm: () {},
                isDestructive: true,
              ) ??
              false,
          onChanged: (items) {
            setState(() {
              _displayedSets = _normalizeSetPositions(
                List<ComplexSetEditorData>.from(items),
              );
            });
          },
          itemBuilder: (context, index, setData) {
            Widget form(
              ComplexSetEditorData setData,
              ValueChanged<ComplexSetEditorData> replace,
              StateSetter refresh,
            ) {
              return AdvancedSetEditor(
                compact: widget.header != null,
                setData: setData,
                units: widget.units,
                isLoading: state.isLoading || _isCompleting,
                onChanged: (updatedSet) {
                  replace(updatedSet);
                },
              );
            }

            void commit(ComplexSetEditorData updated) {
              setState(() {
                _displayedSets[index] = updated;
              });
            }

            if (widget.header == null) return form(setData, commit, setState);
            return EditorItem<ComplexSetEditorData>(
              key:
                  identical(_displayedSets.where(_invalid).firstOrNull, setData)
                  ? _invalidKey
                  : null,
              error: _invalid(setData) ? 'Check exercise and targets' : null,
              title: setData.setType.name.toUpperCase(),
              summary:
                  '${setData.minSets} sets · ${setData.recommendedRestSecs}s rest${setData.exercises.isEmpty ? '\nChoose exercise' : setData.exercises.map((e) => '\n${e.exerciseName ?? "Choose exercise"} · ${e.minReps}${e.maxReps == null ? '' : '–${e.maxReps}'} reps${formatDraftTargets(e.targets, widget.units)}').join()}',
              sheet: false,
              copy: () => ComplexSetEditorData.fromDraft(setData.toDraft()),
              form: form,
              commit: commit,
            );
          },
        );
        if (widget.header == null) {
          return Column(
            children: [
              list,
              SizedBox(height: sizes.halfSpacing),
              AppSaveButtons(
                isLoading: _isCompleting || state.isLoading,
                onCancel: () => context.pop(),
                onSave: _onComplete,
              ),
            ],
          );
        }
        final details = widget.creation;
        return EditorWorkspace(
          editingHeader: widget.editingHeader,
          revision: widget.revision.toString(),
          metadata: details == null
              ? null
              : {
                  'name': details.name,
                  'difficulty': details.difficulty.name,
                  'isFavorite': details.isFavorite,
                  'description': details.description.value,
                  'editorType': details.editorType.name,
                },
          restoreMetadata: widget.restoreMetadata,
          saveMetadata: widget.workoutId == 0 || details == null
              ? null
              : () async {
                  final cubit = context.read<WorkoutCubit>();
                  await cubit.updateWorkout(widget.workoutId, details);
                  return cubit.state.error == null;
                },

          scope:
              'advanced:${widget.workoutId == 0 ? 'new:${widget.creation?.name}' : widget.workoutId}',
          title: 'Edit workout',
          header: widget.header!,
          items: _displayedSets.map((e) => e.toDraft()).toList(),
          restore: (data) => setState(
            () => _displayedSets = data
                .map(ComplexSetEditorData.fromDraft)
                .toList(),
          ),
          add: add,
          addLabel: 'Add group',
          save: _onComplete,
          busy: _isCompleting || state.isLoading,
          child: list,
        );
      },
    );
  }
}
