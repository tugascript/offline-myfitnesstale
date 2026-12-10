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

/// Strength vs Cardio segmented toggle shared by `exercises` and `workouts`.
class ExerciseTypeToggle extends StatelessWidget {
  final ExerciseType selectedType;
  final ValueChanged<ExerciseType> onChanged;
  final bool enabled;

  const ExerciseTypeToggle({
    super.key,
    required this.selectedType,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return SizedBox(
      width: double.infinity,
      child: AppSegmentedButton<ExerciseType>(
        showSelectedIcon: false,
        enabled: enabled,
        segments: [
          ButtonSegment<ExerciseType>(
            value: ExerciseType.strength,
            icon: Icon(Icons.fitness_center, size: sizes.iconXs),
            label: Text(
              EnumDisplayNames.getExerciseTypeDisplayName(
                ExerciseType.strength,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: sizes.smallFontSize),
            ),
          ),
          ButtonSegment<ExerciseType>(
            value: ExerciseType.cardio,
            icon: Icon(Icons.directions_run, size: sizes.iconXs),
            label: Text(
              EnumDisplayNames.getExerciseTypeDisplayName(ExerciseType.cardio),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: sizes.smallFontSize),
            ),
          ),
        ],
        selected: {selectedType},
        onSelectionChanged: (selection) {
          if (selection.isEmpty) return;
          final nextType = selection.first;
          if (nextType != selectedType) {
            onChanged(nextType);
          }
        },
      ),
    );
  }
}
