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

import '../../core/design_system/design_system.dart';
import '../utils/macro_colors.dart';

/// Calorie-weighted macronutrient ratio bar (`4P + 4C + 9F` denominator)
/// built on [AppStackedRatioBar] and [MacroColors].
class MacroRatioStrip extends StatelessWidget {
  final num protein;
  final num carbs;
  final num fat;
  final bool showLegend;
  final double? height;
  final String? emptyLabel;
  final String? semanticsLabel;

  const MacroRatioStrip({
    super.key,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.showLegend = false,
    this.height,
    this.emptyLabel,
    this.semanticsLabel,
  });

  static double _nonNegative(num value) {
    final asDouble = value.toDouble();
    if (asDouble.isNaN || asDouble.isInfinite || asDouble < 0) return 0.0;
    return asDouble;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final pKcal = _nonNegative(protein) * 4.0;
    final cKcal = _nonNegative(carbs) * 4.0;
    final fKcal = _nonNegative(fat) * 9.0;
    final totalKcal = pKcal + cKcal + fKcal;

    final resolvedSemanticsValue = totalKcal <= 0
        ? (emptyLabel ?? 'No macros logged')
        : 'Protein ${(pKcal / totalKcal * 100).round()}%, '
              'Carbs ${(cKcal / totalKcal * 100).round()}%, '
              'Fat ${(fKcal / totalKcal * 100).round()}%';

    return AppStackedRatioBar(
      height: height,
      showLegend: showLegend,
      emptyLabel: emptyLabel,
      semanticsLabel: semanticsLabel ?? 'Macro split',
      semanticsValue: resolvedSemanticsValue,
      segments: [
        AppRatioSegment(
          value: pKcal,
          color: MacroColors.protein(colors),
          label: 'Protein',
        ),
        AppRatioSegment(
          value: cKcal,
          color: MacroColors.carbs(colors),
          label: 'Carbs',
        ),
        AppRatioSegment(
          value: fKcal,
          color: MacroColors.fat(colors),
          label: 'Fat',
        ),
      ],
    );
  }
}
