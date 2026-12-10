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
import './cardio_rpe_input.dart';

class ActiveCardioUnitsExercise extends StatefulWidget {
  final int workoutCardioSetExerciseId;
  final int roundNumber;
  final int initialQuantity;
  final String? unit;
  final int initialRpe;
  final bool isLoading;
  final String completeLabel;
  final DateTime Function()? now;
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
    this.unit,
    this.initialRpe = 8,
    required this.isLoading,
    this.completeLabel = 'Complete & Next',
    this.now,
    required this.onComplete,
  });

  @override
  State<ActiveCardioUnitsExercise> createState() =>
      _ActiveCardioUnitsExerciseState();
}

class _ActiveCardioUnitsExerciseState extends State<ActiveCardioUnitsExercise>
    with WidgetsBindingObserver {
  Duration _accumulatedElapsed = Duration.zero;
  DateTime? _runningSince;
  bool _isSubmitting = false;
  late int _rpe;
  late final TextEditingController _quantityController;
  Timer? _timer;

  DateTime _now() => (widget.now ?? clock.now)();

  bool get _isPaused => _runningSince == null;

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
    _quantityController = TextEditingController(
      text: widget.initialQuantity > 0 ? '${widget.initialQuantity}' : '',
    );
    _resetClock();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant ActiveCardioUnitsExercise oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutCardioSetExerciseId !=
            widget.workoutCardioSetExerciseId ||
        oldWidget.roundNumber != widget.roundNumber) {
      _rpe = widget.initialRpe.clamp(
        WorkoutSetExerciseDifficultyType.rpe.minValue,
        WorkoutSetExerciseDifficultyType.rpe.maxValue,
      );
      _quantityController.text = widget.initialQuantity > 0
          ? '${widget.initialQuantity}'
          : '';
      _resetClock();
      _startTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_isPaused) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _quantityController.dispose();
    super.dispose();
  }

  void _resetClock() {
    _accumulatedElapsed = Duration.zero;
    _runningSince = _now();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isPaused) return;
      setState(() {});
    });
  }

  void _togglePause() {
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
  }

  Future<void> _submit() async {
    if (_isSubmitting || widget.isLoading) return;
    final parsed = int.tryParse(_quantityController.text.trim());
    if (parsed == null || parsed <= 0) {
      AppSnackBar.showError(context, 'Please enter a valid completed amount');
      return;
    }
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
    final colors = context.appTheme.colorScheme;
    final sizes = context.appSizes;
    final trimmedUnit = widget.unit?.trim();
    final quantityLabel = trimmedUnit != null && trimmedUnit.isNotEmpty
        ? 'Completed ($trimmedUnit)'
        : 'Completed Units';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.all(sizes.padding),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              children: [
                Text(
                  _isPaused ? 'Elapsed Time (Paused)' : 'Elapsed Time',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: sizes.fontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: sizes.quarterSpacing),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _formatElapsed(_elapsedSeconds),
                    style: TextStyle(
                      fontSize: sizes.mainTitleFontSize,
                      fontWeight: FontWeight.bold,
                      color: colors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.inputSpacing),
          AppTextFormField(
            controller: _quantityController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            labelText: quantityLabel,
            hintText: '${widget.initialQuantity}',
            isLoading: widget.isLoading || _isSubmitting,
            filled: true,
            prefixIcon: Icon(Icons.straighten, size: sizes.iconSm),
          ),
          SizedBox(height: sizes.inputSpacing),
          CardioRpeInput(
            key: ValueKey((
              widget.workoutCardioSetExerciseId,
              widget.roundNumber,
            )),
            initialRpe: _rpe,
            isLoading: widget.isLoading || _isSubmitting,
            onChanged: (value) {
              _rpe = value;
            },
          ),
          SizedBox(height: sizes.inputSpacing),
          AppOutlinedButton(
            isLoading: widget.isLoading || _isSubmitting,
            isDense: true,
            fullWidth: true,
            color: colors.secondary,
            icon: _isPaused ? Icons.play_arrow : Icons.pause,
            label: _isPaused ? 'Resume' : 'Pause',
            onPressed: _togglePause,
          ),
          SizedBox(height: sizes.inputSpacing),
          AppOutlinedButton(
            isLoading: widget.isLoading || _isSubmitting,
            isDense: true,
            fullWidth: true,
            icon: Icons.check,
            label: widget.completeLabel,
            onPressed: _submit,
          ),
        ],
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
