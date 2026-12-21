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
import '../../../../data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_cardio_set_exercise_record_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_record_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../utils/nullable.dart';
import '../../../core/view_models/states/common_state.dart';

class ActiveWorkoutState extends Equatable {
  final WorkoutDto? workout;
  final WorkoutRecordDto? workoutRecord;
  final DateTime currentSetStartedAt;
  final int currentSetPosition;
  final int currentSetNumber;
  final int currentExercisePosition;
  final bool isResting;
  final int? pendingRestSecs;
  final bool isRoundRest;
  final bool isLoading;
  final bool isPendingCompletion;
  final bool isCompleted;
  final ErrorState? error;
  final int? workoutPlanRecordId;
  final int? week;
  final int? day;
  final int? workoutPosition;

  /// Maps `workoutSetExercise.id` -> selected `exerciseId` for this session.
  final Map<int, int> selectedExerciseIds;

  const ActiveWorkoutState({
    this.workout,
    this.workoutRecord,
    required this.currentSetPosition,
    required this.currentSetNumber,
    required this.currentExercisePosition,
    required this.isResting,
    this.pendingRestSecs,
    this.isRoundRest = true,
    required this.currentSetStartedAt,
    required this.isLoading,
    this.isPendingCompletion = false,
    required this.isCompleted,
    this.error,
    this.workoutPlanRecordId,
    this.week,
    this.day,
    this.workoutPosition,
    this.selectedExerciseIds = const {},
  });

  bool get isCardio => workout?.isCardio ?? false;

  DateTime? get sessionStartedAt => workoutRecord?.startedAt;

  ExerciseWeightProgress get currentExerciseWeightProgress =>
      currentSelectedExercise
          ?.getDetails<StrengthExerciseDetails>()
          ?.weightProgress ??
      ExerciseWeightProgress.positive;

  List<({int setNumber, int weightGrams, int reps, bool? hitTarget})>
  get loggedSetsForCurrentExercise {
    if (isCardio) return const [];
    final set = currentSet;
    final exercise = currentExercise;
    final selectedExerciseId = currentSelectedExerciseId;
    final records = workoutRecord?.setRecords;
    if (set == null ||
        exercise == null ||
        selectedExerciseId == null ||
        records == null ||
        currentSetNumber <= 1) {
      return const [];
    }

    final weightProgress = currentExerciseWeightProgress;
    final items =
        <({int setNumber, int weightGrams, int reps, bool? hitTarget})>[];
    for (final setRecord in records) {
      if (setRecord.workoutSetId != set.id ||
          setRecord.setNumber >= currentSetNumber) {
        continue;
      }
      for (final record in setRecord.setExerciseRecords ?? const []) {
        if (record.workoutSetExerciseId != exercise.id) continue;
        final resolvedTarget = exercise.resolveTarget(
          exerciseId: record.exerciseId,
          setNumber: setRecord.setNumber,
        );
        final bool? hitTarget = resolvedTarget == null
            ? null
            : _didHitStrengthTarget(
                target: resolvedTarget,
                weightGrams: record.weightGrams,
                reps: record.reps,
                weightProgress: weightProgress,
              );
        items.add((
          setNumber: setRecord.setNumber,
          weightGrams: record.weightGrams,
          reps: record.reps,
          hitTarget: hitTarget,
        ));
        break;
      }
    }
    items.sort((a, b) => a.setNumber.compareTo(b.setNumber));
    return items;
  }

  static bool _didHitStrengthTarget({
    required ResolvedWorkoutSetExerciseTarget target,
    required int weightGrams,
    required int reps,
    required ExerciseWeightProgress weightProgress,
  }) {
    final targetWeight = target.targetWeight;
    final targetReps = target.targetReps;
    final meetsWeight = switch (weightProgress) {
      ExerciseWeightProgress.negative =>
        targetWeight == null || weightGrams <= targetWeight,
      ExerciseWeightProgress.positive =>
        targetWeight == null || weightGrams >= targetWeight,
    };
    return meetsWeight && reps >= targetReps;
  }

  String? get nextStepSummary {
    if (isCompleted || isPendingCompletion) return null;
    if (isCardio) {
      final blocks = workout?.cardioSets;
      final block = currentCardioSet;
      if (blocks == null || block == null) return null;
      final exercises = block.exercises ?? const [];
      if (currentExercisePosition + 1 < exercises.length) {
        final nextEx = exercises[currentExercisePosition + 1].exercise?.name;
        return nextEx != null
            ? 'Round $currentSetNumber · $nextEx'
            : 'Round $currentSetNumber';
      }
      if (currentSetNumber < block.rounds) {
        final firstEx = exercises.firstOrNull?.exercise?.name;
        final nextRound = currentSetNumber + 1;
        return firstEx != null
            ? 'Round $nextRound · $firstEx'
            : 'Round $nextRound';
      }
      if (currentSetPosition + 1 < blocks.length) {
        final nextBlock = blocks[currentSetPosition + 1];
        final firstEx = nextBlock.exercises?.firstOrNull?.exercise?.name;
        return firstEx != null
            ? 'Block ${currentSetPosition + 2} · $firstEx'
            : null;
      }
      return null;
    }

    final sets = workout?.sets;
    final set = currentSet;
    if (sets == null || set == null) return null;
    final exercises = set.exercises ?? const [];
    if (currentExercisePosition + 1 < exercises.length) {
      final nextEx = _selectedExerciseFor(
        set,
        exercises[currentExercisePosition + 1],
      )?.name;
      return nextEx != null ? 'Set $currentSetNumber · $nextEx' : null;
    }
    final maxSetCount = set.maxSets ?? set.minSets;
    if (currentSetNumber < maxSetCount) {
      final firstEx =
          (exercises.firstOrNull != null
              ? _selectedExerciseFor(set, exercises.first)?.name
              : null) ??
          currentSelectedExercise?.name;
      final nextSetNum = currentSetNumber + 1;
      return firstEx != null ? 'Set $nextSetNum · $firstEx' : 'Set $nextSetNum';
    }
    if (currentSetPosition + 1 < sets.length) {
      final nextGroup = sets[currentSetPosition + 1];
      final firstSlot = nextGroup.exercises?.firstOrNull;
      final firstEx = firstSlot != null
          ? _selectedExerciseFor(nextGroup, firstSlot)?.name
          : null;
      return firstEx != null ? 'Set 1 · $firstEx' : null;
    }
    return null;
  }

  WorkoutSetDto? get currentSet {
    if (workout == null || workout!.sets == null) return null;
    if (currentSetPosition < 0 || currentSetPosition >= workout!.sets!.length) {
      return null;
    }
    return workout!.sets![currentSetPosition];
  }

  WorkoutSetExerciseDto? get currentExercise {
    final set = currentSet;
    if (set == null || set.exercises == null) return null;
    if (currentExercisePosition < 0 ||
        currentExercisePosition >= set.exercises!.length) {
      return null;
    }
    return set.exercises![currentExercisePosition];
  }

  bool _isAllowedOptionForSet(
    WorkoutSetDto set,
    WorkoutSetExerciseDto exercise,
    int exerciseId,
  ) {
    if (exerciseId == exercise.exerciseId) return true;
    if (exercise.options?.any((opt) => opt.exerciseId == exerciseId) ?? false) {
      return true;
    }
    if (!set.setType.sharesSingleExercise) return false;
    for (final slot in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
      if (slot.id == exercise.id) continue;
      if (slot.options?.any((opt) => opt.exerciseId == exerciseId) ?? false) {
        return true;
      }
    }
    return false;
  }

  int _selectedExerciseIdFor(
    WorkoutSetDto set,
    WorkoutSetExerciseDto exercise,
  ) {
    int? selectedId = selectedExerciseIds[exercise.id];
    if (selectedId == null && set.setType.sharesSingleExercise) {
      for (final slot in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
        final siblingSelected = selectedExerciseIds[slot.id];
        if (siblingSelected != null) {
          selectedId = siblingSelected;
          break;
        }
      }
    }
    if (selectedId == null || selectedId == exercise.exerciseId) {
      return exercise.exerciseId;
    }
    return _isAllowedOptionForSet(set, exercise, selectedId)
        ? selectedId
        : exercise.exerciseId;
  }

  ExerciseDto? _selectedExerciseFor(
    WorkoutSetDto set,
    WorkoutSetExerciseDto exercise,
  ) {
    final selectedId = _selectedExerciseIdFor(set, exercise);
    if (selectedId == exercise.exerciseId) {
      return exercise.exercise;
    }
    for (final option in exercise.options ?? const []) {
      if (option.exerciseId == selectedId && option.exercise != null) {
        return option.exercise;
      }
    }
    if (set.setType.sharesSingleExercise) {
      for (final slot in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
        if (slot.id == exercise.id) continue;
        for (final option in slot.options ?? const []) {
          if (option.exerciseId == selectedId && option.exercise != null) {
            return option.exercise;
          }
        }
      }
    }
    return exercise.exercise;
  }

  int? get currentSelectedExerciseId {
    final set = currentSet;
    final exercise = currentExercise;
    if (set == null || exercise == null) return null;
    return _selectedExerciseIdFor(set, exercise);
  }

  ExerciseDto? get currentSelectedExercise {
    final set = currentSet;
    final exercise = currentExercise;
    if (set == null || exercise == null) return null;
    return _selectedExerciseFor(set, exercise);
  }

  bool get canChangeCurrentExercise {
    if (isCardio || isResting || isCompleted || isPendingCompletion) {
      return false;
    }
    if (currentSetNumber != 1) return false;
    final set = currentSet;
    final exercise = currentExercise;
    if (set == null || exercise == null) return false;
    if (set.setType.sharesSingleExercise && currentExercisePosition > 0) {
      return false;
    }
    final options = exercise.options;
    if (options == null || options.isEmpty) return false;
    return options.any((opt) => opt.exerciseId != exercise.exerciseId);
  }

  ResolvedWorkoutSetExerciseTarget? get currentTarget {
    if (isCardio) return null;
    return currentExercise?.resolveTarget(
      exerciseId: currentSelectedExerciseId,
      setNumber: currentSetNumber,
    );
  }

  bool get isCurrentTargetSetOverride => currentTarget?.isSetOverride ?? false;

  ({int weightGrams, int reps}) get initialLogValues {
    final (:record, :isExactCurrentSlot) =
        _resolvedLatestMatchingExerciseRecord;
    final target = currentTarget;
    if (target == null) {
      return (weightGrams: record?.weightGrams ?? 0, reps: record?.reps ?? 0);
    }
    final bool isUnloggedFirstSet =
        currentSetNumber == 1 && !isExactCurrentSlot;
    final bool preferTarget =
        record == null ||
        isUnloggedFirstSet ||
        (!isExactCurrentSlot && target.isSetOverride);
    if (preferTarget) {
      return (
        weightGrams: target.targetWeight ?? record?.weightGrams ?? 0,
        reps: target.targetReps,
      );
    }
    return (weightGrams: record.weightGrams, reps: record.reps);
  }

  WorkoutCardioSetDto? get currentCardioSet {
    if (workout == null || workout!.cardioSets == null) return null;
    if (currentSetPosition < 0 ||
        currentSetPosition >= workout!.cardioSets!.length) {
      return null;
    }
    return workout!.cardioSets![currentSetPosition];
  }

  WorkoutCardioSetExerciseDto? get currentCardioExercise {
    final cardioSet = currentCardioSet;
    if (cardioSet == null || cardioSet.exercises == null) return null;
    if (currentExercisePosition < 0 ||
        currentExercisePosition >= cardioSet.exercises!.length) {
      return null;
    }
    return cardioSet.exercises![currentExercisePosition];
  }

  /// The current entry when resuming, or the most recently logged occurrence
  /// of the selected exercise in this set group.
  WorkoutSetExerciseRecordDto? get latestMatchingExerciseRecord =>
      _resolvedLatestMatchingExerciseRecord.record;

  ({WorkoutSetExerciseRecordDto? record, bool isExactCurrentSlot})
  get _resolvedLatestMatchingExerciseRecord {
    final set = currentSet;
    final exercise = currentExercise;
    final selectedExerciseId = currentSelectedExerciseId;
    final records = workoutRecord?.setRecords;
    if (set == null ||
        exercise == null ||
        selectedExerciseId == null ||
        records == null) {
      return (record: null, isExactCurrentSlot: false);
    }

    WorkoutSetExerciseRecordDto? latestMatch;
    var latestSetNumber = -1;

    for (final setRecord in records) {
      if (setRecord.workoutSetId != set.id ||
          setRecord.setNumber > currentSetNumber) {
        continue;
      }

      final exerciseRecords = setRecord.setExerciseRecords;
      if (exerciseRecords == null || exerciseRecords.isEmpty) continue;

      // Prefer the exact current entry when returning to or resuming an
      // exercise, even if this set group contains the same exercise twice.
      if (setRecord.setNumber == currentSetNumber) {
        for (final record in exerciseRecords) {
          if (record.workoutSetExerciseId == exercise.id &&
              record.exerciseId == selectedExerciseId) {
            return (record: record, isExactCurrentSlot: true);
          }
        }
      }

      if (latestMatch != null && setRecord.setNumber <= latestSetNumber) {
        continue;
      }

      for (var i = exerciseRecords.length - 1; i >= 0; i--) {
        final record = exerciseRecords[i];
        if (record.exerciseId == selectedExerciseId) {
          latestMatch = record;
          latestSetNumber = setRecord.setNumber;
          break;
        }
      }
    }

    return (record: latestMatch, isExactCurrentSlot: false);
  }

  /// The current cardio entry when resuming, or the most recently logged
  /// occurrence of the same exercise in this cardio block.
  WorkoutCardioSetExerciseRecordDto? get latestMatchingCardioExerciseRecord {
    final cardioSet = currentCardioSet;
    final cardioExercise = currentCardioExercise;
    final records = workoutRecord?.cardioSetRecords;
    if (cardioSet == null || cardioExercise == null || records == null) {
      return null;
    }

    WorkoutCardioSetExerciseRecordDto? latestMatch;
    var latestRoundNumber = -1;

    for (final setRecord in records) {
      if (setRecord.workoutCardioSetId != cardioSet.id ||
          setRecord.roundNumber > currentSetNumber) {
        continue;
      }

      final exerciseRecords = setRecord.exerciseRecords;
      if (exerciseRecords == null || exerciseRecords.isEmpty) continue;

      if (setRecord.roundNumber == currentSetNumber) {
        for (final record in exerciseRecords) {
          if (record.workoutCardioSetExerciseId == cardioExercise.id &&
              record.mode == cardioExercise.mode) {
            return record;
          }
        }
      }

      if (latestMatch != null && setRecord.roundNumber <= latestRoundNumber) {
        continue;
      }

      for (var i = exerciseRecords.length - 1; i >= 0; i--) {
        final record = exerciseRecords[i];
        if (record.exerciseId == cardioExercise.exerciseId &&
            record.mode == cardioExercise.mode) {
          latestMatch = record;
          latestRoundNumber = setRecord.roundNumber;
          break;
        }
      }
    }

    return latestMatch;
  }

  int get totalSets {
    return workout?.totalSets ?? 0;
  }

  int get totalCurrentSet {
    if (isCardio) {
      final cardioSets = workout?.cardioSets;
      if (cardioSets == null || cardioSets.isEmpty) return currentSetNumber;
      final boundedPosition = currentSetPosition < 0
          ? 0
          : currentSetPosition > cardioSets.length
          ? cardioSets.length
          : currentSetPosition;
      var precedingRoundCount = 0;
      for (var i = 0; i < boundedPosition; i++) {
        precedingRoundCount += cardioSets[i].rounds;
      }
      return precedingRoundCount + currentSetNumber;
    }

    final sets = workout?.sets;
    if (sets == null || sets.isEmpty) return currentSetNumber;
    final boundedPosition = currentSetPosition < 0
        ? 0
        : currentSetPosition > sets.length
        ? sets.length
        : currentSetPosition;
    var precedingSetCount = 0;
    for (var i = 0; i < boundedPosition; i++) {
      final set = sets[i];
      precedingSetCount += set.maxSets ?? set.minSets;
    }
    return precedingSetCount + currentSetNumber;
  }

  double get progress {
    if (totalSets == 0) return 0.0;
    return (totalCurrentSet / totalSets).clamp(0.0, 1.0).toDouble();
  }

  factory ActiveWorkoutState.initial() {
    return ActiveWorkoutState(
      currentSetPosition: 0,
      currentExercisePosition: 0,
      currentSetNumber: 1,
      isResting: false,
      isRoundRest: true,
      isLoading: false,
      isPendingCompletion: false,
      isCompleted: false,
      currentSetStartedAt: DateTime.now(),
    );
  }

  ActiveWorkoutState copyWith({
    Nullable<WorkoutDto>? workout,
    Nullable<WorkoutRecordDto>? workoutRecord,
    int? currentSetPosition,
    int? currentExercisePosition,
    int? currentSetNumber,
    bool? isResting,
    Nullable<int>? pendingRestSecs,
    bool? isRoundRest,
    DateTime? currentSetStartedAt,
    bool? isLoading,
    bool? isPendingCompletion,
    bool? isCompleted,
    Nullable<ErrorState>? error,
    int? workoutPlanRecordId,
    int? week,
    int? day,
    int? workoutPosition,
    Map<int, int>? selectedExerciseIds,
  }) {
    return ActiveWorkoutState(
      workout: workout != null ? workout.value : this.workout,
      workoutRecord: workoutRecord != null
          ? workoutRecord.value
          : this.workoutRecord,
      currentSetPosition: currentSetPosition ?? this.currentSetPosition,
      currentExercisePosition:
          currentExercisePosition ?? this.currentExercisePosition,
      currentSetNumber: currentSetNumber ?? this.currentSetNumber,
      isResting: isResting ?? this.isResting,
      pendingRestSecs: pendingRestSecs != null
          ? pendingRestSecs.value
          : this.pendingRestSecs,
      isRoundRest: isRoundRest ?? this.isRoundRest,
      currentSetStartedAt: currentSetStartedAt ?? this.currentSetStartedAt,
      isLoading: isLoading ?? this.isLoading,
      isPendingCompletion: isPendingCompletion ?? this.isPendingCompletion,
      isCompleted: isCompleted ?? this.isCompleted,
      error: error != null ? error.value : this.error,
      workoutPlanRecordId: workoutPlanRecordId ?? this.workoutPlanRecordId,
      week: week ?? this.week,
      day: day ?? this.day,
      workoutPosition: workoutPosition ?? this.workoutPosition,
      selectedExerciseIds: selectedExerciseIds ?? this.selectedExerciseIds,
    );
  }

  @override
  List<Object?> get props => [
    workout,
    workoutRecord,
    currentSetPosition,
    currentExercisePosition,
    currentSetNumber,
    isResting,
    pendingRestSecs,
    isRoundRest,
    currentSetStartedAt,
    isLoading,
    isPendingCompletion,
    error,
    isCompleted,
    workoutPlanRecordId,
    week,
    day,
    workoutPosition,
    selectedExerciseIds,
  ];
}
