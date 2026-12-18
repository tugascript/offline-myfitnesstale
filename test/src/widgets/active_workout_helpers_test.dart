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
import 'package:myfitnesstale/src/data/repositories/exercises/dtos/exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import 'package:myfitnesstale/src/data/repositories/workouts/dtos/workout_set_record_dto.dart';
import 'package:myfitnesstale/src/data/utils/enums.dart';
import 'package:myfitnesstale/src/data/utils/exercise_details.dart';
import 'package:myfitnesstale/src/data/utils/json_data.dart';
import 'package:myfitnesstale/src/ui/workouts/view_models/states/active_workout_state.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_rest_phase.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_target_evaluation.dart';
import 'package:myfitnesstale/src/ui/workouts/widgets/progress/active_workout_draft.dart';

void main() {
  group('computeRestSnapshot & formatSignedRestTime', () {
    test(
      'counts down from recommendedSecs when maxSecs is null and goes negative',
      () {
        final start = computeRestSnapshot(elapsedSecs: 0, recommendedSecs: 90);
        expect(start.remainingSecs, 90);
        expect(start.progress, 1.0);
        expect(start.phase, ActiveRestPhase.resting);
        expect(formatSignedRestTime(start.remainingSecs), '01:30');

        final zero = computeRestSnapshot(elapsedSecs: 90, recommendedSecs: 90);
        expect(zero.remainingSecs, 0);
        expect(zero.progress, 0.0);
        expect(zero.phase, ActiveRestPhase.ready);
        expect(formatSignedRestTime(zero.remainingSecs), '00:00');

        final over = computeRestSnapshot(elapsedSecs: 95, recommendedSecs: 90);
        expect(over.remainingSecs, -5);
        expect(over.progress, 0.0);
        expect(over.phase, ActiveRestPhase.overtime);
        expect(formatSignedRestTime(over.remainingSecs), '-00:05');

        expect(formatSignedRestTime(-65), '-01:05');
      },
    );

    test(
      'counts down from maxSecs with Ready window between recommended and max',
      () {
        final resting = computeRestSnapshot(
          elapsedSecs: 89,
          recommendedSecs: 90,
          maxSecs: 120,
        );
        expect(resting.remainingSecs, 31);
        expect(resting.phase, ActiveRestPhase.resting);

        final ready = computeRestSnapshot(
          elapsedSecs: 90,
          recommendedSecs: 90,
          maxSecs: 120,
        );
        expect(ready.remainingSecs, 30);
        expect(ready.phase, ActiveRestPhase.ready);

        final atMax = computeRestSnapshot(
          elapsedSecs: 120,
          recommendedSecs: 90,
          maxSecs: 120,
        );
        expect(atMax.remainingSecs, 0);
        expect(atMax.phase, ActiveRestPhase.ready);

        final overMax = computeRestSnapshot(
          elapsedSecs: 125,
          recommendedSecs: 90,
          maxSecs: 120,
        );
        expect(overMax.remainingSecs, -5);
        expect(overMax.phase, ActiveRestPhase.overtime);
        expect(formatSignedRestTime(overMax.remainingSecs), '-00:05');
      },
    );
  });

  group('evaluateStrengthTarget & evaluateCardioTarget', () {
    const ResolvedWorkoutSetExerciseTarget target = (
      targetReps: 10,
      targetWeight: 80000,
      effectiveFrom: 1700000000,
      isSetOverride: false,
    );

    test('evaluates positive weight progress in metric and imperial', () {
      final hit = evaluateStrengthTarget(
        target: target,
        weightGrams: 80000,
        reps: 10,
        weightProgress: ExerciseWeightProgress.positive,
        units: Units.metric,
      );
      expect(hit.status, ActiveTargetMatchStatus.onTarget);
      expect(hit.statusLabel, 'On target');
      expect(hit.matchesExactly, isTrue);

      final over = evaluateStrengthTarget(
        target: target,
        weightGrams: 82500,
        reps: 10,
        weightProgress: ExerciseWeightProgress.positive,
        units: Units.metric,
      );
      expect(over.status, ActiveTargetMatchStatus.exceeded);
      expect(over.statusLabel, '+2.5 kg');
      expect(over.matchesExactly, isFalse);

      final under = evaluateStrengthTarget(
        target: target,
        weightGrams: 75000,
        reps: 10,
        weightProgress: ExerciseWeightProgress.positive,
        units: Units.metric,
      );
      expect(under.status, ActiveTargetMatchStatus.below);
      expect(under.statusLabel, '-5 kg');
    });

    test(
      'evaluates negative (assisted) weight progress and reps-only fallback',
      () {
        final assistedBetter = evaluateStrengthTarget(
          target: target,
          weightGrams: 70000,
          reps: 10,
          weightProgress: ExerciseWeightProgress.negative,
          units: Units.metric,
        );
        expect(assistedBetter.status, ActiveTargetMatchStatus.exceeded);
        expect(assistedBetter.statusLabel, '-10 kg');

        final assistedWorse = evaluateStrengthTarget(
          target: target,
          weightGrams: 85000,
          reps: 10,
          weightProgress: ExerciseWeightProgress.negative,
          units: Units.metric,
        );
        expect(assistedWorse.status, ActiveTargetMatchStatus.below);
        expect(assistedWorse.statusLabel, '+5 kg');

        const ResolvedWorkoutSetExerciseTarget repsOnly = (
          targetReps: 12,
          targetWeight: null,
          effectiveFrom: 1700000000,
          isSetOverride: false,
        );
        final repsBelow = evaluateStrengthTarget(
          target: repsOnly,
          weightGrams: 0,
          reps: 10,
          weightProgress: ExerciseWeightProgress.positive,
          units: Units.metric,
        );
        expect(repsBelow.status, ActiveTargetMatchStatus.below);
        expect(repsBelow.statusLabel, '-2 reps');
      },
    );

    test('evaluates cardio time and unit targets', () {
      final timeHit = evaluateCardioTarget(
        targetQuantity: 60,
        currentQuantity: 60,
        mode: CardioBaseMode.time,
      );
      expect(timeHit.status, ActiveTargetMatchStatus.onTarget);
      expect(timeHit.matchesExactly, isTrue);

      final unitsOver = evaluateCardioTarget(
        targetQuantity: 500,
        currentQuantity: 600,
        mode: CardioBaseMode.units,
        unit: 'm',
      );
      expect(unitsOver.status, ActiveTargetMatchStatus.exceeded);
      expect(unitsOver.statusLabel, '+100 m');
    });
  });

  group('ActiveWorkoutDraft & ActiveWorkoutState helpers', () {
    test('ActiveWorkoutDraft round-trips and rejects corrupt JSON', () {
      const draft = ActiveWorkoutDraft(
        setPosition: 0,
        setNumber: 2,
        exercisePosition: 1,
        isResting: true,
        restStartedAtMs: 1700000000000,
        pendingRestSecs: 90,
        isRoundRest: true,
        weightGrams: 80000,
        reps: 10,
        difficultyType: WorkoutSetExerciseDifficultyType.rir,
        difficultyValue: 2,
      );
      expect(activeWorkoutDraftScope(42), 'active-workout:42');
      expect(activeWorkoutDraftScope(42), isNot(contains(':new:')));

      final decoded = ActiveWorkoutDraft.tryDecode(draft.encode());
      expect(decoded, isNotNull);
      expect(decoded!.isResting, isTrue);
      expect(decoded.restStartedAtMs, 1700000000000);
      expect(decoded.weightGrams, 80000);
      expect(decoded.difficultyType, WorkoutSetExerciseDifficultyType.rir);
      expect(
        decoded.matchesCursor(
          setPosition: 0,
          setNumber: 2,
          exercisePosition: 1,
        ),
        isTrue,
      );
      expect(
        decoded.matchesCursor(
          setPosition: 0,
          setNumber: 3,
          exercisePosition: 1,
        ),
        isFalse,
      );

      expect(ActiveWorkoutDraft.tryDecode('{bad'), isNull);
      expect(ActiveWorkoutDraft.tryDecode(null), isNull);
    });

    test('ActiveWorkoutState exposes sessionStartedAt, loggedSetsForCurrentExercise, and nextStepSummary', () {
      const emptyMuscles = TargetMuscles(primary: {}, secondary: {});
      const bench = ExerciseDto(
        id: 1,
        name: 'Bench Press',
        description: '',
        details: StrengthExerciseDetails(
          muscleGroup: MuscleGroup.push,
          muscles: emptyMuscles,
          weightProgress: ExerciseWeightProgress.positive,
        ),
        createdBy: CreatedBy.system,
      );
      final startedAt = DateTime.utc(2026, 12, 18, 7, 0);
      final state = ActiveWorkoutState(
        workout: const WorkoutDto(
          id: 1,
          name: 'Push Day',
          muscleGroups: {MuscleGroup.push},
          muscles: emptyMuscles,
          difficulty: Difficulty.intermediate,
          version: 1,
          isFavorite: false,
          totalSets: 3,
          totalReps: 30,
          editorType: EditorType.basic,
          createdBy: CreatedBy.user,
          sets: [
            WorkoutSetDto(
              id: 10,
              position: 1,
              setType: WorkoutSetType.standard,
              minSets: 3,
              recommendedRestSecs: 90,
              totalExercises: 1,
              totalReps: 30,
              exercises: [
                WorkoutSetExerciseDto(
                  id: 100,
                  position: 1,
                  minReps: 8,
                  maxReps: 10,
                  exerciseId: 1,
                  toMaxReps: false,
                  exercise: bench,
                  targets: [
                    WorkoutSetExerciseTargetDto(
                      id: 1,
                      workoutSetExerciseId: 100,
                      exerciseId: 1,
                      setNumber: null,
                      targetReps: 10,
                      targetWeight: 80000,
                      effectiveFrom: 1700000000,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        workoutRecord: WorkoutRecordDto(
          id: 99,
          workoutId: 1,
          version: 1,
          currentSetPosition: 0,
          currentSetNumber: 2,
          currentExercisePosition: 0,
          startedAt: startedAt,
          totalSets: 3,
          totalReps: 30,
          totalRestSecs: 90,
          totalVolume: 800000,
          muscles: emptyMuscles,
          setRecords: [
            WorkoutSetRecordDto(
              id: 500,
              workoutSetId: 10,
              setNumber: 1,
              startedAt: startedAt,
              totalRestSecs: 90,
              setExerciseRecords: [
                WorkoutSetExerciseRecordDto(
                  id: 600,
                  workoutSetExerciseId: 100,
                  exerciseId: 1,
                  reps: 10,
                  weightGrams: 80000,
                  difficulty: const WorkoutSetExerciseDifficulty(
                    type: WorkoutSetExerciseDifficultyType.rir,
                    value: 2,
                  ),
                  exercise: bench,
                ),
              ],
            ),
          ],
        ),
        currentSetPosition: 0,
        currentSetNumber: 2,
        currentExercisePosition: 0,
        isResting: true,
        currentSetStartedAt: startedAt,
        isLoading: false,
        isCompleted: false,
      );

      expect(state.sessionStartedAt, startedAt);
      expect(state.nextStepSummary, 'Set 3 · Bench Press');
      final prior = state.loggedSetsForCurrentExercise;
      expect(prior, hasLength(1));
      expect(prior.single.setNumber, 1);
      expect(prior.single.weightGrams, 80000);
      expect(prior.single.reps, 10);
      expect(prior.single.hitTarget, isTrue);
    });
  });
}
