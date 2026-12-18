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
import '../dtos/workout_plan_record_dto.dart';
import '../dtos/workout_plan_workout_record_dto.dart';

final class UndoSkipPlanSlotInput extends Equatable implements Input {
  final int week;
  final int day;
  final int workoutPosition;
  final int workoutRecordId;
  final int planWorkoutRecordId;
  final bool wasNewlyCreated;
  final ProgressStatus? previousStatus;

  const UndoSkipPlanSlotInput({
    required this.week,
    required this.day,
    required this.workoutPosition,
    required this.workoutRecordId,
    required this.planWorkoutRecordId,
    required this.wasNewlyCreated,
    this.previousStatus,
  });

  /// Diffs [before] vs [after] to capture every workout slot in [week]
  /// (optionally filtered by [day] and [workoutPosition]) that transitioned
  /// to [ProgressStatus.skipped].
  static List<UndoSkipPlanSlotInput> diffSkippedSlots({
    required WorkoutPlanRecordDto? before,
    required WorkoutPlanRecordDto? after,
    required int week,
    int? day,
    int? workoutPosition,
  }) {
    if (after == null) return const [];

    final beforeSlots = <(int, int, int), WorkoutPlanWorkoutRecordDto>{};
    if (before != null) {
      for (final weekRecord in before.weeks) {
        if (weekRecord.week != week) continue;
        for (final dayRecord in weekRecord.days) {
          if (day != null && dayRecord.day != day) continue;
          for (final workoutRecord in dayRecord.workouts) {
            if (workoutPosition != null &&
                workoutRecord.position != workoutPosition) {
              continue;
            }
            beforeSlots[(
                  weekRecord.week,
                  dayRecord.day,
                  workoutRecord.position,
                )] =
                workoutRecord;
          }
        }
      }
    }

    final result = <UndoSkipPlanSlotInput>[];
    for (final weekRecord in after.weeks) {
      if (weekRecord.week != week) continue;
      for (final dayRecord in weekRecord.days) {
        if (day != null && dayRecord.day != day) continue;
        for (final workoutRecord in dayRecord.workouts) {
          if (workoutPosition != null &&
              workoutRecord.position != workoutPosition) {
            continue;
          }
          if (workoutRecord.status != ProgressStatus.skipped) continue;
          final key = (weekRecord.week, dayRecord.day, workoutRecord.position);
          final prior = beforeSlots[key];
          if (prior != null && prior.status == ProgressStatus.skipped) {
            continue;
          }
          result.add(
            UndoSkipPlanSlotInput(
              week: weekRecord.week,
              day: dayRecord.day,
              workoutPosition: workoutRecord.position,
              workoutRecordId: workoutRecord.workoutRecordId,
              planWorkoutRecordId: workoutRecord.id,
              wasNewlyCreated: prior == null,
              previousStatus: prior?.status,
            ),
          );
        }
      }
    }
    return result;
  }

  @override
  List<Object?> get props => [
    week,
    day,
    workoutPosition,
    workoutRecordId,
    planWorkoutRecordId,
    wasNewlyCreated,
    previousStatus,
  ];
}
