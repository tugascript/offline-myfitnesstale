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

import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import 'active_rest_phase.dart';

class ActiveRestTimer extends StatefulWidget {
  final int recommendedSecs;
  final int? maxSecs;
  final bool isLoading;
  final DateTime? startedAt;
  final int initialAdjustmentSecs;
  final ValueChanged<int>? onAdjustmentChanged;
  final DateTime Function()? now;
  final String? nextStepSummary;
  final bool showNextButton;
  final FutureOr<void> Function(int) onNext;

  const ActiveRestTimer({
    super.key,
    required this.recommendedSecs,
    this.maxSecs,
    this.isLoading = false,
    this.startedAt,
    this.initialAdjustmentSecs = 0,
    this.onAdjustmentChanged,
    this.now,
    this.nextStepSummary,
    this.showNextButton = true,
    required this.onNext,
  });

  @override
  State<ActiveRestTimer> createState() => ActiveRestTimerState();
}

class ActiveRestTimerState extends State<ActiveRestTimer>
    with WidgetsBindingObserver {
  late DateTime _startedAt;
  bool _isSubmitting = false;
  Timer? _restTimer;
  int _adjustmentSecs = 0;
  ActiveRestPhase? _lastNotifiedPhase;
  late final ValueNotifier<int> _elapsedNotifier = ValueNotifier<int>(0);
  late final ValueNotifier<ActiveRestPhase> _phaseNotifier =
      ValueNotifier<ActiveRestPhase>(ActiveRestPhase.resting);

  DateTime _now() => (widget.now ?? clock.now)();

  int get _elapsedSeconds {
    final delta = _now().difference(_startedAt);
    return delta.isNegative ? 0 : delta.inSeconds;
  }

  int get _adjustedRecommendedSecs =>
      (widget.recommendedSecs + _adjustmentSecs).clamp(1, 3600);

  int? get _adjustedMaxSecs => widget.maxSecs != null
      ? (widget.maxSecs! + _adjustmentSecs).clamp(
          _adjustedRecommendedSecs,
          3600,
        )
      : null;

  void _syncTimerState({bool triggerHaptic = true}) {
    final elapsed = _elapsedSeconds;
    final snapshot = computeRestSnapshot(
      elapsedSecs: elapsed,
      recommendedSecs: _adjustedRecommendedSecs,
      maxSecs: _adjustedMaxSecs,
    );
    _elapsedNotifier.value = elapsed;
    _phaseNotifier.value = snapshot.phase;
    if (triggerHaptic &&
        snapshot.phase != _lastNotifiedPhase &&
        (snapshot.phase == ActiveRestPhase.ready ||
            snapshot.phase == ActiveRestPhase.overtime)) {
      _lastNotifiedPhase = snapshot.phase;
      HapticFeedback.mediumImpact();
    }
  }

  int _clampAdjustment(int raw) {
    final baseRec = widget.recommendedSecs.clamp(1, 3600);
    final baseLimit =
        (widget.maxSecs != null && widget.maxSecs! > baseRec
                ? widget.maxSecs!
                : baseRec)
            .clamp(baseRec, 3600);
    final minAdj = 1 - baseLimit;
    final maxAdj = 3600 - baseRec;
    return raw.clamp(minAdj, maxAdj);
  }

  void _adjustRest(int deltaSecs) {
    HapticFeedback.selectionClick();
    final next = _clampAdjustment(_adjustmentSecs + deltaSecs);
    setState(() {
      _adjustmentSecs = next;
      _lastNotifiedPhase = null;
    });
    _syncTimerState();
    widget.onAdjustmentChanged?.call(next);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startedAt = widget.startedAt ?? _now();
    _adjustmentSecs = _clampAdjustment(widget.initialAdjustmentSecs);
    _syncTimerState(triggerHaptic: false);
    _restTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _syncTimerState();
    });
  }

  @override
  void didUpdateWidget(covariant ActiveRestTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.startedAt != null && widget.startedAt != oldWidget.startedAt) {
      _startedAt = widget.startedAt!;
      _adjustmentSecs = _clampAdjustment(widget.initialAdjustmentSecs);
      _lastNotifiedPhase = null;
      _syncTimerState(triggerHaptic: false);
    } else if (widget.initialAdjustmentSecs !=
        oldWidget.initialAdjustmentSecs) {
      _adjustmentSecs = _clampAdjustment(widget.initialAdjustmentSecs);
      _lastNotifiedPhase = null;
      _syncTimerState(triggerHaptic: false);
    } else if (widget.recommendedSecs != oldWidget.recommendedSecs ||
        widget.maxSecs != oldWidget.maxSecs) {
      _adjustmentSecs = _clampAdjustment(_adjustmentSecs);
      _lastNotifiedPhase = null;
      _syncTimerState(triggerHaptic: false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _syncTimerState();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _restTimer?.cancel();
    _elapsedNotifier.dispose();
    _phaseNotifier.dispose();
    super.dispose();
  }

  Future<void> triggerNext() async {
    if (_isSubmitting || widget.isLoading) return;
    HapticFeedback.mediumImpact();
    final elapsedSecs = _elapsedSeconds;
    setState(() {
      _isSubmitting = true;
    });
    try {
      await widget.onNext(elapsedSecs);
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String _phaseLabel(ActiveRestPhase phase) => switch (phase) {
    ActiveRestPhase.resting => 'Resting',
    ActiveRestPhase.ready => 'Ready',
    ActiveRestPhase.overtime => 'Over max',
  };

  Color _phaseColor(AppColorsExtension colors, ActiveRestPhase phase) =>
      switch (phase) {
        ActiveRestPhase.resting => colors.primaryEmphasis,
        ActiveRestPhase.ready => colors.success,
        ActiveRestPhase.overtime => colors.danger,
      };

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    final adjustedRecommended = _adjustedRecommendedSecs;
    final adjustedMax = _adjustedMaxSecs;
    final hasRange = adjustedMax != null && adjustedMax > adjustedRecommended;
    final rangeCaption = hasRange
        ? 'Rec ${Formatters.formatDuration(adjustedRecommended)} · Max ${Formatters.formatDuration(adjustedMax)}'
        : 'Target ${Formatters.formatDuration(adjustedRecommended)}';
    final canSubtract = (adjustedMax ?? adjustedRecommended) > 15;
    final canAdd = adjustedRecommended < 3600;
    final adjustEnabled = !widget.isLoading && !_isSubmitting;

    final staticControls = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceVariant,
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Row(
            children: [
              Expanded(
                child: _RestAdjustButton(
                  key: const ValueKey('active-rest-minus-15'),
                  label: '-15s',
                  semanticLabel: 'Subtract 15 seconds from rest timer',
                  enabled: adjustEnabled && canSubtract,
                  onPressed: () => _adjustRest(-15),
                ),
              ),
              Container(
                width: 1,
                height: sizes.minTapTarget,
                color: colors.borderSubtle,
              ),
              Expanded(
                child: _RestAdjustButton(
                  key: const ValueKey('active-rest-plus-15'),
                  label: '+15s',
                  semanticLabel: 'Add 15 seconds to rest timer',
                  enabled: adjustEnabled && canAdd,
                  onPressed: () => _adjustRest(15),
                ),
              ),
            ],
          ),
        ),
        if (widget.nextStepSummary != null) ...[
          SizedBox(height: sizes.halfSpacing),
          Text(
            'Next up: ${widget.nextStepSummary}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textMuted,
            ),
          ),
        ],
        if (widget.showNextButton) ...[
          SizedBox(height: sizes.spacing),
          AppElevatedButton(
            label: 'Next',
            icon: Icons.skip_next,
            fullWidth: true,
            isLoading: _isSubmitting || widget.isLoading,
            onPressed: triggerNext,
          ),
        ],
      ],
    );

    final liveCountdown = ValueListenableBuilder<int>(
      valueListenable: _elapsedNotifier,
      builder: (_, elapsed, _) {
        final snapshot = computeRestSnapshot(
          elapsedSecs: elapsed,
          recommendedSecs: adjustedRecommended,
          maxSecs: adjustedMax,
        );
        final phaseColor = _phaseColor(colors, snapshot.phase);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatSignedRestTime(snapshot.remainingSecs),
                  style: TextStyle(
                    fontSize: sizes.mainTitleFontSize * 1.4,
                    fontWeight: FontWeight.w700,
                    color: snapshot.phase == ActiveRestPhase.resting
                        ? colors.textPrimary
                        : phaseColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            SizedBox(height: sizes.spacing),
            AppLinearProgressBar(
              value: snapshot.phase == ActiveRestPhase.overtime
                  ? 1.0
                  : snapshot.progress,
              color: phaseColor,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              minHeight: 8,
            ),
          ],
        );
      },
    );

    return ValueListenableBuilder<ActiveRestPhase>(
      valueListenable: _phaseNotifier,
      child: staticControls,
      builder: (_, phase, controls) {
        final phaseColor = _phaseColor(colors, phase);
        return AppCard(
          fullWidth: true,
          borderColor: phase == ActiveRestPhase.overtime ? colors.danger : null,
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
                      label: _phaseLabel(phase),
                      color: phaseColor,
                      isCompact: true,
                    ),
                    Text(
                      rangeCaption,
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: sizes.spacing),
                liveCountdown,
                SizedBox(height: sizes.halfSpacing),
                controls!,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _RestAdjustButton extends StatelessWidget {
  final String label;
  final String semanticLabel;
  final bool enabled;
  final VoidCallback onPressed;

  const _RestAdjustButton({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: InkWell(
        borderRadius: BorderRadius.zero,
        onTap: enabled ? onPressed : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: sizes.minTapTarget),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  fontWeight: FontWeight.w700,
                  color: enabled ? colors.primaryEmphasis : colors.disabled,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
