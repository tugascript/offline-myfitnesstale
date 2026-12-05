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

import 'package:equatable/equatable.dart';

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_set_exercise_dto.dart';

final class WorkoutSetExerciseOptionChoice extends Equatable {
  final int exerciseId;
  final String name;
  final ExerciseDto? exercise;
  final bool isDefault;

  const WorkoutSetExerciseOptionChoice({
    required this.exerciseId,
    required this.name,
    this.exercise,
    required this.isDefault,
  });

  static List<WorkoutSetExerciseOptionChoice> fromSetExercise(
    WorkoutSetExerciseDto setExercise,
  ) {
    final List<WorkoutSetExerciseOptionChoice> choices = [
      WorkoutSetExerciseOptionChoice(
        exerciseId: setExercise.exerciseId,
        name: setExercise.exercise?.name ?? 'Unknown Exercise',
        exercise: setExercise.exercise,
        isDefault: true,
      ),
    ];
    final Set<int> seenIds = {setExercise.exerciseId};

    for (final option in setExercise.options ?? const []) {
      if (seenIds.add(option.exerciseId)) {
        choices.add(
          WorkoutSetExerciseOptionChoice(
            exerciseId: option.exerciseId,
            name: option.exercise?.name ?? 'Unknown Exercise',
            exercise: option.exercise,
            isDefault: false,
          ),
        );
      }
    }

    return choices;
  }

  static bool hasAlternatives(WorkoutSetExerciseDto setExercise) {
    return fromSetExercise(setExercise).length > 1;
  }

  static WorkoutSetExerciseOptionChoice resolveSelected(
    WorkoutSetExerciseDto setExercise,
    int? selectedExerciseId,
  ) {
    final choices = fromSetExercise(setExercise);
    if (selectedExerciseId == null) return choices.first;
    for (final choice in choices) {
      if (choice.exerciseId == selectedExerciseId) {
        return choice;
      }
    }
    return choices.first;
  }

  static bool isAllowedExerciseId(
    WorkoutSetExerciseDto setExercise,
    int exerciseId,
  ) {
    if (exerciseId == setExercise.exerciseId) return true;
    return setExercise.options?.any(
          (option) => option.exerciseId == exerciseId,
        ) ??
        false;
  }

  @override
  List<Object?> get props => [exerciseId, name, exercise, isDefault];
}
