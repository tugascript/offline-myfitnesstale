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

import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';

class ActiveProgressBar extends StatefulWidget {
  final double progress;
  final int totalSets;
  final int currentSet;
  final String unitLabel;

  const ActiveProgressBar({
    super.key,
    required this.progress,
    required this.totalSets,
    required this.currentSet,
    this.unitLabel = 'Set',
  });

  @override
  State<ActiveProgressBar> createState() => _ActiveProgressBarState();
}

class _ActiveProgressBarState extends State<ActiveProgressBar> {
  int _elapsedSeconds = 0;
  late final Timer? _workoutTimer;

  @override
  void initState() {
    super.initState();
    _workoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (context.mounted) {
        setState(() {
          _elapsedSeconds++;
        });
      }
    });
  }

  @override
  void dispose() {
    _workoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colors = context.appColors;
    final sizes = context.appSizes;

    return AppCard(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Progress',
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              Text(
                '${(widget.progress * 100).toStringAsFixed(0)}%',
                style: TextStyle(
                  fontSize: sizes.subtitleFontSize,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppLinearProgressBar(
            value: widget.progress,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            minHeight: sizes.fontSize / 2,
          ),
          SizedBox(height: sizes.halfSpacing),
          SizedBox(
            width: double.infinity,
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
                      Icons.repeat,
                      size: sizes.iconSm,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    Flexible(
                      child: Text(
                        ' ${widget.unitLabel} ${widget.currentSet} of ${widget.totalSets}',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _elapsedSeconds % 2 == 0
                          ? Icons.hourglass_top_outlined
                          : Icons.hourglass_bottom_outlined,
                      size: sizes.iconSm,
                      color: colors.textSubtle,
                    ),
                    Flexible(
                      child: Text(
                        ' ${Formatters.formatTimer(_elapsedSeconds)}',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          color: colors.textSubtle,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
