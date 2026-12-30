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

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../tokens/build_context_tokens.dart';

enum AppCadenceCellState {
  completed('completed'),
  missed('missed'),
  scheduled('scheduled'),
  optional('optional'),
  rest('rest day'),
  empty('not scheduled');

  final String semanticLabel;
  const AppCadenceCellState(this.semanticLabel);
}

@immutable
final class AppCadenceCell extends Equatable {
  final String label;
  final AppCadenceCellState state;
  final bool isToday;
  final String semanticsLabel;

  const AppCadenceCell({
    required this.label,
    required this.state,
    this.isToday = false,
    required this.semanticsLabel,
  });

  @override
  List<Object?> get props => [label, state, isToday, semanticsLabel];
}

/// Read-only sharp geometric cadence strip (e.g., 7-day plan progress row).
///
/// Deliberately avoids [LayoutBuilder] so it stays safe inside
/// `AppCarousel.getDryLayout`.
class AppCadenceGrid extends StatelessWidget {
  final List<AppCadenceCell> cells;

  const AppCadenceGrid({super.key, required this.cells});

  @override
  Widget build(BuildContext context) {
    if (cells.isEmpty) return const SizedBox.shrink();

    final sizes = context.appSizes;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < cells.length; i++) ...[
          if (i > 0) SizedBox(width: sizes.gaugeGap),
          Expanded(child: _CadenceCellWidget(cell: cells[i])),
        ],
      ],
    );
  }
}

class _CadenceCellWidget extends StatelessWidget {
  static const double _defaultBorderWidth = 1.0;
  static const double _statusBorderWidth = 1.5;
  static const double _todayBorderWidth = 2.0;

  static const double _completedBgAlpha = 0.15;
  static const double _completedBorderAlpha = 0.7;
  static const double _missedBgAlpha = 0.15;
  static const double _missedBorderAlpha = 0.7;
  static const double _scheduledBgAlpha = 0.10;
  static const double _scheduledBorderAlpha = 0.40;
  static const double _optionalBgAlpha = 0.12;
  static const double _optionalBorderAlpha = 0.55;
  static const double _restBgAlpha = 0.35;
  static const double _emptyBorderAlpha = 0.5;

  static const double _emptyDashWidthFactor = 0.6;
  static const double _emptyDashHeightFactor = 1.5;

  final AppCadenceCell cell;

  const _CadenceCellWidget({required this.cell});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    final (:bg, :borderColor, :borderWidth, :indicator) = switch (cell.state) {
      AppCadenceCellState.completed => (
        bg: colors.success.withValues(alpha: _completedBgAlpha),
        borderColor: colors.success.withValues(alpha: _completedBorderAlpha),
        borderWidth: _statusBorderWidth,
        indicator: Icon(Icons.check, size: sizes.iconXs, color: colors.success),
      ),
      AppCadenceCellState.missed => (
        bg: colors.warning.withValues(alpha: _missedBgAlpha),
        borderColor: colors.warning.withValues(alpha: _missedBorderAlpha),
        borderWidth: _statusBorderWidth,
        indicator: Icon(Icons.close, size: sizes.iconXs, color: colors.warning),
      ),
      AppCadenceCellState.scheduled => (
        bg: colors.primaryEmphasis.withValues(alpha: _scheduledBgAlpha),
        borderColor: colors.primaryEmphasis.withValues(
          alpha: _scheduledBorderAlpha,
        ),
        borderWidth: _defaultBorderWidth,
        indicator: SizedBox.square(
          dimension: sizes.legendSwatchSize,
          child: ColoredBox(color: colors.primaryEmphasis),
        ),
      ),
      AppCadenceCellState.optional => (
        bg: colors.accentAmber.withValues(alpha: _optionalBgAlpha),
        borderColor: colors.accentAmber.withValues(alpha: _optionalBorderAlpha),
        borderWidth: _defaultBorderWidth,
        indicator: SizedBox.square(
          dimension: sizes.legendSwatchSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: colors.accentAmber,
                width: _statusBorderWidth,
              ),
            ),
          ),
        ),
      ),
      AppCadenceCellState.rest => (
        bg: colors.surfaceVariant.withValues(alpha: _restBgAlpha),
        borderColor: colors.borderSubtle,
        borderWidth: _defaultBorderWidth,
        indicator: Icon(
          Icons.snooze,
          size: sizes.iconXs,
          color: colors.textSubtle,
        ),
      ),
      AppCadenceCellState.empty => (
        bg: Colors.transparent,
        borderColor: colors.borderSubtle.withValues(alpha: _emptyBorderAlpha),
        borderWidth: _defaultBorderWidth,
        indicator: SizedBox(
          width: sizes.iconXs * _emptyDashWidthFactor,
          height: sizes.gaugeBorderWidth * _emptyDashHeightFactor,
          child: ColoredBox(color: colors.textSubtle),
        ),
      ),
    };

    final border = Border.all(
      color: cell.isToday ? colors.primaryEmphasis : borderColor,
      width: cell.isToday ? _todayBorderWidth : borderWidth,
    );

    return Semantics(
      container: true,
      label: cell.semanticsLabel,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              cell.label,
              style: TextStyle(
                fontSize: sizes.smallFontSize,
                fontWeight: cell.isToday ? FontWeight.bold : FontWeight.w600,
                color: cell.isToday
                    ? colors.primaryEmphasis
                    : colors.textSubtle,
              ),
            ),
          ),
          SizedBox(height: sizes.quarterSpacing),
          Skeleton.replace(
            height: sizes.iconLg,
            replacement: SizedBox(
              height: sizes.iconLg,
              width: double.infinity,
              child: ColoredBox(color: colors.surfaceVariant),
            ),
            child: Container(
              height: sizes.iconLg,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: bg, border: border),
              child: indicator,
            ),
          ),
        ],
      ),
    );
  }
}
