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

import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../tokens/build_context_tokens.dart';
import 'gauge_frame.dart';

/// Value descriptor for a single slice in [AppStackedRatioBar].
@immutable
final class AppRatioSegment extends Equatable {
  final double value;
  final Color color;
  final String label;

  const AppRatioSegment({
    required this.value,
    required this.color,
    required this.label,
  });

  @override
  List<Object?> get props => [value, color, label];
}

/// Sharp multi-segment proportional horizontal strip painted via [CustomPaint]
/// (no `LayoutBuilder`, no `Expanded(flex: 0)` crashes).
class AppStackedRatioBar extends StatelessWidget {
  final List<AppRatioSegment> segments;
  final double? height;
  final bool showLegend;
  final bool animate;
  final String? emptyLabel;
  final String? semanticsLabel;
  final String? semanticsValue;

  const AppStackedRatioBar({
    super.key,
    required this.segments,
    this.height,
    this.showLegend = false,
    this.animate = true,
    this.emptyLabel,
    this.semanticsLabel,
    this.semanticsValue,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final shouldAnimate = animate && !disableAnimations;
    final resolvedHeight = height ?? sizes.ratioBarHeight;

    final sanitizedValues = [
      for (final s in segments) sanitizeGaugeValue(s.value),
    ];
    final total = sanitizedValues.fold<double>(0.0, (sum, v) => sum + v);
    final shares = total <= 0
        ? List<double>.filled(segments.length, 0.0)
        : [for (final v in sanitizedValues) v / total];
    final segmentColors = [for (final s in segments) s.color];

    final resolvedSemanticsValue =
        semanticsValue ??
        (total <= 0
            ? (emptyLabel ?? 'No data')
            : [
                for (var i = 0; i < segments.length; i++)
                  '${segments[i].label} ${(shares[i] * 100).round()}%',
              ].join(', '));

    Widget buildPaint(List<double> animatedShares) {
      return SizedBox(
        width: double.infinity,
        height: resolvedHeight,
        child: CustomPaint(
          painter: _StackedRatioBarPainter(
            shares: animatedShares,
            colors: segmentColors,
            trackColor: colors.surfaceVariant,
            gap: sizes.gaugeGap,
          ),
        ),
      );
    }

    final bar = shouldAnimate
        ? TweenAnimationBuilder<_SharesValue>(
            tween: _SharesTween(end: _SharesValue(shares)),
            duration: GaugeFrame.animationDuration,
            curve: Curves.easeOutCubic,
            builder: (_, animatedShares, _) =>
                buildPaint(animatedShares.values),
          )
        : buildPaint(shares);

    final barWithSkeleton = GaugeFrame(
      height: resolvedHeight,
      semanticsLabel: semanticsLabel,
      semanticsValue: resolvedSemanticsValue,
      isolateRepaint: shouldAnimate,
      child: bar,
    );

    if (!showLegend && (total > 0 || emptyLabel == null)) {
      return barWithSkeleton;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        barWithSkeleton,
        if (total <= 0 && emptyLabel != null) ...[
          SizedBox(height: sizes.quarterSpacing),
          Text(
            emptyLabel!,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          ),
        ] else if (showLegend && segments.isNotEmpty) ...[
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.quarterSpacing,
            children: [
              for (var i = 0; i < segments.length; i++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: sizes.legendSwatchSize,
                      height: sizes.legendSwatchSize,
                      color: segments[i].color,
                    ),
                    SizedBox(width: sizes.quarterSpacing),
                    Flexible(
                      child: Text(
                        '${segments[i].label} ${(shares[i] * 100).round()}%',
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
        ],
      ],
    );
  }
}

@immutable
final class _SharesValue {
  final List<double> values;

  const _SharesValue(this.values);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _SharesValue && listEquals(other.values, values);
  }

  @override
  int get hashCode => Object.hashAll(values);
}

final class _SharesTween extends Tween<_SharesValue> {
  _SharesTween({super.end}) : super(begin: end);

  @override
  _SharesValue lerp(double t) {
    final a = begin?.values ?? const <double>[];
    final b = end?.values ?? const <double>[];
    final length = math.max(a.length, b.length);
    return _SharesValue([
      for (var i = 0; i < length; i++)
        (i < a.length ? a[i] : 0.0) +
            ((i < b.length ? b[i] : 0.0) - (i < a.length ? a[i] : 0.0)) * t,
    ]);
  }
}

final class _StackedRatioBarPainter extends CustomPainter {
  final List<double> shares;
  final List<Color> colors;
  final Color trackColor;
  final double gap;

  const _StackedRatioBarPainter({
    required this.shares,
    required this.colors,
    required this.trackColor,
    required this.gap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final paint = Paint()..color = trackColor;
    canvas.drawRect(Offset.zero & size, paint);

    var activeCount = 0;
    var lastActiveIndex = -1;
    var totalShare = 0.0;
    final count = math.min(shares.length, colors.length);
    for (var i = 0; i < count; i++) {
      final share = shares[i];
      if (share > 0) {
        activeCount++;
        lastActiveIndex = i;
        totalShare += share;
      }
    }

    if (activeCount == 0 || totalShare <= 0) return;

    final totalGap = gap * (activeCount - 1);
    final availableWidth = (size.width - totalGap).clamp(0.0, size.width);
    var x = 0.0;

    for (var i = 0; i < count; i++) {
      final share = shares[i];
      if (share <= 0) continue;
      final normalized = share / totalShare;
      final width = i == lastActiveIndex
          ? (size.width - x).clamp(0.0, size.width)
          : availableWidth * normalized;
      if (width > 0) {
        paint.color = colors[i];
        canvas.drawRect(Rect.fromLTWH(x, 0, width, size.height), paint);
      }
      x += width + gap;
    }
  }

  @override
  bool shouldRepaint(_StackedRatioBarPainter oldDelegate) =>
      !listEquals(oldDelegate.shares, shares) ||
      !listEquals(oldDelegate.colors, colors) ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.gap != gap;
}
