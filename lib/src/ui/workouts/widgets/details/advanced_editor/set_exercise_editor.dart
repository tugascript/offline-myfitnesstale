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

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/json_data.dart';
import '../../../../core/design_system/design_system.dart';
import '../editors/exercise_selection_button.dart';
import '../editors/exercise_target_editor_data.dart';
import '../editors/exercise_targets_input.dart';
import '../editors/reps_input.dart';
import '../editors/set_exercise_search_modal.dart';
import './alternative_exercises_input.dart';
import './complex_set_editor_data.dart';

class SetExerciseEditor extends StatelessWidget {
  final ComplexSetExerciseEditorData exerciseData;
  final int maxAllowedSets;
  final Units units;
  final bool isLoading;
  final ValueChanged<ExerciseDto>? onExerciseChanged;
  final ValueChanged<String>? onMinRepsChanged;
  final ValueChanged<String>? onMaxRepsChanged;
  final ValueChanged<bool?>? onToMaxRepsChanged;
  final void Function(int minReps, int? maxReps, bool toMaxReps)? onRepsChanged;
  final ValueChanged<WorkoutSetExerciseDifficultyType?>?
  onDifficultyTypeChanged;
  final ValueChanged<String>? onDifficultyValueChanged;
  final ValueChanged<Set<AlternativeExerciseData>>?
  onAlternativeExercisesChanged;
  final ValueChanged<List<ExerciseTargetEditorData>>? onTargetsChanged;
  final bool lockExercise;

  const SetExerciseEditor({
    super.key,
    required this.exerciseData,
    this.maxAllowedSets = 1,
    this.units = Units.metric,
    required this.isLoading,
    this.lockExercise = false,
    this.onExerciseChanged,
    this.onMinRepsChanged,
    this.onMaxRepsChanged,
    this.onToMaxRepsChanged,
    this.onRepsChanged,
    this.onDifficultyTypeChanged,
    this.onDifficultyValueChanged,
    this.onAlternativeExercisesChanged,
    this.onTargetsChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final difficulty = exerciseData.difficulty;

    return Material(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: EdgeInsets.all(sizes.padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepsInput(
              initialMinReps: exerciseData.minReps,
              initialMaxReps: exerciseData.maxReps,
              minRepsOnChanged: onMinRepsChanged,
              maxRepsOnChanged: onMaxRepsChanged,
              toMaxReps: exerciseData.toMaxReps,
              onToMaxRepsChanged: onToMaxRepsChanged,
              onRepsChanged: onRepsChanged,
            ),
            if (!lockExercise) ...[
              SizedBox(height: sizes.halfSpacing),
              ExerciseSelectionButton(
                exerciseName: exerciseData.exerciseName,
                onPressed: () {
                  if (onExerciseChanged == null) {
                    return;
                  }

                  showAppModal<void>(
                    context: context,
                    builder: (dialogContext) {
                      return SetExerciseSearchModal(
                        isLoading: isLoading,
                        onExerciseSelected: (exercise) {
                          onExerciseChanged!(exercise);
                          Navigator.of(dialogContext).pop();
                        },
                      );
                    },
                  );
                },
              ),
            ],
            SizedBox(height: sizes.halfSpacing),
            _DifficultyInput(
              difficulty: difficulty,
              onDifficultyValueChanged: onDifficultyValueChanged,
              isLoading: isLoading,
              onDifficultyTypeChanged: onDifficultyTypeChanged,
            ),
            if (exerciseData.exerciseId != null) ...[
              if (!lockExercise) ...[
                SizedBox(height: sizes.halfSpacing),
                AlternativeExercisesInput(
                  exerciseData: exerciseData,
                  isLoading: isLoading,
                  onAlternativesChanged: onAlternativeExercisesChanged,
                ),
              ],
              SizedBox(height: sizes.halfSpacing),
              ExerciseTargetsInput(
                targets: exerciseData.targets,
                maxAllowedSets: maxAllowedSets,
                minReps: exerciseData.minReps > 0 ? exerciseData.minReps : 1,
                maxReps: exerciseData.maxReps,
                toMaxReps: exerciseData.toMaxReps,
                units: units,
                isLoading: isLoading,
                onChanged: onTargetsChanged,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DifficultyInput extends StatelessWidget {
  final WorkoutSetExerciseDifficulty? difficulty;
  final ValueChanged<String>? onDifficultyValueChanged;
  final bool isLoading;
  final ValueChanged<WorkoutSetExerciseDifficultyType?>?
  onDifficultyTypeChanged;

  const _DifficultyInput({
    required this.difficulty,
    required this.onDifficultyValueChanged,
    required this.isLoading,
    required this.onDifficultyTypeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: _DifficultyTypeInput(
            label: "Difficulty",
            initialValue: difficulty?.value.toString() ?? "",
            difficultyType: difficulty?.type,
            onChanged: onDifficultyValueChanged,
            enabled: !isLoading,
          ),
        ),
        SizedBox(width: sizes.halfSpacing),
        Expanded(
          flex: 3,
          child: AppDropdown<WorkoutSetExerciseDifficultyType>(
            isLoading: isLoading,
            value: difficulty?.type,
            emptyLabel: "None",
            items: WorkoutSetExerciseDifficultyType.values,
            labelBuilder: (s) => s.value,
            onChanged: (v) {
              if (isLoading) {
                return;
              }
              onDifficultyTypeChanged?.call(v);
            },
            onSaved: (v) {
              if (isLoading) {
                return;
              }
              onDifficultyTypeChanged?.call(v);
            },
            filled: true,
          ),
        ),
      ],
    );
  }
}

class _DifficultyTypeInput extends StatelessWidget {
  final String label;
  final String initialValue;
  final WorkoutSetExerciseDifficultyType? difficultyType;
  final ValueChanged<String>? onChanged;
  final bool enabled;

  const _DifficultyTypeInput({
    required this.label,
    required this.initialValue,
    required this.difficultyType,
    required this.onChanged,
    required this.enabled,
  });

  String _formatValue(String val, WorkoutSetExerciseDifficultyType? type) {
    if (val.isEmpty) return val;
    if (type == WorkoutSetExerciseDifficultyType.rmp) {
      final parsed = double.tryParse(val);
      if (parsed != null && !val.endsWith('%')) {
        return '${parsed.toInt()}%';
      }
    }
    return val;
  }

  (int, int, int) _getRanges() {
    switch (difficultyType) {
      case WorkoutSetExerciseDifficultyType.rir:
        return (0, 5, 0);
      case WorkoutSetExerciseDifficultyType.rpe:
        return (1, 10, 8);
      case WorkoutSetExerciseDifficultyType.rmp:
        return (50, 100, 75);
      case null:
        return (0, 10, 0);
    }
  }

  String _getHelperText(WorkoutSetExerciseDifficultyType type) {
    switch (type) {
      case WorkoutSetExerciseDifficultyType.rir:
        return "(0 is hardest, 5 is easiest)";
      case WorkoutSetExerciseDifficultyType.rpe:
        return "(1 is easiest, 10 is hardest)";
      case WorkoutSetExerciseDifficultyType.rmp:
        return "(percentage of your 1-rep max)";
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    if (difficultyType == null) {
      return AppTextFormField(
        readOnly: true,
        enabled: false,
        labelText: "Difficulty",
        filled: true,
        prefixIcon: Icon(Icons.bolt, size: sizes.iconSm),
      );
    }

    final displayValue = _formatValue(initialValue, difficultyType);
    final type = difficultyType!;

    return AppTextFormField(
      key: ValueKey('$label:$displayValue'),
      initialValue: displayValue,
      readOnly: true,
      enabled: enabled,
      labelText: label,
      hintText: 'Value',
      filled: true,
      prefixIcon: Icon(Icons.bolt, size: sizes.iconSm),
      suffixIcon: Icon(Icons.unfold_more, size: sizes.iconSm),
      onTap: !enabled
          ? null
          : () async {
              final (minVal, maxVal, defaultVal) = _getRanges();
              final numStr = displayValue.replaceAll('%', '');
              final initial = (int.tryParse(numStr) ?? defaultVal).clamp(
                minVal,
                maxVal,
              );

              final result = await showAppWheelPicker(
                context: context,
                title: 'Difficulty',
                headerExtra: Text(
                  _getHelperText(type),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.textSubtle,
                  ),
                ),
                columns: [
                  AppWheelColumn(
                    minValue: minVal,
                    maxValue: maxVal,
                    initialValue: initial,
                  ),
                ],
              );

              if (!context.mounted) return;
              if (result != null) {
                onChanged?.call(result.first.toString());
              }
            },
    );
  }
}
