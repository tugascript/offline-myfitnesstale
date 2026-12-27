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

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../tokens/build_context_tokens.dart';

/// Value descriptor for a single slice in [AppStackedRatioBar].
@immutable
final class AppRatioSegment {
  final double value;
  final Color color;
  final String label;

  const AppRatioSegment({
    required this.value,
    required this.color,
    required this.label,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppRatioSegment &&
        other.value == value &&
        other.color == color &&
        other.label == label;
  }

  @override
  int get hashCode => Object.hash(value, color, label);
}

/// Sharp multi-segment proportional horizontal strip painted via [CustomPaint]
/// (no `LayoutBuilder`, no `Expanded(flex: 0)` crashes).
class AppStackedRatioBar extends StatelessWidget {
  static const Duration _animationDuration = Duration(milliseconds: 280);

  final List<AppRatioSegment> segments;
  final double? height;
  final bool showLegend;
  final String? emptyLabel;
  final String? semanticsLabel;
  final String? semanticsValue;

  const AppStackedRatioBar({
    super.key,
    required this.segments,
    this.height,
    this.showLegend = false,
    this.emptyLabel,
    this.semanticsLabel,
    this.semanticsValue,
  });

  static double _sanitize(double raw) {
    if (raw.isNaN || raw.isInfinite || raw < 0) return 0.0;
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final resolvedHeight = height ?? sizes.ratioBarHeight;

    final sanitizedValues = [for (final s in segments) _sanitize(s.value)];
    final total = sanitizedValues.fold<double>(0.0, (sum, v) => sum + v);
    final shares = total <= 0
        ? List<double>.filled(segments.length, 0.0)
        : [for (final v in sanitizedValues) v / total];
    final targetShares = _SharesValue(shares);
    final segmentColors = [for (final s in segments) s.color];

    final resolvedSemanticsValue =
        semanticsValue ??
        (total <= 0
            ? (emptyLabel ?? 'No data')
            : [
                for (var i = 0; i < segments.length; i++)
                  '${segments[i].label} ${(shares[i] * 100).round()}%',
              ].join(', '));

    Widget buildPaint(_SharesValue animatedShares) {
      return SizedBox(
        width: double.infinity,
        height: resolvedHeight,
        child: CustomPaint(
          painter: _StackedRatioBarPainter(
            shares: animatedShares.values,
            colors: segmentColors,
            trackColor: colors.surfaceVariant,
          ),
        ),
      );
    }

    final bar = disableAnimations
        ? buildPaint(targetShares)
        : TweenAnimationBuilder<_SharesValue>(
            tween: _SharesTween(end: targetShares),
            duration: _animationDuration,
            curve: Curves.easeOutCubic,
            builder: (_, animatedShares, _) => buildPaint(animatedShares),
          );

    final barWithSkeleton = Semantics(
      container: true,
      label: semanticsLabel,
      value: resolvedSemanticsValue,
      excludeSemantics: true,
      child: Skeleton.replace(
        replacement: SizedBox(
          width: double.infinity,
          height: resolvedHeight,
          child: ColoredBox(color: colors.surfaceVariant),
        ),
        child: bar,
      ),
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
                    Container(width: 8, height: 8, color: segments[i].color),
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
  static const double _gap = 2.0;

  final List<double> shares;
  final List<Color> colors;
  final Color trackColor;

  const _StackedRatioBarPainter({
    required this.shares,
    required this.colors,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final trackPaint = Paint()..color = trackColor;
    final fullRect = Offset.zero & size;
    canvas.drawRect(fullRect, trackPaint);

    final activeIndices = <int>[];
    var totalShare = 0.0;
    final count = math.min(shares.length, colors.length);
    for (var i = 0; i < count; i++) {
      final share = shares[i];
      if (share > 0) {
        activeIndices.add(i);
        totalShare += share;
      }
    }

    if (activeIndices.isEmpty || totalShare <= 0) return;

    final totalGap = _gap * (activeIndices.length - 1);
    final availableWidth = (size.width - totalGap).clamp(0.0, size.width);
    var x = 0.0;

    for (var idx = 0; idx < activeIndices.length; idx++) {
      final segIndex = activeIndices[idx];
      final normalized = shares[segIndex] / totalShare;
      final width = idx == activeIndices.length - 1
          ? (size.width - x).clamp(0.0, size.width)
          : availableWidth * normalized;
      if (width > 0) {
        canvas.drawRect(
          Rect.fromLTWH(x, 0, width, size.height),
          Paint()..color = colors[segIndex],
        );
      }
      x += width + _gap;
    }
  }

  @override
  bool shouldRepaint(_StackedRatioBarPainter oldDelegate) =>
      !listEquals(oldDelegate.shares, shares) ||
      !listEquals(oldDelegate.colors, colors) ||
      oldDelegate.trackColor != trackColor;
}
