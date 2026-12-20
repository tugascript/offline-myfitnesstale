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

import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import 'active_effort_sheet_row.dart';
import 'active_numeric_field.dart';
import 'active_target_evaluation.dart';
import 'active_target_tracker.dart';

class ActiveCardioUnitsExercise extends StatefulWidget {
  final int workoutCardioSetExerciseId;
  final int roundNumber;
  final int initialQuantity;
  final int? targetQuantity;
  final String? unit;
  final int initialRpe;
  final bool isLoading;
  final String completeLabel;
  final DateTime Function()? now;
  final Duration initialAccumulatedElapsed;
  final DateTime? initialRunningSince;
  final bool initialPaused;
  final int restoreRevision;
  final bool showCompleteButton;
  final void Function({
    required int accumulatedMs,
    required int? runningSinceMs,
    required bool isPaused,
    required int quantity,
    required int rpe,
  })?
  onStateChanged;
  final FutureOr<void> Function({
    required int quantity,
    required int elapsedSecs,
    required int rpe,
  })
  onComplete;

  const ActiveCardioUnitsExercise({
    super.key,
    required this.workoutCardioSetExerciseId,
    required this.roundNumber,
    required this.initialQuantity,
    this.targetQuantity,
    this.unit,
    this.initialRpe = 8,
    required this.isLoading,
    this.completeLabel = 'Complete & Next',
    this.now,
    this.initialAccumulatedElapsed = Duration.zero,
    this.initialRunningSince,
    this.initialPaused = false,
    this.restoreRevision = 0,
    this.showCompleteButton = true,
    this.onStateChanged,
    required this.onComplete,
  });

  @override
  State<ActiveCardioUnitsExercise> createState() =>
      ActiveCardioUnitsExerciseState();
}

class ActiveCardioUnitsExerciseState extends State<ActiveCardioUnitsExercise>
    with WidgetsBindingObserver {
  static final List<TextInputFormatter> _digitsOnlyFormatters = [
    FilteringTextInputFormatter.digitsOnly,
  ];
  Duration _accumulatedElapsed = Duration.zero;
  DateTime? _runningSince;
  bool _isSubmitting = false;
  late int _rpe;
  late int _quantity;
  late final TextEditingController _quantityController;
  late final ValueNotifier<int> _elapsedNotifier;
  Timer? _timer;

  DateTime _now() => (widget.now ?? clock.now)();

  bool get _isPaused => _runningSince == null;

  ({
    int accumulatedMs,
    int? runningSinceMs,
    bool isPaused,
    int quantity,
    int rpe,
  })
  get draftSnapshot => (
    accumulatedMs: _accumulatedElapsed.inMilliseconds,
    runningSinceMs: _runningSince?.millisecondsSinceEpoch,
    isPaused: _isPaused,
    quantity: _quantity,
    rpe: _rpe,
  );

  Duration get _currentElapsed {
    final runningSince = _runningSince;
    if (runningSince == null) {
      return _accumulatedElapsed;
    }
    final delta = _now().difference(runningSince);
    if (delta.isNegative) {
      return _accumulatedElapsed;
    }
    return _accumulatedElapsed + delta;
  }

  int get _elapsedSeconds => _currentElapsed.inSeconds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rpe = widget.initialRpe.clamp(
      WorkoutSetExerciseDifficultyType.rpe.minValue,
      WorkoutSetExerciseDifficultyType.rpe.maxValue,
    );
    _quantity = widget.initialQuantity;
    _quantityController = TextEditingController(
      text: widget.initialQuantity > 0 ? '${widget.initialQuantity}' : '',
    );
    _initClockFromProps();
    _elapsedNotifier = ValueNotifier<int>(_elapsedSeconds);
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant ActiveCardioUnitsExercise oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutCardioSetExerciseId !=
            widget.workoutCardioSetExerciseId ||
        oldWidget.roundNumber != widget.roundNumber ||
        oldWidget.restoreRevision != widget.restoreRevision) {
      _rpe = widget.initialRpe.clamp(
        WorkoutSetExerciseDifficultyType.rpe.minValue,
        WorkoutSetExerciseDifficultyType.rpe.maxValue,
      );
      _quantity = widget.initialQuantity;
      _quantityController.text = widget.initialQuantity > 0
          ? '${widget.initialQuantity}'
          : '';
      _initClockFromProps();
      _elapsedNotifier.value = _elapsedSeconds;
      _startTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_isPaused) {
      _elapsedNotifier.value = _elapsedSeconds;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _elapsedNotifier.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  void _initClockFromProps() {
    _accumulatedElapsed = widget.initialAccumulatedElapsed;
    if (widget.initialPaused) {
      _runningSince = null;
    } else {
      _runningSince = widget.initialRunningSince ?? _now();
    }
  }

  void _notifyState() {
    widget.onStateChanged?.call(
      accumulatedMs: _accumulatedElapsed.inMilliseconds,
      runningSinceMs: _runningSince?.millisecondsSinceEpoch,
      isPaused: _isPaused,
      quantity: _quantity,
      rpe: _rpe,
    );
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isPaused) return;
      _elapsedNotifier.value = _elapsedSeconds;
    });
  }

  void _togglePause() {
    HapticFeedback.selectionClick();
    setState(() {
      final runningSince = _runningSince;
      if (runningSince != null) {
        final delta = _now().difference(runningSince);
        if (!delta.isNegative) {
          _accumulatedElapsed += delta;
        }
        _runningSince = null;
      } else {
        _runningSince = _now();
      }
    });
    _notifyState();
  }

  void _matchTarget() {
    final target = widget.targetQuantity ?? widget.initialQuantity;
    if (target <= 0) return;
    HapticFeedback.selectionClick();
    setState(() {
      _quantity = target;
      _quantityController.text = '$target';
    });
    _notifyState();
  }

  int _nudgeStep(int target) {
    if (target >= 500) return 50;
    if (target >= 100) return 10;
    if (target >= 20) return 5;
    return 1;
  }

  void _nudgeQuantity(int delta) {
    final next = (_quantity + delta).clamp(0, 99999);
    setState(() {
      _quantity = next;
      _quantityController.text = next > 0 ? '$next' : '';
    });
    _notifyState();
  }

  Future<void> triggerComplete() async {
    if (_isSubmitting || widget.isLoading) return;
    final parsed = int.tryParse(_quantityController.text.trim());
    if (parsed == null || parsed <= 0) {
      AppSnackBar.showError(context, 'Please enter a valid completed amount');
      return;
    }
    HapticFeedback.mediumImpact();
    final elapsedSecs = _elapsedSeconds;
    setState(() {
      _isSubmitting = true;
    });
    try {
      await widget.onComplete(
        quantity: parsed,
        elapsedSecs: elapsedSecs,
        rpe: _rpe,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;
    final trimmedUnit = widget.unit?.trim();
    final quantityLabel = trimmedUnit != null && trimmedUnit.isNotEmpty
        ? 'Completed ($trimmedUnit)'
        : 'Completed Units';
    final effectiveTarget = widget.targetQuantity ?? widget.initialQuantity;
    final targetUnitSuffix = trimmedUnit != null && trimmedUnit.isNotEmpty
        ? ' $trimmedUnit'
        : ' units';
    final evaluation = effectiveTarget > 0
        ? evaluateCardioTarget(
            targetQuantity: effectiveTarget,
            currentQuantity: _quantity,
            mode: CardioBaseMode.units,
            unit: widget.unit,
          )
        : null;

    return AppCard(
      fullWidth: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: sizes.fontSize * 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceVariant,
                border: Border.all(color: colors.borderSubtle),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: sizes.halfPadding,
                  vertical: sizes.thirdPadding,
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.quarterSpacing,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule,
                          size: sizes.iconSm,
                          color: colors.textMuted,
                        ),
                        SizedBox(width: sizes.quarterSpacing),
                        ValueListenableBuilder<int>(
                          valueListenable: _elapsedNotifier,
                          builder: (_, elapsed, _) => Text(
                            _isPaused
                                ? 'Paused · ${_formatElapsed(elapsed)}'
                                : _formatElapsed(elapsed),
                            style: TextStyle(
                              fontSize: sizes.subtitleFontSize,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    AppTextButton(
                      isLoading: widget.isLoading || _isSubmitting,
                      isDense: true,
                      isSecondary: true,
                      icon: _isPaused ? Icons.play_arrow : Icons.pause,
                      label: _isPaused ? 'Resume' : 'Pause',
                      onPressed: _togglePause,
                    ),
                  ],
                ),
              ),
            ),
            if (evaluation != null) ...[
              SizedBox(height: sizes.inputSpacing),
              ActiveTargetTracker(
                targetLabel: 'Target: $effectiveTarget$targetUnitSuffix',
                evaluation: evaluation,
                onMatch: _matchTarget,
              ),
            ],
            SizedBox(height: sizes.inputSpacing),
            Builder(
              builder: (context) {
                final step = _nudgeStep(effectiveTarget);
                return ActiveNumericField(
                  fieldKey: const ValueKey('active-cardio-units-input'),
                  decrementKey: const ValueKey('active-cardio-units-decrement'),
                  incrementKey: const ValueKey('active-cardio-units-increment'),
                  controller: _quantityController,
                  keyboardType: TextInputType.number,
                  inputFormatters: _digitsOnlyFormatters,
                  textInputAction: TextInputAction.done,
                  labelText: quantityLabel,
                  hintText: '${widget.initialQuantity}',
                  isLoading: widget.isLoading || _isSubmitting,
                  prefixIcon: Icon(Icons.straighten, size: sizes.iconSm),
                  decrementLabel: '-$step',
                  incrementLabel: '+$step',
                  decrementSemanticLabel: 'Decrease completed amount by $step',
                  incrementSemanticLabel: 'Increase completed amount by $step',
                  canDecrement: _quantity > 0,
                  canIncrement: _quantity < 99999,
                  onDecrement: () => _nudgeQuantity(-step),
                  onIncrement: () => _nudgeQuantity(step),
                  onChanged: (value) {
                    setState(() {
                      _quantity = int.tryParse(value.trim()) ?? 0;
                    });
                    _notifyState();
                  },
                  onFieldSubmitted: (_) => FocusScope.of(context).unfocus(),
                );
              },
            ),
            SizedBox(height: sizes.inputSpacing),
            ActiveEffortSheetRow.cardio(
              key: ValueKey((
                widget.workoutCardioSetExerciseId,
                widget.roundNumber,
              )),
              rpe: _rpe,
              isLoading: widget.isLoading || _isSubmitting,
              onChanged: (value) {
                setState(() => _rpe = value);
                _notifyState();
              },
            ),
            if (widget.showCompleteButton) ...[
              SizedBox(height: sizes.spacing),
              AppElevatedButton(
                isLoading: widget.isLoading || _isSubmitting,
                fullWidth: true,
                icon: Icons.check,
                label: widget.completeLabel,
                onPressed: triggerComplete,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _formatElapsed(int seconds) {
  if (seconds >= 3600) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${remainingSeconds.toString().padLeft(2, '0')}';
  }
  final minutes = seconds ~/ 60;
  final remainingSeconds = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:'
      '${remainingSeconds.toString().padLeft(2, '0')}';
}
