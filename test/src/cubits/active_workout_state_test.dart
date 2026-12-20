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

import 'package:myfitnesstale/src/data/models/sqlite/exercise_model.dart';
import 'package:myfitnesstale/src/data/models/sqlite/workout_record_model.dart';
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workout_plans/workout_plan_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_cardio_set_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_option_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_target_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_exercise_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/inputs/workout_set_upsert_input.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_record_repository.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/workout_repository.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/active_workout_cubit.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/active_workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/workout_set_exercise_option_choice.dart';
import 'package:myfitnesstale/src/utils/nullable.dart';

import '../../support/test_database.dart';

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

  group('WorkoutSetExerciseOptionChoice', () {
    const legDetails = StrengthExerciseDetails(
      muscleGroup: MuscleGroup.legs,
      muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
      weightProgress: ExerciseWeightProgress.positive,
    );
    const primaryExercise = ExerciseDto(
      id: 100,
      name: 'Back Squat',
      description: '',
      details: legDetails,
      difficulty: Difficulty.intermediate,
      createdBy: CreatedBy.system,
      isFavorite: false,
    );
    const alt1 = ExerciseDto(
      id: 101,
      name: 'Front Squat',
      description: '',
      details: legDetails,
      difficulty: Difficulty.intermediate,
      createdBy: CreatedBy.system,
      isFavorite: false,
    );
    const alt2 = ExerciseDto(
      id: 102,
      name: 'Hack Squat',
      description: '',
      details: legDetails,
      difficulty: Difficulty.beginner,
      createdBy: CreatedBy.system,
      isFavorite: false,
    );

    const setExerciseWithDuplicateOptions = WorkoutSetExerciseDto(
      id: 11,
      position: 0,
      minReps: 8,
      exerciseId: 100,
      toMaxReps: false,
      exercise: primaryExercise,
      options: [
        WorkoutSetExerciseOptionDto(
          id: 1,
          workoutSetExerciseId: 11,
          exerciseId: 100,
          position: 1,
          exercise: primaryExercise,
        ),
        WorkoutSetExerciseOptionDto(
          id: 2,
          workoutSetExerciseId: 11,
          exerciseId: 101,
          position: 2,
          exercise: alt1,
        ),
        WorkoutSetExerciseOptionDto(
          id: 3,
          workoutSetExerciseId: 11,
          exerciseId: 101,
          position: 3,
          exercise: alt1,
        ),
        WorkoutSetExerciseOptionDto(
          id: 4,
          workoutSetExerciseId: 11,
          exerciseId: 102,
          position: 4,
          exercise: alt2,
        ),
      ],
    );

    test('orders primary first, deduplicates IDs, and resolves selections', () {
      final choices = WorkoutSetExerciseOptionChoice.fromSetExercise(
        setExerciseWithDuplicateOptions,
      );
      expect(choices.map((c) => c.exerciseId).toList(), [100, 101, 102]);
      expect(choices.first.isDefault, isTrue);
      expect(choices[1].isDefault, isFalse);
      expect(
        WorkoutSetExerciseOptionChoice.hasAlternatives(
          setExerciseWithDuplicateOptions,
        ),
        isTrue,
      );
      expect(WorkoutSetExerciseOptionChoice.hasAlternatives(squat), isFalse);
      expect(
        WorkoutSetExerciseOptionChoice.resolveSelected(
          setExerciseWithDuplicateOptions,
          102,
        ).name,
        'Hack Squat',
      );
      expect(
        WorkoutSetExerciseOptionChoice.resolveSelected(
          setExerciseWithDuplicateOptions,
          999,
        ).exerciseId,
        100,
      );
      expect(
        WorkoutSetExerciseOptionChoice.isAllowedExerciseId(
          setExerciseWithDuplicateOptions,
          101,
        ),
        isTrue,
      );
      expect(
        WorkoutSetExerciseOptionChoice.isAllowedExerciseId(
          setExerciseWithDuplicateOptions,
          999,
        ),
        isFalse,
      );
    });
  });

  group('ActiveWorkoutState exercise option getters', () {
    const legDetails = StrengthExerciseDetails(
      muscleGroup: MuscleGroup.legs,
      muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
      weightProgress: ExerciseWeightProgress.positive,
    );
    const primaryExercise = ExerciseDto(
      id: 100,
      name: 'Back Squat',
      description: '',
      details: legDetails,
      difficulty: Difficulty.intermediate,
      createdBy: CreatedBy.system,
      isFavorite: false,
    );
    const frontSquat = ExerciseDto(
      id: 101,
      name: 'Front Squat',
      description: '',
      details: legDetails,
      difficulty: Difficulty.intermediate,
      createdBy: CreatedBy.system,
      isFavorite: false,
    );
    const squatWithOption = WorkoutSetExerciseDto(
      id: 11,
      position: 0,
      minReps: 8,
      exerciseId: 100,
      toMaxReps: false,
      exercise: primaryExercise,
      options: [
        WorkoutSetExerciseOptionDto(
          id: 1,
          workoutSetExerciseId: 11,
          exerciseId: 101,
          position: 1,
          exercise: frontSquat,
        ),
      ],
    );
    const optionSet = WorkoutSetDto(
      id: 10,
      position: 0,
      setType: WorkoutSetType.standard,
      minSets: 2,
      recommendedRestSecs: 60,
      totalExercises: 1,
      totalReps: 16,
      exercises: [squatWithOption],
    );
    const optionWorkout = WorkoutDto(
      id: 1,
      name: 'Leg day',
      muscleGroups: {MuscleGroup.legs},
      muscles: TargetMuscles(primary: {Muscle.quadriceps}, secondary: {}),
      difficulty: Difficulty.beginner,
      version: 1,
      isFavorite: false,
      totalSets: 2,
      totalReps: 16,
      editorType: EditorType.advanced,
      createdBy: CreatedBy.user,
      sets: [optionSet],
    );

    test('canChangeCurrentExercise is only true on Set 1 when active with alternatives', () {
      final set1State = ActiveWorkoutState.initial().copyWith(
        workout: const Nullable(optionWorkout),
        currentSetNumber: 1,
      );
      expect(set1State.canChangeCurrentExercise, isTrue);
      expect(
        set1State.copyWith(currentSetNumber: 2).canChangeCurrentExercise,
        isFalse,
      );
      expect(
        set1State.copyWith(isResting: true).canChangeCurrentExercise,
        isFalse,
      );
      expect(
        set1State.copyWith(isPendingCompletion: true).canChangeCurrentExercise,
        isFalse,
      );
      expect(
        set1State.copyWith(isCompleted: true).canChangeCurrentExercise,
        isFalse,
      );

      final noOptionState = ActiveWorkoutState.initial().copyWith(
        workout: const Nullable(workout),
        currentSetNumber: 1,
      );
      expect(noOptionState.canChangeCurrentExercise, isFalse);
    });

    test('drop and pyramid sets lock change after step 1 and preserve selected alternative across steps and nextStepSummary', () {
      for (final setType in [WorkoutSetType.drop, WorkoutSetType.pyramid]) {
        const step1 = WorkoutSetExerciseDto(
          id: 21,
          position: 1,
          minReps: 8,
          exerciseId: 100,
          toMaxReps: false,
          exercise: primaryExercise,
          options: [
            WorkoutSetExerciseOptionDto(
              id: 1,
              workoutSetExerciseId: 21,
              exerciseId: 101,
              position: 1,
              exercise: frontSquat,
            ),
          ],
        );
        // Legacy step 2 with no duplicated options rows.
        const step2Legacy = WorkoutSetExerciseDto(
          id: 22,
          position: 2,
          minReps: 6,
          exerciseId: 100,
          toMaxReps: false,
          exercise: primaryExercise,
        );
        final sharedSet = WorkoutSetDto(
          id: 20,
          position: 1,
          setType: setType,
          minSets: 2,
          recommendedRestSecs: 60,
          totalExercises: 2,
          totalReps: 28,
          exercises: const [step1, step2Legacy],
        );
        final sharedWorkout = WorkoutDto(
          id: 2,
          name: 'Shared ${setType.name}',
          muscleGroups: const {MuscleGroup.legs},
          muscles: const TargetMuscles(
            primary: {Muscle.quadriceps},
            secondary: {},
          ),
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 2,
          totalReps: 28,
          editorType: EditorType.advanced,
          createdBy: CreatedBy.user,
          sets: [sharedSet],
        );

        final step1State = ActiveWorkoutState.initial().copyWith(
          workout: Nullable(sharedWorkout),
          currentSetPosition: 0,
          currentSetNumber: 1,
          currentExercisePosition: 0,
          selectedExerciseIds: {step1.id: frontSquat.id},
        );
        expect(step1State.canChangeCurrentExercise, isTrue);
        expect(step1State.currentSelectedExerciseId, frontSquat.id);
        expect(step1State.currentSelectedExercise?.name, 'Front Squat');
        expect(step1State.nextStepSummary, 'Set 1 · Front Squat');

        final step2State = step1State.copyWith(currentExercisePosition: 1);
        expect(step2State.canChangeCurrentExercise, isFalse);
        expect(step2State.currentSelectedExerciseId, frontSquat.id);
        expect(step2State.currentSelectedExercise?.name, 'Front Squat');
        expect(step2State.nextStepSummary, 'Set 2 · Front Squat');

        final set2Step1State = step1State.copyWith(
          currentSetNumber: 2,
          currentExercisePosition: 0,
        );
        expect(set2Step1State.canChangeCurrentExercise, isFalse);
        expect(set2Step1State.currentSelectedExerciseId, frontSquat.id);
        expect(set2Step1State.currentSelectedExercise?.name, 'Front Squat');
      }
    });

    test('currentSelectedExercise resolves option, falls back on invalid ID, and latestMatchingExerciseRecord carries swapped option values', () {
      final swappedSet2 = ActiveWorkoutState.initial().copyWith(
        workout: const Nullable(optionWorkout),
        workoutRecord: Nullable(
          recordWith([
            WorkoutSetRecordDto(
              id: 60,
              workoutSetId: optionSet.id,
              setNumber: 1,
              startedAt: DateTime(2026),
              setExerciseRecords: [
                WorkoutSetExerciseRecordDto(
                  id: 70,
                  workoutSetExerciseId: squatWithOption.id,
                  exerciseId: frontSquat.id,
                  reps: 10,
                  weightGrams: 75000,
                  difficulty: difficulty,
                ),
              ],
            ),
          ]),
        ),
        currentSetNumber: 2,
        selectedExerciseIds: {squatWithOption.id: frontSquat.id},
      );

      expect(swappedSet2.currentSelectedExerciseId, frontSquat.id);
      expect(swappedSet2.currentSelectedExercise?.name, 'Front Squat');
      expect(
        swappedSet2.latestMatchingExerciseRecord?.exerciseId,
        frontSquat.id,
      );
      expect(swappedSet2.latestMatchingExerciseRecord?.reps, 10);
      expect(swappedSet2.latestMatchingExerciseRecord?.weightGrams, 75000);

      // Unknown exercise ID falls back to default primary exercise
      final invalidSelected = swappedSet2.copyWith(
        selectedExerciseIds: {squatWithOption.id: 999},
      );
      expect(invalidSelected.currentSelectedExerciseId, primaryExercise.id);
      expect(invalidSelected.currentSelectedExercise?.name, 'Back Squat');
      expect(invalidSelected.latestMatchingExerciseRecord, isNull);
    });

    test('ActiveWorkoutState.currentTarget delegates current set and selected exercise', () {
      const targetPrimaryDefault = WorkoutSetExerciseTargetDto(
        id: 1,
        workoutSetExerciseId: 11,
        exerciseId: 100,
        targetReps: 8,
        targetWeight: 100000,
        effectiveFrom: 1700000000,
      );
      const targetFrontSquat = WorkoutSetExerciseTargetDto(
        id: 3,
        workoutSetExerciseId: 11,
        exerciseId: 200,
        targetReps: 10,
        targetWeight: 75000,
        effectiveFrom: 1700000000,
      );

      final exerciseWithTargets = squat.copyWith(
        options: const Nullable([
          WorkoutSetExerciseOptionDto(
            id: 1,
            workoutSetExerciseId: 11,
            exerciseId: 200,
            position: 1,
          ),
        ]),
        targets: const Nullable([targetPrimaryDefault, targetFrontSquat]),
      );
      final workout = WorkoutDto(
        id: 1,
        name: 'Leg Day',
        muscleGroups: const {MuscleGroup.legs},
        muscles: const TargetMuscles(
          primary: {Muscle.quadriceps},
          secondary: {},
        ),
        isFavorite: false,
        difficulty: Difficulty.intermediate,
        version: 1,
        totalSets: 3,
        totalReps: 24,
        editorType: EditorType.advanced,
        createdBy: CreatedBy.user,
        sets: [
          WorkoutSetDto(
            id: 1,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 24,
            exercises: [exerciseWithTargets],
          ),
        ],
      );

      expect(ActiveWorkoutState.initial().currentTarget, isNull);

      final mainState = ActiveWorkoutState.initial().copyWith(
        workout: Nullable(workout),
        currentSetNumber: 1,
      );
      expect(mainState.currentTarget, (
        targetReps: 8,
        targetWeight: 100000,
        effectiveFrom: 1700000000,
        isSetOverride: false,
      ));

      final swappedState = mainState.copyWith(selectedExerciseIds: {11: 200});
      expect(swappedState.currentTarget, (
        targetReps: 10,
        targetWeight: 75000,
        effectiveFrom: 1700000000,
        isSetOverride: false,
      ));
    });

    test('initialLogValues respects Set 1 target, Set 2 previous-set carry-forward for default, and Set 2 per-set override priority', () {
      const defaultTarget = WorkoutSetExerciseTargetDto(
        id: 1,
        workoutSetExerciseId: 11,
        exerciseId: 100,
        setNumber: null,
        targetReps: 8,
        targetWeight: 80000,
        effectiveFrom: 1700000000,
      );
      const set2Override = WorkoutSetExerciseTargetDto(
        id: 2,
        workoutSetExerciseId: 11,
        exerciseId: 100,
        setNumber: 2,
        targetReps: 6,
        targetWeight: 90000,
        effectiveFrom: 1700000000,
      );

      final setExerciseWithDefaultOnly = WorkoutSetExerciseDto(
        id: 11,
        position: 1,
        exerciseId: 100,
        minReps: 8,
        toMaxReps: false,
        options: const [
          WorkoutSetExerciseOptionDto(
            id: 1,
            workoutSetExerciseId: 11,
            exerciseId: 200,
            position: 1,
          ),
        ],
        targets: const [defaultTarget],
      );

      final defaultOnlyWorkout = WorkoutDto(
        id: 1,
        name: 'Push',
        muscleGroups: const {MuscleGroup.push},
        muscles: const TargetMuscles(primary: {Muscle.chest}, secondary: {}),
        isFavorite: false,
        difficulty: Difficulty.intermediate,
        version: 1,
        totalSets: 3,
        totalReps: 24,
        editorType: EditorType.advanced,
        createdBy: CreatedBy.user,
        sets: [
          WorkoutSetDto(
            id: 1,
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 3,
            recommendedRestSecs: 90,
            totalExercises: 1,
            totalReps: 24,
            exercises: [setExerciseWithDefaultOnly],
          ),
        ],
      );

      // Set 1 with no previous record -> prefills from default target
      final set1State = ActiveWorkoutState.initial().copyWith(
        workout: Nullable(defaultOnlyWorkout),
        currentSetNumber: 1,
      );
      expect(set1State.isCurrentTargetSetOverride, isFalse);
      expect(set1State.initialLogValues, (weightGrams: 80000, reps: 8));

      // Set 1 swapped to option without own target -> reps-only fallback (weight 0)
      final set1OptionState = set1State.copyWith(
        selectedExerciseIds: {11: 200},
      );
      expect(set1OptionState.initialLogValues, (weightGrams: 0, reps: 8));

      // Set 2 with previous record (85kg x 9) and default-only target -> carries previous set
      final loggedSet1Record = WorkoutSetRecordDto(
        id: 50,
        workoutSetId: 1,
        setNumber: 1,
        startedAt: DateTime.utc(2026, 1, 1),
        setExerciseRecords: const [
          WorkoutSetExerciseRecordDto(
            id: 500,
            workoutSetExerciseId: 11,
            exerciseId: 100,
            reps: 9,
            weightGrams: 85000,
            difficulty: WorkoutSetExerciseDifficulty(
              value: 2,
              type: WorkoutSetExerciseDifficultyType.rir,
            ),
          ),
        ],
      );
      final set2DefaultState = set1State.copyWith(
        currentSetNumber: 2,
        workoutRecord: Nullable(
          WorkoutRecordDto(
            id: 1,
            workoutId: 1,
            currentSetPosition: 0,
            currentSetNumber: 2,
            currentExercisePosition: 0,
            totalSets: 1,
            totalReps: 9,
            totalRestSecs: 0,
            totalVolume: 85000 * 9,
            muscles: const TargetMuscles(primary: {}, secondary: {}),
            startedAt: DateTime.utc(2026, 1, 1),
            setRecords: [loggedSet1Record],
          ),
        ),
      );
      expect(set2DefaultState.isCurrentTargetSetOverride, isFalse);
      expect(set2DefaultState.initialLogValues, (weightGrams: 85000, reps: 9));

      // Set 2 with explicit per-set override -> override beats previous record
      final overrideWorkout = defaultOnlyWorkout.copyWith(
        sets: Nullable([
          defaultOnlyWorkout.sets!.single.copyWith(
            exercises: Nullable([
              setExerciseWithDefaultOnly.copyWith(
                targets: const Nullable([defaultTarget, set2Override]),
              ),
            ]),
          ),
        ]),
      );
      final set2OverrideState = set2DefaultState.copyWith(
        workout: Nullable(overrideWorkout),
      );
      expect(set2OverrideState.isCurrentTargetSetOverride, isTrue);
      expect(set2OverrideState.initialLogValues, (weightGrams: 90000, reps: 6));

      // Set 2 swapped to option without own target, primary has Set 2 override ->
      // uses override's reps (6) while keeping option's Set 1 logged weight
      final optionSet1Record = WorkoutSetRecordDto(
        id: 51,
        workoutSetId: 1,
        setNumber: 1,
        startedAt: DateTime.utc(2026, 1, 1),
        setExerciseRecords: const [
          WorkoutSetExerciseRecordDto(
            id: 501,
            workoutSetExerciseId: 11,
            exerciseId: 200,
            reps: 10,
            weightGrams: 65000,
            difficulty: WorkoutSetExerciseDifficulty(
              value: 2,
              type: WorkoutSetExerciseDifficultyType.rir,
            ),
          ),
        ],
      );
      final set2OptionOverrideState = set2OverrideState.copyWith(
        selectedExerciseIds: {11: 200},
        workoutRecord: Nullable(
          WorkoutRecordDto(
            id: 1,
            workoutId: 1,
            currentSetPosition: 0,
            currentSetNumber: 2,
            currentExercisePosition: 0,
            totalSets: 1,
            totalReps: 10,
            totalRestSecs: 0,
            totalVolume: 65000 * 10,
            muscles: const TargetMuscles(primary: {}, secondary: {}),
            startedAt: DateTime.utc(2026, 1, 1),
            setRecords: [optionSet1Record],
          ),
        ),
      );
      expect(set2OptionOverrideState.isCurrentTargetSetOverride, isTrue);
      expect(set2OptionOverrideState.initialLogValues, (
        weightGrams: 65000,
        reps: 6,
      ));

      // Mixed-scope option fallback: option has set-1 target only, primary has set-2 override (8 reps).
      // After logging 12 reps at 35kg on option in set 1, set 2 uses 8 reps & 35kg.
      const optionSet1Target = WorkoutSetExerciseTargetDto(
        id: 3,
        workoutSetExerciseId: 11,
        exerciseId: 200,
        setNumber: 1,
        targetReps: 12,
        targetWeight: 35000,
        effectiveFrom: 1700000000,
      );
      const primarySet2Override = WorkoutSetExerciseTargetDto(
        id: 4,
        workoutSetExerciseId: 11,
        exerciseId: 100,
        setNumber: 2,
        targetReps: 8,
        targetWeight: 90000,
        effectiveFrom: 1700000000,
      );
      final mixedScopeWorkout = defaultOnlyWorkout.copyWith(
        sets: Nullable([
          defaultOnlyWorkout.sets!.single.copyWith(
            exercises: Nullable([
              setExerciseWithDefaultOnly.copyWith(
                targets: const Nullable([
                  optionSet1Target,
                  primarySet2Override,
                ]),
              ),
            ]),
          ),
        ]),
      );
      final mixedSet2State = set2OptionOverrideState.copyWith(
        workout: Nullable(mixedScopeWorkout),
        workoutRecord: Nullable(
          WorkoutRecordDto(
            id: 1,
            workoutId: 1,
            currentSetPosition: 0,
            currentSetNumber: 2,
            currentExercisePosition: 0,
            totalSets: 1,
            totalReps: 12,
            totalRestSecs: 0,
            totalVolume: 35000 * 12,
            muscles: const TargetMuscles(primary: {}, secondary: {}),
            startedAt: DateTime.utc(2026, 1, 1),
            setRecords: [
              WorkoutSetRecordDto(
                id: 52,
                workoutSetId: 1,
                setNumber: 1,
                startedAt: DateTime.utc(2026, 1, 1),
                setExerciseRecords: const [
                  WorkoutSetExerciseRecordDto(
                    id: 502,
                    workoutSetExerciseId: 11,
                    exerciseId: 200,
                    reps: 12,
                    weightGrams: 35000,
                    difficulty: WorkoutSetExerciseDifficulty(
                      value: 2,
                      type: WorkoutSetExerciseDifficultyType.rir,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      expect(mixedSet2State.isCurrentTargetSetOverride, isTrue);
      expect(mixedSet2State.initialLogValues, (weightGrams: 35000, reps: 8));
    });

    test('initialLogValues uses slot target on unlogged Set 1 even when an earlier slot logged the same exercise', () {
      const slot1Exercise = WorkoutSetExerciseDto(
        id: 11,
        position: 1,
        exerciseId: 100,
        minReps: 8,
        maxReps: 10,
        toMaxReps: false,
        targets: [
          WorkoutSetExerciseTargetDto(
            id: 1,
            workoutSetExerciseId: 11,
            exerciseId: 100,
            setNumber: null,
            targetReps: 8,
            targetWeight: 100000,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      const slot2Exercise = WorkoutSetExerciseDto(
        id: 12,
        position: 2,
        exerciseId: 100,
        minReps: 10,
        maxReps: 12,
        toMaxReps: false,
        targets: [
          WorkoutSetExerciseTargetDto(
            id: 2,
            workoutSetExerciseId: 12,
            exerciseId: 100,
            setNumber: null,
            targetReps: 10,
            targetWeight: 60000,
            effectiveFrom: 1700000000,
          ),
        ],
      );
      const supersetWorkout = WorkoutDto(
        id: 1,
        name: 'Superset',
        muscleGroups: {MuscleGroup.push},
        muscles: TargetMuscles(primary: {}, secondary: {}),
        difficulty: Difficulty.intermediate,
        version: 1,
        isFavorite: false,
        totalSets: 2,
        totalReps: 20,
        editorType: EditorType.advanced,
        createdBy: CreatedBy.user,
        sets: [
          WorkoutSetDto(
            id: 1,
            position: 1,
            setType: WorkoutSetType.superSet,
            minSets: 2,
            recommendedRestSecs: 60,
            totalExercises: 2,
            totalReps: 20,
            exercises: [slot1Exercise, slot2Exercise],
          ),
        ],
      );

      final unloggedSlot2OnSet1 = ActiveWorkoutState.initial().copyWith(
        workout: Nullable(supersetWorkout),
        workoutRecord: Nullable(
          WorkoutRecordDto(
            id: 1,
            workoutId: 1,
            currentSetPosition: 0,
            currentSetNumber: 1,
            currentExercisePosition: 1,
            totalSets: 1,
            totalReps: 12,
            totalRestSecs: 0,
            totalVolume: 100000 * 12,
            muscles: const TargetMuscles(primary: {}, secondary: {}),
            startedAt: DateTime.utc(2026, 1, 1),
            setRecords: [
              WorkoutSetRecordDto(
                id: 50,
                workoutSetId: 1,
                setNumber: 1,
                startedAt: DateTime.utc(2026, 1, 1),
                setExerciseRecords: const [
                  WorkoutSetExerciseRecordDto(
                    id: 500,
                    workoutSetExerciseId: 11,
                    exerciseId: 100,
                    reps: 12,
                    weightGrams: 100000,
                    difficulty: WorkoutSetExerciseDifficulty(
                      value: 2,
                      type: WorkoutSetExerciseDifficultyType.rir,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        currentSetPosition: 0,
        currentSetNumber: 1,
        currentExercisePosition: 1,
      );
      expect(unloggedSlot2OnSet1.initialLogValues, (
        weightGrams: 60000,
        reps: 10,
      ));

      // When resuming after slot 2 itself is logged on Set 1, keep slot 2's
      // logged values.
      final loggedSlot2OnSet1 = unloggedSlot2OnSet1.copyWith(
        workoutRecord: Nullable(
          unloggedSlot2OnSet1.workoutRecord!.copyWith(
            setRecords: Nullable([
              unloggedSlot2OnSet1.workoutRecord!.setRecords!.single.copyWith(
                setExerciseRecords: const Nullable([
                  WorkoutSetExerciseRecordDto(
                    id: 500,
                    workoutSetExerciseId: 11,
                    exerciseId: 100,
                    reps: 12,
                    weightGrams: 100000,
                    difficulty: WorkoutSetExerciseDifficulty(
                      value: 2,
                      type: WorkoutSetExerciseDifficultyType.rir,
                    ),
                  ),
                  WorkoutSetExerciseRecordDto(
                    id: 501,
                    workoutSetExerciseId: 12,
                    exerciseId: 100,
                    reps: 11,
                    weightGrams: 62500,
                    difficulty: WorkoutSetExerciseDifficulty(
                      value: 2,
                      type: WorkoutSetExerciseDifficultyType.rir,
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
      expect(loggedSlot2OnSet1.initialLogValues, (
        weightGrams: 62500,
        reps: 11,
      ));
    });
  });

  group('ActiveWorkoutCubit exercise option lifecycle', () {
    final testDatabase = TestDatabase();
    final workoutRepository = WorkoutRepository.create();
    final workoutRecordRepository = WorkoutRecordRepository.create();
    final workoutPlanRecordRepository = WorkoutPlanRecordRepository.create();

    setUpAll(() => testDatabase.initialize());
    setUp(() => testDatabase.clearWorkoutTables());
    tearDownAll(() => testDatabase.destroy());

    test('selectExerciseOption swaps on Set 1, persists option on log, hydrates on resume, and clears on cancel', () async {
      final db = await testDatabase.db;
      final primaryId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: 'Barbell Bench Press',
          type: ExerciseType.strength,
          difficulty: Difficulty.intermediate,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      final altId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: 'Dumbbell Incline Press',
          type: ExerciseType.strength,
          difficulty: Difficulty.intermediate,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.pull,
          muscles: TargetMuscles(
            primary: {Muscle.frontDelts},
            secondary: {Muscle.chest},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );

      final createdWorkout = await workoutRepository.createWorkout(
        const WorkoutInput(
          name: 'Push Day',
          difficulty: Difficulty.intermediate,
          isFavorite: false,
          editorType: EditorType.advanced,
        ),
      );
      expect(createdWorkout.isOk(), isTrue);
      final workoutId = createdWorkout.value.id;

      final setsResult = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            position: 1,
            setType: WorkoutSetType.standard,
            minSets: 2,
            recommendedRestSecs: 60,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                exerciseId: primaryId,
                minReps: 8,
                alternativeExerciseIds: [altId],
              ),
            ],
          ),
        ],
      );
      expect(setsResult.isOk(), isTrue);

      final cubit = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(cubit.close);

      await cubit.startWorkout(workoutId);
      expect(cubit.state.currentSetNumber, 1);
      expect(cubit.state.canChangeCurrentExercise, isTrue);
      expect(cubit.state.currentSelectedExerciseId, primaryId);

      // Invalid option ID is ignored
      cubit.selectExerciseOption(9999);
      expect(cubit.state.currentSelectedExerciseId, primaryId);

      // Valid option ID swaps on Set 1
      cubit.selectExerciseOption(altId);
      expect(cubit.state.currentSelectedExerciseId, altId);
      expect(
        cubit.state.currentSelectedExercise?.name,
        'Dumbbell Incline Press',
      );

      // Log Set 1 -> persists altId
      await cubit.logExerciseSet(
        position: 1,
        reps: 10,
        weight: 40000,
        setNumber: 1,
        difficulty: difficulty,
      );
      expect(cubit.state.error, isNull);
      final set1Logged = cubit
          .state
          .workoutRecord!
          .setRecords!
          .first
          .setExerciseRecords!
          .first;
      expect(set1Logged.exerciseId, altId);

      // During rest after Set 1, cannot change exercise
      cubit.startRest(recommendedSecs: 60);
      expect(cubit.state.canChangeCurrentExercise, isFalse);
      cubit.selectExerciseOption(primaryId);
      expect(cubit.state.currentSelectedExerciseId, altId);

      // Move to Set 2 -> cannot change exercise, still keeps altId
      cubit.nextExercise();
      expect(cubit.state.currentSetNumber, 2);
      expect(cubit.state.canChangeCurrentExercise, isFalse);
      cubit.selectExerciseOption(primaryId);
      expect(cubit.state.currentSelectedExerciseId, altId);

      // Simulate app restart / resume with a brand-new ActiveWorkoutCubit
      final resumedCubit = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(resumedCubit.close);

      await resumedCubit.startWorkout(workoutId);
      expect(resumedCubit.state.currentSetNumber, 2);
      expect(resumedCubit.state.currentSelectedExerciseId, altId);
      expect(
        resumedCubit.state.currentSelectedExercise?.name,
        'Dumbbell Incline Press',
      );
      expect(resumedCubit.state.canChangeCurrentExercise, isFalse);
      expect(resumedCubit.state.latestMatchingExerciseRecord?.reps, 10);
      expect(
        resumedCubit.state.latestMatchingExerciseRecord?.weightGrams,
        40000,
      );

      // Logging Set 2 after resume persists altId cleanly
      await resumedCubit.logExerciseSet(
        position: 1,
        reps: 9,
        weight: 40000,
        setNumber: 2,
        difficulty: difficulty,
      );
      expect(resumedCubit.state.error, isNull);
      final allRecords = resumedCubit.state.workoutRecord!.setRecords!;
      expect(allRecords, hasLength(2));
      expect(
        allRecords.every(
          (sr) => sr.setExerciseRecords!.every((er) => er.exerciseId == altId),
        ),
        isTrue,
      );

      // Canceling clears selectedExerciseIds
      await resumedCubit.cancelWorkout();
      expect(resumedCubit.state.selectedExerciseIds, isEmpty);
    });

    test(
      'startWorkout loads targets asOf workoutRecord.startedAt across resume',
      () async {
        final db = await testDatabase.db;
        final exId = await insertExerciseWithDetails(
          db,
          exercise: Exercise.create(
            name: 'Barbell Squat',
            type: ExerciseType.strength,
            difficulty: Difficulty.intermediate,
          ),
          details: const StrengthExerciseDetails(
            muscleGroup: MuscleGroup.legs,
            muscles: TargetMuscles(
              primary: {Muscle.quadriceps},
              secondary: {Muscle.glutes},
            ),
            weightProgress: ExerciseWeightProgress.positive,
          ),
        );
        final created = await workoutRepository.createWorkout(
          const WorkoutInput(
            name: 'Squat Session',
            difficulty: Difficulty.intermediate,
          ),
        );
        final workoutId = created.value.id;
        await workoutRepository.batchUpsertWorkoutSets(
          workoutId: workoutId,
          inputs: [
            WorkoutSetUpsertInput(
              position: 1,
              setType: WorkoutSetType.standard,
              minSets: 2,
              recommendedRestSecs: 90,
              exercises: [
                WorkoutSetExerciseUpsertInput(
                  exerciseId: exId,
                  position: 1,
                  minReps: 8,
                  targets: const [
                    WorkoutSetExerciseTargetInput(
                      targetReps: 8,
                      targetWeight: 60000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
        final setExerciseId = (await workoutRepository.getWorkout(workoutId))
            .value
            .sets!
            .single
            .exercises!
            .single
            .id;

        const pastStartedUnix = 1700050000;
        await db.insert(
          WorkoutRecord.table,
          WorkoutRecord.create(
            workoutId: workoutId,
            totalSets: 2,
            totalReps: 16,
            totalRestSecs: 90,
            totalVolume: 0,
            muscleGroups: const {MuscleGroup.legs},
            muscles: const TargetMuscles(
              primary: {Muscle.quadriceps},
              secondary: {Muscle.glutes},
            ),
            version: 1,
            startedAt: pastStartedUnix,
          ).toMap(),
        );

        // Add a second past target strictly after startedAt (but still <= now).
        await workoutRepository.upsertWorkoutTargets(
          workoutId: workoutId,
          targets: [
            WorkoutSetExerciseTargetUpsertInput(
              workoutSetExerciseId: setExerciseId,
              targetReps: 8,
              targetWeight: 80000,
              effectiveFrom: 1700100000,
            ),
          ],
        );

        // Default getWorkout resolves the latest target (80kg).
        final defaultWorkout = (await workoutRepository.getWorkout(workoutId))
            .value;
        expect(
          defaultWorkout
              .sets!
              .single
              .exercises!
              .single
              .targets!
              .single
              .targetWeight,
          80000,
        );

        // Resuming the in-progress record resolves the target active at startedAt (60kg).
        final cubit = ActiveWorkoutCubit(
          workoutRepository: workoutRepository,
          workoutRecordRepository: workoutRecordRepository,
          workoutPlanRecordRepository: workoutPlanRecordRepository,
        );
        addTearDown(cubit.close);

        await cubit.startWorkout(workoutId);
        expect(cubit.state.currentTarget?.targetWeight, 60000);
      },
    );

    test('drop set propagates alternative across steps, locks step 2, survives mid-drop resume, and persists altId on all logs', () async {
      final db = await testDatabase.db;
      final primaryId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: 'Barbell Bench Press',
          type: ExerciseType.strength,
          difficulty: Difficulty.intermediate,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.chest}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      final altId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: 'Dumbbell Incline Press',
          type: ExerciseType.strength,
          difficulty: Difficulty.intermediate,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(
            primary: {Muscle.upperChest},
            secondary: {Muscle.chest},
          ),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );

      final createdWorkout = await workoutRepository.createWorkout(
        const WorkoutInput(
          name: 'Drop Push',
          difficulty: Difficulty.intermediate,
          isFavorite: false,
          editorType: EditorType.advanced,
        ),
      );
      final workoutId = createdWorkout.value.id;

      final setsResult = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            position: 1,
            setType: WorkoutSetType.drop,
            minSets: 2,
            recommendedRestSecs: 60,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                exerciseId: primaryId,
                minReps: 10,
                alternativeExerciseIds: [altId],
              ),
              WorkoutSetExerciseUpsertInput(
                position: 2,
                exerciseId: primaryId,
                minReps: 8,
                alternativeExerciseIds: [altId],
              ),
            ],
          ),
        ],
      );
      expect(setsResult.isOk(), isTrue);

      final cubit = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(cubit.close);

      await cubit.startWorkout(workoutId);
      final stepIds = cubit.state.currentSet!.exercises!
          .map((e) => e.id)
          .toList();
      expect(stepIds, hasLength(2));

      // Select alternative -> populates both steps; back to primary -> clears both.
      cubit.selectExerciseOption(altId);
      expect(cubit.state.selectedExerciseIds, {
        stepIds[0]: altId,
        stepIds[1]: altId,
      });
      cubit.selectExerciseOption(primaryId);
      expect(cubit.state.selectedExerciseIds, isEmpty);

      // Re-select alternative, log Set 1 Step 1, advance to Step 2.
      cubit.selectExerciseOption(altId);
      await cubit.logExerciseSet(
        position: 1,
        reps: 10,
        weight: 60000,
        setNumber: 1,
        difficulty: difficulty,
      );
      expect(cubit.state.error, isNull);
      cubit.nextExercise();
      expect(cubit.state.currentSetNumber, 1);
      expect(cubit.state.currentExercisePosition, 1);
      expect(cubit.state.currentSelectedExerciseId, altId);
      expect(cubit.state.canChangeCurrentExercise, isFalse);

      // Resume mid-drop-set with a brand new cubit.
      final resumedCubit = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(resumedCubit.close);

      await resumedCubit.startWorkout(workoutId);
      expect(resumedCubit.state.currentSetNumber, 1);
      expect(resumedCubit.state.currentExercisePosition, 1);
      expect(resumedCubit.state.currentSelectedExerciseId, altId);
      expect(resumedCubit.state.canChangeCurrentExercise, isFalse);

      // Log Set 1 Step 2, then Set 2 Step 1 and Step 2.
      await resumedCubit.logExerciseSet(
        position: 2,
        reps: 8,
        weight: 45000,
        setNumber: 1,
        difficulty: difficulty,
      );
      expect(resumedCubit.state.error, isNull);

      resumedCubit.nextExercise();
      expect(resumedCubit.state.currentSetNumber, 2);
      expect(resumedCubit.state.currentExercisePosition, 0);
      expect(resumedCubit.state.currentSelectedExerciseId, altId);
      await resumedCubit.logExerciseSet(
        position: 1,
        reps: 9,
        weight: 60000,
        setNumber: 2,
        difficulty: difficulty,
      );
      expect(resumedCubit.state.error, isNull);

      resumedCubit.nextExercise();
      expect(resumedCubit.state.currentSetNumber, 2);
      expect(resumedCubit.state.currentExercisePosition, 1);
      expect(resumedCubit.state.currentSelectedExerciseId, altId);
      await resumedCubit.logExerciseSet(
        position: 2,
        reps: 7,
        weight: 45000,
        setNumber: 2,
        difficulty: difficulty,
      );
      expect(resumedCubit.state.error, isNull);

      final allSetRecords = resumedCubit.state.workoutRecord!.setRecords!;
      expect(allSetRecords, hasLength(2));
      for (final sr in allSetRecords) {
        expect(sr.setExerciseRecords, hasLength(2));
        expect(
          sr.setExerciseRecords!.every((er) => er.exerciseId == altId),
          isTrue,
        );
      }
    });

    test('legacy drop set where only step 1 has options still keeps and persists altId on step 2', () async {
      final db = await testDatabase.db;
      final primaryId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: 'Cable Lateral Raise',
          type: ExerciseType.strength,
          difficulty: Difficulty.beginner,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.sideDelts}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );
      final altId = await insertExerciseWithDetails(
        db,
        exercise: Exercise.create(
          name: 'Dumbbell Lateral Raise',
          type: ExerciseType.strength,
          difficulty: Difficulty.beginner,
        ),
        details: const StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: TargetMuscles(primary: {Muscle.sideDelts}, secondary: {}),
          weightProgress: ExerciseWeightProgress.positive,
        ),
      );

      final createdWorkout = await workoutRepository.createWorkout(
        const WorkoutInput(
          name: 'Legacy Drop Delts',
          difficulty: Difficulty.beginner,
          isFavorite: false,
          editorType: EditorType.advanced,
        ),
      );
      final workoutId = createdWorkout.value.id;

      final setsResult = await workoutRepository.batchUpsertWorkoutSets(
        workoutId: workoutId,
        inputs: [
          WorkoutSetUpsertInput(
            position: 1,
            setType: WorkoutSetType.drop,
            minSets: 1,
            recommendedRestSecs: 60,
            exercises: [
              WorkoutSetExerciseUpsertInput(
                position: 1,
                exerciseId: primaryId,
                minReps: 12,
                alternativeExerciseIds: [altId],
              ),
              WorkoutSetExerciseUpsertInput(
                position: 2,
                exerciseId: primaryId,
                minReps: 10,
              ),
            ],
          ),
        ],
      );
      expect(setsResult.isOk(), isTrue);

      final cubit = ActiveWorkoutCubit(
        workoutRepository: workoutRepository,
        workoutRecordRepository: workoutRecordRepository,
        workoutPlanRecordRepository: workoutPlanRecordRepository,
      );
      addTearDown(cubit.close);

      await cubit.startWorkout(workoutId);
      cubit.selectExerciseOption(altId);
      await cubit.logExerciseSet(
        position: 1,
        reps: 12,
        weight: 10000,
        setNumber: 1,
        difficulty: difficulty,
      );
      expect(cubit.state.error, isNull);

      cubit.nextExercise();
      expect(cubit.state.currentExercisePosition, 1);
      expect(cubit.state.currentSelectedExerciseId, altId);
      expect(
        cubit.state.currentSelectedExercise?.name,
        'Dumbbell Lateral Raise',
      );

      await cubit.logExerciseSet(
        position: 2,
        reps: 10,
        weight: 7500,
        setNumber: 1,
        difficulty: difficulty,
      );
      expect(cubit.state.error, isNull);
      final records =
          cubit.state.workoutRecord!.setRecords!.single.setExerciseRecords!;
      expect(records, hasLength(2));
      expect(records.every((r) => r.exerciseId == altId), isTrue);
    });
  });
}
