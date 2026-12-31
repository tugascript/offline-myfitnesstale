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

import '../../tokens/build_context_tokens.dart';

/// Square-cornered accessible checkbox with a sharp mitered check mark.
class AppCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final double? size;
  final Color? activeColor;
  final Color? checkColor;
  final String? semanticLabel;

  const AppCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.size,
    this.activeColor,
    this.checkColor,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isInteractive = enabled && onChanged != null;
    final boxSize = size ?? sizes.iconSm;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 120);

    final Color fillColor;
    final Color borderColor;
    final Color resolvedCheckColor;

    if (!isInteractive) {
      fillColor = value ? colors.disabled : Colors.transparent;
      borderColor = colors.disabled;
      resolvedCheckColor = colors.surface;
    } else if (value) {
      fillColor = activeColor ?? colors.primary;
      borderColor = fillColor;
      resolvedCheckColor = checkColor ?? colors.onPrimary;
    } else {
      fillColor = Colors.transparent;
      borderColor = colors.textMuted;
      resolvedCheckColor = checkColor ?? colors.onPrimary;
    }

    return Semantics(
      checked: value,
      button: true,
      enabled: isInteractive,
      label: semanticLabel,
      child: InkWell(
        onTap: isInteractive ? () => onChanged!(!value) : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: sizes.minTapTarget,
            minHeight: sizes.minTapTarget,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: AnimatedContainer(
              duration: duration,
              width: boxSize,
              height: boxSize,
              decoration: BoxDecoration(
                color: fillColor,
                border: Border.all(color: borderColor, width: 1.5),
              ),
              child: value
                  ? CustomPaint(
                      size: Size.square(boxSize),
                      painter: _SharpCheckPainter(color: resolvedCheckColor),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _SharpCheckPainter extends CustomPainter {
  final Color color;

  const _SharpCheckPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0.22 * w, 0.52 * h)
      ..lineTo(0.42 * w, 0.72 * h)
      ..lineTo(0.78 * w, 0.28 * h);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.14).clamp(1.75, 3.0)
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SharpCheckPainter oldDelegate) =>
      color != oldDelegate.color;
}
