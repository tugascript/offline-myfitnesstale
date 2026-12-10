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

class WorkoutSelectionButton extends StatelessWidget {
  final String? workoutName;
  final bool isCardio;
  final VoidCallback onPressed;

  const WorkoutSelectionButton({
    super.key,
    required this.workoutName,
    this.isCardio = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return AppSelectionButton(
      label: workoutName ?? 'Select Workout',
      icon: isCardio ? Icons.directions_run : Icons.fitness_center,
      isSelected: workoutName != null,
      color: context.appTheme.colorScheme.primary,
      onPressed: onPressed,
    );
  }
}
