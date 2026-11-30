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

import 'package:myfitnesstale/src/ui/workouts/view_models/states/active_workout_state.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_record_dto.dart';

void main() {
  const difficulty = WorkoutSetExerciseDifficulty(
    value: 2,
    type: WorkoutSetExerciseDifficultyType.rir,
  );
  const squat = WorkoutSetExerciseDto(
    id: 11,
    position: 0,
    minReps: 8,
    exerciseId: 100,
    toMaxReps: false,
  );
  const set = WorkoutSetDto(
    id: 10,
    position: 0,
    setType: WorkoutSetType.standard,
    minSets: 2,
    recommendedRestSecs: 60,
    totalExercises: 1,
    totalReps: 16,
    exercises: [squat],
  );
  const workout = WorkoutDto(
    id: 1,
    name: 'Leg day',
    muscleGroups: {MuscleGroup.legs},
    muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
    difficulty: Difficulty.beginner,
    version: 1,
    isFavorite: false,
    totalSets: 2,
    totalReps: 16,
    editorType: EditorType.basic,
    createdBy: CreatedBy.user,
    sets: [set],
  );

  WorkoutRecordDto recordWith(List<WorkoutSetRecordDto> sets) {
    return WorkoutRecordDto(
      id: 50,
      workoutId: workout.id,
      currentSetPosition: 0,
      currentSetNumber: 2,
      currentExercisePosition: 0,
      totalSets: 1,
      totalReps: 8,
      totalRestSecs: 0,
      totalVolume: 800000,
      muscles: workout.muscles,
      startedAt: DateTime(2026),
      setRecords: sets,
    );
  }

  WorkoutSetExerciseRecordDto squatRecord({
    required int id,
    required int workoutSetExerciseId,
    required int reps,
    required int weight,
  }) {
    return WorkoutSetExerciseRecordDto(
      id: id,
      workoutSetExerciseId: workoutSetExerciseId,
      exerciseId: squat.exerciseId,
      reps: reps,
      weightGrams: weight,
      difficulty: difficulty,
    );
  }

  test('uses the previous matching exercise values in the same set group', () {
    final state = ActiveWorkoutState.initial().copyWith(
      workout: const Nullable(workout),
      workoutRecord: Nullable(
        recordWith([
          WorkoutSetRecordDto(
            id: 60,
            workoutSetId: set.id,
            setNumber: 1,
            startedAt: DateTime(2026),
            setExerciseRecords: [
              squatRecord(
                id: 70,
                workoutSetExerciseId: squat.id,
                reps: 8,
                weight: 100000,
              ),
            ],
          ),
        ]),
      ),
      currentSetNumber: 2,
    );

    expect(state.latestMatchingExerciseRecord?.reps, 8);
    expect(state.latestMatchingExerciseRecord?.weightGrams, 100000);
  });

  test('does not carry values from another set group', () {
    final state = ActiveWorkoutState.initial().copyWith(
      workout: const Nullable(workout),
      workoutRecord: Nullable(
        recordWith([
          WorkoutSetRecordDto(
            id: 60,
            workoutSetId: 999,
            setNumber: 1,
            startedAt: DateTime(2026),
            setExerciseRecords: [
              squatRecord(
                id: 70,
                workoutSetExerciseId: squat.id,
                reps: 12,
                weight: 50000,
              ),
            ],
          ),
        ]),
      ),
      currentSetNumber: 2,
    );

    expect(state.latestMatchingExerciseRecord, isNull);
  });

  test('sums heterogeneous preceding set blocks and clamps progress', () {
    const secondSet = WorkoutSetDto(
      id: 12,
      position: 1,
      setType: WorkoutSetType.drop,
      minSets: 4,
      recommendedRestSecs: 60,
      totalExercises: 1,
      totalReps: 32,
      exercises: [squat],
    );
    const heterogeneousWorkout = WorkoutDto(
      id: 2,
      name: 'Mixed sets',
      muscleGroups: {MuscleGroup.legs},
      muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
      difficulty: Difficulty.beginner,
      version: 1,
      isFavorite: false,
      totalSets: 6,
      totalReps: 48,
      editorType: EditorType.advanced,
      createdBy: CreatedBy.user,
      sets: [set, secondSet],
    );

    final state = ActiveWorkoutState.initial().copyWith(
      workout: const Nullable(heterogeneousWorkout),
      currentSetPosition: 1,
      currentSetNumber: 2,
    );
    expect(state.totalCurrentSet, 4);
    expect(state.progress, closeTo(4 / 6, 0.0001));

    final beyondEnd = state.copyWith(currentSetNumber: 99);
    expect(beyondEnd.progress, 1.0);
  });

  test('latestMatchingCardioExerciseRecord requires matching mode before carrying prior values', () {
    const timeRun = WorkoutCardioSetExerciseDto(
      id: 211,
      position: 1,
      exerciseId: 300,
      restSecs: 0,
      mode: CardioBaseMode.time,
      quantity: 60,
    );
    const distanceRun = WorkoutCardioSetExerciseDto(
      id: 212,
      position: 2,
      exerciseId: 300,
      restSecs: 0,
      mode: CardioBaseMode.units,
      quantity: 500,
    );
    const intervalBlock = WorkoutCardioSetDto(
      id: 210,
      position: 1,
      setType: CardioSetType.interval,
      restSecs: 30,
      rounds: 2,
      exercises: [timeRun, distanceRun],
    );
    const cardioWorkout = WorkoutDto(
      id: 3,
      name: 'Mixed mode run',
      muscleGroups: {},
      muscles: TargetMuscles(primary: {}, secondary: {}),
      difficulty: Difficulty.intermediate,
      version: 1,
      isFavorite: false,
      totalSets: 2,
      totalReps: 0,
      editorType: EditorType.cardio,
      createdBy: CreatedBy.user,
      cardioSets: [intervalBlock],
    );

    final recordAfterTimeStep = WorkoutRecordDto(
      id: 301,
      workoutId: cardioWorkout.id,
      version: 1,
      currentSetPosition: 0,
      currentSetNumber: 1,
      currentExercisePosition: 1,
      totalSets: 1,
      totalReps: 0,
      totalRestSecs: 0,
      totalVolume: 0,
      muscles: const TargetMuscles(primary: {}, secondary: {}),
      startedAt: DateTime(2026),
      cardioSetRecords: [
        WorkoutCardioSetRecordDto(
          id: 401,
          workoutCardioSetId: intervalBlock.id,
          roundNumber: 1,
          startedAt: DateTime(2026),
          exerciseRecords: const [
            WorkoutCardioSetExerciseRecordDto(
              id: 501,
              workoutCardioSetExerciseId: 211,
              exerciseId: 300,
              position: 1,
              mode: CardioBaseMode.time,
              quantity: 60,
              durationSecs: 60,
              restSecs: 0,
              rpe: 8,
            ),
          ],
        ),
      ],
    );

    // Moving to the units-mode step of the same exercise must NOT carry 60s as 60 units
    final unitsStepState = ActiveWorkoutState.initial().copyWith(
      workout: const Nullable(cardioWorkout),
      workoutRecord: Nullable(recordAfterTimeStep),
      currentSetPosition: 0,
      currentSetNumber: 1,
      currentExercisePosition: 1,
    );
    expect(unitsStepState.latestMatchingCardioExerciseRecord, isNull);

    // Once a units-mode entry is logged in round 1, round 2 carries that units record forward
    final recordAfterRound1 = recordAfterTimeStep.copyWith(
      cardioSetRecords: Nullable([
        WorkoutCardioSetRecordDto(
          id: 401,
          workoutCardioSetId: intervalBlock.id,
          roundNumber: 1,
          startedAt: DateTime(2026),
          exerciseRecords: const [
            WorkoutCardioSetExerciseRecordDto(
              id: 501,
              workoutCardioSetExerciseId: 211,
              exerciseId: 300,
              position: 1,
              mode: CardioBaseMode.time,
              quantity: 60,
              durationSecs: 60,
              restSecs: 0,
              rpe: 8,
            ),
            WorkoutCardioSetExerciseRecordDto(
              id: 502,
              workoutCardioSetExerciseId: 212,
              exerciseId: 300,
              position: 2,
              mode: CardioBaseMode.units,
              quantity: 520,
              durationSecs: 115,
              restSecs: 0,
              rpe: 9,
            ),
          ],
        ),
      ]),
    );

    final round2UnitsStep = unitsStepState.copyWith(
      workoutRecord: Nullable(recordAfterRound1),
      currentSetNumber: 2,
      currentExercisePosition: 1,
    );
    expect(round2UnitsStep.latestMatchingCardioExerciseRecord?.quantity, 520);
    expect(
      round2UnitsStep.latestMatchingCardioExerciseRecord?.mode,
      CardioBaseMode.units,
    );
  });
}
