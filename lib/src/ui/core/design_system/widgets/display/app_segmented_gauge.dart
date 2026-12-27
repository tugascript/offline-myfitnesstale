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

import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../tokens/build_context_tokens.dart';

/// Sharp geometric horizontal segmented progress gauge rendered via
/// [CustomPaint] (no `LayoutBuilder`, safe inside `AppCarousel.getDryLayout`).
///
/// Accepts unclamped non-negative ratios (`value > 1.0` triggers [overfillColor]
/// with a high-contrast border cue). Bypasses [TweenAnimationBuilder] when
/// `MediaQuery.disableAnimationsOf(context)` is `true` so mid-animation
/// preference changes snap immediately.
class AppSegmentedGauge extends StatelessWidget {
  static const Duration _animationDuration = Duration(milliseconds: 280);

  final double value;
  final int segments;
  final Color? color;
  final Color? trackColor;
  final Color? overfillColor;
  final double? height;
  final String? semanticsLabel;
  final String? semanticsValue;

  const AppSegmentedGauge({
    super.key,
    required this.value,
    this.segments = 12,
    this.color,
    this.trackColor,
    this.overfillColor,
    this.height,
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

    final sanitized = _sanitize(value);
    final resolvedSegments = segments < 1 ? 1 : segments;
    final resolvedHeight = height ?? sizes.segmentedGaugeHeight;
    final resolvedColor = color ?? colors.primaryEmphasis;
    final resolvedTrackColor = trackColor ?? colors.surfaceVariant;
    final isOverfilled = sanitized > 1.0 && overfillColor != null;
    final clampedTarget = sanitized.clamp(0.0, 1.0);
    final resolvedSemanticsValue =
        semanticsValue ?? '${(sanitized * 100).round()}%';

    Widget buildPaint(double animatedProgress) {
      return SizedBox(
        width: double.infinity,
        height: resolvedHeight,
        child: CustomPaint(
          painter: _SegmentedGaugePainter(
            progress: animatedProgress,
            segments: resolvedSegments,
            fillColor: isOverfilled ? overfillColor! : resolvedColor,
            trackColor: resolvedTrackColor,
            overfillBorderColor: isOverfilled ? overfillColor : null,
          ),
        ),
      );
    }

    final gauge = disableAnimations
        ? buildPaint(clampedTarget)
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(end: clampedTarget),
            duration: _animationDuration,
            curve: Curves.easeOutCubic,
            builder: (_, animatedProgress, _) => buildPaint(animatedProgress),
          );

    return Semantics(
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
        child: gauge,
      ),
    );
  }
}

final class _SegmentedGaugePainter extends CustomPainter {
  static const double _gap = 2.0;

  final double progress;
  final int segments;
  final Color fillColor;
  final Color trackColor;
  final Color? overfillBorderColor;

  const _SegmentedGaugePainter({
    required this.progress,
    required this.segments,
    required this.fillColor,
    required this.trackColor,
    this.overfillBorderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || segments <= 0) return;

    final hasOverfillBorder = overfillBorderColor != null;
    final top = hasOverfillBorder ? 2.0 : 0.0;
    final barHeight = (size.height - (hasOverfillBorder ? 4.0 : 0.0)).clamp(
      1.0,
      size.height,
    );

    if (hasOverfillBorder) {
      final borderPaint = Paint()
        ..color = overfillBorderColor!
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset.zero, Offset(size.width, 0), borderPaint);
      canvas.drawLine(
        Offset(0, size.height - 0.5),
        Offset(size.width, size.height - 0.5),
        borderPaint,
      );
    }

    final totalGap = _gap * (segments - 1);
    final availableWidth = (size.width - totalGap).clamp(0.0, size.width);
    final segmentWidth = availableWidth / segments;
    if (segmentWidth <= 0) return;

    final trackPaint = Paint()..color = trackColor;
    final fillPaint = Paint()..color = fillColor;
    final filledUnits = (progress.clamp(0.0, 1.0) * segments);

    for (var i = 0; i < segments; i++) {
      final left = i * (segmentWidth + _gap);
      final rect = Rect.fromLTWH(left, top, segmentWidth, barHeight);
      canvas.drawRect(rect, trackPaint);

      final segmentFill = (filledUnits - i).clamp(0.0, 1.0);
      if (segmentFill > 0) {
        final fillRect = Rect.fromLTWH(
          left,
          top,
          segmentWidth * segmentFill,
          barHeight,
        );
        canvas.drawRect(fillRect, fillPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_SegmentedGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.segments != segments ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.overfillBorderColor != overfillBorderColor;
}
