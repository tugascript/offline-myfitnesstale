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

import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/utils/formatters.dart';

class ActiveProgressBar extends StatefulWidget {
  final DataDisplaySizesList sizes;

  final double progress;
  final int totalSets;
  final int currentSet;
  final String unitLabel;

  const ActiveProgressBar({
    super.key,
    required this.sizes,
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
    final halfSpacing = widget.sizes.spacing / 2;
    final greyColor =
        Theme.of(context).colorScheme.brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(widget.sizes.padding),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Progress',
                    style: TextStyle(
                      fontSize: widget.sizes.subtitleFontSize,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                SizedBox(width: widget.sizes.halfSpacing),
                Text(
                  '${(widget.progress * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: widget.sizes.subtitleFontSize,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
            SizedBox(height: halfSpacing),
            LinearProgressIndicator(
              value: widget.progress,
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest,
              minHeight: widget.sizes.fontSize / 2,
            ),
            SizedBox(height: halfSpacing),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: widget.sizes.halfSpacing,
                runSpacing: widget.sizes.quarterSpacing,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.repeat,
                        size: widget.sizes.fontSize * 1.2,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      Flexible(
                        child: Text(
                          ' ${widget.unitLabel} ${widget.currentSet} of ${widget.totalSets}',
                          style: TextStyle(
                            fontSize: widget.sizes.fontSize,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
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
                        size: widget.sizes.fontSize * 1.2,
                        color: greyColor,
                      ),
                      Flexible(
                        child: Text(
                          ' ${Formatters.formatTimer(_elapsedSeconds)}',
                          style: TextStyle(
                            fontSize: widget.sizes.fontSize,
                            color: greyColor,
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
      ),
    );
  }
}
