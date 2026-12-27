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

import '../../../core/design_system/design_system.dart';

/// Full-width sharp square-framed horizontal graduated water level bar painted
/// via [CustomPaint]. Respects `MediaQuery.disableAnimationsOf(context)`,
/// isolates animated repaints via [RepaintBoundary], and integrates with
/// [AppSkeleton] via [Skeleton.replace].
class WaterLevelGauge extends StatelessWidget {
  static const Duration _animationDuration = Duration(milliseconds: 280);

  final int currentMl;
  final int targetMl;
  final double? height;
  final String? semanticsLabel;

  const WaterLevelGauge({
    super.key,
    required this.currentMl,
    required this.targetMl,
    this.height,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final resolvedHeight = height ?? sizes.waterGaugeHeight;

    final safeCurrent = currentMl < 0 ? 0 : currentMl;
    final rawProgress = targetMl > 0 ? safeCurrent / targetMl : 0.0;
    final clampedTarget = rawProgress.clamp(0.0, 1.0);
    final pct = (rawProgress * 100).round();

    Widget buildPaint(double animatedProgress) {
      return SizedBox(
        width: double.infinity,
        height: resolvedHeight,
        child: CustomPaint(
          painter: _WaterLevelPainter(
            progress: animatedProgress,
            fillColor: colors.water,
            trackColor: colors.surfaceVariant,
            borderColor: colors.borderSubtle,
            tickColor: colors.textSubtle,
            filledTickColor: colors.surface,
          ),
        ),
      );
    }

    final gauge = disableAnimations
        ? buildPaint(clampedTarget)
        : RepaintBoundary(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: clampedTarget),
              duration: _animationDuration,
              curve: Curves.easeOutCubic,
              builder: (_, animatedProgress, _) => buildPaint(animatedProgress),
            ),
          );

    return Semantics(
      container: true,
      label: semanticsLabel ?? 'Water intake',
      value: '$safeCurrent of $targetMl ml ($pct%)',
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

final class _WaterLevelPainter extends CustomPainter {
  final double progress;
  final Color fillColor;
  final Color trackColor;
  final Color borderColor;
  final Color tickColor;
  final Color filledTickColor;

  const _WaterLevelPainter({
    required this.progress,
    required this.fillColor,
    required this.trackColor,
    required this.borderColor,
    required this.tickColor,
    required this.filledTickColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final fullRect = Offset.zero & size;
    final paint = Paint()..color = trackColor;
    canvas.drawRect(fullRect, paint);

    final fillWidth = size.width * progress.clamp(0.0, 1.0);
    if (fillWidth > 0) {
      paint.color = fillColor;
      canvas.drawRect(Rect.fromLTWH(0, 0, fillWidth, size.height), paint);
    }

    // Graduation ticks at 25%, 50%, 75% with high contrast on both track & fill.
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final tickHeight = size.height * 0.35;
    final unfilledTick = tickColor.withValues(alpha: 0.7);
    final filledTick = filledTickColor.withValues(alpha: 0.85);
    for (final fraction in const [0.25, 0.5, 0.75]) {
      final x = size.width * fraction;
      paint.color = x <= fillWidth ? filledTick : unfilledTick;
      canvas.drawLine(
        Offset(x, size.height - tickHeight),
        Offset(x, size.height),
        paint,
      );
    }

    paint.color = borderColor;
    canvas.drawRect(fullRect.deflate(0.5), paint);
  }

  @override
  bool shouldRepaint(_WaterLevelPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.tickColor != tickColor ||
      oldDelegate.filledTickColor != filledTickColor;
}
