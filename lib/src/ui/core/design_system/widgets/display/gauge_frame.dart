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

/// Shared non-negative finite sanitizer for geometric gauge inputs.
double sanitizeGaugeValue(num raw) {
  final value = raw.toDouble();
  if (value.isNaN || value.isInfinite || value < 0) return 0.0;
  return value;
}

/// Internal frame shared by design-system [CustomPaint] gauges.
///
/// Provides [Semantics], [Skeleton.replace], and optional [RepaintBoundary]
/// isolation (for animating gauges) without introducing `LayoutBuilder`.
class GaugeFrame extends StatelessWidget {
  static const Duration animationDuration = Duration(milliseconds: 280);

  final double height;
  final String? semanticsLabel;
  final String semanticsValue;
  final bool isolateRepaint;
  final Widget child;

  const GaugeFrame({
    super.key,
    required this.height,
    this.semanticsLabel,
    required this.semanticsValue,
    this.isolateRepaint = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final content = isolateRepaint ? RepaintBoundary(child: child) : child;

    return Semantics(
      container: true,
      label: semanticsLabel,
      value: semanticsValue,
      excludeSemantics: true,
      child: Skeleton.replace(
        replacement: SizedBox(
          width: double.infinity,
          height: height,
          child: ColoredBox(color: colors.surfaceVariant),
        ),
        child: content,
      ),
    );
  }
}
