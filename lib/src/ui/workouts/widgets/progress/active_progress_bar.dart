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

import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';

class ActiveProgressBar extends StatefulWidget {
  final double progress;
  final int totalSets;
  final int currentSet;
  final String unitLabel;
  final DateTime? startedAt;
  final DateTime Function()? now;
  final bool isPaused;

  const ActiveProgressBar({
    super.key,
    required this.progress,
    required this.totalSets,
    required this.currentSet,
    this.unitLabel = 'Set',
    this.startedAt,
    this.now,
    this.isPaused = false,
  });

  @override
  State<ActiveProgressBar> createState() => _ActiveProgressBarState();
}

class _ActiveProgressBarState extends State<ActiveProgressBar>
    with WidgetsBindingObserver {
  late final DateTime _fallbackStartedAt;
  late final ValueNotifier<int> _elapsedNotifier;
  Timer? _workoutTimer;

  DateTime _now() => (widget.now ?? clock.now)();

  int get _elapsedSeconds {
    final anchor = widget.startedAt ?? _fallbackStartedAt;
    final delta = _now().difference(anchor);
    return delta.isNegative ? 0 : delta.inSeconds;
  }

  void _syncTimer() {
    if (widget.isPaused) {
      _workoutTimer?.cancel();
      _workoutTimer = null;
      return;
    }
    _workoutTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !widget.isPaused) {
        _elapsedNotifier.value = _elapsedSeconds;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fallbackStartedAt = _now();
    _elapsedNotifier = ValueNotifier<int>(_elapsedSeconds);
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant ActiveProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPaused != widget.isPaused ||
        oldWidget.startedAt != widget.startedAt) {
      _elapsedNotifier.value = _elapsedSeconds;
      _syncTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _elapsedNotifier.value = _elapsedSeconds;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _workoutTimer?.cancel();
    _elapsedNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    return DecoratedBox(
      decoration: BoxDecoration(color: colors.surface),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppLinearProgressBar(
            value: widget.progress,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            minHeight: 4,
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: sizes.viewPadding,
              vertical: sizes.thirdPadding,
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: sizes.halfSpacing,
              runSpacing: sizes.quarterSpacing,
              children: [
                Text(
                  '${widget.unitLabel} ${widget.currentSet} of ${widget.totalSets} · ${(widget.progress * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule,
                      size: sizes.iconXs,
                      color: colors.textSubtle,
                    ),
                    SizedBox(width: sizes.quarterSpacing),
                    ValueListenableBuilder<int>(
                      valueListenable: _elapsedNotifier,
                      builder: (_, elapsed, _) => Text(
                        Formatters.formatTimer(elapsed),
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          color: colors.textSubtle,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const AppDivider(height: 1),
        ],
      ),
    );
  }
}
