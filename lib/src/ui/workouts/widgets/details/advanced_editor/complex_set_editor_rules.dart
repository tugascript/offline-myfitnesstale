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

import './complex_set_editor_data.dart';

/// Synchronizes exercise identity and alternatives from step 1 onto all
/// subsequent steps when [setData.setType] shares a single exercise (drop /
/// pyramid sets), clearing stale targets on any step whose exercise changed.
void syncSharedExercise(ComplexSetEditorData setData) {
  if (!setData.setType.sharesSingleExercise || setData.exercises.length <= 1) {
    return;
  }
  final first = setData.exercises.first;
  for (int i = 1; i < setData.exercises.length; i++) {
    final step = setData.exercises[i];
    if (step.exerciseId != null &&
        step.exerciseId != first.exerciseId &&
        step.targets.isNotEmpty) {
      step.targets = [];
      step.targetsModified = true;
    }
    step.exerciseId = first.exerciseId;
    step.exerciseName = first.exerciseName;
    step.exerciseMuscleGroup = first.exerciseMuscleGroup;
    step.alternativeExercises = Set<AlternativeExerciseData>.from(
      first.alternativeExercises,
    );
  }
}
