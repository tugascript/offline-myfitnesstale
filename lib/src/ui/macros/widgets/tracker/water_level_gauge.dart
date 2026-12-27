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

import '../../../core/design_system/design_system.dart';

/// Full-width sharp square-framed horizontal graduated water level bar built on
/// [AppSegmentedGauge] (`segments: 1`, `25% / 50% / 75%` ticks, overfill cue).
class WaterLevelGauge extends StatelessWidget {
  static const List<double> _ticks = [0.25, 0.5, 0.75];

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

    final safeCurrent = currentMl < 0 ? 0 : currentMl;
    final rawProgress = targetMl > 0 ? safeCurrent / targetMl : 0.0;
    final pct = (rawProgress * 100).round();

    return AppSegmentedGauge(
      value: rawProgress,
      segments: 1,
      height: height ?? sizes.waterGaugeHeight,
      color: colors.water,
      overfillColor: colors.warning,
      frameBorderColor: colors.borderSubtle,
      ticks: _ticks,
      tickColor: colors.textSubtle,
      filledTickColor: colors.surface,
      semanticsLabel: semanticsLabel ?? 'Water intake',
      semanticsValue: '$safeCurrent of $targetMl ml ($pct%)',
    );
  }
}
