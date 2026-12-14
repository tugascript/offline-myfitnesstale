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
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import '../workout_set_exercise_difficulty_input.dart';

class ActiveSetExerciseLog extends StatefulWidget {
  final Units units;
  final bool isLoading;

  final WorkoutSetExerciseDifficultyType initialDifficultyType;
  final int initialDifficultyValue;
  final int workoutSetExerciseId;
  final int exerciseId;
  final int setNumber;
  final int initialWeightGrams;
  final int initialReps;
  final bool isOptional;

  final void Function({
    required int weightGrams,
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
    this.initialWeightGrams = 0,
    this.initialReps = 0,
    required this.isLoading,
    required this.onLogSet,
    required this.onSkip,
    required this.isOptional,
  });

  double get initialWeight => units == Units.imperial
      ? Converters.gramsToLbs(initialWeightGrams)
      : Converters.gramsToKg(initialWeightGrams);

  @override
  State<ActiveSetExerciseLog> createState() => _ActiveSetExerciseLogState();
}

class _ActiveSetExerciseLogState extends State<ActiveSetExerciseLog> {
  int _weightGrams = 0;
  int _reps = 0;

  late final TextEditingController _weightController;
  late WorkoutSetExerciseDifficultyType _difficultyType;
  late int _difficultyValue;

  @override
  void initState() {
    super.initState();
    _difficultyType = widget.initialDifficultyType;
    _difficultyValue = widget.initialDifficultyValue;
    _weightGrams = widget.initialWeightGrams;
    _reps = widget.initialReps;
    _weightController = TextEditingController(
      text: _formatGramsForInput(_weightGrams),
    );
  }

  @override
  void didUpdateWidget(covariant ActiveSetExerciseLog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutSetExerciseId != widget.workoutSetExerciseId ||
        oldWidget.exerciseId != widget.exerciseId ||
        oldWidget.setNumber != widget.setNumber ||
        oldWidget.initialWeightGrams != widget.initialWeightGrams ||
        oldWidget.initialReps != widget.initialReps) {
      _weightGrams = widget.initialWeightGrams;
      _weightController.text = _formatGramsForInput(_weightGrams);
      _reps = widget.initialReps;
      _difficultyType = widget.initialDifficultyType;
      _difficultyValue = widget.initialDifficultyValue;
    } else if (oldWidget.units != widget.units) {
      _weightController.text = _formatGramsForInput(_weightGrams);
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    super.dispose();
  }

  int _weightToGrams(double displayWeight) {
    if (displayWeight <= 0) return 0;
    return widget.units == Units.imperial
        ? Converters.lbsToGrams(displayWeight)
        : Converters.kgToGrams(displayWeight);
  }

  String _formatGramsForInput(int grams) {
    final double displayWeight = widget.units == Units.imperial
        ? Converters.gramsToLbs(grams)
        : Converters.gramsToKg(grams);
    return Formatters.formatWeight(displayWeight);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppResponsiveFields(
            children: [
              AppTextFormField(
                key: const ValueKey('active-weight-input'),
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [Formatters.weightDecimalInputFormatter],
                isLoading: widget.isLoading,
                filled: true,
                labelText: 'Weight',
                hintText: '0',
                prefixIcon: Icon(Icons.scale, size: sizes.iconSm),
                suffixIcon: Center(
                  widthFactor: 1,
                  child: Padding(
                    padding: EdgeInsets.only(right: sizes.halfSpacing),
                    child: Text(
                      widget.units == Units.imperial ? 'LB' : 'KG',
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.w600,
                        color: colors.textSubtle,
                      ),
                    ),
                  ),
                ),
                onChanged: (value) {
                  final parsed = double.tryParse(value) ?? 0.0;
                  _weightGrams = _weightToGrams(parsed);
                },
              ),
              AppWheelPickerField(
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
              widget.onLogSet(
                weightGrams: _weightGrams,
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
