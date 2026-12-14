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

import 'package:flutter_test/flutter_test.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

void main() {
  group('DTO target resolution helpers', () {
    const mainExerciseId = 10;
    const optionWithOwnTargetId = 20;
    const optionWithoutOwnTargetId = 30;

    const exercise = WorkoutSetExerciseDto(
      id: 1,
      position: 1,
      minReps: 8,
      maxReps: 12,
      exerciseId: mainExerciseId,
      toMaxReps: false,
      targets: [
        WorkoutSetExerciseTargetDto(
          id: 1,
          workoutSetExerciseId: 1,
          exerciseId: mainExerciseId,
          targetReps: 10,
          targetWeight: 80000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetDto(
          id: 2,
          workoutSetExerciseId: 1,
          exerciseId: mainExerciseId,
          setNumber: 1,
          targetReps: 8,
          targetWeight: 90000,
          effectiveFrom: 1700000000,
        ),
        WorkoutSetExerciseTargetDto(
          id: 3,
          workoutSetExerciseId: 1,
          exerciseId: optionWithOwnTargetId,
          targetReps: 12,
          targetWeight: 32000,
          effectiveFrom: 1700000000,
        ),
      ],
    );

    test('resolveTarget resolves per-set, default fallback, option own target, and option reps-only fallback', () {
      expect(exercise.resolveTarget(setNumber: 1), (
        targetReps: 8,
        targetWeight: 90000,
        effectiveFrom: 1700000000,
        isSetOverride: true,
      ));
      expect(exercise.resolveTarget(setNumber: 2), (
        targetReps: 10,
        targetWeight: 80000,
        effectiveFrom: 1700000000,
        isSetOverride: false,
      ));
      expect(
        exercise.resolveTarget(exerciseId: optionWithOwnTargetId, setNumber: 1),
        (
          targetReps: 12,
          targetWeight: 32000,
          effectiveFrom: 1700000000,
          isSetOverride: false,
        ),
      );
      expect(
        exercise.resolveTarget(
          exerciseId: optionWithoutOwnTargetId,
          setNumber: 1,
        ),
        (
          targetReps: 8,
          targetWeight: null,
          effectiveFrom: 1700000000,
          isSetOverride: true,
        ),
      );
      expect(
        exercise.resolveTarget(
          exerciseId: optionWithoutOwnTargetId,
          setNumber: 2,
        ),
        (
          targetReps: 10,
          targetWeight: null,
          effectiveFrom: 1700000000,
          isSetOverride: false,
        ),
      );
      expect(
        exercise.copyWith(targets: const Nullable(null)).resolveTarget(),
        isNull,
      );
    });

    test('resolveTarget and hasSetOverrideTarget handle mixed-scope option fallback, direct option default precedence, and cleared targets', () {
      const mixedScopeExercise = WorkoutSetExerciseDto(
        id: 1,
        position: 1,
        minReps: 8,
        maxReps: 12,
        exerciseId: mainExerciseId,
        toMaxReps: false,
        targets: [
          WorkoutSetExerciseTargetDto(
            id: 1,
            workoutSetExerciseId: 1,
            exerciseId: mainExerciseId,
            setNumber: 2,
            targetReps: 8,
            targetWeight: 90000,
            effectiveFrom: 1700000000,
          ),
          WorkoutSetExerciseTargetDto(
            id: 2,
            workoutSetExerciseId: 1,
            exerciseId: optionWithOwnTargetId,
            setNumber: 1,
            targetReps: 12,
            targetWeight: 35000,
            effectiveFrom: 1700000000,
          ),
        ],
      );

      // Option 20 has set-1 target only; on set 2 it falls back to primary set-2 override.
      expect(
        mixedScopeExercise.resolveTarget(
          exerciseId: optionWithOwnTargetId,
          setNumber: 2,
        ),
        (
          targetReps: 8,
          targetWeight: null,
          effectiveFrom: 1700000000,
          isSetOverride: true,
        ),
      );
      expect(
        mixedScopeExercise.hasSetOverrideTarget(
          exerciseId: optionWithOwnTargetId,
          setNumber: 2,
        ),
        isTrue,
      );

      // Direct option default takes precedence over primary set-2 override.
      expect(
        exercise.resolveTarget(exerciseId: optionWithOwnTargetId, setNumber: 2),
        (
          targetReps: 12,
          targetWeight: 32000,
          effectiveFrom: 1700000000,
          isSetOverride: false,
        ),
      );
      expect(
        exercise.hasSetOverrideTarget(
          exerciseId: optionWithOwnTargetId,
          setNumber: 2,
        ),
        isFalse,
      );

      // Cleared set-1 override falls back to default; cleared default resolves to null.
      final clearedExercise = exercise.copyWith(
        targets: Nullable([
          ...exercise.targets!,
          const WorkoutSetExerciseTargetDto(
            id: 4,
            workoutSetExerciseId: 1,
            exerciseId: mainExerciseId,
            setNumber: 1,
            targetReps: null,
            targetWeight: null,
            effectiveFrom: 1700100000,
          ),
          const WorkoutSetExerciseTargetDto(
            id: 5,
            workoutSetExerciseId: 1,
            exerciseId: optionWithOwnTargetId,
            setNumber: null,
            targetReps: null,
            targetWeight: null,
            effectiveFrom: 1700100000,
          ),
        ]),
      );
      expect(clearedExercise.resolveTarget(setNumber: 1), (
        targetReps: 10,
        targetWeight: 80000,
        effectiveFrom: 1700000000,
        isSetOverride: false,
      ));
      // Option 20's default was cleared, so it falls back to primary's default (10 reps).
      expect(
        clearedExercise.resolveTarget(
          exerciseId: optionWithOwnTargetId,
          setNumber: 1,
        ),
        (
          targetReps: 10,
          targetWeight: null,
          effectiveFrom: 1700000000,
          isSetOverride: false,
        ),
      );
    });

    test(
      'resolveTarget breaks multi-timestamp ties consistently via isNewerThan',
      () {
        const multiTimestamp = WorkoutSetExerciseDto(
          id: 1,
          position: 1,
          minReps: 8,
          maxReps: 12,
          exerciseId: mainExerciseId,
          toMaxReps: false,
          targets: [
            WorkoutSetExerciseTargetDto(
              id: 2,
              workoutSetExerciseId: 1,
              exerciseId: mainExerciseId,
              setNumber: 1,
              targetReps: 8,
              targetWeight: 95000,
              effectiveFrom: 1700100000,
            ),
            WorkoutSetExerciseTargetDto(
              id: 1,
              workoutSetExerciseId: 1,
              exerciseId: mainExerciseId,
              setNumber: 1,
              targetReps: 8,
              targetWeight: 85000,
              effectiveFrom: 1700000000,
            ),
            WorkoutSetExerciseTargetDto(
              id: 4,
              workoutSetExerciseId: 1,
              exerciseId: mainExerciseId,
              targetReps: 10,
              targetWeight: 82500,
              effectiveFrom: 1700100000,
            ),
            WorkoutSetExerciseTargetDto(
              id: 3,
              workoutSetExerciseId: 1,
              exerciseId: mainExerciseId,
              targetReps: 10,
              targetWeight: 75000,
              effectiveFrom: 1700000000,
            ),
          ],
        );

        expect(multiTimestamp.resolveTarget(setNumber: 1), (
          targetReps: 8,
          targetWeight: 95000,
          effectiveFrom: 1700100000,
          isSetOverride: true,
        ));
        expect(multiTimestamp.resolveTarget(setNumber: 2), (
          targetReps: 10,
          targetWeight: 82500,
          effectiveFrom: 1700100000,
          isSetOverride: false,
        ));
      },
    );
  });
}
