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

/// Centralized color mapping for macronutrients across all nutrition screens.
///
/// Keeps Calories on brand orange (`primary` / `primaryEmphasis`) with zero
/// Dark Mode collision, separates P/C/F cleanly across Light & Dark themes,
/// and reserves `warning` / `danger` exclusively for overfill and errors.
abstract final class MacroColors {
  static Color protein(AppColorsExtension colors) => colors.info;
  static Color carbs(AppColorsExtension colors) => colors.accentTeal;
  static Color fat(AppColorsExtension colors) => colors.accentPurple;

  static String _formatGrams(num value) => value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);

  static TextSpan _macroSpan(String prefix, num value, Color color) => TextSpan(
    text: '$prefix: ${_formatGrams(value)}g',
    style: TextStyle(color: color, fontWeight: FontWeight.w600),
  );

  /// Builds color-coded `P: Xg C: Yg F: Zg` inline spans for list cards.
  static List<InlineSpan> summarySpans(
    AppColorsExtension colors, {
    required num protein,
    required num carbs,
    required num fat,
  }) => [
    _macroSpan('P', protein, MacroColors.protein(colors)),
    const TextSpan(text: ' '),
    _macroSpan('C', carbs, MacroColors.carbs(colors)),
    const TextSpan(text: ' '),
    _macroSpan('F', fat, MacroColors.fat(colors)),
  ];
}
