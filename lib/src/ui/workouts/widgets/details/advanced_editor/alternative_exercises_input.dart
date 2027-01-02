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

import '../../../../core/design_system/design_system.dart';
import '../editors/set_exercise_search_modal.dart';
import './complex_set_editor_data.dart';

class AlternativeExercisesInput extends StatelessWidget {
  const AlternativeExercisesInput({
    super.key,
    required this.exerciseData,
    required this.isLoading,
    required this.onAlternativesChanged,
  });

  final ComplexSetExerciseEditorData exerciseData;
  final bool isLoading;
  final ValueChanged<Set<AlternativeExerciseData>>? onAlternativesChanged;

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppExpandingSection(
      icon: Icons.swap_horiz,
      title:
          "${exerciseData.alternativeExercises.length} alternative${exerciseData.alternativeExercises.length == 1 ? '' : 's'}",
      titleFontSize: sizes.fontSize,
      titleFontWeight: FontWeight.w300,
      contentPadding: EdgeInsets.zero,
      dense: true,
      initiallyExpanded: false,
      children: [
        AppDynamicListInput<AlternativeExerciseData>(
          addButtonHeight: sizes.smallFontSize * 3,
          filled: true,
          items: exerciseData.alternativeExercises.toList(),
          isLoading: isLoading,
          addLabel: "Add Alternative",
          keyBuilder: (id) => ValueKey(id),
          onAdd: () {
            showAppModal<void>(
              context: context,
              builder: (dialogContext) {
                return SetExerciseSearchModal(
                  isLoading: isLoading,
                  initialMuscleGroup: exerciseData.exerciseMuscleGroup,
                  onExerciseSelected: (exercise) {
                    if (ModalRoute.of(dialogContext)?.isCurrent != true) {
                      return;
                    }
                    if (exercise.id == exerciseData.exerciseId) {
                      Navigator.of(dialogContext).pop();
                      return;
                    }
                    if (onAlternativesChanged != null) {
                      final newAlternatives =
                          Set<AlternativeExerciseData>.from(
                            exerciseData.alternativeExercises,
                          )..add(
                            AlternativeExerciseData(
                              id: exercise.id,
                              name: exercise.name,
                            ),
                          );
                      onAlternativesChanged!(newAlternatives);
                    }
                    Navigator.of(dialogContext).pop();
                  },
                );
              },
            );
          },
          onChanged: (items) {
            onAlternativesChanged?.call(items.toSet());
          },
          itemBuilder: (context, index, alternative) {
            return AppSelectionButton(
              label: alternative.name,
              icon: Icons.fitness_center,
              isSelected: true,
              color: context.appTheme.colorScheme.primary,
              onPressed: () {
                showAppModal<void>(
                  context: context,
                  builder: (dialogContext) {
                    return SetExerciseSearchModal(
                      isLoading: isLoading,
                      initialMuscleGroup: exerciseData.exerciseMuscleGroup,
                      onExerciseSelected: (exercise) {
                        if (ModalRoute.of(dialogContext)?.isCurrent != true) {
                          return;
                        }
                        if (exercise.id == exerciseData.exerciseId) {
                          Navigator.of(dialogContext).pop();
                          return;
                        }
                        if (onAlternativesChanged != null) {
                          final newAlternatives =
                              List<AlternativeExerciseData>.from(
                                exerciseData.alternativeExercises,
                              );
                          newAlternatives[index] = AlternativeExerciseData(
                            id: exercise.id,
                            name: exercise.name,
                          );
                          onAlternativesChanged!(newAlternatives.toSet());
                        }
                        Navigator.of(dialogContext).pop();
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }
}
