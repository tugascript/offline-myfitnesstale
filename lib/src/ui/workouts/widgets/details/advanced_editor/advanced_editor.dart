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
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../view_models/states/workout_state.dart';
import '../../../view_models/workout_cubit.dart';
import '../editors/exercise_target_editor_data.dart';
import './advanced_set_editor.dart';
import './complex_set_editor_data.dart';

class AdvancedEditor extends StatefulWidget {
  final int workoutId;
  final List<WorkoutSetDto> initialSets;
  final Units units;

  const AdvancedEditor({
    super.key,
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
          final split = splitExerciseTargets(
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
            targets: split.mainTargets,
            preservedOptionTargets: split.preservedOptionTargets,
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

  Future<void> _onComplete() async {
    if (_isCompleting) {
      return;
    }

    if (_displayedSets.isEmpty) {
      AppSnackBar.showError(context, 'Add at least one set before completing.');
      return;
    }

    if (_displayedSets.any((set) => set.exercises.isEmpty)) {
      AppSnackBar.showError(
        context,
        'All sets must include at least one exercise.',
      );
      return;
    }

    if (_displayedSets.any(
      (set) => set.exercises.any((exercise) => exercise.exerciseId == null),
    )) {
      AppSnackBar.showError(
        context,
        'Select a primary exercise for all set exercises.',
      );
      return;
    }

    if (_displayedSets.any(
      (set) => set.exercises.any(
        (exercise) => exercise.targets.any((target) => target.targetReps <= 0),
      ),
    )) {
      AppSnackBar.showError(context, 'Target reps must be greater than 0.');
      return;
    }

    setState(() {
      _isCompleting = true;
    });

    final normalizedSets = _normalizeSetPositions(
      List<ComplexSetEditorData>.from(_displayedSets),
    );

    final workoutCubit = context.read<WorkoutCubit>();
    await workoutCubit.batchUpsertComplexWorkoutSets(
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
                preservedOptionTargets: exercise.preservedOptionTargets,
                allowedOptionExerciseIds: exercise.alternativeExercises
                    .map((e) => e.id)
                    .toSet(),
                maxAllowedSets: effectiveMaxSets(set.minSets, set.maxSets),
              ),
            );
          }).toList(),
        );
      }).toList(),
    );

    if (mounted) {
      if (workoutCubit.state.error == null && context.canPop()) {
        context.pop();
      }

      setState(() {
        _isCompleting = false;
      });
    }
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
        if (selectedWorkout != null &&
            selectedWorkout.id == widget.workoutId &&
            !_isCompleting) {
          setState(() {
            _displayedSets = _mapSets(selectedWorkout.sets ?? []);
          });
        }
      },
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppDynamicListInput<ComplexSetEditorData>(
              filled: true,
              stackControlsOnCompact: true,
              items: _displayedSets,
              isLoading: state.isLoading || _isCompleting,
              addLabel: "Add Set",
              keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
              onAdd: () {
                final lastSet = _displayedSets.lastOrNull;
                setState(() {
                  _displayedSets.add(
                    ComplexSetEditorData(
                      id: null,
                      setType: lastSet?.setType ?? WorkoutSetType.standard,
                      position: _displayedSets.length + 1,
                      minSets: lastSet?.minSets ?? 1,
                      maxSets: lastSet?.maxSets,
                      recommendedRestSecs: lastSet?.recommendedRestSecs ?? 60,
                      maxRestSecs: lastSet?.maxRestSecs,
                      exercises: [],
                    ),
                  );
                });
              },
              onChanged: (items) {
                setState(() {
                  _displayedSets = _normalizeSetPositions(
                    List<ComplexSetEditorData>.from(items),
                  );
                });
              },
              itemBuilder: (context, index, setData) {
                return AdvancedSetEditor(
                  setData: setData,
                  units: widget.units,
                  isLoading: state.isLoading || _isCompleting,
                  onChanged: (updatedSet) {
                    setState(() {
                      _displayedSets[index] = updatedSet;
                    });
                  },
                );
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
