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

/// Compact line-chart legend item supporting solid and dashed swatches.
class AppChartLegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool isDashed;

  const AppChartLegendItem({
    super.key,
    required this.color,
    required this.label,
    this.isDashed = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final strokeHeight = sizes.quarterSpacing * 0.75;
    final dashWidth = sizes.halfSpacing;
    final dashGap = sizes.quarterSpacing * 0.5;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDashed)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: dashWidth, height: strokeHeight, color: color),
              SizedBox(width: dashGap),
              Container(width: dashWidth, height: strokeHeight, color: color),
            ],
          )
        else
          Container(
            width: dashWidth * 2 + dashGap,
            height: strokeHeight,
            color: color,
          ),
        SizedBox(width: sizes.quarterSpacing),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          ),
        ),
      ],
    );
  }
}
