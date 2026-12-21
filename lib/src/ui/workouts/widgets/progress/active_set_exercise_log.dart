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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import '../details/editors/exercise_target_editor_data.dart';
import 'active_effort_sheet_row.dart';
import 'active_numeric_field.dart';
import 'active_target_evaluation.dart';
import 'active_target_tracker.dart';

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
  final ResolvedWorkoutSetExerciseTarget? target;
  final ExerciseWeightProgress weightProgress;
  final List<({int setNumber, int weightGrams, int reps, bool? hitTarget})>
  priorSets;
  final bool showActions;
  final int restoreRevision;
  final void Function({
    required int weightGrams,
    required int reps,
    required WorkoutSetExerciseDifficultyType difficultyType,
    required int difficultyValue,
  })?
  onDraftChanged;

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
    this.target,
    this.weightProgress = ExerciseWeightProgress.positive,
    this.priorSets = const [],
    this.showActions = true,
    this.restoreRevision = 0,
    this.onDraftChanged,
  });

  double get initialWeight => units == Units.imperial
      ? Converters.gramsToLbs(initialWeightGrams)
      : Converters.gramsToKg(initialWeightGrams);

  @override
  State<ActiveSetExerciseLog> createState() => ActiveSetExerciseLogState();
}

class ActiveSetExerciseLogState extends State<ActiveSetExerciseLog> {
  int _weightGrams = 0;
  int _reps = 0;

  static final List<TextInputFormatter> _weightFormatters = [
    Formatters.weightDecimalInputFormatter,
  ];
  static final List<TextInputFormatter> _repsFormatters = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(2),
  ];

  late final TextEditingController _weightController;
  late final TextEditingController _repsController;
  final FocusNode _repsFocusNode = FocusNode();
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
    _repsController = TextEditingController(text: _reps > 0 ? '$_reps' : '');
  }

  @override
  void didUpdateWidget(covariant ActiveSetExerciseLog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutSetExerciseId != widget.workoutSetExerciseId ||
        oldWidget.exerciseId != widget.exerciseId ||
        oldWidget.setNumber != widget.setNumber ||
        oldWidget.restoreRevision != widget.restoreRevision ||
        (oldWidget.initialWeightGrams != widget.initialWeightGrams &&
            _weightGrams != widget.initialWeightGrams) ||
        (oldWidget.initialReps != widget.initialReps &&
            _reps != widget.initialReps)) {
      _weightGrams = widget.initialWeightGrams;
      _weightController.text = _formatGramsForInput(_weightGrams);
      _reps = widget.initialReps;
      _repsController.text = _reps > 0 ? '$_reps' : '';
      _difficultyType = widget.initialDifficultyType;
      _difficultyValue = widget.initialDifficultyValue;
    } else if (oldWidget.units != widget.units) {
      _weightController.text = _formatGramsForInput(_weightGrams);
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _repsController.dispose();
    _repsFocusNode.dispose();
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

  void _notifyDraft() {
    widget.onDraftChanged?.call(
      weightGrams: _weightGrams,
      reps: _reps,
      difficultyType: _difficultyType,
      difficultyValue: _difficultyValue,
    );
  }

  void _matchTarget() {
    final target = widget.target;
    if (target == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (target.targetWeight != null) {
        _weightGrams = target.targetWeight!;
        _weightController.text = _formatGramsForInput(_weightGrams);
      }
      _reps = target.targetReps;
      _repsController.text = '$_reps';
    });
    _notifyDraft();
  }

  void _nudgeWeight(double deltaDisplay) {
    final currentDisplay = widget.units == Units.imperial
        ? Converters.gramsToLbs(_weightGrams)
        : Converters.gramsToKg(_weightGrams);
    final rawNext = currentDisplay + deltaDisplay;
    final nextDisplay = rawNext <= 0 ? 0.0 : (rawNext * 100).round() / 100;
    setState(() {
      _weightGrams = _weightToGrams(nextDisplay);
      _weightController.text = _formatGramsForInput(_weightGrams);
    });
    _notifyDraft();
  }

  void _nudgeReps(int delta) {
    final next = (_reps + delta).clamp(0, 99);
    setState(() {
      _reps = next;
      _repsController.text = next > 0 ? '$next' : '';
    });
    _notifyDraft();
  }

  void submit() {
    if (widget.isLoading) return;
    HapticFeedback.mediumImpact();
    widget.onLogSet(
      weightGrams: _weightGrams,
      reps: _reps,
      difficulty: WorkoutSetExerciseDifficulty.create(
        value: _difficultyValue,
        type: _difficultyType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final colors = context.appColors;
    final target = widget.target;
    final evaluation = target == null
        ? null
        : evaluateStrengthTarget(
            target: target,
            weightGrams: _weightGrams,
            reps: _reps,
            weightProgress: widget.weightProgress,
            units: widget.units,
          );

    return AppCard(
      fullWidth: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: sizes.fontSize * 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (target != null || widget.priorSets.isNotEmpty) ...[
              ActiveTargetTracker(
                targetLabel: target != null
                    ? 'Target: ${formatResolvedTarget(target, units: widget.units)}'
                    : 'Previous sets',
                evaluation: evaluation,
                isSetOverride: target?.isSetOverride ?? false,
                setNumber: widget.setNumber,
                onMatch: target != null ? _matchTarget : null,
                priorSets: widget.priorSets,
                units: widget.units,
              ),
              SizedBox(height: sizes.spacing),
            ],
            AppResponsiveFields(
              children: [
                ActiveNumericField(
                  fieldKey: const ValueKey('active-weight-input'),
                  decrementKey: const ValueKey('active-weight-decrement'),
                  incrementKey: const ValueKey('active-weight-increment'),
                  controller: _weightController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: _weightFormatters,
                  textInputAction: TextInputAction.next,
                  isLoading: widget.isLoading,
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
                  decrementLabel: widget.units == Units.imperial
                      ? '-5'
                      : '-2.5',
                  incrementLabel: widget.units == Units.imperial
                      ? '+5'
                      : '+2.5',
                  decrementSemanticLabel: widget.units == Units.imperial
                      ? 'Decrease weight by 5 lb'
                      : 'Decrease weight by 2.5 kg',
                  incrementSemanticLabel: widget.units == Units.imperial
                      ? 'Increase weight by 5 lb'
                      : 'Increase weight by 2.5 kg',
                  canDecrement: _weightGrams > 0,
                  onDecrement: () =>
                      _nudgeWeight(widget.units == Units.imperial ? -5 : -2.5),
                  onIncrement: () =>
                      _nudgeWeight(widget.units == Units.imperial ? 5 : 2.5),
                  onChanged: (value) {
                    final parsed = double.tryParse(value) ?? 0.0;
                    final nextGrams = _weightToGrams(parsed);
                    if (nextGrams != _weightGrams) {
                      setState(() {
                        _weightGrams = nextGrams;
                      });
                    }
                    _notifyDraft();
                  },
                  onFieldSubmitted: (_) => _repsFocusNode.requestFocus(),
                ),
                ActiveNumericField(
                  fieldKey: const ValueKey('active-reps-input'),
                  decrementKey: const ValueKey('active-reps-decrement'),
                  incrementKey: const ValueKey('active-reps-increment'),
                  controller: _repsController,
                  focusNode: _repsFocusNode,
                  keyboardType: TextInputType.number,
                  inputFormatters: _repsFormatters,
                  textInputAction: TextInputAction.done,
                  isLoading: widget.isLoading,
                  labelText: 'Reps',
                  hintText: '0',
                  prefixIcon: Icon(Icons.repeat_one, size: sizes.iconSm),
                  decrementLabel: '-1',
                  incrementLabel: '+1',
                  decrementSemanticLabel: 'Decrease reps by 1',
                  incrementSemanticLabel: 'Increase reps by 1',
                  canDecrement: _reps > 0,
                  canIncrement: _reps < 99,
                  onDecrement: () => _nudgeReps(-1),
                  onIncrement: () => _nudgeReps(1),
                  onChanged: (value) {
                    final nextReps = int.tryParse(value) ?? 0;
                    if (nextReps != _reps) {
                      setState(() {
                        _reps = nextReps;
                      });
                    }
                    _notifyDraft();
                  },
                  onFieldSubmitted: (_) => FocusScope.of(context).unfocus(),
                ),
              ],
            ),
            SizedBox(height: sizes.inputSpacing),
            ActiveEffortSheetRow.strength(
              type: _difficultyType,
              value: _difficultyValue,
              isLoading: widget.isLoading,
              onChanged: (type, value) {
                setState(() {
                  _difficultyType = type;
                  _difficultyValue = value;
                });
                _notifyDraft();
              },
            ),
            if (widget.showActions) ...[
              SizedBox(height: sizes.spacing),
              AppElevatedButton(
                isLoading: widget.isLoading,
                fullWidth: true,
                onPressed: submit,
                label: 'Log Set',
                icon: Icons.check,
              ),
              if (widget.isOptional) ...[
                SizedBox(height: sizes.quarterSpacing),
                AppTextButton(
                  isLoading: widget.isLoading,
                  icon: Icons.skip_next,
                  color: theme.colorScheme.secondary,
                  isDense: true,
                  label: 'Skip to next group',
                  onPressed: widget.onSkip,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
