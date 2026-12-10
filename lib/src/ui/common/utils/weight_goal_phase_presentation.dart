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

import '../../../data/utils/display_names.dart';
import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';

@immutable
final class WeightGoalPhasePresentation {
  final String label;
  final IconData icon;
  final Color color;

  const WeightGoalPhasePresentation({
    required this.label,
    required this.icon,
    required this.color,
  });

  factory WeightGoalPhasePresentation.fromPhase(
    WeightGoalPhase? phase, [
    Brightness brightness = Brightness.light,
  ]) {
    final colors = AppColorsExtension.fromBrightness(brightness);
    final label = EnumDisplayNames.getWeightGoalPhaseDisplayName(phase);
    return switch (phase) {
      WeightGoalPhase.cut => WeightGoalPhasePresentation(
        label: label,
        icon: Icons.trending_down,
        color: colors.success,
      ),
      WeightGoalPhase.maintain => WeightGoalPhasePresentation(
        label: label,
        icon: Icons.trending_flat,
        color: colors.accentOrange,
      ),
      WeightGoalPhase.bulk => WeightGoalPhasePresentation(
        label: label,
        icon: Icons.trending_up,
        color: colors.danger,
      ),
      null => WeightGoalPhasePresentation(
        label: label,
        icon: Icons.help,
        color: colors.disabled,
      ),
    };
  }
}
