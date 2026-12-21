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

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:logging/logging.dart';

import '../../../data/repositories/workout_plans/inputs/workout_plan_workout_record_input.dart';
import '../../../data/repositories/workout_plans/workout_plan_record_repository.dart';
import '../../../data/repositories/workouts/dtos/workout_cardio_set_record_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_record_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_record_dto.dart';
import '../../../data/repositories/workouts/inputs/workout_cardio_exercise_log_input.dart';
import '../../../data/repositories/workouts/inputs/workout_record_input.dart';
import '../../../data/repositories/workouts/inputs/workout_set_exercise_record_input.dart';
import '../../../data/repositories/workouts/inputs/workout_set_record_input.dart';
import '../../../data/repositories/workouts/workout_record_repository.dart';
import '../../../data/repositories/workouts/workout_repository.dart';
import '../../../data/utils/dates.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../../utils/errors.dart';
import '../../../utils/nullable.dart';
import '../../core/view_models/states/common_state.dart';
import './states/active_workout_state.dart';

class ActiveWorkoutCubit extends Cubit<ActiveWorkoutState> {
  final WorkoutRepository _workoutService;
  final WorkoutRecordRepository _workoutRecordService;
  final WorkoutPlanRecordRepository _workoutPlanRecordService;
  final Logger _logger = Logger("ActiveWorkoutCubit");
  int _startWorkoutRequestId = 0;

  ActiveWorkoutCubit({
    required WorkoutRepository workoutRepository,
    required WorkoutRecordRepository workoutRecordRepository,
    required WorkoutPlanRecordRepository workoutPlanRecordRepository,
  }) : _workoutService = workoutRepository,
       _workoutRecordService = workoutRecordRepository,
       _workoutPlanRecordService = workoutPlanRecordRepository,
       super(ActiveWorkoutState.initial());

  Future<void> startWorkout(
    int workoutId, {
    int? workoutPlanRecordId,
    int? week,
    int? day,
    int? workoutPosition,
  }) async {
    _logger.info("Starting workout...");
    final requestId = ++_startWorkoutRequestId;
    emit(
      state.copyWith(
        workout: const Nullable(null),
        workoutRecord: const Nullable(null),
        isLoading: true,
        isResting: false,
        pendingRestSecs: const Nullable(null),
        isRoundRest: true,
        isPendingCompletion: false,
        isCompleted: false,
        workoutPlanRecordId: workoutPlanRecordId,
        week: week,
        day: day,
        workoutPosition: workoutPosition,
        selectedExerciseIds: const {},
        error: const Nullable(null),
      ),
    );

    final startedAt = DateTime.now();

    final workoutRecordResult = await _workoutRecordService
        .getOrCreateWorkoutRecord(
          WorkoutRecordInput(workoutId: workoutId, startedAt: startedAt),
        );
    if (isClosed || requestId != _startWorkoutRequestId) return;
    if (workoutRecordResult.isErr()) {
      final error = workoutRecordResult.error;
      switch (error.type) {
        case OperationErrorTypes.operationFailure:
          _logger.info(
            "Failed to create workout record for workout with id $workoutId",
          );
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: 'Failed to create workout record',
                ),
              ),
              isLoading: false,
            ),
          );
          return;
        case OperationErrorTypes.invalidInput:
          _logger.info("Invalid workout id $workoutId");
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    if (workoutPlanRecordId != null &&
        week != null &&
        day != null &&
        workoutPosition != null) {
      final planRecordService = _workoutPlanRecordService;
      final planWorkoutResult = await planRecordService
          .upsertWorkoutPlanWorkoutRecord(
            WorkoutPlanWorkoutRecordInput(
              workoutPlanRecordId: workoutPlanRecordId,
              workoutRecordId: workoutRecordResult.value.id,
              status: ProgressStatus.inProgress,
              week: week,
              weekDay: day,
              workoutPosition: workoutPosition,
              startedAt: startedAt,
            ),
          );
      if (isClosed || requestId != _startWorkoutRequestId) return;
      if (planWorkoutResult.isErr()) {
        emit(
          state.copyWith(
            isLoading: false,
            error: Nullable(
              ErrorState(
                type: planWorkoutResult.error.type.name,
                description: 'Failed to link the workout to this plan',
              ),
            ),
          ),
        );
        return;
      }
    }

    final workoutResult = await _workoutService.getWorkout(
      workoutId,
      version: workoutRecordResult.value.version,
      targetsAsOf: DateUtilities.getDateUnix(
        workoutRecordResult.value.startedAt,
      ),
    );
    if (isClosed || requestId != _startWorkoutRequestId) return;
    if (workoutResult.isErr()) {
      final error = workoutResult.error;
      switch (error.type) {
        case SingleErrorTypes.notFound:
        case SingleErrorTypes.invalidInput:
          _logger.info("Workout with id $workoutId ${error.type.name}");
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: error.description,
                ),
              ),
              isLoading: false,
            ),
          );
          return;
        case SingleErrorTypes.operationFailure:
          _logger.info("Failed to get workout with id $workoutId");
          emit(
            state.copyWith(
              error: Nullable(
                ErrorState(
                  type: error.type.name,
                  description: 'Failed to get workout',
                ),
              ),
              isLoading: false,
            ),
          );
          return;
      }
    }

    final hydratedRecordResult = await _workoutRecordService.getWorkoutRecord(
      workoutRecordResult.value.id,
      isCardio: workoutResult.value.isCardio,
    );
    if (isClosed || requestId != _startWorkoutRequestId) return;
    if (hydratedRecordResult.isErr()) {
      final error = hydratedRecordResult.error;
      _logger.warning(
        'Failed to hydrate workout record ${workoutRecordResult.value.id}',
      );
      emit(
        state.copyWith(
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
          isLoading: false,
        ),
      );
      return;
    }

    final workoutRecord = hydratedRecordResult.value;
    final resumeCursor = _resolveResumeCursor(
      workout: workoutResult.value,
      workoutRecord: workoutRecord,
      fallbackStartedAt: startedAt,
    );
    final resolvedSelectedExerciseIds = _resolveSelectedExerciseIds(
      workout: workoutResult.value,
      workoutRecord: workoutRecord,
    );
    emit(
      state.copyWith(
        workout: Nullable(workoutResult.value),
        workoutRecord: Nullable(workoutRecord),
        currentSetPosition: resumeCursor.setPosition,
        currentExercisePosition: resumeCursor.exercisePosition,
        currentSetNumber: resumeCursor.setNumber,
        isResting: false,
        pendingRestSecs: const Nullable(null),
        isRoundRest: true,
        currentSetStartedAt: resumeCursor.setStartedAt,
        isPendingCompletion: resumeCursor.isPendingCompletion,
        isLoading: false,
        error: const Nullable(null),
        selectedExerciseIds: Map.unmodifiable(resolvedSelectedExerciseIds),
      ),
    );
  }

  Map<int, int> _resolveSelectedExerciseIds({
    required WorkoutDto workout,
    required WorkoutRecordDto workoutRecord,
  }) {
    if (workout.isCardio) return const {};
    final sets = workout.sets;
    final setRecords = workoutRecord.setRecords;
    if (sets == null ||
        sets.isEmpty ||
        setRecords == null ||
        setRecords.isEmpty) {
      return const {};
    }

    final Map<int, WorkoutSetExerciseDto> setExercisesById = {};
    final Map<int, WorkoutSetDto> setByExerciseId = {};
    for (final set in sets) {
      for (final exercise in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
        setExercisesById[exercise.id] = exercise;
        setByExerciseId[exercise.id] = set;
      }
    }

    final sortedSetRecords = List<WorkoutSetRecordDto>.from(setRecords)
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));

    final Map<int, int> selected = {};
    final Set<int> resolvedSetExerciseIds = {};
    for (final setRecord in sortedSetRecords) {
      for (final exRecord in setRecord.setExerciseRecords ?? const []) {
        if (!resolvedSetExerciseIds.add(exRecord.workoutSetExerciseId)) {
          continue;
        }
        final setExercise = setExercisesById[exRecord.workoutSetExerciseId];
        final parentSet = setByExerciseId[exRecord.workoutSetExerciseId];
        if (setExercise == null || parentSet == null) continue;
        if (parentSet.setType.sharesSingleExercise) {
          final slots = parentSet.exercises ?? const <WorkoutSetExerciseDto>[];
          for (final slot in slots) {
            resolvedSetExerciseIds.add(slot.id);
          }
          if (exRecord.exerciseId == setExercise.exerciseId) continue;
          final isAllowedOption =
              (setExercise.options?.any(
                    (opt) => opt.exerciseId == exRecord.exerciseId,
                  ) ??
                  false) ||
              slots.any(
                (slot) =>
                    slot.options?.any(
                      (opt) => opt.exerciseId == exRecord.exerciseId,
                    ) ??
                    false,
              );
          if (isAllowedOption) {
            for (final slot in slots) {
              if (slot.exerciseId != exRecord.exerciseId) {
                selected[slot.id] = exRecord.exerciseId;
              }
            }
          }
          continue;
        }
        if (exRecord.exerciseId == setExercise.exerciseId) continue;
        final isAllowedOption =
            setExercise.options?.any(
              (opt) => opt.exerciseId == exRecord.exerciseId,
            ) ??
            false;
        if (isAllowedOption) {
          selected[exRecord.workoutSetExerciseId] = exRecord.exerciseId;
        }
      }
    }
    return selected;
  }

  ({
    int setPosition,
    int setNumber,
    int exercisePosition,
    DateTime setStartedAt,
    bool isPendingCompletion,
  })
  _resolveResumeCursor({
    required WorkoutDto workout,
    required WorkoutRecordDto workoutRecord,
    required DateTime fallbackStartedAt,
  }) {
    if (workout.isCardio) {
      final cardioSets = workout.cardioSets;
      if (cardioSets == null || cardioSets.isEmpty) {
        return (
          setPosition: 0,
          setNumber: 1,
          exercisePosition: 0,
          setStartedAt: fallbackStartedAt,
          isPendingCompletion: false,
        );
      }

      final List<({int setPos, int round, int exPos, int blockId})> steps = [];
      for (var setPos = 0; setPos < cardioSets.length; setPos++) {
        final block = cardioSets[setPos];
        final exercises = block.exercises ?? const [];
        for (var round = 1; round <= block.rounds; round++) {
          for (var exPos = 0; exPos < exercises.length; exPos++) {
            steps.add((
              setPos: setPos,
              round: round,
              exPos: exPos,
              blockId: block.id,
            ));
          }
        }
      }

      if (steps.isEmpty) {
        return (
          setPosition: 0,
          setNumber: 1,
          exercisePosition: 0,
          setStartedAt: fallbackStartedAt,
          isPendingCompletion: false,
        );
      }

      final Map<(int, int), WorkoutCardioSetRecordDto> roundRecords = {};
      final Set<(int, int, int)> loggedExerciseKeys = {};
      for (final setRecord in workoutRecord.cardioSetRecords ?? const []) {
        roundRecords[(setRecord.workoutCardioSetId, setRecord.roundNumber)] =
            setRecord;
        for (final exRecord in setRecord.exerciseRecords ?? const []) {
          loggedExerciseKeys.add((
            setRecord.workoutCardioSetId,
            setRecord.roundNumber,
            exRecord.workoutCardioSetExerciseId,
          ));
        }
      }

      int lastLoggedStepIndex = -1;
      int checkpointStepIndex = -1;
      for (var i = 0; i < steps.length; i++) {
        final step = steps[i];
        final exercise = cardioSets[step.setPos].exercises![step.exPos];
        if (loggedExerciseKeys.contains((
          step.blockId,
          step.round,
          exercise.id,
        ))) {
          lastLoggedStepIndex = i;
        }
        if (step.setPos == workoutRecord.currentSetPosition &&
            step.round == workoutRecord.currentSetNumber &&
            step.exPos == workoutRecord.currentExercisePosition) {
          checkpointStepIndex = i;
        }
      }

      final isPendingCompletion =
          lastLoggedStepIndex >= steps.length - 1 ||
          workoutRecord.currentSetPosition >= cardioSets.length;
      final nextFromLogsIndex = lastLoggedStepIndex + 1;
      final targetIndex = isPendingCompletion
          ? steps.length - 1
          : (checkpointStepIndex > nextFromLogsIndex
                ? checkpointStepIndex
                : nextFromLogsIndex);
      final target = steps[targetIndex];
      final existingRound = roundRecords[(target.blockId, target.round)];
      return (
        setPosition: target.setPos,
        setNumber: target.round,
        exercisePosition: target.exPos,
        setStartedAt: existingRound?.startedAt ?? fallbackStartedAt,
        isPendingCompletion: isPendingCompletion,
      );
    }

    final sets = workout.sets;
    if (sets == null || sets.isEmpty) {
      return (
        setPosition: 0,
        setNumber: 1,
        exercisePosition: 0,
        setStartedAt: fallbackStartedAt,
        isPendingCompletion: false,
      );
    }

    final List<({int setPos, int setNum, int exPos, int setId})> steps = [];
    for (var setPos = 0; setPos < sets.length; setPos++) {
      final set = sets[setPos];
      final exercises = set.exercises ?? const [];
      final maxSetCount = set.maxSets ?? set.minSets;
      for (var setNum = 1; setNum <= maxSetCount; setNum++) {
        for (var exPos = 0; exPos < exercises.length; exPos++) {
          steps.add((
            setPos: setPos,
            setNum: setNum,
            exPos: exPos,
            setId: set.id,
          ));
        }
      }
    }

    if (steps.isEmpty) {
      return (
        setPosition: 0,
        setNumber: 1,
        exercisePosition: 0,
        setStartedAt: fallbackStartedAt,
        isPendingCompletion: false,
      );
    }

    final Map<(int, int), WorkoutSetRecordDto> roundRecords = {};
    final Set<(int, int, int)> loggedExerciseKeys = {};
    for (final setRecord in workoutRecord.setRecords ?? const []) {
      roundRecords[(setRecord.workoutSetId, setRecord.setNumber)] = setRecord;
      for (final exRecord in setRecord.setExerciseRecords ?? const []) {
        loggedExerciseKeys.add((
          setRecord.workoutSetId,
          setRecord.setNumber,
          exRecord.workoutSetExerciseId,
        ));
      }
    }

    int lastLoggedStepIndex = -1;
    int checkpointStepIndex = -1;
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      final exercise = sets[step.setPos].exercises![step.exPos];
      if (loggedExerciseKeys.contains((step.setId, step.setNum, exercise.id))) {
        lastLoggedStepIndex = i;
      }
      if (step.setPos == workoutRecord.currentSetPosition &&
          step.setNum == workoutRecord.currentSetNumber &&
          step.exPos == workoutRecord.currentExercisePosition) {
        checkpointStepIndex = i;
      }
    }

    final isPendingCompletion =
        lastLoggedStepIndex >= steps.length - 1 ||
        workoutRecord.currentSetPosition >= sets.length;
    final nextFromLogsIndex = lastLoggedStepIndex + 1;
    final targetIndex = isPendingCompletion
        ? steps.length - 1
        : (checkpointStepIndex > nextFromLogsIndex
              ? checkpointStepIndex
              : nextFromLogsIndex);
    final target = steps[targetIndex];
    final existingSet = roundRecords[(target.setId, target.setNum)];
    return (
      setPosition: target.setPos,
      setNumber: target.setNum,
      exercisePosition: target.exPos,
      setStartedAt: existingSet?.startedAt ?? fallbackStartedAt,
      isPendingCompletion: isPendingCompletion,
    );
  }

  Future<void> startWorkoutSet(int position) async {
    emit(state.copyWith(currentSetPosition: position));
  }

  void selectExerciseOption(int exerciseId) {
    if (state.isLoading || !state.canChangeCurrentExercise) return;
    final currentSet = state.currentSet;
    final currentExercise = state.currentExercise;
    if (currentSet == null || currentExercise == null) return;

    final isAllowed =
        exerciseId == currentExercise.exerciseId ||
        (currentExercise.options?.any((opt) => opt.exerciseId == exerciseId) ??
            false);
    if (!isAllowed) return;
    if (state.currentSelectedExerciseId == exerciseId) return;

    final updated = Map<int, int>.from(state.selectedExerciseIds);
    final targets = currentSet.setType.sharesSingleExercise
        ? (currentSet.exercises ?? [currentExercise])
        : [currentExercise];
    for (final slot in targets) {
      if (exerciseId == slot.exerciseId) {
        updated.remove(slot.id);
      } else {
        updated[slot.id] = exerciseId;
      }
    }

    emit(state.copyWith(selectedExerciseIds: Map.unmodifiable(updated)));
  }

  Future<bool> logExerciseSet({
    required int position,
    required int reps,
    required int weight,
    required int setNumber,
    required WorkoutSetExerciseDifficulty difficulty,
    int? restSecs,
  }) async {
    if (state.isLoading) return false;
    final currentSet = state.currentSet;
    final currentExercise = state.currentExercise;

    if (currentSet == null || currentExercise == null) {
      _logger.warning("No current set or exercise found");
      return false;
    }

    if ((currentSet.maxSets ?? currentSet.minSets) < setNumber) {
      _logger.warning("Set number $setNumber exceeds the number of sets");
      return false;
    }

    emit(state.copyWith(isLoading: true, isCompleted: false));
    final setRecordResult = await _workoutRecordService.upsertWorkoutSetRecord(
      WorkoutSetRecordInput(
        workoutSetId: currentSet.id,
        workoutRecordId: state.workoutRecord!.id,
        setNumber: setNumber,
        startedAt: state.currentSetStartedAt,
        totalRestSecs: Nullable(restSecs),
        completedAt: Nullable(DateTime.now()),
      ),
    );
    if (isClosed) return false;

    if (setRecordResult.isErr()) {
      final error = setRecordResult.error;
      _logger.warning("Failed to create set record");
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return false;
    }

    final setRecord = setRecordResult.value;
    final selectedExerciseId =
        state.currentSelectedExerciseId ?? currentExercise.exerciseId;

    final exerciseRecordResult = await _workoutRecordService
        .upsertWorkoutSetExerciseRecord(
          WorkoutSetExerciseRecordInput(
            workoutSetExerciseId: currentExercise.id,
            workoutRecordId: state.workoutRecord!.id,
            workoutSetRecordId: setRecord.id,
            exerciseId: selectedExerciseId,
            position: position,
            reps: reps,
            weight: weight,
            difficulty: difficulty,
          ),
        );
    if (isClosed) return false;

    if (exerciseRecordResult.isErr()) {
      final error = exerciseRecordResult.error;
      _logger.warning("Failed to create exercise record");
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return false;
    }

    // Refresh workout record to get updated sets
    final updatedRecordResult = await _workoutRecordService.getWorkoutRecord(
      state.workoutRecord!.id,
      isCardio: false,
    );
    if (isClosed) return false;
    if (updatedRecordResult.isErr()) {
      final error = updatedRecordResult.error;
      _logger.warning("Failed to refresh workout record");
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return false;
    }

    emit(
      state.copyWith(
        workoutRecord: Nullable(updatedRecordResult.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
    return true;
  }

  Future<void> logCardioExerciseSet({
    required int position,
    required CardioBaseMode mode,
    required int quantity,
    required int durationSecs,
    required int roundNumber,
    required int rpe,
    int exerciseRestSecs = 0,
    int? roundRestSecs,
    bool markRoundCompleted = false,
  }) async {
    if (state.isLoading) return;
    final currentCardioSet = state.currentCardioSet;
    final currentCardioExercise = state.currentCardioExercise;
    final workoutRecord = state.workoutRecord;

    if (currentCardioSet == null ||
        currentCardioExercise == null ||
        workoutRecord == null) {
      _logger.warning("No current cardio set, exercise, or record found");
      return;
    }

    if (roundNumber < 1 || roundNumber > currentCardioSet.rounds) {
      _logger.warning(
        "Round number $roundNumber exceeds rounds ${currentCardioSet.rounds}",
      );
      return;
    }

    emit(state.copyWith(isLoading: true, isCompleted: false));
    final logResult = await _workoutRecordService.logWorkoutCardioExercise(
      WorkoutCardioExerciseLogInput(
        workoutRecordId: workoutRecord.id,
        workoutCardioSetId: currentCardioSet.id,
        workoutCardioSetExerciseId: currentCardioExercise.id,
        exerciseId: currentCardioExercise.exerciseId,
        roundNumber: roundNumber,
        position: position,
        mode: mode,
        quantity: quantity,
        durationSecs: durationSecs,
        rpe: rpe,
        exerciseRestSecs: exerciseRestSecs,
        roundRestSecs: roundRestSecs,
        startedAt: state.currentSetStartedAt,
        completedAt: markRoundCompleted ? DateTime.now() : null,
      ),
    );
    if (isClosed) return;

    if (logResult.isErr()) {
      final error = logResult.error;
      _logger.warning("Failed to log cardio exercise");
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    final updatedRecordResult = await _workoutRecordService.getWorkoutRecord(
      workoutRecord.id,
      isCardio: true,
    );
    if (isClosed) return;
    if (updatedRecordResult.isErr()) {
      final error = updatedRecordResult.error;
      _logger.warning("Failed to refresh workout record");
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        workoutRecord: Nullable(updatedRecordResult.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> updateSetRestSecs({
    required int setPosition,
    required int setNumber,
    required int restSecs,
  }) async {
    final workoutRecord = state.workoutRecord;
    final sets = state.workout?.sets;
    if (state.isLoading ||
        workoutRecord == null ||
        sets == null ||
        setPosition < 0 ||
        setPosition >= sets.length) {
      return;
    }
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));
    final result = await _workoutRecordService.updateWorkoutSetRestSecs(
      workoutRecordId: workoutRecord.id,
      workoutSetId: sets[setPosition].id,
      setNumber: setNumber,
      restSecs: restSecs,
    );
    if (isClosed) return;
    if (result.isErr()) {
      final error = result.error;
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }
    final refreshed = await _workoutRecordService.getWorkoutRecord(
      workoutRecord.id,
      isCardio: false,
    );
    if (isClosed) return;
    if (refreshed.isErr()) {
      final error = refreshed.error;
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        workoutRecord: Nullable(refreshed.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  Future<void> updateCardioSetRestSecs({
    required int setPosition,
    required int roundNumber,
    required int exercisePosition,
    required bool isRoundRest,
    required int restSecs,
  }) async {
    final workoutRecord = state.workoutRecord;
    final cardioSets = state.workout?.cardioSets;
    if (state.isLoading ||
        workoutRecord == null ||
        cardioSets == null ||
        setPosition < 0 ||
        setPosition >= cardioSets.length) {
      return;
    }
    emit(state.copyWith(isLoading: true, error: const Nullable(null)));
    final exercises = cardioSets[setPosition].exercises;
    final resolvedExercisePosition =
        (exercises != null &&
            exercisePosition >= 0 &&
            exercisePosition < exercises.length)
        ? exercises[exercisePosition].position
        : exercisePosition + 1;
    final result = await _workoutRecordService.updateCardioSetRestSecs(
      workoutRecordId: workoutRecord.id,
      workoutCardioSetId: cardioSets[setPosition].id,
      roundNumber: roundNumber,
      exercisePosition: resolvedExercisePosition,
      isRoundRest: isRoundRest,
      restSecs: restSecs,
    );
    if (isClosed) return;
    if (result.isErr()) {
      final error = result.error;
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }
    final refreshed = await _workoutRecordService.getWorkoutRecord(
      workoutRecord.id,
      isCardio: true,
    );
    if (isClosed) return;
    if (refreshed.isErr()) {
      final error = refreshed.error;
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        workoutRecord: Nullable(refreshed.value),
        isLoading: false,
        error: const Nullable(null),
      ),
    );
  }

  void startRest({int? recommendedSecs, bool isRoundRest = true}) {
    emit(
      state.copyWith(
        isResting: true,
        pendingRestSecs: Nullable(recommendedSecs),
        isRoundRest: isRoundRest,
      ),
    );
  }

  void stopRest() {
    emit(
      state.copyWith(
        isResting: false,
        pendingRestSecs: const Nullable(null),
        isRoundRest: true,
      ),
    );
  }

  void nextExercise() {
    if (state.isLoading || state.workout == null) return;

    final nextSetStartedAt = DateTime.now();
    int nextSetIndex = state.currentSetPosition;
    int nextExerciseIndex = state.currentExercisePosition + 1;
    int nextSetNumber = state.currentSetNumber;

    if (state.isCardio) {
      final currentCardioSet = state.currentCardioSet;
      if (currentCardioSet != null && currentCardioSet.exercises != null) {
        if (nextExerciseIndex >= currentCardioSet.exercises!.length) {
          if (nextSetNumber < currentCardioSet.rounds) {
            nextSetNumber++;
            nextExerciseIndex = 0;
          } else {
            nextSetIndex++;
            nextExerciseIndex = 0;
            nextSetNumber = 1;
          }
        }
      } else {
        nextSetIndex++;
        nextExerciseIndex = 0;
        nextSetNumber = 1;
      }

      final isWorkoutCompleted =
          nextSetIndex >= (state.workout?.cardioSets?.length ?? 0);
      if (isWorkoutCompleted) {
        emit(
          state.copyWith(
            isResting: false,
            pendingRestSecs: const Nullable(null),
            isRoundRest: true,
            isPendingCompletion: true,
            error: const Nullable(null),
          ),
        );
        completeWorkout();
        return;
      }

      final isNewRound =
          nextSetIndex != state.currentSetPosition ||
          nextSetNumber != state.currentSetNumber;

      emit(
        state.copyWith(
          isResting: false,
          pendingRestSecs: const Nullable(null),
          isRoundRest: true,
          isPendingCompletion: false,
          currentSetPosition: nextSetIndex,
          currentExercisePosition: nextExerciseIndex,
          currentSetNumber: nextSetNumber,
          currentSetStartedAt: isNewRound
              ? nextSetStartedAt
              : state.currentSetStartedAt,
          error: const Nullable(null),
        ),
      );
      return;
    }

    final currentSet = state.currentSet;

    if (currentSet != null && currentSet.exercises != null) {
      if (nextExerciseIndex >= currentSet.exercises!.length) {
        bool moveToNextSetBlock = false;

        if (currentSet.maxSets != null) {
          if (nextSetNumber < currentSet.maxSets!) {
            nextSetNumber++;
            nextExerciseIndex = 0;
          } else {
            moveToNextSetBlock = true;
          }
        } else {
          if (nextSetNumber < currentSet.minSets) {
            nextSetNumber++;
            nextExerciseIndex = 0;
          } else {
            moveToNextSetBlock = true;
          }
        }

        if (moveToNextSetBlock) {
          nextSetIndex++;
          nextExerciseIndex = 0;
          nextSetNumber = 1;
        }
      }
    } else {
      nextSetIndex++;
      nextExerciseIndex = 0;
      nextSetNumber = 1;
    }

    final isWorkoutCompleted =
        nextSetIndex >= (state.workout?.sets?.length ?? 0);
    if (isWorkoutCompleted) {
      emit(
        state.copyWith(
          isResting: false,
          pendingRestSecs: const Nullable(null),
          isRoundRest: true,
          isPendingCompletion: true,
          error: const Nullable(null),
        ),
      );
      completeWorkout();
      return;
    }

    emit(
      state.copyWith(
        isResting: false,
        pendingRestSecs: const Nullable(null),
        isRoundRest: true,
        isPendingCompletion: false,
        currentSetPosition: nextSetIndex,
        currentExercisePosition: nextExerciseIndex,
        currentSetNumber: nextSetNumber,
        currentSetStartedAt: nextSetStartedAt,
        error: const Nullable(null),
      ),
    );
  }

  void previousExercise() {
    if (state.isLoading || state.workout == null) return;

    int prevSetIndex = state.currentSetPosition;
    int prevExerciseIndex = state.currentExercisePosition - 1;
    int prevSetNumber = state.currentSetNumber;

    if (state.isCardio) {
      final cardioSets = state.workout!.cardioSets;
      if (cardioSets == null || cardioSets.isEmpty) return;

      if (prevExerciseIndex < 0) {
        prevSetNumber--;
        if (prevSetNumber > 0) {
          final currentSet = cardioSets[prevSetIndex];
          prevExerciseIndex = (currentSet.exercises?.length ?? 1) - 1;
        } else {
          prevSetIndex--;
          if (prevSetIndex >= 0) {
            final prevSet = cardioSets[prevSetIndex];
            prevSetNumber = prevSet.rounds;
            prevExerciseIndex = (prevSet.exercises?.length ?? 1) - 1;
          } else {
            prevSetIndex = 0;
            prevExerciseIndex = 0;
            prevSetNumber = 1;
          }
        }
      }

      emit(
        state.copyWith(
          isResting: false,
          pendingRestSecs: const Nullable(null),
          isRoundRest: true,
          isPendingCompletion: false,
          currentSetPosition: prevSetIndex,
          currentExercisePosition: prevExerciseIndex,
          currentSetNumber: prevSetNumber,
        ),
      );
      return;
    }

    if (state.workout!.sets == null) return;

    if (prevExerciseIndex < 0) {
      prevSetNumber--;
      if (prevSetNumber > 0) {
        final currentSet = state.workout!.sets![prevSetIndex];
        prevExerciseIndex = (currentSet.exercises?.length ?? 1) - 1;
      } else {
        prevSetIndex--;
        if (prevSetIndex >= 0) {
          final prevSet = state.workout!.sets![prevSetIndex];
          prevSetNumber = prevSet.maxSets ?? prevSet.minSets;
          prevExerciseIndex = (prevSet.exercises?.length ?? 1) - 1;
        } else {
          prevSetIndex = 0;
          prevExerciseIndex = 0;
          prevSetNumber = 1;
        }
      }
    }

    emit(
      state.copyWith(
        isResting: false,
        pendingRestSecs: const Nullable(null),
        isRoundRest: true,
        isPendingCompletion: false,
        currentSetPosition: prevSetIndex,
        currentExercisePosition: prevExerciseIndex,
        currentSetNumber: prevSetNumber,
      ),
    );
  }

  Future<void> skipToNextSet() async {
    if (state.isLoading) return;

    final nextSetIndex = state.currentSetPosition + 1;
    final totalBlocks = state.isCardio
        ? (state.workout?.cardioSets?.length ?? 0)
        : (state.workout?.sets?.length ?? 0);

    final isWorkoutCompleted = nextSetIndex >= totalBlocks;
    final targetSetPosition = isWorkoutCompleted ? totalBlocks : nextSetIndex;
    final workoutRecord = state.workoutRecord;

    if (workoutRecord != null) {
      emit(state.copyWith(isLoading: true, error: const Nullable(null)));
      final cursorResult = await _workoutRecordService
          .updateWorkoutRecordCursor(
            workoutRecord.id,
            currentSetPosition: targetSetPosition,
            currentSetNumber: 1,
            currentExercisePosition: 0,
          );
      if (isClosed || state.workoutRecord?.id != workoutRecord.id) {
        return;
      }
      if (cursorResult.isErr()) {
        final error = cursorResult.error;
        _logger.warning(
          'Failed to save skip checkpoint for workout record ${workoutRecord.id}: ${error.description}',
        );
        emit(
          state.copyWith(
            isLoading: false,
            error: Nullable(
              ErrorState(type: error.type.name, description: error.description),
            ),
          ),
        );
        return;
      }
    }

    final updatedRecord = workoutRecord != null
        ? state.workoutRecord?.copyWith(
            currentSetPosition: targetSetPosition,
            currentSetNumber: 1,
            currentExercisePosition: 0,
          )
        : null;

    if (isWorkoutCompleted) {
      emit(
        state.copyWith(
          isLoading: false,
          workoutRecord: updatedRecord != null ? Nullable(updatedRecord) : null,
          isResting: false,
          pendingRestSecs: const Nullable(null),
          isRoundRest: true,
          isPendingCompletion: true,
          error: const Nullable(null),
        ),
      );
      if (!isClosed) {
        await completeWorkout();
      }
      return;
    }

    emit(
      state.copyWith(
        isLoading: false,
        workoutRecord: updatedRecord != null ? Nullable(updatedRecord) : null,
        isResting: false,
        pendingRestSecs: const Nullable(null),
        isRoundRest: true,
        isPendingCompletion: false,
        currentSetPosition: nextSetIndex,
        currentExercisePosition: 0,
        currentSetNumber: 1,
        currentSetStartedAt: DateTime.now(),
        error: const Nullable(null),
      ),
    );
  }

  Future<void> cancelWorkout() async {
    if (state.workoutRecord != null) {
      if (state.workoutPlanRecordId != null) {
        await _workoutPlanRecordService.removeWorkoutPlanWorkoutRecord(
          workoutPlanRecordId: state.workoutPlanRecordId!,
          workoutRecordId: state.workoutRecord!.id,
        );
      }
      await _workoutRecordService.deleteWorkoutRecord(state.workoutRecord!.id);
    }
    if (isClosed) return;
    emit(ActiveWorkoutState.initial());
  }

  Future<void> completeWorkout() async {
    if (state.workoutRecord == null || state.isLoading) return;

    emit(state.copyWith(isLoading: true, isCompleted: false));
    final result = await _workoutRecordService.updateWorkoutRecord(
      state.workoutRecord!.id,
      WorkoutRecordInput(
        workoutId: state.workoutRecord!.workoutId,
        startedAt: state.workoutRecord!.startedAt,
        completedAt: Nullable(DateTime.now()),
      ),
    );
    if (isClosed) return;

    if (result.isOk()) {
      final planRecordId = state.workoutPlanRecordId;
      final week = state.week;
      final day = state.day;
      final position = state.workoutPosition;

      if (planRecordId != null &&
          week != null &&
          day != null &&
          position != null) {
        final planRecordService = _workoutPlanRecordService;
        final planResult = await planRecordService
            .upsertWorkoutPlanWorkoutRecord(
              WorkoutPlanWorkoutRecordInput(
                workoutPlanRecordId: planRecordId,
                workoutRecordId: state.workoutRecord!.id,
                week: week,
                weekDay: day,
                workoutPosition: position,
                status: ProgressStatus.completed,
              ),
            );
        if (isClosed) return;
        if (planResult.isErr()) {
          emit(
            state.copyWith(
              isLoading: false,
              error: Nullable(
                ErrorState(
                  type: planResult.error.type.name,
                  description:
                      'Workout saved, but plan progress could not be updated',
                ),
              ),
            ),
          );
          return;
        }
      }

      emit(
        state.copyWith(
          workoutRecord: Nullable(result.value),
          isPendingCompletion: false,
          isCompleted: true,
          isLoading: false,
          isResting: false,
          pendingRestSecs: const Nullable(null),
          isRoundRest: true,
          error: const Nullable(null),
        ),
      );
    } else {
      final error = result.error;
      emit(
        state.copyWith(
          isLoading: false,
          error: Nullable(
            ErrorState(type: error.type.name, description: error.description),
          ),
        ),
      );
    }
  }
}
