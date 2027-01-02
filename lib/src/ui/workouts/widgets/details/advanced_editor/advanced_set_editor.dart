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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../../data/utils/json_data.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../editors/exercise_selection_button.dart';
import '../editors/exercise_target_editor_data.dart';
import '../editors/rest_input.dart';
import '../editors/set_exercise_search_modal.dart';
import '../editors/sets_input.dart';
import '../editors/workout_summary_formatters.dart';
import './alternative_exercises_input.dart';
import './complex_set_editor_data.dart';
import './complex_set_editor_rules.dart';
import './drop_weight_calculator_modal.dart';
import './set_exercise_editor.dart';

class AdvancedSetEditor extends StatefulWidget {
  final ComplexSetEditorData setData;
  final Units units;
  final bool isLoading;
  final bool wrapInCard;
  final ValueChanged<ComplexSetEditorData>? onPromoteToPage;
  final ValueChanged<ComplexSetEditorData> onChanged;

  const AdvancedSetEditor({
    super.key,
    required this.setData,
    this.units = Units.metric,
    required this.isLoading,
    this.wrapInCard = true,
    this.onPromoteToPage,
    required this.onChanged,
  });

  @override
  State<AdvancedSetEditor> createState() => _AdvancedSetEditorState();
}

class _AdvancedSetEditorState extends State<AdvancedSetEditor> {
  final _undoSnackBar = EditorUndoSnackBarController();
  late ComplexSetEditorData _workingSetData;
  int _setTypeResetCount = 0;

  @override
  void initState() {
    super.initState();
    _workingSetData = widget.setData.copy();
  }

  @override
  void didUpdateWidget(covariant AdvancedSetEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.setData, widget.setData) &&
        !identical(_workingSetData, widget.setData)) {
      _undoSnackBar.dismiss();
      _workingSetData = widget.setData.copy();
    }
  }

  @override
  void dispose() {
    _undoSnackBar.dispose();
    super.dispose();
  }

  void _emitSetChange(void Function(ComplexSetEditorData setData) update) {
    final nextSet = _workingSetData.copy();
    update(nextSet);
    _workingSetData = nextSet;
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

  bool _isSharedExerciseSetType(WorkoutSetType type) =>
      type.sharesSingleExercise;

  bool _isSingleExercisePickerSetType(WorkoutSetType type) =>
      type == WorkoutSetType.standard || _isSharedExerciseSetType(type);

  Widget _buildExerciseEditor(
    ComplexSetEditorData setData,
    int index,
    ComplexSetExerciseEditorData exerciseData, {
    ComplexSetExerciseEditorData Function()? readLatest,
    ValueChanged<ComplexSetExerciseEditorData>? onReplace,
    bool lockExercise = false,
    bool padded = true,
  }) {
    void update(void Function(ComplexSetExerciseEditorData) change) {
      if (onReplace == null) {
        _updateExerciseAtIndex(index, change);
      } else {
        final next = (readLatest?.call() ?? exerciseData).copy();
        change(next);
        onReplace(next);
      }
    }

    return SetExerciseEditor(
      exerciseData: exerciseData,
      maxAllowedSets: effectiveMaxSets(setData.minSets, setData.maxSets),
      units: widget.units,
      isLoading: widget.isLoading,
      lockExercise: lockExercise,
      padded: padded,
      onExerciseChanged: (value) {
        update((exercise) {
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
      onRepsChanged: (minReps, maxReps, toMaxReps) {
        update((exercise) {
          exercise.minReps = minReps;
          exercise.maxReps = maxReps;
          exercise.toMaxReps = toMaxReps;
        });
      },
      onMinRepsChanged: (value) {
        final parsed = int.tryParse(value);
        if (parsed == null) {
          return;
        }
        update((exercise) {
          exercise.minReps = parsed;
        });
      },
      onMaxRepsChanged: (value) {
        final parsed = int.tryParse(value);
        update((exercise) {
          exercise.maxReps = value.isEmpty ? null : parsed;
        });
      },
      onToMaxRepsChanged: (value) {
        update((exercise) {
          exercise.toMaxReps = value ?? false;
        });
      },
      onDifficultyTypeChanged: (type) {
        update((exercise) {
          int? value = exercise.difficulty?.value;
          if (type != null &&
              (value == null ||
                  value < type.minValue ||
                  value > type.maxValue)) {
            value = type.defaultValue;
          }

          exercise.difficulty = _buildDifficulty(type: type, value: value);
        });
      },
      onDifficultyValueChanged: (value) {
        final parsed = int.tryParse(value);
        update((exercise) {
          final type = exercise.difficulty?.type;
          exercise.difficulty = _buildDifficulty(
            type: type,
            value: value.isEmpty ? null : parsed,
          );
        });
      },
      onAlternativeExercisesChanged: (value) {
        update((exercise) {
          exercise.alternativeExercises = value;
        });
      },
      onTargetsChanged: (updatedTargets) {
        update((exercise) {
          exercise.targets = updatedTargets;
          exercise.targetsModified = true;
        });
      },
    );
  }

  int _capacityFor(WorkoutSetType type) => switch (type) {
    WorkoutSetType.standard => 1,
    WorkoutSetType.drop => 5,
    WorkoutSetType.superSet => 3,
    WorkoutSetType.giant || WorkoutSetType.pyramid => 6,
    WorkoutSetType.circuit => 10,
  };

  void _applyTopLevelExercise(ExerciseDto value) {
    final muscleGroup = value
        .getDetails<StrengthExerciseDetails>()
        ?.muscleGroup;
    final first = _workingSetData.exercises.firstOrNull;
    if (first != null && first.exerciseId == value.id) {
      return;
    }
    _undoSnackBar.dismiss();
    _emitSetChange((next) {
      if (next.exercises.isEmpty) {
        next.exercises = [
          ComplexSetExerciseEditorData(
            id: null,
            position: 1,
            minReps: 8,
            maxReps: 12,
            toMaxReps: false,
            exerciseId: value.id,
            exerciseName: value.name,
            exerciseMuscleGroup: muscleGroup,
            alternativeExercises: const {},
          ),
        ];
        return;
      }
      final step1 = next.exercises.first;
      if (step1.exerciseId != null &&
          step1.exerciseId != value.id &&
          step1.targets.isNotEmpty) {
        step1.targets = [];
        step1.targetsModified = true;
      }
      step1.exerciseId = value.id;
      step1.exerciseName = value.name;
      step1.exerciseMuscleGroup = muscleGroup;
      step1.alternativeExercises = Set<AlternativeExerciseData>.from(
        step1.alternativeExercises,
      )..removeWhere((alt) => alt.id == value.id);
      syncSharedExercise(next);
    });
  }

  Widget _buildSharedExerciseControls(ComplexSetEditorData setData) {
    final sizes = context.appSizes;
    final first = setData.exercises.firstOrNull;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExerciseSelectionButton(
          exerciseName: first?.exerciseName,
          onPressed: () {
            if (widget.isLoading) return;
            showAppModal<void>(
              context: context,
              builder: (dialogContext) {
                return SetExerciseSearchModal(
                  isLoading: widget.isLoading,
                  onExerciseSelected: (exercise) {
                    if (ModalRoute.of(dialogContext)?.isCurrent != true) {
                      return;
                    }
                    _applyTopLevelExercise(exercise);
                    Navigator.of(dialogContext).pop();
                  },
                );
              },
            );
          },
        ),
        if (first != null && first.exerciseId != null) ...[
          SizedBox(height: sizes.halfSpacing),
          AlternativeExercisesInput(
            exerciseData: first,
            isLoading: widget.isLoading,
            onAlternativesChanged: (alternatives) {
              _emitSetChange((next) {
                if (next.exercises.isEmpty) return;
                next.exercises.first.alternativeExercises = alternatives;
                syncSharedExercise(next);
              });
            },
          ),
        ],
      ],
    );
  }

  Future<void> _openDropWeightCalculator(ComplexSetEditorData setData) async {
    if (widget.isLoading || setData.exercises.length < 2) return;
    final first = setData.exercises.first;
    final firstDefault =
        first.targets.where((t) => t.setNumber == null).firstOrNull ??
        first.targets.where((t) => t.setNumber == 1).firstOrNull;
    final hasOverrides = setData.exercises.any(
      (step) => step.targets.any((t) => t.setNumber != null),
    );
    final weights = await showAppModal<List<int>>(
      context: context,
      builder: (_) => DropWeightCalculatorModal(
        dropCount: setData.exercises.length - 1,
        units: widget.units,
        initialWorkingWeightGrams: firstDefault?.targetWeight,
        hasPerSetOverrides: hasOverrides,
      ),
    );
    if (!mounted || weights == null) return;
    _emitSetChange((next) {
      for (int i = 0; i < next.exercises.length && i < weights.length; i++) {
        final step = next.exercises[i];
        final existing =
            step.targets.where((t) => t.setNumber == null).firstOrNull ??
            step.targets.where((t) => t.setNumber == 1).firstOrNull;
        final resolvedReps = (existing != null && existing.targetReps > 0)
            ? existing.targetReps
            : step.minReps.clamp(1, 99);
        step.targets = [
          ExerciseTargetEditorData(
            setNumber: null,
            targetReps: resolvedReps,
            targetWeight: weights[i],
          ),
        ];
        step.targetsModified = true;
      }
    });
  }

  String _stepTitle(ComplexSetEditorData setData, int index) {
    if (setData.setType == WorkoutSetType.drop) {
      return index == 0 ? 'Working Set' : 'Drop $index';
    }
    if (setData.setType == WorkoutSetType.pyramid) {
      return 'Step ${index + 1}';
    }
    return setData.exercises[index].exerciseName ?? 'Select exercise';
  }

  String _stepSummary(ComplexSetExerciseEditorData exerciseData) {
    final repsStr = formatRepCountRange(
      exerciseData.minReps,
      exerciseData.maxReps,
      toMaxReps: exerciseData.toMaxReps,
    );
    final difficulty = exerciseData.difficulty;
    final difficultyStr = difficulty == null
        ? ''
        : ' · ${difficulty.type.value} ${difficulty.value}${difficulty.type == WorkoutSetExerciseDifficultyType.rmp ? '%' : ''}';
    return '$repsStr$difficultyStr${formatDraftTargets(exerciseData.targets, widget.units)}';
  }

  Widget _buildSettingsFields(ComplexSetEditorData setData) {
    final sizes = context.appSizes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDropdown<WorkoutSetType>(
          key: ValueKey((setData.setType, _setTypeResetCount)),
          isLoading: widget.isLoading,
          value: setData.setType,
          emptyLabel: "Set Type",
          labelText: "Set Type",
          showEmptyValue: false,
          items: WorkoutSetType.values
              .where((t) => _remaining(setData, type: t) >= 0)
              .toList(),
          labelBuilder: EnumDisplayNames.getSetTypeDisplayName,
          onChanged: (setType) async {
            if (widget.isLoading ||
                setType == null ||
                setType == setData.setType) {
              return;
            }
            if (setType.sharesSingleExercise && setData.exercises.length > 1) {
              final primaryId = setData.exercises.first.exerciseId;
              final hasDistinct = setData.exercises
                  .skip(1)
                  .any((e) => e.exerciseId != primaryId);
              if (hasDistinct) {
                final confirmed = await showAppConfirmationDialog(
                  context: context,
                  title:
                      'Switch to ${EnumDisplayNames.getSetTypeDisplayName(setType)}?',
                  content: 'All steps will use the first exercise and other exercises\' targets will be cleared.',
                  confirmLabel: 'Switch',
                  isDestructive: true,
                );
                if (!mounted) return;
                if (confirmed != true) {
                  setState(() => _setTypeResetCount++);
                  return;
                }
              }
            }
            if (widget.onPromoteToPage != null &&
                setType != WorkoutSetType.standard) {
              _undoSnackBar.dismiss();
              final nextSet = _workingSetData.copy();
              nextSet.setType = setType;
              syncSharedExercise(nextSet);
              setState(() => _setTypeResetCount++);
              widget.onPromoteToPage!(nextSet);
              return;
            }
            _undoSnackBar.dismiss();
            _emitSetChange((setData) {
              setData.setType = setType;
              syncSharedExercise(setData);
            });
          },
          filled: true,
        ),
        SizedBox(height: sizes.halfSpacing),
        AppResponsiveFields(
          children: [
            SetsInput(
              initialMinSets: setData.minSets,
              initialMaxSets: setData.maxSets,
              onSetsChanged: (minSets, maxSets) async {
                if (_workingSetData.exercises.any(
                  (e) => pruneTargetsToMaxSets(
                    e.targets,
                    effectiveMaxSets(minSets, maxSets),
                  ).pruned,
                )) {
                  final yes = await showAppConfirmationDialog(
                    context: context,
                    title: 'Reduce sets?',
                    content: 'Individual targets beyond the new set count will be removed.',
                    confirmLabel: 'Reduce',
                    isDestructive: true,
                  );
                  if (!mounted || yes != true) return;
                }
                _undoSnackBar.dismiss();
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
                    }
                  }
                });
              },
            ),
            RestInput(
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
          ],
        ),
      ],
    );
  }

  Widget _buildExercisesList(ComplexSetEditorData setData) {
    final colors = context.appColors;
    final isShared = _isSharedExerciseSetType(setData.setType);
    final addLabel = switch (setData.setType) {
      WorkoutSetType.drop => 'Add Drop',
      WorkoutSetType.pyramid => 'Add Step',
      _ => 'Add Exercise',
    };
    final deleteTitle = isShared ? 'Delete step?' : 'Delete exercise?';
    final deleteContent = isShared
        ? 'Remove this step from the group?'
        : 'Remove this exercise from the group?';

    return AppDynamicListInput<ComplexSetExerciseEditorData>(
      filled: true,
      cardWrapped: widget.wrapInCard,
      itemBorderColor: (_) => colors.borderSubtle,
      items: setData.exercises,
      duplicate: (v) => v.copy(clearIds: true),
      confirmDelete: (_) => confirmEditorItemDelete(
        context,
        title: deleteTitle,
        content: deleteContent,
      ),
      onDeleted: (oldIndex, entry) {
        final snapshot = entry.copy();
        final postDeleteLength = _workingSetData.exercises.length;
        final restoreLimit = math.max(
          _capacityFor(_workingSetData.setType),
          postDeleteLength + 1,
        );
        final capturedType = _workingSetData.setType;
        _undoSnackBar.show(
          context,
          message: isShared ? 'Step removed' : 'Exercise removed',
          onUndo: () {
            if (!mounted || widget.isLoading) return;
            final currentCap = _capacityFor(_workingSetData.setType);
            final effectiveLimit = _workingSetData.setType == capturedType
                ? restoreLimit
                : currentCap;
            if (_workingSetData.exercises.length >= effectiveLimit ||
                _workingSetData.exercises.any(
                  (e) =>
                      e.internalId == snapshot.internalId ||
                      (snapshot.id != null && e.id == snapshot.id),
                )) {
              return;
            }
            _emitSetChange((next) {
              final restored = snapshot.copy();
              if (next.setType.sharesSingleExercise &&
                  next.exercises.isNotEmpty) {
                final first = next.exercises.first;
                if (restored.exerciseId != first.exerciseId) {
                  restored.targets = [];
                  restored.targetsModified = true;
                }
                restored.exerciseId = first.exerciseId;
                restored.exerciseName = first.exerciseName;
                restored.exerciseMuscleGroup = first.exerciseMuscleGroup;
                restored.alternativeExercises =
                    Set<AlternativeExerciseData>.from(
                      first.alternativeExercises,
                    );
              }
              final insertIdx = oldIndex.clamp(0, next.exercises.length);
              next.exercises.insert(insertIdx, restored);
              _normalizeExercisePositions(next.exercises);
              syncSharedExercise(next);
            });
          },
        );
      },
      onReorder: (_, _) => _undoSnackBar.dismiss(),
      onDuplicated: _undoSnackBar.dismiss,
      isLoading: widget.isLoading,
      addEnabled: _addExerciseButtonEnabled(setData),
      addLabel: addLabel,
      keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
      onAdd: () {
        _undoSnackBar.dismiss();
        _addExerciseLogic(context, setData);
      },
      onChanged: (items) {
        if (items.length > _workingSetData.exercises.length &&
            _remaining(_workingSetData) <= 0) {
          AppSnackBar.showError(context, 'This group is full.');
          return;
        }
        _emitSetChange((setData) {
          setData.exercises = _normalizeExercisePositions(
            List<ComplexSetExerciseEditorData>.from(items),
          );
        });
      },
      itemBuilder: (context, index, exerciseData) {
        void commit(ComplexSetExerciseEditorData entry) =>
            _emitSetChange((group) {
              final targetIndex = group.exercises.indexWhere(
                (e) => e.internalId == entry.internalId,
              );
              if (targetIndex != -1) {
                group.exercises[targetIndex] = entry;
                if (targetIndex == 0) {
                  syncSharedExercise(group);
                }
              }
            });
        if (setData.setType == WorkoutSetType.standard) {
          return _buildExerciseEditor(setData, index, exerciseData);
        }
        return EditorItem<ComplexSetExerciseEditorData>(
          title: _stepTitle(setData, index),
          summary: _stepSummary(exerciseData),
          style: EditorFormStyle.sheet,
          guardSheetDismiss: true,
          copy: () => exerciseData.copy(),
          form: (_, current, replace) {
            var latest = current;
            return _buildExerciseEditor(
              setData,
              index,
              latest,
              readLatest: () => latest,
              lockExercise: isShared,
              padded: false,
              onReplace: (next) {
                latest = next;
                replace(next);
              },
            );
          },
          commit: commit,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final setData = widget.setData;
    final isShared = _isSharedExerciseSetType(setData.setType);
    final showWeightDropsButton =
        setData.setType == WorkoutSetType.drop &&
        setData.exercises.length >= 2 &&
        setData.exercises.first.exerciseId != null;

    final exercisesBody = setData.setType == WorkoutSetType.standard
        ? (setData.exercises.isEmpty
              ? AppOutlinedButton(
                  label: 'Add Exercise',
                  icon: Icons.add,
                  fullWidth: true,
                  isLoading: widget.isLoading,
                  onPressed: _addExerciseButtonEnabled(setData)
                      ? () => _addExerciseLogic(context, setData)
                      : null,
                )
              : widget.wrapInCard
              ? AppCard(
                  fullWidth: true,
                  child: _buildExerciseEditor(
                    setData,
                    0,
                    setData.exercises.first,
                  ),
                )
              : _buildExerciseEditor(
                  setData,
                  0,
                  setData.exercises.first,
                  padded: false,
                ))
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showWeightDropsButton) ...[
                AppOutlinedButton(
                  key: const ValueKey('weight-drops-calculator-button'),
                  label: 'Weight drops (%)',
                  icon: Icons.percent,
                  isDense: true,
                  fullWidth: true,
                  onPressed: widget.isLoading
                      ? null
                      : () => _openDropWeightCalculator(setData),
                ),
                SizedBox(height: sizes.halfSpacing),
              ],
              _buildExercisesList(setData),
            ],
          );

    if (!widget.wrapInCard) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSettingsFields(setData),
          if (isShared) ...[
            SizedBox(height: sizes.halfSpacing),
            _buildSharedExerciseControls(setData),
          ],
          SizedBox(height: sizes.spacing),
          const AppDivider(),
          SizedBox(height: sizes.spacing),
          exercisesBody,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFormSection(
          title: 'Set Settings',
          icon: Icons.tune,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSettingsFields(setData),
              if (isShared) ...[
                SizedBox(height: sizes.halfSpacing),
                _buildSharedExerciseControls(setData),
              ],
            ],
          ),
        ),
        SizedBox(height: sizes.spacing),
        AppFormSection(
          wrapInCard: false,
          title: isShared ? 'Steps' : 'Exercises',
          icon: Icons.fitness_center,
          trailing: AppBadge(
            label: '${setData.exercises.length}',
            color: colors.textSubtle,
            isCompact: true,
          ),
          child: exercisesBody,
        ),
      ],
    );
  }

  bool _addExerciseButtonEnabled(ComplexSetEditorData setData) {
    if (_isSharedExerciseSetType(setData.setType) &&
        setData.exercises.firstOrNull?.exerciseId == null) {
      return false;
    }
    return _remaining(setData) > 0;
  }

  int _remaining(ComplexSetEditorData data, {WorkoutSetType? type}) =>
      _capacityFor(type ?? data.setType) - data.exercises.length;
  void _openExercisePicker(
    BuildContext context, {
    required ComplexSetExerciseEditorData? lastExercise,
    required WorkoutSetType setType,
  }) {
    showAppModal<void>(
      context: context,
      builder: (dialogContext) {
        ComplexSetExerciseEditorData createEntry(
          ExerciseDto exercise,
          int position,
        ) {
          return ComplexSetExerciseEditorData(
            id: null,
            position: position,
            minReps: lastExercise?.minReps ?? 8,
            maxReps: lastExercise == null ? 12 : lastExercise.maxReps,
            toMaxReps: lastExercise?.toMaxReps ?? false,
            exerciseId: exercise.id,
            exerciseName: exercise.name,
            exerciseMuscleGroup: exercise
                .getDetails<StrengthExerciseDetails>()
                ?.muscleGroup,
            alternativeExercises: const {},
            difficulty: null,
          );
        }

        void addMany(List<ExerciseDto> exercises) {
          if (exercises.isEmpty) return;
          _emitSetChange((setData) {
            for (final exercise in exercises) {
              setData.exercises.add(
                createEntry(exercise, setData.exercises.length + 1),
              );
            }
          });
        }

        final singleSelect = _isSingleExercisePickerSetType(setType);
        return SetExerciseSearchModal(
          isLoading: widget.isLoading,
          capacity: singleSelect ? 1 : _remaining(_workingSetData),
          onSelected: singleSelect
              ? null
              : (values) {
                  if (ModalRoute.of(dialogContext)?.isCurrent != true) {
                    return;
                  }
                  addMany(values);
                  Navigator.of(dialogContext).pop();
                },
          onExerciseSelected: (e) {
            if (ModalRoute.of(dialogContext)?.isCurrent != true) {
              return;
            }
            addMany([e]);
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
    final firstExercise = setData.exercises.firstOrNull;
    final lastExercise = setData.exercises.lastOrNull;
    if (firstExercise == null || lastExercise == null) {
      _openExercisePicker(context, lastExercise: null, setType: setType);
      return;
    }

    switch (setType) {
      case WorkoutSetType.standard:
        return;
      case WorkoutSetType.drop:
        _emitSetChange((setData) {
          final toMax = setData.exercises.length >= 2 || lastExercise.toMaxReps;
          final minReps = (lastExercise.minReps - 2).clamp(1, 99);
          final maxReps = toMax || lastExercise.maxReps == null
              ? null
              : (lastExercise.maxReps! - 2).clamp(minReps, 99);

          setData.exercises.add(
            ComplexSetExerciseEditorData(
              id: null,
              position: setData.exercises.length + 1,
              minReps: minReps,
              maxReps: maxReps,
              toMaxReps: toMax,
              exerciseId: firstExercise.exerciseId,
              exerciseName: firstExercise.exerciseName,
              exerciseMuscleGroup: firstExercise.exerciseMuscleGroup,
              alternativeExercises: Set<AlternativeExerciseData>.from(
                firstExercise.alternativeExercises,
              ),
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
          final toMax = lastExercise.toMaxReps;
          final minReps = (lastExercise.minReps + 2).clamp(1, 99);
          final maxReps = toMax || lastExercise.maxReps == null
              ? null
              : (lastExercise.maxReps! + 2).clamp(minReps, 99);
          setData.exercises.add(
            ComplexSetExerciseEditorData(
              id: null,
              position: setData.exercises.length + 1,
              minReps: minReps,
              maxReps: maxReps,
              toMaxReps: toMax,
              exerciseId: firstExercise.exerciseId,
              exerciseName: firstExercise.exerciseName,
              exerciseMuscleGroup: firstExercise.exerciseMuscleGroup,
              alternativeExercises: Set<AlternativeExerciseData>.from(
                firstExercise.alternativeExercises,
              ),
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
