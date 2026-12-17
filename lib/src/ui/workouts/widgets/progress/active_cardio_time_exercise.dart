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
import '../../../core/utils/converters.dart';
import 'active_effort_sheet_row.dart';

class ActiveCardioTimeExercise extends StatefulWidget {
  final int workoutCardioSetExerciseId;
  final int roundNumber;
  final int targetSecs;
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
    required int rpe,
  })?
  onStateChanged;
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
    this.initialAccumulatedElapsed = Duration.zero,
    this.initialRunningSince,
    this.initialPaused = false,
    this.restoreRevision = 0,
    this.showCompleteButton = true,
    this.onStateChanged,
    required this.onComplete,
  });

  @override
  State<ActiveCardioTimeExercise> createState() =>
      ActiveCardioTimeExerciseState();
}

class ActiveCardioTimeExerciseState extends State<ActiveCardioTimeExercise>
    with WidgetsBindingObserver {
  Duration _accumulatedElapsed = Duration.zero;
  DateTime? _runningSince;
  bool _isSubmitting = false;
  late int _rpe;
  Timer? _timer;

  DateTime _now() => (widget.now ?? clock.now)();

  bool get _isPaused => _runningSince == null;

  ({int accumulatedMs, int? runningSinceMs, bool isPaused, int rpe})
  get draftSnapshot => (
    accumulatedMs: _accumulatedElapsed.inMilliseconds,
    runningSinceMs: _runningSince?.millisecondsSinceEpoch,
    isPaused: _isPaused,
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
    _initClockFromProps();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant ActiveCardioTimeExercise oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutCardioSetExerciseId !=
            widget.workoutCardioSetExerciseId ||
        oldWidget.roundNumber != widget.roundNumber ||
        oldWidget.restoreRevision != widget.restoreRevision) {
      _rpe = widget.initialRpe.clamp(
        WorkoutSetExerciseDifficultyType.rpe.minValue,
        WorkoutSetExerciseDifficultyType.rpe.maxValue,
      );
      _initClockFromProps();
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
      rpe: _rpe,
    );
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _isPaused) return;
      setState(() {});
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

  Future<void> triggerComplete() async {
    if (_isSubmitting || widget.isLoading) return;
    HapticFeedback.mediumImpact();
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

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;
    final targetReached =
        widget.targetSecs > 0 && _elapsedSeconds >= widget.targetSecs;
    final progressColor = targetReached
        ? colors.success
        : colors.primaryEmphasis;
    final statusLabel = _isPaused
        ? 'Paused'
        : targetReached
        ? 'Target reached'
        : 'Active';

    return AppCard(
      fullWidth: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: sizes.fontSize * 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: sizes.halfSpacing,
              runSpacing: sizes.quarterSpacing,
              children: [
                AppBadge(
                  label: statusLabel,
                  color: _isPaused ? colors.textMuted : progressColor,
                  isCompact: true,
                ),
                Text(
                  'Target ${Converters.formatDuration(widget.targetSecs)}',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
            SizedBox(height: sizes.spacing),
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _formatElapsed(_elapsedSeconds),
                  style: TextStyle(
                    fontSize: sizes.mainTitleFontSize * 1.4,
                    fontWeight: FontWeight.w700,
                    color: targetReached ? colors.success : colors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            SizedBox(height: sizes.spacing),
            AppLinearProgressBar(
              value: _progress,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              color: progressColor,
              minHeight: 8,
            ),
            SizedBox(height: sizes.spacing),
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
            ActiveEffortSheetRow.cardio(
              key: ValueKey((
                widget.workoutCardioSetExerciseId,
                widget.roundNumber,
                _rpe,
              )),
              context: context,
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
