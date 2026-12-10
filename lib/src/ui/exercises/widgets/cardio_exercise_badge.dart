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
import '../../../data/utils/exercise_details.dart';
import '../../core/design_system/design_system.dart';

class CardioExerciseBadge extends StatelessWidget {
  final CardioExerciseDetails details;
  final bool isCompact;

  const CardioExerciseBadge({
    super.key,
    required this.details,
    this.isCompact = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final modeLabel = EnumDisplayNames.getCardioBaseModeDisplayName(
      details.defaultMode,
    );
    final label = details.unit.isNotEmpty
        ? '$modeLabel • ${details.unit}'
        : modeLabel;

    return AppChip(
      label: label,
      backgroundColor: theme.colorScheme.secondary.withValues(alpha: 0.2),
      isCompact: isCompact,
    );
  }
}
