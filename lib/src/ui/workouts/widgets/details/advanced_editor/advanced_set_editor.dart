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

import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../../data/utils/json_data.dart';
import '../../../../core/design_system/design_system.dart';
import '../editors/exercise_target_editor_data.dart';
import '../editors/rest_input.dart';
import '../editors/set_exercise_search_modal.dart';
import '../editors/sets_input.dart';
import './complex_set_editor_data.dart';
import './set_exercise_editor.dart';

class AdvancedSetEditor extends StatefulWidget {
  final ComplexSetEditorData setData;
  final Units units;
  final bool isLoading;
  final ValueChanged<ComplexSetEditorData> onChanged;

  const AdvancedSetEditor({
    super.key,
    required this.setData,
    this.units = Units.metric,
    required this.isLoading,
    required this.onChanged,
  });

  @override
  State<AdvancedSetEditor> createState() => _AdvancedSetEditorState();
}

class _AdvancedSetEditorState extends State<AdvancedSetEditor> {
  late ComplexSetEditorData _workingSetData;

  ComplexSetEditorData _cloneSetData(ComplexSetEditorData source) {
    return ComplexSetEditorData(
      internalId: source.internalId,
      id: source.id,
      position: source.position,
      minSets: source.minSets,
      maxSets: source.maxSets,
      recommendedRestSecs: source.recommendedRestSecs,
      maxRestSecs: source.maxRestSecs,
      setType: source.setType,
      exercises: source.exercises
          .map(
            (exercise) => ComplexSetExerciseEditorData(
              internalId: exercise.internalId,
              id: exercise.id,
              position: exercise.position,
              minReps: exercise.minReps,
              maxReps: exercise.maxReps,
              toMaxReps: exercise.toMaxReps,
              difficulty: exercise.difficulty,
              exerciseId: exercise.exerciseId,
              exerciseName: exercise.exerciseName,
              exerciseMuscleGroup: exercise.exerciseMuscleGroup,
              alternativeExercises: Set<AlternativeExerciseData>.from(
                exercise.alternativeExercises,
              ),
              targets: exercise.targets.map((t) => t.copy()).toList(),
              preservedOptionTargets: List<WorkoutSetExerciseTargetInput>.from(
                exercise.preservedOptionTargets,
              ),
              targetsModified: exercise.targetsModified,
            ),
          )
          .toList(),
    );
  }

  @override
  void initState() {
    super.initState();
    _workingSetData = _cloneSetData(widget.setData);
  }

  @override
  void didUpdateWidget(covariant AdvancedSetEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _workingSetData = _cloneSetData(widget.setData);
  }

  void _emitSetChange(void Function(ComplexSetEditorData setData) update) {
    final nextSet = _cloneSetData(_workingSetData);
    update(nextSet);
    _workingSetData = _cloneSetData(nextSet);
    widget.onChanged(nextSet);
  }

  List<ComplexSetExerciseEditorData> _normalizeExercisePositions(
    List<ComplexSetExerciseEditorData> exercises,
  ) {
    for (int i = 0; i < exercises.length; i++) {
      exercises[i].position = i + 1;
    }
    return exercises;
  }

  WorkoutSetExerciseDifficulty? _buildDifficulty({
    required WorkoutSetExerciseDifficultyType? type,
    required int? value,
  }) {
    if (type == null || value == null) {
      return null;
    }

    return WorkoutSetExerciseDifficulty.create(value: value, type: type);
  }

  void _updateExerciseAtIndex(
    int index,
    void Function(ComplexSetExerciseEditorData exercise) update,
  ) {
    _emitSetChange((setData) {
      final exercise = setData.exercises[index];
      update(exercise);
      setData.exercises = _normalizeExercisePositions(setData.exercises);
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final setData = widget.setData;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDropdown<WorkoutSetType>(
            isLoading: widget.isLoading,
            value: setData.setType,
            emptyLabel: "Set Type",
            labelText: "Set Type",
            showEmptyValue: false,
            items: WorkoutSetType.values,
            labelBuilder: EnumDisplayNames.getSetTypeDisplayName,
            onChanged: (setType) {
              if (widget.isLoading || setType == null) {
                return;
              }
              _emitSetChange((setData) {
                setData.setType = setType;
              });
            },
            onSaved: (setType) {
              if (widget.isLoading || setType == null) {
                return;
              }
              _emitSetChange((setData) {
                setData.setType = setType;
              });
            },
            filled: true,
          ),
          SizedBox(height: sizes.halfSpacing),
          Row(
            children: [
              Expanded(
                child: SetsInput(
                  initialMinSets: setData.minSets,
                  initialMaxSets: setData.maxSets,
                  onSetsChanged: (minSets, maxSets) {
                    _emitSetChange((setData) {
                      setData.minSets = minSets;
                      setData.maxSets = maxSets;
                      final maxAllowed = effectiveMaxSets(minSets, maxSets);
                      for (final exercise in setData.exercises) {
                        final pruned = pruneTargetsToMaxSets(
                          exercise.targets,
                          maxAllowed,
                        );
                        if (pruned.pruned) {
                          exercise.targets = pruned.targets;
                          exercise.targetsModified = true;
                        }
                      }
                    });
                  },
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: RestInput(
                  initialRest: setData.recommendedRestSecs,
                  initialMaxRest: setData.maxRestSecs,
                  restOnChanged: (value) {
                    final parsed = int.tryParse(value);
                    if (parsed == null) {
                      return;
                    }
                    _emitSetChange((setData) {
                      setData.recommendedRestSecs = parsed;
                    });
                  },
                  maxRestOnChanged: (value) {
                    final parsed = int.tryParse(value);
                    _emitSetChange((setData) {
                      setData.maxRestSecs = value.isEmpty ? null : parsed;
                    });
                  },
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppExpandingSection(
            icon: Icons.fitness_center,
            dense: true,
            title:
                "${setData.exercises.length} exercise${setData.exercises.length == 1 ? '' : 's'}",
            titleFontSize: sizes.fontSize,
            initiallyExpanded: setData.exercises.isEmpty,
            titleFontWeight: FontWeight.w500,
            contentPadding: EdgeInsets.all(sizes.halfSpacing),
            children: [
              AppDynamicListInput<ComplexSetExerciseEditorData>(
                addButtonHeight: sizes.fontSize * 3,
                filled: true,
                items: setData.exercises,
                isLoading: widget.isLoading,
                addEnabled: _addExerciseButtonEnabled(setData),
                addLabel: "Add Exercise",
                keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
                onAdd: () => _addExerciseLogic(context, setData),
                onChanged: (items) {
                  _emitSetChange((setData) {
                    setData.exercises = _normalizeExercisePositions(
                      List<ComplexSetExerciseEditorData>.from(items),
                    );
                  });
                },
                itemBuilder: (context, index, exerciseData) {
                  return SetExerciseEditor(
                    exerciseData: exerciseData,
                    maxAllowedSets: effectiveMaxSets(
                      setData.minSets,
                      setData.maxSets,
                    ),
                    units: widget.units,
                    isLoading: widget.isLoading,
                    onExerciseChanged: (value) {
                      _updateExerciseAtIndex(index, (exercise) {
                        if (exercise.exerciseId != null &&
                            exercise.exerciseId != value.id &&
                            exercise.targets.isNotEmpty) {
                          exercise.targets = [];
                          exercise.targetsModified = true;
                        }
                        exercise.exerciseId = value.id;
                        exercise.exerciseName = value.name;
                        exercise.exerciseMuscleGroup = value
                            .getDetails<StrengthExerciseDetails>()
                            ?.muscleGroup;
                      });
                    },
                    onMinRepsChanged: (value) {
                      final parsed = int.tryParse(value);
                      if (parsed == null) {
                        return;
                      }
                      _updateExerciseAtIndex(index, (exercise) {
                        exercise.minReps = parsed;
                      });
                    },
                    onMaxRepsChanged: (value) {
                      final parsed = int.tryParse(value);
                      _updateExerciseAtIndex(index, (exercise) {
                        exercise.maxReps = value.isEmpty ? null : parsed;
                      });
                    },
                    onToMaxRepsChanged: (value) {
                      _updateExerciseAtIndex(index, (exercise) {
                        exercise.toMaxReps = value ?? false;
                      });
                    },
                    onDifficultyTypeChanged: (type) {
                      _updateExerciseAtIndex(index, (exercise) {
                        int? value = exercise.difficulty?.value;
                        if (type != null &&
                            (value == null ||
                                value < type.minValue ||
                                value > type.maxValue)) {
                          value = type.defaultValue;
                        }

                        exercise.difficulty = _buildDifficulty(
                          type: type,
                          value: value,
                        );
                      });
                    },
                    onDifficultyValueChanged: (value) {
                      final parsed = int.tryParse(value);
                      _updateExerciseAtIndex(index, (exercise) {
                        final type = exercise.difficulty?.type;
                        exercise.difficulty = _buildDifficulty(
                          type: type,
                          value: value.isEmpty ? null : parsed,
                        );
                      });
                    },
                    onAlternativeExercisesChanged: (value) {
                      _updateExerciseAtIndex(index, (exercise) {
                        exercise.alternativeExercises = value;
                      });
                    },
                    onTargetsChanged: (updatedTargets) {
                      _updateExerciseAtIndex(index, (exercise) {
                        exercise.targets = updatedTargets;
                        exercise.targetsModified = true;
                      });
                    },
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool _addExerciseButtonEnabled(ComplexSetEditorData setData) {
    switch (setData.setType) {
      case WorkoutSetType.standard:
        return setData.exercises.isEmpty;
      case WorkoutSetType.drop:
        return setData.exercises.length < 5;
      case WorkoutSetType.superSet:
        return setData.exercises.length < 3;
      case WorkoutSetType.giant:
      case WorkoutSetType.pyramid:
        return setData.exercises.length < 6;
      case WorkoutSetType.circuit:
        return setData.exercises.length < 10;
    }
  }

  void _openExercisePicker(
    BuildContext context, {
    required ComplexSetExerciseEditorData? lastExercise,
    required WorkoutSetType setType,
  }) {
    showAppModal<void>(
      context: context,
      builder: (dialogContext) {
        return SetExerciseSearchModal(
          isLoading: widget.isLoading,
          onExerciseSelected: (exercise) async {
            if (!dialogContext.mounted) {
              return;
            }

            _emitSetChange((setData) {
              setData.exercises.add(
                ComplexSetExerciseEditorData(
                  id: null,
                  position: setData.exercises.length + 1,
                  minReps: lastExercise?.minReps ?? 1,
                  maxReps: lastExercise?.maxReps,
                  toMaxReps: lastExercise?.toMaxReps ?? false,
                  exerciseId: exercise.id,
                  exerciseName: exercise.name,
                  exerciseMuscleGroup: exercise
                      .getDetails<StrengthExerciseDetails>()
                      ?.muscleGroup,
                  alternativeExercises: const {},
                  difficulty: lastExercise == null
                      ? null
                      : _calculateDifficulty(setType, lastExercise.difficulty),
                ),
              );
            });

            Navigator.of(dialogContext).pop();
          },
        );
      },
    );
  }

  void _addExerciseLogic(BuildContext context, ComplexSetEditorData setData) {
    if (!_addExerciseButtonEnabled(setData)) {
      return;
    }

    final setType = setData.setType;
    final lastExercise = setData.exercises.lastOrNull;
    if (lastExercise == null) {
      _openExercisePicker(context, lastExercise: null, setType: setType);
      return;
    }

    switch (setType) {
      case WorkoutSetType.standard:
        return;
      case WorkoutSetType.drop:
        _emitSetChange((setData) {
          final minReps = lastExercise.minReps - 2;
          final maxReps = lastExercise.maxReps != null
              ? lastExercise.maxReps! - 2
              : null;

          setData.exercises.add(
            ComplexSetExerciseEditorData(
              id: null,
              position: setData.exercises.length + 1,
              minReps: minReps > 0 ? minReps : 1,
              maxReps: maxReps != null && maxReps > 0 ? maxReps : null,
              toMaxReps:
                  setData.exercises.length >= 2 || lastExercise.toMaxReps,
              exerciseId: lastExercise.exerciseId,
              exerciseName: lastExercise.exerciseName,
              exerciseMuscleGroup: lastExercise.exerciseMuscleGroup,
              alternativeExercises: lastExercise.alternativeExercises,
              difficulty: _calculateDifficulty(
                setType,
                lastExercise.difficulty,
              ),
            ),
          );
        });
        return;
      case WorkoutSetType.pyramid:
        _emitSetChange((setData) {
          final minReps = lastExercise.minReps + 2;
          final maxReps = lastExercise.maxReps != null
              ? lastExercise.maxReps! + 2
              : null;
          setData.exercises.add(
            ComplexSetExerciseEditorData(
              id: null,
              position: setData.exercises.length + 1,
              minReps: minReps,
              maxReps: maxReps,
              toMaxReps: lastExercise.toMaxReps,
              exerciseId: lastExercise.exerciseId,
              exerciseName: lastExercise.exerciseName,
              exerciseMuscleGroup: lastExercise.exerciseMuscleGroup,
              alternativeExercises: lastExercise.alternativeExercises,
              difficulty: _calculateDifficulty(
                setType,
                lastExercise.difficulty,
              ),
            ),
          );
        });
        return;
      case WorkoutSetType.superSet:
      case WorkoutSetType.giant:
      case WorkoutSetType.circuit:
        _openExercisePicker(
          context,
          lastExercise: lastExercise,
          setType: setType,
        );
        return;
    }
  }

  WorkoutSetExerciseDifficulty? _calculateDifficulty(
    WorkoutSetType setType,
    WorkoutSetExerciseDifficulty? prevDifficulty,
  ) {
    if (prevDifficulty == null) {
      return null;
    }

    return switch (setType) {
      WorkoutSetType.standard => null,
      WorkoutSetType.drop => WorkoutSetExerciseDifficulty(
        type: prevDifficulty.type,
        value: _stepDifficultyValue(
          prevDifficulty.type,
          prevDifficulty.value,
          isDrop: true,
        ),
      ),
      WorkoutSetType.pyramid => WorkoutSetExerciseDifficulty(
        type: prevDifficulty.type,
        value: _stepDifficultyValue(
          prevDifficulty.type,
          prevDifficulty.value,
          isDrop: false,
        ),
      ),
      WorkoutSetType.superSet ||
      WorkoutSetType.giant ||
      WorkoutSetType.circuit => prevDifficulty,
    };
  }

  int _stepDifficultyValue(
    WorkoutSetExerciseDifficultyType type,
    int prevVal, {
    required bool isDrop,
  }) {
    final delta = switch (type) {
      WorkoutSetExerciseDifficultyType.rir => -1,
      WorkoutSetExerciseDifficultyType.rpe => 1,
      WorkoutSetExerciseDifficultyType.rmp => isDrop ? -10 : 10,
    };
    return (prevVal + delta).clamp(type.minValue, type.maxValue);
  }
}
