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

import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../core/design_system/design_system.dart';
import '../workout_set_exercise_difficulty_input.dart';

class ActiveSetExerciseLog extends StatefulWidget {
  final Units units;
  final bool isLoading;

  final WorkoutSetExerciseDifficultyType initialDifficultyType;
  final int initialDifficultyValue;
  final int workoutSetExerciseId;
  final int exerciseId;
  final int setNumber;
  final double initialWeight;
  final int initialReps;
  final bool isOptional;

  final void Function({
    required double weight,
    required int reps,
    required WorkoutSetExerciseDifficulty difficulty,
  })
  onLogSet;
  final VoidCallback onSkip;

  const ActiveSetExerciseLog({
    super.key,
    required this.units,
    required this.initialDifficultyType,
    required this.initialDifficultyValue,
    required this.workoutSetExerciseId,
    required this.exerciseId,
    this.setNumber = 1,
    this.initialWeight = 0,
    this.initialReps = 0,
    required this.isLoading,
    required this.onLogSet,
    required this.onSkip,
    required this.isOptional,
  });

  @override
  State<ActiveSetExerciseLog> createState() => _ActiveSetExerciseLogState();
}

class _ActiveSetExerciseLogState extends State<ActiveSetExerciseLog> {
  static const List<double> _decimalValues = [0.0, 0.25, 0.5, 0.75];
  static const List<String> _decimalLabels = ['.00', '.25', '.50', '.75'];

  int _weightHundreds = 0;
  int _weightTens = 0;
  double _weightDecimals = 0.0;
  int _reps = 0;

  late WorkoutSetExerciseDifficultyType _difficultyType;
  late int _difficultyValue;

  @override
  void initState() {
    super.initState();
    _difficultyType = widget.initialDifficultyType;
    _difficultyValue = widget.initialDifficultyValue;
    _applyInitialValues();
  }

  @override
  void didUpdateWidget(covariant ActiveSetExerciseLog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutSetExerciseId != widget.workoutSetExerciseId ||
        oldWidget.exerciseId != widget.exerciseId ||
        oldWidget.setNumber != widget.setNumber ||
        oldWidget.initialWeight != widget.initialWeight ||
        oldWidget.initialReps != widget.initialReps) {
      _applyInitialValues();
      _difficultyType = widget.initialDifficultyType;
      _difficultyValue = widget.initialDifficultyValue;
    }
  }

  void _applyInitialValues() {
    final roundedWeight = (widget.initialWeight * 4).round() / 4;
    final integerWeight = roundedWeight.truncate();
    _weightHundreds = integerWeight ~/ 100;
    _weightTens = integerWeight % 100;
    _weightDecimals = roundedWeight - integerWeight;
    _reps = widget.initialReps;
  }

  String _formatWeight() {
    final total = (_weightHundreds * 100) + _weightTens + _weightDecimals;
    return total.toStringAsFixed(2).replaceAll(RegExp(r'\.00$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final maxHundreds = widget.units == Units.metric ? 5 : 10;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AppWheelPickerField(
                  labelText: 'Weight',
                  displayValue: _formatWeight(),
                  sheetTitle:
                      'Weight (${widget.units == Units.metric ? "KG" : "LBS"})',
                  prefixIcon: Icons.scale,
                  filled: true,
                  columnsBuilder: () => [
                    AppWheelColumn(
                      minValue: 0,
                      maxValue: maxHundreds,
                      initialValue: _weightHundreds.clamp(0, maxHundreds),
                    ),
                    AppWheelColumn(
                      minValue: 0,
                      maxValue: 99,
                      initialValue: _weightTens.clamp(0, 99),
                      labelBuilder: (value) => value.toString().padLeft(2, '0'),
                    ),
                    AppWheelColumn(
                      minValue: 0,
                      maxValue: _decimalLabels.length - 1,
                      initialValue: _decimalValues
                          .indexOf(_weightDecimals)
                          .clamp(0, _decimalLabels.length - 1),
                      labelBuilder: (index) => _decimalLabels[index],
                    ),
                  ],
                  onSelected: (values) {
                    setState(() {
                      _weightHundreds = values[0];
                      _weightTens = values[1];
                      _weightDecimals =
                          _decimalValues[values[2].clamp(
                            0,
                            _decimalValues.length - 1,
                          )];
                    });
                  },
                ),
              ),
              SizedBox(width: sizes.inputSpacing),
              Expanded(
                child: AppWheelPickerField(
                  labelText: 'Reps',
                  displayValue: '$_reps',
                  sheetTitle: 'Reps',
                  prefixIcon: Icons.repeat_one,
                  filled: true,
                  columnsBuilder: () => [
                    AppWheelColumn(
                      minValue: 0,
                      maxValue: 99,
                      initialValue: _reps.clamp(0, 99),
                    ),
                  ],
                  onSelected: (values) {
                    setState(() => _reps = values.first);
                  },
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.inputSpacing),
          WorkoutSetExerciseDifficultyInput(
            key: ValueKey((
              widget.workoutSetExerciseId,
              widget.exerciseId,
              widget.setNumber,
            )),
            initialDifficultyType: widget.initialDifficultyType,
            initialDifficultyValue: widget.initialDifficultyValue,
            onChanged: (type, value) {
              _difficultyType = type;
              _difficultyValue = value;
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppOutlinedButton(
            isLoading: widget.isLoading,
            isDense: true,
            fullWidth: true,
            onPressed: () {
              final double weight =
                  (_weightHundreds * 100) + _weightTens + _weightDecimals;
              widget.onLogSet(
                weight: weight,
                reps: _reps,
                difficulty: WorkoutSetExerciseDifficulty.create(
                  value: _difficultyValue,
                  type: _difficultyType,
                ),
              );
            },
            label: "Log Set",
            icon: Icons.add,
          ),
          if (widget.isOptional) ...[
            SizedBox(height: sizes.inputSpacing),
            AppOutlinedButton(
              isLoading: widget.isLoading,
              icon: Icons.skip_next,
              color: theme.colorScheme.secondary,
              isDense: true,
              fullWidth: true,
              label: "Skip to next group",
              onPressed: widget.onSkip,
            ),
          ],
        ],
      ),
    );
  }
}
