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

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import 'active_cardio_clock_controller.dart';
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
  late final ActiveCardioClockController _clock;
  bool _isSubmitting = false;
  late int _rpe;

  bool get _isPaused => _clock.isPaused;

  ({int accumulatedMs, int? runningSinceMs, bool isPaused, int rpe})
  get draftSnapshot => (
    accumulatedMs: _clock.accumulatedMs,
    runningSinceMs: _clock.runningSinceMs,
    isPaused: _clock.isPaused,
    rpe: _rpe,
  );

  int get _elapsedSeconds => _clock.currentElapsedSeconds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _rpe = widget.initialRpe.clamp(
      WorkoutSetExerciseDifficultyType.rpe.minValue,
      WorkoutSetExerciseDifficultyType.rpe.maxValue,
    );
    _clock = ActiveCardioClockController(now: widget.now);
    _initClockFromProps();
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
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _clock.handleAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock.dispose();
    super.dispose();
  }

  void _initClockFromProps() {
    _clock.reset(
      now: widget.now,
      initialAccumulatedElapsed: widget.initialAccumulatedElapsed,
      initialRunningSince: widget.initialRunningSince,
      initialPaused: widget.initialPaused,
    );
  }

  void _notifyState() {
    widget.onStateChanged?.call(
      accumulatedMs: _clock.accumulatedMs,
      runningSinceMs: _clock.runningSinceMs,
      isPaused: _clock.isPaused,
      rpe: _rpe,
    );
  }

  void _togglePause() {
    HapticFeedback.selectionClick();
    setState(_clock.togglePause);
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

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    return AppCard(
      fullWidth: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: sizes.fontSize * 12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder<int>(
              valueListenable: _clock.elapsedSeconds,
              builder: (context, elapsedSeconds, _) {
                final targetReached =
                    widget.targetSecs > 0 &&
                    elapsedSeconds >= widget.targetSecs;
                final progressColor = targetReached
                    ? colors.success
                    : colors.primaryEmphasis;
                final statusLabel = _isPaused
                    ? 'Paused'
                    : targetReached
                    ? 'Target reached'
                    : 'Active';
                final progress = widget.targetSecs <= 0
                    ? 1.0
                    : (elapsedSeconds / widget.targetSecs)
                          .clamp(0.0, 1.0)
                          .toDouble();
                return Column(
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
                          ActiveCardioClockController.formatElapsed(
                            elapsedSeconds,
                          ),
                          style: TextStyle(
                            fontSize: sizes.mainTitleFontSize * 1.4,
                            fontWeight: FontWeight.w700,
                            color: targetReached
                                ? colors.success
                                : colors.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: sizes.spacing),
                    AppLinearProgressBar(
                      value: progress,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                      color: progressColor,
                      minHeight: 8,
                    ),
                  ],
                );
              },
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
