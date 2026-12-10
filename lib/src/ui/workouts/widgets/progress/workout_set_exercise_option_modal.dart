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
import './workout_set_exercise_option_choice.dart';

class WorkoutSetExerciseOptionModal extends StatelessWidget {
  final List<WorkoutSetExerciseOptionChoice> choices;
  final int selectedExerciseId;

  const WorkoutSetExerciseOptionModal({
    super.key,
    required this.choices,
    required this.selectedExerciseId,
  });

  static Future<int?> show({
    required BuildContext context,
    required List<WorkoutSetExerciseOptionChoice> choices,
    required int selectedExerciseId,
  }) {
    return showAppModal<int>(
      context: context,
      builder: (_) => WorkoutSetExerciseOptionModal(
        choices: choices,
        selectedExerciseId: selectedExerciseId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.appTheme.colorScheme;
    final sizes = context.appSizes;

    return AppModal(
      title: 'Change Exercise',
      icon: Icons.swap_horiz,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Applies to all sets in this group.',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: sizes.spacing),
          for (var i = 0; i < choices.length; i++) ...[
            _ExerciseOptionTile(
              choice: choices[i],
              isSelected: choices[i].exerciseId == selectedExerciseId,
              onTap: () => Navigator.of(context).pop(choices[i].exerciseId),
            ),
            if (i < choices.length - 1) SizedBox(height: sizes.halfSpacing),
          ],
        ],
      ),
    );
  }
}

class _ExerciseOptionTile extends StatelessWidget {
  final WorkoutSetExerciseOptionChoice choice;
  final bool isSelected;
  final VoidCallback onTap;

  const _ExerciseOptionTile({
    required this.choice,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final colorScheme = theme.colorScheme;
    final sizes = context.appSizes;

    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected
            ? colorScheme.primary.withValues(alpha: 0.08)
            : theme.cardColor,
        shape: const BeveledRectangleBorder(),
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: sizes.minTapTarget),
            padding: EdgeInsets.all(sizes.padding),
            decoration: BoxDecoration(
              border: Border.all(
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        choice.name,
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: colorScheme.onSurface,
                        ),
                        softWrap: true,
                      ),
                      if (choice.isDefault) ...[
                        SizedBox(height: sizes.quarterSpacing / 2),
                        Text(
                          'Default',
                          style: TextStyle(
                            fontSize: sizes.smallFontSize,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (isSelected) ...[
                  SizedBox(width: sizes.halfSpacing),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.check,
                      size: sizes.iconMd,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
