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
import 'package:material_ui/material_ui.dart';

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import './cardio_rpe_input.dart';

const double _kProgressRingBase = 100;

class ActiveCardioTimeExercise extends StatefulWidget {
  final int workoutCardioSetExerciseId;
  final int roundNumber;
  final int targetSecs;
  final int initialRpe;
  final bool isLoading;
  final String completeLabel;
  final DateTime Function()? now;
  final FutureOr<void> Function({required int elapsedSecs, required int rpe})
  onComplete;

  const ActiveCardioTimeExercise({
    super.key,
    required this.workoutCardioSetExerciseId,
    required this.roundNumber,
    required this.targetSecs,
    this.initialRpe = 8,
    required this.isLoading,
    this.completeLabel = 'Complete & Next',
    this.now,
    required this.onComplete,
  });

  @override
  State<ActiveCardioTimeExercise> createState() =>
      _ActiveCardioTimeExerciseState();
}

class _ActiveCardioTimeExerciseState extends State<ActiveCardioTimeExercise>
    with WidgetsBindingObserver {
  Duration _accumulatedElapsed = Duration.zero;
  DateTime? _runningSince;
  bool _isSubmitting = false;
  late int _rpe;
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
    _resetClock();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant ActiveCardioTimeExercise oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutCardioSetExerciseId !=
            widget.workoutCardioSetExerciseId ||
        oldWidget.roundNumber != widget.roundNumber) {
      _rpe = widget.initialRpe.clamp(
        WorkoutSetExerciseDifficultyType.rpe.minValue,
        WorkoutSetExerciseDifficultyType.rpe.maxValue,
      );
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

  Future<void> _handleComplete() async {
    if (_isSubmitting || widget.isLoading) return;
    final elapsedSecs = _elapsedSeconds;
    setState(() {
      _isSubmitting = true;
    });
    try {
      await widget.onComplete(elapsedSecs: elapsedSecs, rpe: _rpe);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  double get _progress {
    if (widget.targetSecs <= 0) return 1.0;
    return (_elapsedSeconds / widget.targetSecs).clamp(0.0, 1.0).toDouble();
  }

  Color _resolveProgressColor(BuildContext context) {
    final colors = context.appColors;
    if (widget.targetSecs > 0 && _elapsedSeconds >= widget.targetSecs) {
      return colors.success;
    }
    return context.appTheme.colorScheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final ringSize = sizes.fontSize * 4 + sizes.padding * 7;
    final progressColor = _resolveProgressColor(context);

    return AppCard(
      fullWidth: true,
      child: Column(
        children: [
          SizedBox.square(
            dimension: ringSize,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox.square(
                      dimension: _kProgressRingBase,
                      // design-system-allow: determinate countdown timer ring
                      child: CircularProgressIndicator(
                        value: _progress,
                        backgroundColor: theme.colorScheme.onSurface.withValues(
                          alpha: 0.1,
                        ),
                        strokeWidth:
                            ((sizes.halfSpacing) *
                                    (_kProgressRingBase / ringSize))
                                .clamp(2.0, _kProgressRingBase * 0.22),
                        color: progressColor,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(sizes.padding * 1.25),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _isPaused ? 'Paused' : 'Timer',
                          style: TextStyle(
                            fontSize: sizes.subtitleFontSize,
                            fontWeight: FontWeight.bold,
                            color: progressColor,
                          ),
                        ),
                        SizedBox(height: sizes.quarterSpacing),
                        Text(
                          _formatElapsed(_elapsedSeconds),
                          style: TextStyle(
                            fontSize: sizes.titleFontSize,
                            fontWeight: FontWeight.w700,
                            color: progressColor,
                          ),
                        ),
                        SizedBox(height: sizes.quarterSpacing),
                        Text(
                          'Target ${Converters.formatDuration(widget.targetSecs)}',
                          style: TextStyle(
                            fontSize: sizes.smallFontSize,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: sizes.spacing),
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
            color: theme.colorScheme.secondary,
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
            onPressed: _handleComplete,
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
