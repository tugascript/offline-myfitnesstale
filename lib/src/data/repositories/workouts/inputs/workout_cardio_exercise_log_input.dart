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

import '../../../utils/enums.dart';
import '../../core/inputs/input.dart';

final class WorkoutCardioExerciseLogInput extends Equatable implements Input {
  final int workoutRecordId;
  final int workoutCardioSetId;
  final int workoutCardioSetExerciseId;
  final int exerciseId;
  final int roundNumber;
  final int position;
  final CardioBaseMode mode;
  final int quantity;
  final int durationSecs;
  final int rpe;
  final int exerciseRestSecs;
  final int? roundRestSecs;
  final DateTime startedAt;
  final DateTime? completedAt;

  const WorkoutCardioExerciseLogInput({
    required this.workoutRecordId,
    required this.workoutCardioSetId,
    required this.workoutCardioSetExerciseId,
    required this.exerciseId,
    required this.roundNumber,
    required this.position,
    required this.mode,
    required this.quantity,
    required this.durationSecs,
    required this.rpe,
    this.exerciseRestSecs = 0,
    this.roundRestSecs,
    required this.startedAt,
    this.completedAt,
  });

  @override
  List<Object?> get props => [
    workoutRecordId,
    workoutCardioSetId,
    workoutCardioSetExerciseId,
    exerciseId,
    roundNumber,
    position,
    mode,
    quantity,
    durationSecs,
    rpe,
    exerciseRestSecs,
    roundRestSecs,
    startedAt,
    completedAt,
  ];
}
