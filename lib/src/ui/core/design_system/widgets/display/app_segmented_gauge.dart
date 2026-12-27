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

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../tokens/build_context_tokens.dart';
import 'gauge_frame.dart';

/// Sharp geometric horizontal segmented (or single-bar graduated) progress
/// gauge rendered via [CustomPaint] (`AppCarousel.getDryLayout`-safe).
///
/// Accepts unclamped non-negative ratios (`value > 1.0` triggers [overfillColor]
/// with a high-contrast border cue). Bypasses [TweenAnimationBuilder] when
/// `MediaQuery.disableAnimationsOf(context)` is `true` so mid-animation
/// preference changes snap immediately.
class AppSegmentedGauge extends StatelessWidget {
  final double value;
  final int segments;
  final Color? color;
  final Color? trackColor;
  final Color? overfillColor;
  final Color? frameBorderColor;
  final List<double> ticks;
  final Color? tickColor;
  final Color? filledTickColor;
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
    this.frameBorderColor,
    this.ticks = const [],
    this.tickColor,
    this.filledTickColor,
    this.height,
    this.semanticsLabel,
    this.semanticsValue,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final sanitized = sanitizeGaugeValue(value);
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
            gap: sizes.gaugeGap,
            borderWidth: sizes.gaugeBorderWidth,
            fillColor: isOverfilled ? overfillColor! : resolvedColor,
            trackColor: resolvedTrackColor,
            overfillBorderColor: isOverfilled ? overfillColor : null,
            frameBorderColor: isOverfilled ? null : frameBorderColor,
            ticks: ticks,
            tickColor: tickColor ?? colors.textSubtle,
            filledTickColor: filledTickColor ?? colors.surface,
          ),
        ),
      );
    }

    final gauge = disableAnimations
        ? buildPaint(clampedTarget)
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(end: clampedTarget),
            duration: GaugeFrame.animationDuration,
            curve: Curves.easeOutCubic,
            builder: (_, animatedProgress, _) => buildPaint(animatedProgress),
          );

    return GaugeFrame(
      height: resolvedHeight,
      semanticsLabel: semanticsLabel,
      semanticsValue: resolvedSemanticsValue,
      isolateRepaint: !disableAnimations,
      child: gauge,
    );
  }
}

final class _SegmentedGaugePainter extends CustomPainter {
  final double progress;
  final int segments;
  final double gap;
  final double borderWidth;
  final Color fillColor;
  final Color trackColor;
  final Color? overfillBorderColor;
  final Color? frameBorderColor;
  final List<double> ticks;
  final Color tickColor;
  final Color filledTickColor;

  const _SegmentedGaugePainter({
    required this.progress,
    required this.segments,
    required this.gap,
    required this.borderWidth,
    required this.fillColor,
    required this.trackColor,
    this.overfillBorderColor,
    this.frameBorderColor,
    this.ticks = const [],
    required this.tickColor,
    required this.filledTickColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || segments <= 0) return;

    final hasOverfillBorder = overfillBorderColor != null;
    final top = hasOverfillBorder ? borderWidth * 2 : 0.0;
    final barHeight = (size.height - (hasOverfillBorder ? borderWidth * 4 : 0))
        .clamp(1.0, size.height);

    if (hasOverfillBorder) {
      final halfBorder = borderWidth / 2;
      final borderPaint = Paint()
        ..color = overfillBorderColor!
        ..strokeWidth = borderWidth;
      canvas.drawLine(
        Offset(0, halfBorder),
        Offset(size.width, halfBorder),
        borderPaint,
      );
      canvas.drawLine(
        Offset(0, size.height - halfBorder),
        Offset(size.width, size.height - halfBorder),
        borderPaint,
      );
    }

    final totalGap = gap * (segments - 1);
    final availableWidth = (size.width - totalGap).clamp(0.0, size.width);
    final segmentWidth = availableWidth / segments;
    if (segmentWidth <= 0) return;

    final trackPaint = Paint()..color = trackColor;
    final fillPaint = Paint()..color = fillColor;
    final clampedProgress = progress.clamp(0.0, 1.0);
    final filledUnits = clampedProgress * segments;

    for (var i = 0; i < segments; i++) {
      final left = i * (segmentWidth + gap);
      canvas.drawRect(
        Rect.fromLTWH(left, top, segmentWidth, barHeight),
        trackPaint,
      );

      final segmentFill = (filledUnits - i).clamp(0.0, 1.0);
      if (segmentFill > 0) {
        canvas.drawRect(
          Rect.fromLTWH(left, top, segmentWidth * segmentFill, barHeight),
          fillPaint,
        );
      }
    }

    if (ticks.isNotEmpty) {
      final fillEdgeX = size.width * clampedProgress;
      final tickHeight = barHeight * 0.35;
      final bottom = top + barHeight;
      final tickPaint = Paint()..strokeWidth = borderWidth;
      final unfilledColor = tickColor.withValues(alpha: 0.7);
      final filledColor = filledTickColor.withValues(alpha: 0.85);
      for (final fraction in ticks) {
        final x = size.width * fraction;
        tickPaint.color = x <= fillEdgeX ? filledColor : unfilledColor;
        canvas.drawLine(
          Offset(x, bottom - tickHeight),
          Offset(x, bottom),
          tickPaint,
        );
      }
    }

    if (frameBorderColor != null) {
      canvas.drawRect(
        (Offset.zero & size).deflate(borderWidth / 2),
        Paint()
          ..color = frameBorderColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth,
      );
    }
  }

  @override
  bool shouldRepaint(_SegmentedGaugePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.segments != segments ||
      oldDelegate.gap != gap ||
      oldDelegate.borderWidth != borderWidth ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.overfillBorderColor != overfillBorderColor ||
      oldDelegate.frameBorderColor != frameBorderColor ||
      !listEquals(oldDelegate.ticks, ticks) ||
      oldDelegate.tickColor != tickColor ||
      oldDelegate.filledTickColor != filledTickColor;
}
