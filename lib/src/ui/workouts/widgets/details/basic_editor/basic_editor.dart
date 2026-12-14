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

class BasicEditor extends StatefulWidget {
  final int workoutId;
  final List<WorkoutSetDto> initialSets;
  final Units units;

  const BasicEditor({
    super.key,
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
    final split = splitExerciseTargets(exercise?.targets, exercise?.exerciseId);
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
      targets: split.mainTargets,
      preservedOptionTargets: split.preservedOptionTargets,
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
            preservedOptionTargets: s.preservedOptionTargets,
            allowedOptionExerciseIds: const {},
            maxAllowedSets: effectiveMaxSets(s.minSets, s.maxSets),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _onComplete() async {
    if (_isCompleting) {
      return;
    }

    if (_displayedSets.any((s) => s.exerciseId == null)) {
      AppSnackBar.showError(
        context,
        'Select an exercise for all sets before completing.',
      );
      return;
    }

    if (_displayedSets.any((s) => s.targets.any((t) => t.targetReps <= 0))) {
      AppSnackBar.showError(context, 'Target reps must be greater than 0.');
      return;
    }

    setState(() {
      _isCompleting = true;
    });

    final workoutCubit = context.read<WorkoutCubit>();
    await _saveSets();

    if (mounted) {
      if (workoutCubit.state.error == null && context.canPop()) {
        context.pop();
      }

      setState(() {
        _isCompleting = false;
      });
    }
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppDynamicListInput<SetEditorData>(
              filled: true,
              items: _displayedSets,
              isLoading: false,
              addLabel: "Add Set",
              onAdd: () {
                final lastSet = _displayedSets.lastOrNull;
                setState(() {
                  _displayedSets.add(
                    SetEditorData(
                      id: null,
                      position: _displayedSets.length + 1,
                      minSets: lastSet?.minSets ?? 1,
                      maxSets: lastSet?.maxSets ?? 0,
                      minReps: lastSet?.minReps ?? 1,
                      maxReps: lastSet?.maxReps ?? 0,
                      recommendedRestSecs: lastSet?.recommendedRestSecs ?? 0,
                      maxRestSecs: lastSet?.maxRestSecs ?? 0,
                      toMaxReps: lastSet?.toMaxReps ?? false,
                      exerciseName: null,
                      exerciseId: null,
                      status: SetEditorDataStatus.initial,
                      setExerciseId: null,
                    ),
                  );
                });
                showAppModal<void>(
                  context: context,
                  builder: (dialogContext) {
                    return SetExerciseSearchModal(
                      isLoading: state.isLoading,
                      onExerciseSelected: (exercise) async {
                        if (!dialogContext.mounted) return;
                        setState(() {
                          _displayedSets.last.exerciseId = exercise.id;
                          _displayedSets.last.exerciseName = exercise.name;
                          _displayedSets.last.status =
                              SetEditorDataStatus.pending;
                        });
                        Navigator.of(dialogContext).pop();
                      },
                    );
                  },
                );
              },
              keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
              itemBuilder: (context, index, item) {
                return BasicSetEditor(
                  setData: item,
                  units: widget.units,
                  isLoading: _isCompleting || state.isLoading,
                  onExerciseChanged: (value) {
                    setState(() {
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
                  onSetsChanged: (minSets, maxSets) {
                    setState(() {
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
                        item.targetsModified = true;
                      }
                    });
                  },
                  onTargetsChanged: (updatedTargets) {
                    setState(() {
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

                    setState(() {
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

                    setState(() {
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

                    setState(() {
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

                    setState(() {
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

                    setState(() {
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

                    setState(() {
                      if (item.status != SetEditorDataStatus.pending) {
                        item.status = SetEditorDataStatus.pending;
                      }
                      item.maxRestSecs = intRest;
                    });
                  },
                  onToMaxRepsChanged: (value) {
                    setState(() {
                      if (item.status != SetEditorDataStatus.pending) {
                        item.status = SetEditorDataStatus.pending;
                      }
                      item.toMaxReps = value ?? false;
                    });
                  },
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
            ),
            SizedBox(height: sizes.halfSpacing),
            AppSaveButtons(
              isLoading: _isCompleting || state.isLoading,
              onCancel: _isCompleting
                  ? null
                  : () {
                      if (context.canPop()) {
                        context.pop();
                      }
                    },
              onSave: _isCompleting ? null : _onComplete,
            ),
          ],
        );
      },
    );
  }
}
