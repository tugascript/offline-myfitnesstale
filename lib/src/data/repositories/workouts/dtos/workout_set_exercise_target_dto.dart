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

import '../../../../utils/nullable.dart';
import '../../../models/sqlite/workout_set_exercise_target_model.dart';
import '../../core/dtos/dto.dart';

typedef ResolvedWorkoutSetExerciseTarget = ({
  int targetReps,
  int? targetWeight,
  int effectiveFrom,
  bool isSetOverride,
});

final class WorkoutSetExerciseTargetDto extends Equatable
    implements ModelDto<WorkoutSetExerciseTarget> {
  @override
  final int id;
  final int workoutSetExerciseId;
  final int exerciseId;
  final int? setNumber;
  final int? targetReps;
  final int? targetWeight;
  final int effectiveFrom;

  const WorkoutSetExerciseTargetDto({
    required this.id,
    required this.workoutSetExerciseId,
    required this.exerciseId,
    this.setNumber,
    required this.targetReps,
    required this.targetWeight,
    required this.effectiveFrom,
  }) : assert(
         (targetReps == null) == (targetWeight == null),
         'targetReps and targetWeight must both be null (cleared) or both non-null',
       );

  bool get isCleared => targetReps == null && targetWeight == null;

  factory WorkoutSetExerciseTargetDto.fromModel(
    WorkoutSetExerciseTarget model,
  ) {
    return WorkoutSetExerciseTargetDto(
      id: model.id!,
      workoutSetExerciseId: model.workoutSetExerciseId,
      exerciseId: model.exerciseId,
      setNumber: model.setNumber,
      targetReps: model.targetReps,
      targetWeight: model.targetWeight,
      effectiveFrom: model.effectiveFrom,
    );
  }

  bool isNewerThan(WorkoutSetExerciseTargetDto? other) {
    if (other == null) return true;
    if (effectiveFrom != other.effectiveFrom) {
      return effectiveFrom > other.effectiveFrom;
    }
    return id > other.id;
  }

  @override
  WorkoutSetExerciseTargetDto copyWith({
    int? id,
    int? workoutSetExerciseId,
    int? exerciseId,
    Nullable<int>? setNumber,
    Nullable<int>? targetReps,
    Nullable<int>? targetWeight,
    int? effectiveFrom,
  }) {
    return WorkoutSetExerciseTargetDto(
      id: id ?? this.id,
      workoutSetExerciseId: workoutSetExerciseId ?? this.workoutSetExerciseId,
      exerciseId: exerciseId ?? this.exerciseId,
      setNumber: setNumber != null ? setNumber.value : this.setNumber,
      targetReps: targetReps != null ? targetReps.value : this.targetReps,
      targetWeight: targetWeight != null
          ? targetWeight.value
          : this.targetWeight,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
    );
  }

  @override
  List<Object?> get props => [
    id,
    workoutSetExerciseId,
    exerciseId,
    setNumber,
    targetReps,
    targetWeight,
    effectiveFrom,
  ];
}
