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

class DifficultyBadge extends StatelessWidget {
  final Difficulty? difficulty;
  final bool isCompact;

  const DifficultyBadge({
    super.key,
    required this.difficulty,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    return AppBadge(
      label: EnumDisplayNames.getDifficultyDisplayName(difficulty),
      color: _difficultyColor(difficulty, context.appColors),
      textColor: context.appTheme.colorScheme.onSurface,
      isCompact: isCompact,
    );
  }

  Color _difficultyColor(Difficulty? d, AppColorsExtension colors) =>
      switch (d) {
        Difficulty.beginner => colors.success,
        Difficulty.beginnerIntermediate => colors.accentLightGreen,
        Difficulty.intermediate => colors.accentOrange,
        Difficulty.intermediateAdvanced => colors.accentDeepOrange,
        Difficulty.advanced => colors.danger,
        null => colors.disabled,
      };
}
