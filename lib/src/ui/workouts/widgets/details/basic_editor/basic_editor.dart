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
import '../../../../../data/repositories/workouts/inputs/standard_set_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../view_models/states/workout_state.dart';
import '../../../view_models/workout_cubit.dart';
import '../editors/exercise_target_editor_data.dart';
import '../editors/set_exercise_search_modal.dart';
import './basic_set_editor.dart';
import './set_editor_data.dart';

import '../../../../common/editor_item.dart';
import '../../../../common/editor_workspace.dart';

class BasicEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget? header;
  final bool editingHeader;
  final int workoutId;
  final List<WorkoutSetDto> initialSets;
  final Units units;

  const BasicEditor({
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
  State<BasicEditor> createState() => _BasicEditorState();
}

class _BasicEditorState extends State<BasicEditor> {
  late List<SetEditorData> _displayedSets;
  bool _isCompleting = false;

  SetEditorData _mapSetDto(WorkoutSetDto s) {
    final exercise = s.exercises?.firstOrNull;
    final mainTargets = extractMainExerciseTargets(
      exercise?.targets,
      exercise?.exerciseId,
    );
    return SetEditorData(
      id: s.id,
      position: s.position,
      minSets: s.minSets,
      maxSets: s.maxSets ?? 0,
      minReps: exercise?.minReps ?? 0,
      maxReps: exercise?.maxReps ?? 0,
      recommendedRestSecs: s.recommendedRestSecs,
      maxRestSecs: s.maxRestSecs ?? 0,
      toMaxReps: exercise?.toMaxReps ?? false,
      exerciseId: exercise?.exerciseId,
      exerciseName: exercise?.exercise?.name,
      status: SetEditorDataStatus.created,
      setExerciseId: exercise?.id,
      targets: mainTargets,
      targetsModified: false,
    );
  }

  @override
  void initState() {
    super.initState();
    _displayedSets = widget.initialSets.map(_mapSetDto).toList();
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.strength,
    );
  }

  Future<void> _saveSets() async {
    final setsToSave = _displayedSets;
    final workoutCubit = context.read<WorkoutCubit>();
    await workoutCubit.batchUpsertBasicWorkoutSets(
      creation: widget.creation,
      workoutId: widget.workoutId,
      sets: setsToSave.map((s) {
        return StandardSetInput(
          id: s.id,
          minSets: s.minSets,
          maxSets: s.maxSets,
          minReps: s.minReps,
          maxReps: s.maxReps,
          toMaxReps: s.toMaxReps,
          recommendedRestSecs: s.recommendedRestSecs,
          maxRestSecs: s.maxRestSecs,
          exerciseId: s.exerciseId!,
          setExerciseId: s.setExerciseId,
          targets: buildTargetsInput(
            targetsModified: s.targetsModified,
            mainTargets: s.targets,
            maxAllowedSets: effectiveMaxSets(s.minSets, s.maxSets),
          ),
        );
      }).toList(),
    );
  }

  final _invalidKey = GlobalKey();
  bool _invalid(SetEditorData v) =>
      v.exerciseId == null || v.targets.any((t) => t.targetReps <= 0);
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

    if (_displayedSets.any((s) => s.exerciseId == null)) {
      AppSnackBar.showError(
        context,
        'Select an exercise for all sets before completing.',
      );
      return false;
    }

    if (_displayedSets.any((s) => s.targets.any((t) => t.targetReps <= 0))) {
      AppSnackBar.showError(context, 'Target reps must be greater than 0.');
      return false;
    }

    setState(() {
      _isCompleting = true;
    });

    final workoutCubit = context.read<WorkoutCubit>();
    await _saveSets();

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

  List<SetEditorData> _baseSetsFromState(WorkoutState state) {
    final rawSets = state.selectedWorkout?.id == widget.workoutId
        ? state.selectedWorkout?.sets ?? []
        : (state.workouts
                  .firstWhere(
                    (w) => w.id == widget.workoutId,
                    orElse: () => state.selectedWorkout!,
                  )
                  .sets ??
              []);
    return rawSets.map(_mapSetDto).toList();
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
        if (selectedWorkout != null && selectedWorkout.id == widget.workoutId) {
          if (_isCompleting) {
            return;
          }

          final sets = selectedWorkout.sets;
          if (sets == null) {
            return;
          }

          if (sets.any((s) => s.setType != WorkoutSetType.standard)) {
            context.pop();
            return;
          }

          final baseSets = _baseSetsFromState(state);
          setState(() {
            _displayedSets = baseSets;
          });
        }
      },
      builder: (context, state) {
        Future<void> add() async {
          final lastSet = _displayedSets.lastOrNull;
          final item = SetEditorData(
            id: null,
            position: _displayedSets.length + 1,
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
              isLoading: state.isLoading,
              onExerciseSelected: (exercise) {
                if (!mounted) return;
                setState(() {
                  item.exerciseId = exercise.id;
                  item.exerciseName = exercise.name;
                  item.status = SetEditorDataStatus.pending;
                  _displayedSets.add(item);
                });
                Navigator.of(dialogContext).pop();
              },
            ),
          );
        }

        final list = AppDynamicListInput<SetEditorData>(
          filled: true,
          items: _displayedSets,
          isLoading: false,
          addLabel: "Add Set",
          onAdd: add,
          showAdd: widget.header == null,
          duplicate: widget.header == null
              ? null
              : (value) {
                  final copy = SetEditorData.fromDraft(value.toDraft())
                    ..id = null;
                  copy.setExerciseId = null;
                  copy.targetsModified = true;
                  copy.status = SetEditorDataStatus.pending;
                  return copy;
                },
          confirmDelete: (item) async {
            final oldIndex = _displayedSets.indexOf(item);
            AppSnackBar.showInfo(
              context,
              'Exercise removed',
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () {
                  if (mounted && !_displayedSets.contains(item)) {
                    setState(
                      () => _displayedSets.insert(
                        oldIndex.clamp(0, _displayedSets.length),
                        item,
                      ),
                    );
                  }
                },
              ),
            );
            return true;
          },
          keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
          itemBuilder: (context, index, item) {
            Widget form(
              SetEditorData item,
              ValueChanged<SetEditorData> replace,
              StateSetter refresh,
            ) {
              return BasicSetEditor(
                setData: item,
                units: widget.units,
                isLoading: _isCompleting || state.isLoading,
                onExerciseChanged: (value) {
                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }

                    if (item.exerciseId != null &&
                        item.exerciseId != value.$1 &&
                        item.targets.isNotEmpty) {
                      item.targets = [];
                      item.targetsModified = true;
                    }

                    item.exerciseId = value.$1;
                    item.exerciseName = value.$2;
                  });
                },
                onSetsChanged: (minSets, maxSets) async {
                  if (widget.header != null &&
                      pruneTargetsToMaxSets(
                        item.targets,
                        effectiveMaxSets(minSets, maxSets),
                      ).pruned) {
                    final yes = await showAppConfirmationDialog(
                      context: context,
                      title: 'Reduce sets?',
                      content: 'Individual targets beyond the new set count will be removed.',
                      isDestructive: true,
                      onConfirm: () {},
                    );
                    if (yes != true || !context.mounted) return;
                  }
                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.minSets = minSets;
                    item.maxSets = maxSets;
                    final pruned = pruneTargetsToMaxSets(
                      item.targets,
                      effectiveMaxSets(minSets, maxSets),
                    );
                    if (pruned.pruned) {
                      item.targets = pruned.targets;
                    }
                  });
                },
                onTargetsChanged: (updatedTargets) {
                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.targets = updatedTargets;
                    item.targetsModified = true;
                  });
                },
                onMinSetsChanged: (value) {
                  final intSets = int.tryParse(value);
                  if (intSets == null) {
                    return;
                  }

                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.minSets = intSets;
                  });
                },
                onMaxSetsChanged: (value) {
                  final intSets = int.tryParse(value);
                  if (intSets == null) {
                    return;
                  }

                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.maxSets = intSets;
                  });
                },
                onMinRepsChanged: (value) {
                  final intReps = int.tryParse(value);
                  if (intReps == null) {
                    return;
                  }

                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.minReps = intReps;
                  });
                },
                onMaxRepsChanged: (value) {
                  final intReps = int.tryParse(value);
                  if (intReps == null) {
                    return;
                  }

                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.maxReps = intReps;
                  });
                },
                onRestChanged: (value) {
                  final intRest = int.tryParse(value);
                  if (intRest == null) {
                    return;
                  }

                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.recommendedRestSecs = intRest;
                  });
                },
                onMaxRestChanged: (value) {
                  final intRest = int.tryParse(value);
                  if (intRest == null) {
                    return;
                  }

                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.maxRestSecs = intRest;
                  });
                },
                onToMaxRepsChanged: (value) {
                  refresh(() {
                    if (item.status != SetEditorDataStatus.pending) {
                      item.status = SetEditorDataStatus.pending;
                    }
                    item.toMaxReps = value ?? false;
                  });
                },
              );
            }

            void commit(SetEditorData updated) {
              setState(() {
                _displayedSets[index] = updated;
              });
            }

            if (widget.header == null) return form(item, commit, setState);
            return EditorItem<SetEditorData>(
              key: identical(_displayedSets.where(_invalid).firstOrNull, item)
                  ? _invalidKey
                  : null,
              error: _invalid(item) ? 'Check exercise and targets' : null,
              title: item.exerciseName ?? 'Choose exercise',
              summary:
                  '${item.minSets} sets × ${item.minReps}${item.maxReps > item.minReps ? '–${item.maxReps}' : ''} reps · ${item.recommendedRestSecs}s rest${formatDraftTargets(item.targets, widget.units)}',
              sheet: true,
              copy: () => SetEditorData.fromDraft(item.toDraft()),
              form: form,
              commit: commit,
            );
          },
          onChanged: (items) {
            if (state.isLoading) {
              return;
            }

            setState(() {
              _displayedSets = List.from(items);
            });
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
              'basic:${widget.workoutId == 0 ? 'new:${widget.creation?.name}' : widget.workoutId}',
          title: 'Edit workout',
          header: widget.header!,
          items: _displayedSets.map((e) => e.toDraft()).toList(),
          restore: (data) => setState(
            () => _displayedSets = data.map(SetEditorData.fromDraft).toList(),
          ),
          add: add,
          addLabel: 'Add exercise',
          save: _onComplete,
          busy: _isCompleting || state.isLoading,
          child: list,
        );
      },
    );
  }
}
