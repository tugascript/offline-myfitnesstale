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

/// Displays buttons side-by-side at equal width, stretching a single child
/// full width and stacking vertically on narrow screens or high text scales.
class AppButtonRow extends StatelessWidget {
  static const double _minButtonWidth = 155;
  static const double _stackAtTextScale = 1.5;

  final List<Widget> children;

  const AppButtonRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    final sizes = context.appSizes;
    final gap = sizes.spacing;
    final effectiveTextScale =
        MediaQuery.textScalerOf(context).scale(sizes.subtitleFontSize) /
        sizes.subtitleFontSize;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (children.length == 1) {
          if (constraints.hasBoundedWidth) {
            return SizedBox(width: double.infinity, child: children.single);
          }
          return children.single;
        }

        final requiredWidth =
            children.length * _minButtonWidth * effectiveTextScale +
            gap * (children.length - 1);
        final shouldStack =
            effectiveTextScale >= _stackAtTextScale ||
            (constraints.hasBoundedWidth &&
                constraints.maxWidth < requiredWidth);

        if (shouldStack) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: constraints.hasBoundedWidth
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.start,
            spacing: gap,
            children: children,
          );
        }

        if (!constraints.hasBoundedWidth) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            spacing: gap,
            children: children,
          );
        }

        return Row(
          spacing: gap,
          children: [for (final child in children) Expanded(child: child)],
        );
      },
    );
  }
}
