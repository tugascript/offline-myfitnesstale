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

import 'package:clock/clock.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/exercise_details.dart';
import '../../../data/utils/json_data.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../../core/view_models/editor_draft_cubit.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../workout_plans/view_models/workout_plan_record_cubit.dart';
import '../view_models/active_workout_cubit.dart';
import '../view_models/states/active_workout_state.dart';
import '../widgets/details/complete_modal.dart';
import '../widgets/details/editors/exercise_target_editor_data.dart';
import '../widgets/progress/active_bottom_action_bar.dart';
import '../widgets/progress/active_cardio_exercise_card.dart';
import '../widgets/progress/active_cardio_time_exercise.dart';
import '../widgets/progress/active_cardio_units_exercise.dart';
import '../widgets/progress/active_completed_workout.dart';
import '../widgets/progress/active_exercise_card.dart';
import '../widgets/progress/active_pending_completion_card.dart';
import '../widgets/progress/active_progress_bar.dart';
import '../widgets/progress/active_rest_timer.dart';
import '../widgets/progress/active_set_exercise_log.dart';
import '../widgets/progress/active_workout_draft.dart';
import '../widgets/progress/not_found_active_workout.dart';
import '../widgets/progress/workout_set_exercise_option_choice.dart';
import '../widgets/progress/workout_set_exercise_option_modal.dart';

enum _ActiveWorkoutMenuAction { finish, cancel }

class ActiveWorkoutScreen extends StatefulWidget {
  final int workoutId;
  final int? workoutPlanRecordId;
  final int? week;
  final int? day;
  final int? workoutPosition;

  const ActiveWorkoutScreen({
    super.key,
    required this.workoutId,
    this.workoutPlanRecordId,
    this.week,
    this.day,
    this.workoutPosition,
  });

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen>
    with WidgetsBindingObserver {
  static final Logger _logger = Logger('ActiveWorkoutScreen');
  final GlobalKey<ActiveSetExerciseLogState> _strengthLogKey = GlobalKey();
  final GlobalKey<ActiveRestTimerState> _restTimerKey = GlobalKey();
  final GlobalKey<ActiveCardioTimeExerciseState> _cardioTimeKey = GlobalKey();
  final GlobalKey<ActiveCardioUnitsExerciseState> _cardioUnitsKey = GlobalKey();

  int _loggedWeightGrams = 0;
  int _loggedReps = 0;
  WorkoutSetExerciseDifficultyType _loggedDifficultyType =
      WorkoutSetExerciseDifficultyType.rir;
  int _loggedDifficultyValue = 2;

  int _loggedCardioQuantity = 0;
  int _loggedCardioDurationSecs = 0;
  int _loggedCardioRpe = WorkoutSetExerciseDifficultyType.rpe.defaultValue;

  int? _restoredRecordId;
  int _draftRestoreRevision = 0;
  DateTime? _restStartedAt;
  bool _restCursorAlreadyAdvanced = false;
  int? _restOriginSetPosition;
  int? _restOriginSetNumber;
  int? _restOriginExercisePosition;
  int _restAdjustmentSecs = 0;
  int _draftWriteEpoch = 0;
  int _editGeneration = 0;
  String? _lastPersistedDraftJson;
  bool _isLeaving = false;
  bool _isAdvancingStep = false;

  int? _draftWeightGrams;
  int? _draftReps;
  WorkoutSetExerciseDifficultyType? _draftDifficultyType;
  int? _draftDifficultyValue;

  int? _draftCardioAccumulatedMs;
  int? _draftCardioRunningSinceMs;
  bool _draftCardioPaused = false;
  int? _draftCardioQuantity;
  int? _draftCardioRpe;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    context.read<ActiveWorkoutCubit>().startWorkout(
      widget.workoutId,
      workoutPlanRecordId: widget.workoutPlanRecordId,
      week: widget.week,
      day: widget.day,
      workoutPosition: widget.workoutPosition,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<ActiveWorkoutCubit>().state;
      if (!state.isLoading &&
          state.workoutRecord?.id != null &&
          _restoredRecordId != state.workoutRecord!.id) {
        unawaited(_restoreDraftIfNeeded(state));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (!mounted) return;
      final activeState = context.read<ActiveWorkoutCubit>().state;
      unawaited(_persistDraft(activeState));
    }
  }

  bool _isMissingStep(ActiveWorkoutState activeState) {
    if (activeState.isCardio) {
      return activeState.currentCardioSet == null ||
          activeState.currentCardioExercise == null ||
          activeState.currentCardioExercise?.exercise == null;
    }
    return activeState.currentExercise == null ||
        activeState.currentSelectedExercise == null ||
        activeState.currentSet == null;
  }

  bool _hasActiveSession(ActiveWorkoutState activeState) =>
      activeState.workoutRecord != null &&
      !activeState.isCompleted &&
      !activeState.isPendingCompletion &&
      !_isMissingStep(activeState);

  Future<void> _restoreDraftIfNeeded(ActiveWorkoutState activeState) async {
    if (activeState.isLoading) return;
    final recordId = activeState.workoutRecord?.id;
    if (recordId == null || _restoredRecordId == recordId) return;
    _restoredRecordId = recordId;
    if (activeState.isCompleted || activeState.isPendingCompletion) return;

    final startGeneration = _editGeneration;
    final expectedSetPosition = activeState.currentSetPosition;
    final expectedSetNumber = activeState.currentSetNumber;
    final expectedExercisePosition = activeState.currentExercisePosition;

    final readResult = await EditorDraftCubit.withContext(
      context,
      (cubit) => cubit.tryReadScope(activeWorkoutDraftScope(recordId)),
    );
    if (!readResult.ok) {
      if (mounted && _restoredRecordId == recordId) {
        _restoredRecordId = null;
      }
      return;
    }
    if (!mounted) return;
    final cubit = context.read<ActiveWorkoutCubit>();
    final liveState = cubit.state;
    if (_editGeneration != startGeneration ||
        liveState.isLoading ||
        liveState.isCompleted ||
        liveState.isPendingCompletion ||
        liveState.isResting ||
        liveState.workoutRecord?.id != recordId ||
        liveState.currentSetPosition != expectedSetPosition ||
        liveState.currentSetNumber != expectedSetNumber ||
        liveState.currentExercisePosition != expectedExercisePosition) {
      return;
    }

    final draft = ActiveWorkoutDraft.tryDecode(readResult.payload);
    if (draft == null) return;
    final matchesCursor = draft.matchesCursor(
      setPosition: liveState.currentSetPosition,
      setNumber: liveState.currentSetNumber,
      exercisePosition: liveState.currentExercisePosition,
    );
    if (draft.isResting) {
      if (!matchesCursor) {
        final originSetPos = draft.restOriginSetPosition ?? draft.setPosition;
        final originSetNum = draft.restOriginSetNumber ?? draft.setNumber;
        final originExPos =
            draft.restOriginExercisePosition ?? draft.exercisePosition;
        if (!_isImmediatePredecessorOfCursor(
          liveState,
          setPosition: originSetPos,
          setNumber: originSetNum,
          exercisePosition: originExPos,
        )) {
          return;
        }
      }
    } else if (!matchesCursor) {
      return;
    }

    if (!draft.isResting &&
        draft.selectedExerciseId != null &&
        liveState.canChangeCurrentExercise) {
      final currentEx = liveState.currentExercise;
      final allowed =
          currentEx != null &&
          (draft.selectedExerciseId == currentEx.exerciseId ||
              (currentEx.options?.any(
                    (o) => o.exerciseId == draft.selectedExerciseId,
                  ) ??
                  false));
      if (allowed) {
        cubit.selectExerciseOption(draft.selectedExerciseId!);
      }
    }

    setState(() {
      _draftRestoreRevision++;
      if (draft.isResting) {
        _restCursorAlreadyAdvanced = !matchesCursor;
        _restOriginSetPosition =
            draft.restOriginSetPosition ?? draft.setPosition;
        _restOriginSetNumber = draft.restOriginSetNumber ?? draft.setNumber;
        _restOriginExercisePosition =
            draft.restOriginExercisePosition ?? draft.exercisePosition;
        _restAdjustmentSecs = draft.restAdjustmentSecs ?? 0;
        _restStartedAt = draft.restStartedAtMs != null
            ? DateTime.fromMillisecondsSinceEpoch(draft.restStartedAtMs!)
            : clock.now();
        _loggedWeightGrams = draft.weightGrams ?? _loggedWeightGrams;
        _loggedReps = draft.reps ?? _loggedReps;
        _loggedDifficultyType = draft.difficultyType ?? _loggedDifficultyType;
        _loggedDifficultyValue =
            draft.difficultyValue ?? _loggedDifficultyValue;
        _loggedCardioQuantity = draft.cardioQuantity ?? _loggedCardioQuantity;
        _loggedCardioDurationSecs =
            draft.cardioDurationSecs ?? _loggedCardioDurationSecs;
        _loggedCardioRpe = draft.cardioRpe ?? _loggedCardioRpe;
      } else {
        _restAdjustmentSecs = 0;
        _draftWeightGrams = draft.weightGrams;
        _draftReps = draft.reps;
        _draftDifficultyType = draft.difficultyType;
        _draftDifficultyValue = draft.difficultyValue;
        _draftCardioAccumulatedMs = draft.cardioAccumulatedMs;
        _draftCardioRunningSinceMs = draft.cardioRunningSinceMs;
        _draftCardioPaused = draft.cardioPaused;
        _draftCardioQuantity = draft.cardioQuantity;
        _draftCardioRpe = draft.cardioRpe;
      }
    });

    if (draft.isResting && !cubit.state.isResting) {
      cubit.startRest(
        recommendedSecs: draft.pendingRestSecs,
        isRoundRest: draft.isRoundRest,
      );
    }
  }

  void _clearInMemoryDraft() {
    _restStartedAt = null;
    _restCursorAlreadyAdvanced = false;
    _restOriginSetPosition = null;
    _restOriginSetNumber = null;
    _restOriginExercisePosition = null;
    _restAdjustmentSecs = 0;
    _editGeneration++;
    _draftWriteEpoch++;
    _lastPersistedDraftJson = null;
    _draftWeightGrams = null;
    _draftReps = null;
    _draftDifficultyType = null;
    _draftDifficultyValue = null;
    _draftCardioAccumulatedMs = null;
    _draftCardioRunningSinceMs = null;
    _draftCardioPaused = false;
    _draftCardioQuantity = null;
    _draftCardioRpe = null;
  }

  bool _isImmediatePredecessorOfCursor(
    ActiveWorkoutState activeState, {
    required int setPosition,
    required int setNumber,
    required int exercisePosition,
  }) {
    var nextSetPos = setPosition;
    var nextSetNum = setNumber;
    var nextExPos = exercisePosition + 1;

    if (activeState.isCardio) {
      final sets = activeState.workout?.cardioSets;
      if (sets == null || setPosition < 0 || setPosition >= sets.length) {
        return false;
      }
      final originSet = sets[setPosition];
      final exCount = originSet.exercises?.length ?? 0;
      if (exCount == 0 || exercisePosition < 0 || exercisePosition >= exCount) {
        return false;
      }
      if (nextExPos >= exCount) {
        if (nextSetNum < originSet.rounds) {
          nextSetNum++;
          nextExPos = 0;
        } else {
          nextSetPos++;
          nextSetNum = 1;
          nextExPos = 0;
        }
      }
    } else {
      final sets = activeState.workout?.sets;
      if (sets == null || setPosition < 0 || setPosition >= sets.length) {
        return false;
      }
      final originSet = sets[setPosition];
      final exCount = originSet.exercises?.length ?? 0;
      if (exCount == 0 || exercisePosition < 0 || exercisePosition >= exCount) {
        return false;
      }
      if (nextExPos >= exCount) {
        final maxSets = originSet.maxSets ?? originSet.minSets;
        if (nextSetNum < maxSets) {
          nextSetNum++;
          nextExPos = 0;
        } else {
          nextSetPos++;
          nextSetNum = 1;
          nextExPos = 0;
        }
      }
    }

    return nextSetPos == activeState.currentSetPosition &&
        nextSetNum == activeState.currentSetNumber &&
        nextExPos == activeState.currentExercisePosition;
  }

  void _clearCardioDraftInputs() {
    _draftCardioAccumulatedMs = null;
    _draftCardioRunningSinceMs = null;
    _draftCardioPaused = false;
    _draftCardioQuantity = null;
    _draftCardioRpe = null;
  }

  void _clearStrengthDraftInputs() {
    _draftWeightGrams = null;
    _draftReps = null;
    _draftDifficultyType = null;
    _draftDifficultyValue = null;
  }

  Future<void> _clearPersistedDraft(int? recordId) async {
    _clearInMemoryDraft();
    if (recordId == null) return;
    final cleared = await EditorDraftCubit.withContext(
      context,
      (cubit) => cubit.writeScope(activeWorkoutDraftScope(recordId), null),
    );
    if (!cleared) {
      _logger.warning(
        'Failed to clear active workout draft for record $recordId',
      );
    }
  }

  ActiveWorkoutDraft _buildCurrentDraft(ActiveWorkoutState activeState) {
    final timeSnapshot = _cardioTimeKey.currentState?.draftSnapshot;
    final unitsSnapshot = _cardioUnitsKey.currentState?.draftSnapshot;
    final cardioAccumulatedMs =
        timeSnapshot?.accumulatedMs ??
        unitsSnapshot?.accumulatedMs ??
        _draftCardioAccumulatedMs;
    final cardioRunningSinceMs =
        timeSnapshot?.runningSinceMs ??
        unitsSnapshot?.runningSinceMs ??
        _draftCardioRunningSinceMs;
    final cardioPaused =
        timeSnapshot?.isPaused ?? unitsSnapshot?.isPaused ?? _draftCardioPaused;
    final cardioQuantity = unitsSnapshot?.quantity ?? _draftCardioQuantity;
    final cardioRpe =
        timeSnapshot?.rpe ?? unitsSnapshot?.rpe ?? _draftCardioRpe;

    final originSetPos = _restCursorAlreadyAdvanced
        ? (_restOriginSetPosition ?? activeState.currentSetPosition)
        : activeState.currentSetPosition;
    final originSetNum = _restCursorAlreadyAdvanced
        ? (_restOriginSetNumber ?? activeState.currentSetNumber)
        : activeState.currentSetNumber;
    final originExPos = _restCursorAlreadyAdvanced
        ? (_restOriginExercisePosition ?? activeState.currentExercisePosition)
        : activeState.currentExercisePosition;

    return ActiveWorkoutDraft(
      setPosition: originSetPos,
      setNumber: originSetNum,
      exercisePosition: originExPos,
      isResting: activeState.isResting,
      restStartedAtMs: activeState.isResting
          ? (_restStartedAt ?? clock.now()).millisecondsSinceEpoch
          : null,
      pendingRestSecs: activeState.pendingRestSecs,
      isRoundRest: activeState.isRoundRest,
      restOriginSetPosition: activeState.isResting ? originSetPos : null,
      restOriginSetNumber: activeState.isResting ? originSetNum : null,
      restOriginExercisePosition: activeState.isResting ? originExPos : null,
      restAdjustmentSecs: activeState.isResting ? _restAdjustmentSecs : null,
      selectedExerciseId: activeState.isCardio
          ? null
          : activeState.currentSelectedExerciseId,
      weightGrams: activeState.isResting
          ? _loggedWeightGrams
          : _draftWeightGrams,
      reps: activeState.isResting ? _loggedReps : _draftReps,
      difficultyType: activeState.isResting
          ? _loggedDifficultyType
          : _draftDifficultyType,
      difficultyValue: activeState.isResting
          ? _loggedDifficultyValue
          : _draftDifficultyValue,
      cardioAccumulatedMs: cardioAccumulatedMs,
      cardioRunningSinceMs: cardioRunningSinceMs,
      cardioPaused: cardioPaused,
      cardioQuantity: activeState.isResting
          ? _loggedCardioQuantity
          : cardioQuantity,
      cardioDurationSecs: activeState.isResting
          ? _loggedCardioDurationSecs
          : null,
      cardioRpe: activeState.isResting ? _loggedCardioRpe : cardioRpe,
    );
  }

  Future<bool> _persistDraft(ActiveWorkoutState activeState) async {
    final recordId = activeState.workoutRecord?.id;
    if (recordId == null || !_hasActiveSession(activeState)) return true;
    final draft = _buildCurrentDraft(activeState);
    final encoded = draft.encode();
    if (encoded == _lastPersistedDraftJson) return true;
    final writeEpoch = ++_draftWriteEpoch;
    final saved = await EditorDraftCubit.withContext(
      context,
      (cubit) => cubit.writeScope(activeWorkoutDraftScope(recordId), encoded),
    );
    if (saved && writeEpoch == _draftWriteEpoch) {
      _lastPersistedDraftJson = encoded;
    }
    return saved;
  }

  WorkoutSetDto? _restOriginStrengthSet(ActiveWorkoutState activeState) {
    if (!_restCursorAlreadyAdvanced) return activeState.currentSet;
    final sets = activeState.workout?.sets;
    final originPos = _restOriginSetPosition;
    if (sets != null &&
        originPos != null &&
        originPos >= 0 &&
        originPos < sets.length) {
      return sets[originPos];
    }
    return activeState.currentSet;
  }

  String? _restNextStepSummary(ActiveWorkoutState activeState) {
    if (!_restCursorAlreadyAdvanced) return activeState.nextStepSummary;
    if (activeState.isCardio) {
      final exName = activeState.currentCardioExercise?.exercise?.name;
      if (exName == null) return null;
      return '$exName · Round ${activeState.currentSetNumber}';
    }
    final exName = activeState.currentSelectedExercise?.name;
    if (exName == null) return null;
    return '$exName · Set ${activeState.currentSetNumber}';
  }

  void _leaveActiveWorkout() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(
        Routes.workoutDetail.name.replaceFirst(
          ':id',
          widget.workoutId.toString(),
        ),
      );
    }
  }

  Future<void> _handleBackPressed(ActiveWorkoutState activeState) async {
    if (_isLeaving) return;
    if (!_hasActiveSession(activeState)) {
      _leaveActiveWorkout();
      return;
    }
    _isLeaving = true;
    try {
      final shouldLeave = await showEditorChoiceModal<bool>(
        context,
        title: 'Leave workout?',
        message: 'Your logged sets and timer state are saved locally so you can resume anytime.',
        icon: Icons.pause_circle_outline,
        options: const [
          EditorChoiceOption(
            label: 'Leave & resume later',
            value: true,
            isPrimary: true,
          ),
          EditorChoiceOption(label: 'Stay', value: false),
        ],
      );
      if (shouldLeave == true && mounted) {
        final saved = await _persistDraft(
          context.read<ActiveWorkoutCubit>().state,
        );
        if (!mounted) return;
        if (!saved) {
          AppSnackBar.showError(context, 'Could not save workout draft.');
          return;
        }
        _leaveActiveWorkout();
      }
    } finally {
      _isLeaving = false;
    }
  }

  Future<void> _handleCancelWorkout(ActiveWorkoutState activeState) async {
    if (!mounted) return;
    final cubit = context.read<ActiveWorkoutCubit>();
    if (cubit.state.isLoading || cubit.state.workoutRecord == null) return;
    final recordId = activeState.workoutRecord?.id;
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Cancel Workout',
      content: 'Are you sure you want to cancel this workout? All progress will be lost.',
      cancelLabel: 'No',
      confirmLabel: 'Yes, Cancel',
      isDestructive: true,
      onConfirm: () {},
    );

    if (confirmed == true && mounted) {
      if (cubit.state.isLoading || cubit.state.workoutRecord == null) return;
      _editGeneration++;
      await _clearPersistedDraft(recordId);
      await cubit.cancelWorkout();
      if (!mounted) return;
      if (widget.workoutPlanRecordId != null) {
        await context
            .read<WorkoutPlanRecordCubit>()
            .getLatestActivePlanRecord();
        if (!mounted) return;
      }
      _leaveActiveWorkout();
    }
  }

  Future<void> _openExerciseOptionPicker({
    required WorkoutSetExerciseDto workoutSetExercise,
    required int selectedExerciseId,
  }) async {
    final choices = WorkoutSetExerciseOptionChoice.fromSetExercise(
      workoutSetExercise,
    );
    if (choices.length <= 1) return;

    final pickedExerciseId = await WorkoutSetExerciseOptionModal.show(
      context: context,
      choices: choices,
      selectedExerciseId: selectedExerciseId,
    );
    if (!mounted || pickedExerciseId == null) return;
    if (pickedExerciseId != selectedExerciseId) {
      _editGeneration++;
      setState(() {
        _draftWeightGrams = null;
        _draftReps = null;
        _draftDifficultyType = null;
        _draftDifficultyValue = null;
        _draftRestoreRevision++;
      });
    }
    context.read<ActiveWorkoutCubit>().selectExerciseOption(pickedExerciseId);
  }

  Future<void> _handleCompleteCardioExercise({
    required ActiveWorkoutState activeState,
    required WorkoutCardioSetDto currentCardioSet,
    required WorkoutCardioSetExerciseDto cardioExercise,
    required int quantity,
    required int durationSecs,
    required int rpe,
  }) async {
    final cubit = context.read<ActiveWorkoutCubit>();
    if (cubit.state.isLoading) return;
    _editGeneration++;

    final totalBlocks = activeState.workout?.cardioSets?.length ?? 0;
    final totalExercises = currentCardioSet.exercises?.length ?? 1;
    final isLastExerciseInRound =
        activeState.currentExercisePosition >= totalExercises - 1;
    final isLastRoundInBlock =
        activeState.currentSetNumber >= currentCardioSet.rounds;
    final isLastBlock = activeState.currentSetPosition >= totalBlocks - 1;
    final isFinalStepOfWorkout =
        isLastExerciseInRound && isLastRoundInBlock && isLastBlock;

    _loggedCardioQuantity = quantity;
    _loggedCardioDurationSecs = durationSecs;
    _loggedCardioRpe = rpe;

    await cubit.logCardioExerciseSet(
      position: cardioExercise.position,
      mode: cardioExercise.mode,
      quantity: quantity,
      durationSecs: durationSecs,
      roundNumber: activeState.currentSetNumber,
      rpe: rpe,
      markRoundCompleted: isLastExerciseInRound,
    );

    if (!mounted || cubit.state.error != null) return;

    if (isFinalStepOfWorkout) {
      await _clearPersistedDraft(cubit.state.workoutRecord?.id);
      cubit.nextExercise();
      return;
    }

    if (!isLastExerciseInRound) {
      if (currentCardioSet.setType == CardioSetType.interval &&
          cardioExercise.restSecs > 0) {
        _clearCardioDraftInputs();
        _restStartedAt = clock.now();
        _restCursorAlreadyAdvanced = false;
        _restOriginSetPosition = activeState.currentSetPosition;
        _restOriginSetNumber = activeState.currentSetNumber;
        _restOriginExercisePosition = activeState.currentExercisePosition;
        _restAdjustmentSecs = 0;
        cubit.startRest(
          recommendedSecs: cardioExercise.restSecs,
          isRoundRest: false,
        );
        unawaited(_persistDraft(cubit.state));
      } else {
        await _clearPersistedDraft(cubit.state.workoutRecord?.id);
        cubit.nextExercise();
      }
      return;
    }

    if (currentCardioSet.restSecs > 0) {
      _clearCardioDraftInputs();
      _restStartedAt = clock.now();
      _restCursorAlreadyAdvanced = false;
      _restOriginSetPosition = activeState.currentSetPosition;
      _restOriginSetNumber = activeState.currentSetNumber;
      _restOriginExercisePosition = activeState.currentExercisePosition;
      _restAdjustmentSecs = 0;
      cubit.startRest(
        recommendedSecs: currentCardioSet.restSecs,
        isRoundRest: true,
      );
      unawaited(_persistDraft(cubit.state));
    } else if (!isLastRoundInBlock &&
        currentCardioSet.setType == CardioSetType.interval &&
        cardioExercise.restSecs > 0) {
      _clearCardioDraftInputs();
      _restStartedAt = clock.now();
      _restCursorAlreadyAdvanced = false;
      _restOriginSetPosition = activeState.currentSetPosition;
      _restOriginSetNumber = activeState.currentSetNumber;
      _restOriginExercisePosition = activeState.currentExercisePosition;
      _restAdjustmentSecs = 0;
      cubit.startRest(
        recommendedSecs: cardioExercise.restSecs,
        isRoundRest: false,
      );
      unawaited(_persistDraft(cubit.state));
    } else {
      await _clearPersistedDraft(cubit.state.workoutRecord?.id);
      cubit.nextExercise();
    }
  }

  Widget? _buildBottomBar(
    ActiveWorkoutState activeState, {
    required bool isMissingStep,
    required bool isFinalCardioStep,
  }) {
    if (activeState.isCompleted ||
        isMissingStep ||
        activeState.workout == null) {
      return null;
    }
    final cubit = context.read<ActiveWorkoutCubit>();
    if (activeState.isPendingCompletion) {
      return ActiveBottomActionBar(
        primaryLabel: 'Finish Workout',
        primaryIcon: Icons.check,
        isLoading: activeState.isLoading,
        onPrimaryPressed: () => cubit.completeWorkout(),
      );
    }

    if (activeState.isResting) {
      final isCardio = activeState.isCardio;
      return ActiveBottomActionBar(
        primaryLabel: isCardio ? 'Next' : 'Next Set',
        primaryIcon: Icons.skip_next,
        isLoading: activeState.isLoading || _isAdvancingStep,
        onPrimaryPressed: () => _restTimerKey.currentState?.triggerNext(),
        secondaryLabel: isCardio && activeState.error != null
            ? 'Continue without saving rest'
            : null,
        secondaryIcon: Icons.skip_next,
        onSecondaryPressed: isCardio && activeState.error != null
            ? () async {
                if (_isAdvancingStep || cubit.state.isLoading) return;
                setState(() => _isAdvancingStep = true);
                try {
                  final alreadyAdvanced = _restCursorAlreadyAdvanced;
                  await _clearPersistedDraft(activeState.workoutRecord?.id);
                  if (!mounted) return;
                  if (alreadyAdvanced) {
                    cubit.stopRest();
                  } else {
                    cubit.nextExercise();
                  }
                } finally {
                  if (mounted) {
                    setState(() => _isAdvancingStep = false);
                  }
                }
              }
            : null,
      );
    }

    if (activeState.isCardio) {
      final mode = activeState.currentCardioExercise?.mode;
      return ActiveBottomActionBar(
        primaryLabel: isFinalCardioStep ? 'Finish Workout' : 'Complete & Next',
        primaryIcon: Icons.check,
        isLoading: activeState.isLoading || _isAdvancingStep,
        onPrimaryPressed: mode == CardioBaseMode.time
            ? () => _cardioTimeKey.currentState?.triggerComplete()
            : () {
                FocusManager.instance.primaryFocus?.unfocus();
                _cardioUnitsKey.currentState?.triggerComplete();
              },
      );
    }

    final currentSet = activeState.currentSet;
    final isOptional =
        currentSet != null &&
        currentSet.maxSets != null &&
        activeState.currentSetNumber > currentSet.minSets;

    return ActiveBottomActionBar(
      primaryLabel: 'Log Set',
      primaryIcon: Icons.check,
      isLoading: activeState.isLoading || _isAdvancingStep,
      onPrimaryPressed: () {
        FocusManager.instance.primaryFocus?.unfocus();
        _strengthLogKey.currentState?.submit();
      },
      secondaryLabel: isOptional ? 'Skip to next group' : null,
      secondaryIcon: Icons.skip_next,
      onSecondaryPressed: isOptional
          ? () async {
              if (_isAdvancingStep || cubit.state.isLoading) return;
              setState(() => _isAdvancingStep = true);
              try {
                _editGeneration++;
                await _clearPersistedDraft(activeState.workoutRecord?.id);
                if (mounted) cubit.skipToNextSet();
              } finally {
                if (mounted) {
                  setState(() => _isAdvancingStep = false);
                }
              }
            }
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return BlocConsumer<ActiveWorkoutCubit, ActiveWorkoutState>(
      listenWhen: (previous, current) {
        return previous.isLoading != current.isLoading ||
            previous.error != current.error ||
            previous.isCompleted != current.isCompleted ||
            previous.workoutRecord?.id != current.workoutRecord?.id;
      },
      listener: (context, state) async {
        if (!state.isLoading &&
            state.workoutRecord?.id != null &&
            _restoredRecordId != state.workoutRecord!.id) {
          unawaited(_restoreDraftIfNeeded(state));
        }
        if (!state.isLoading) {
          if (state.error != null) {
            AppSnackBar.showError(
              context,
              'Error: ${state.error?.toString() ?? 'Unknown error'}',
            );
          }
          if (state.isCompleted) {
            await _clearPersistedDraft(state.workoutRecord?.id);
            if (!context.mounted) return;
            if (widget.workoutPlanRecordId != null) {
              await context
                  .read<WorkoutPlanRecordCubit>()
                  .getLatestActivePlanRecord();
              if (!context.mounted) return;
            }
            _leaveActiveWorkout();
          }
        }
      },
      builder: (context, activeState) {
        final isCardio = activeState.isCardio;
        final isMissingStep = _isMissingStep(activeState);
        final hasActiveSession = _hasActiveSession(activeState);

        final currentCardioSet = activeState.currentCardioSet;
        final currentCardioExercise = activeState.currentCardioExercise;
        final cardioExerciseDto = currentCardioExercise?.exercise;
        final totalBlocks = activeState.workout?.cardioSets?.length ?? 0;
        final totalCardioExercises = currentCardioSet?.exercises?.length ?? 1;
        final isFinalCardioStep =
            isCardio &&
            currentCardioSet != null &&
            activeState.currentExercisePosition >= totalCardioExercises - 1 &&
            activeState.currentSetNumber >= currentCardioSet.rounds &&
            activeState.currentSetPosition >= totalBlocks - 1;

        final workoutSetExercise = activeState.currentExercise;
        final exercise = activeState.currentSelectedExercise;
        final selectedExerciseId =
            activeState.currentSelectedExerciseId ??
            workoutSetExercise?.exerciseId;
        final currentSet = activeState.currentSet;
        final restSourceSet = _restOriginStrengthSet(activeState) ?? currentSet;
        final previousCardioRecord =
            activeState.latestMatchingCardioExerciseRecord;

        final canUseWorkoutActions =
            !activeState.isLoading &&
            !activeState.isCompleted &&
            activeState.workoutRecord != null;

        return PopScope(
          canPop: !hasActiveSession,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              _handleBackPressed(activeState);
            }
          },
          child: AppScaffold(
            title: activeState.isLoading && activeState.workout == null
                ? 'Loading...'
                : activeState.workout?.name ?? 'Active Workout',
            showBackButton: true,
            onBack: () => _handleBackPressed(activeState),
            isEntity: true,
            scrollable: false,
            actions: [
              PopupMenuButton<_ActiveWorkoutMenuAction>(
                icon: Icon(Icons.more_vert, size: sizes.iconSm),
                tooltip: 'Workout actions',
                enabled: canUseWorkoutActions,
                onSelected: (action) {
                  final liveState = context.read<ActiveWorkoutCubit>().state;
                  if (liveState.isLoading ||
                      liveState.isCompleted ||
                      liveState.workoutRecord == null) {
                    return;
                  }
                  switch (action) {
                    case _ActiveWorkoutMenuAction.finish:
                      showAppModal<void>(
                        context: context,
                        builder: (_) => CompleteWorkoutDialog(
                          workoutName: liveState.workout != null
                              ? '"${liveState.workout!.name}"'
                              : 'this',
                        ),
                      );
                    case _ActiveWorkoutMenuAction.cancel:
                      _handleCancelWorkout(liveState);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _ActiveWorkoutMenuAction.finish,
                    child: Text('Finish Workout'),
                  ),
                  PopupMenuItem(
                    value: _ActiveWorkoutMenuAction.cancel,
                    child: Text(
                      'Cancel Workout',
                      style: TextStyle(color: colors.danger),
                    ),
                  ),
                ],
              ),
            ],
            bottomNavigationBar: _buildBottomBar(
              activeState,
              isMissingStep: isMissingStep,
              isFinalCardioStep: isFinalCardioStep,
            ),
            body: Builder(
              builder: (context) {
                final units = context.select<ProfileCubit, Units>(
                  (c) => c.state.system?.units ?? Units.metric,
                );
                final currentTarget = activeState.currentTarget;
                final currentSetIndex = activeState.totalCurrentSet;
                if (activeState.isLoading && isMissingStep) {
                  return AppSkeleton.detailPlaceholder();
                }
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => FocusScope.of(context).unfocus(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!isMissingStep)
                        ActiveProgressBar(
                          progress: activeState.progress,
                          totalSets: activeState.totalSets,
                          currentSet: currentSetIndex,
                          unitLabel: isCardio ? 'Round' : 'Set',
                          startedAt: activeState.sessionStartedAt,
                          isPaused:
                              activeState.isCompleted ||
                              activeState.isPendingCompletion,
                        ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.all(sizes.viewPadding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (activeState.isCompleted)
                                const ActiveCompletedWorkout()
                              else if (activeState.isPendingCompletion)
                                ActivePendingCompletionCard(
                                  isLoading: activeState.isLoading,
                                  showFinishButton: false,
                                  onFinishWorkout: () {
                                    context
                                        .read<ActiveWorkoutCubit>()
                                        .completeWorkout();
                                  },
                                )
                              else if (isMissingStep)
                                const NotFoundActiveWorkout()
                              else if (isCardio) ...[
                                ActiveCardioExerciseCard(
                                  setType: currentCardioSet!.setType,
                                  currentBlock:
                                      activeState.currentSetPosition + 1,
                                  totalBlocks: totalBlocks,
                                  currentRound: activeState.currentSetNumber,
                                  totalRounds: currentCardioSet.rounds,
                                  currentExercise:
                                      activeState.currentExercisePosition + 1,
                                  totalExercises: totalCardioExercises,
                                  exerciseName: cardioExerciseDto!.name,
                                  mode: currentCardioExercise!.mode,
                                  targetQuantity:
                                      currentCardioExercise.quantity,
                                  unit: cardioExerciseDto
                                      .getDetails<CardioExerciseDetails>()
                                      ?.unit,
                                  exerciseRestSecs:
                                      currentCardioExercise.restSecs,
                                  setRestSecs: currentCardioSet.restSecs,
                                ),
                                SizedBox(height: sizes.spacing),
                                if (activeState.isResting)
                                  ActiveRestTimer(
                                    key: _restTimerKey,
                                    recommendedSecs:
                                        (activeState.pendingRestSecs ??
                                                currentCardioSet.restSecs) >
                                            0
                                        ? (activeState.pendingRestSecs ??
                                              currentCardioSet.restSecs)
                                        : 1,
                                    startedAt: _restStartedAt,
                                    initialAdjustmentSecs: _restAdjustmentSecs,
                                    onAdjustmentChanged: (adj) {
                                      _restAdjustmentSecs = adj;
                                    },
                                    nextStepSummary: _restNextStepSummary(
                                      activeState,
                                    ),
                                    showNextButton: false,
                                    isLoading:
                                        activeState.isLoading ||
                                        _isAdvancingStep,
                                    onNext: (int restTime) async {
                                      final cubit = context
                                          .read<ActiveWorkoutCubit>();
                                      if (_isAdvancingStep ||
                                          cubit.state.isLoading) {
                                        return;
                                      }
                                      setState(() => _isAdvancingStep = true);
                                      try {
                                        final alreadyAdvanced =
                                            _restCursorAlreadyAdvanced;
                                        if (alreadyAdvanced) {
                                          final originSetPos =
                                              _restOriginSetPosition;
                                          final originSetNum =
                                              _restOriginSetNumber;
                                          final originExPos =
                                              _restOriginExercisePosition;
                                          if (originSetPos != null &&
                                              originSetNum != null &&
                                              originExPos != null) {
                                            await cubit.updateCardioSetRestSecs(
                                              setPosition: originSetPos,
                                              roundNumber: originSetNum,
                                              exercisePosition: originExPos,
                                              isRoundRest:
                                                  activeState.isRoundRest,
                                              restSecs: restTime,
                                            );
                                            if (!mounted ||
                                                cubit.state.error != null) {
                                              return;
                                            }
                                          }
                                        } else {
                                          await cubit.logCardioExerciseSet(
                                            position:
                                                currentCardioExercise.position,
                                            mode: currentCardioExercise.mode,
                                            quantity: _loggedCardioQuantity,
                                            durationSecs:
                                                _loggedCardioDurationSecs,
                                            roundNumber:
                                                activeState.currentSetNumber,
                                            rpe: _loggedCardioRpe,
                                            exerciseRestSecs:
                                                activeState.isRoundRest
                                                ? 0
                                                : restTime,
                                            roundRestSecs:
                                                activeState.isRoundRest
                                                ? restTime
                                                : null,
                                            markRoundCompleted: false,
                                          );
                                          if (!mounted ||
                                              cubit.state.error != null) {
                                            return;
                                          }
                                        }
                                        await _clearPersistedDraft(
                                          cubit.state.workoutRecord?.id,
                                        );
                                        if (!mounted) return;
                                        if (alreadyAdvanced) {
                                          cubit.stopRest();
                                        } else {
                                          cubit.nextExercise();
                                        }
                                      } finally {
                                        if (mounted) {
                                          setState(
                                            () => _isAdvancingStep = false,
                                          );
                                        }
                                      }
                                    },
                                  )
                                else if (currentCardioExercise.mode ==
                                    CardioBaseMode.time)
                                  ActiveCardioTimeExercise(
                                    key: _cardioTimeKey,
                                    workoutCardioSetExerciseId:
                                        currentCardioExercise.id,
                                    roundNumber: activeState.currentSetNumber,
                                    targetSecs: currentCardioExercise.quantity,
                                    initialRpe:
                                        _draftCardioRpe ??
                                        previousCardioRecord?.rpe ??
                                        WorkoutSetExerciseDifficultyType
                                            .rpe
                                            .defaultValue,
                                    initialAccumulatedElapsed: Duration(
                                      milliseconds:
                                          _draftCardioAccumulatedMs ?? 0,
                                    ),
                                    initialRunningSince:
                                        _draftCardioRunningSinceMs != null
                                        ? DateTime.fromMillisecondsSinceEpoch(
                                            _draftCardioRunningSinceMs!,
                                          )
                                        : null,
                                    initialPaused: _draftCardioPaused,
                                    restoreRevision: _draftRestoreRevision,
                                    showCompleteButton: false,
                                    isLoading: activeState.isLoading,
                                    completeLabel: isFinalCardioStep
                                        ? 'Finish Workout'
                                        : 'Complete & Next',
                                    onStateChanged:
                                        ({
                                          required int accumulatedMs,
                                          required int? runningSinceMs,
                                          required bool isPaused,
                                          required int rpe,
                                        }) {
                                          _editGeneration++;
                                          _draftCardioAccumulatedMs =
                                              accumulatedMs;
                                          _draftCardioRunningSinceMs =
                                              runningSinceMs;
                                          _draftCardioPaused = isPaused;
                                          _draftCardioRpe = rpe;
                                        },
                                    onComplete:
                                        ({
                                          required int elapsedSecs,
                                          required int rpe,
                                        }) {
                                          return _handleCompleteCardioExercise(
                                            activeState: activeState,
                                            currentCardioSet: currentCardioSet,
                                            cardioExercise:
                                                currentCardioExercise,
                                            quantity: elapsedSecs,
                                            durationSecs: elapsedSecs,
                                            rpe: rpe,
                                          );
                                        },
                                  )
                                else
                                  ActiveCardioUnitsExercise(
                                    key: _cardioUnitsKey,
                                    workoutCardioSetExerciseId:
                                        currentCardioExercise.id,
                                    roundNumber: activeState.currentSetNumber,
                                    initialQuantity:
                                        _draftCardioQuantity ??
                                        previousCardioRecord?.quantity ??
                                        currentCardioExercise.quantity,
                                    targetQuantity:
                                        currentCardioExercise.quantity,
                                    unit: cardioExerciseDto
                                        .getDetails<CardioExerciseDetails>()
                                        ?.unit,
                                    initialRpe:
                                        _draftCardioRpe ??
                                        previousCardioRecord?.rpe ??
                                        WorkoutSetExerciseDifficultyType
                                            .rpe
                                            .defaultValue,
                                    initialAccumulatedElapsed: Duration(
                                      milliseconds:
                                          _draftCardioAccumulatedMs ?? 0,
                                    ),
                                    initialRunningSince:
                                        _draftCardioRunningSinceMs != null
                                        ? DateTime.fromMillisecondsSinceEpoch(
                                            _draftCardioRunningSinceMs!,
                                          )
                                        : null,
                                    initialPaused: _draftCardioPaused,
                                    restoreRevision: _draftRestoreRevision,
                                    showCompleteButton: false,
                                    isLoading: activeState.isLoading,
                                    completeLabel: isFinalCardioStep
                                        ? 'Finish Workout'
                                        : 'Complete & Next',
                                    onStateChanged:
                                        ({
                                          required int accumulatedMs,
                                          required int? runningSinceMs,
                                          required bool isPaused,
                                          required int quantity,
                                          required int rpe,
                                        }) {
                                          _editGeneration++;
                                          _draftCardioAccumulatedMs =
                                              accumulatedMs;
                                          _draftCardioRunningSinceMs =
                                              runningSinceMs;
                                          _draftCardioPaused = isPaused;
                                          _draftCardioQuantity = quantity;
                                          _draftCardioRpe = rpe;
                                        },
                                    onComplete:
                                        ({
                                          required int quantity,
                                          required int elapsedSecs,
                                          required int rpe,
                                        }) {
                                          return _handleCompleteCardioExercise(
                                            activeState: activeState,
                                            currentCardioSet: currentCardioSet,
                                            cardioExercise:
                                                currentCardioExercise,
                                            quantity: quantity,
                                            durationSecs: elapsedSecs,
                                            rpe: rpe,
                                          );
                                        },
                                  ),
                              ] else ...[
                                ActiveExerciseCard(
                                  setType: currentSet!.setType,
                                  minSets: currentSet.minSets,
                                  maxSets: currentSet.maxSets,
                                  currentSet: activeState.currentSetNumber,
                                  exercises: currentSet.exercises?.length ?? 0,
                                  currentExercise:
                                      activeState.currentExercisePosition + 1,
                                  minReps: workoutSetExercise!.minReps,
                                  maxReps: workoutSetExercise.maxReps,
                                  toMaxReps: workoutSetExercise.toMaxReps,
                                  exerciseName: exercise!.name,
                                  recommendedRestSecs:
                                      currentSet.recommendedRestSecs,
                                  maxRestSecs: currentSet.maxRestSecs,
                                  difficulty: workoutSetExercise.difficulty,
                                  canChangeExercise:
                                      activeState.canChangeCurrentExercise,
                                  isLoading: activeState.isLoading,
                                  showTargetBadge: activeState.isResting,
                                  targetText: currentTarget != null
                                      ? formatResolvedTarget(
                                          currentTarget,
                                          units: units,
                                        )
                                      : null,
                                  onChangeExercise:
                                      activeState.canChangeCurrentExercise
                                      ? () => _openExerciseOptionPicker(
                                          workoutSetExercise:
                                              workoutSetExercise,
                                          selectedExerciseId:
                                              selectedExerciseId!,
                                        )
                                      : null,
                                ),
                                SizedBox(height: sizes.spacing),
                                if (activeState.isResting)
                                  ActiveRestTimer(
                                    key: _restTimerKey,
                                    recommendedSecs:
                                        restSourceSet!.recommendedRestSecs,
                                    maxSecs: restSourceSet.maxRestSecs,
                                    startedAt: _restStartedAt,
                                    initialAdjustmentSecs: _restAdjustmentSecs,
                                    onAdjustmentChanged: (adj) {
                                      _restAdjustmentSecs = adj;
                                    },
                                    nextStepSummary: _restNextStepSummary(
                                      activeState,
                                    ),
                                    showNextButton: false,
                                    isLoading:
                                        activeState.isLoading ||
                                        _isAdvancingStep,
                                    onNext: (int restTime) async {
                                      final cubit = context
                                          .read<ActiveWorkoutCubit>();
                                      if (_isAdvancingStep ||
                                          cubit.state.isLoading) {
                                        return;
                                      }
                                      setState(() => _isAdvancingStep = true);
                                      try {
                                        final alreadyAdvanced =
                                            _restCursorAlreadyAdvanced;
                                        if (alreadyAdvanced) {
                                          final originSetPos =
                                              _restOriginSetPosition;
                                          final originSetNum =
                                              _restOriginSetNumber;
                                          if (originSetPos != null &&
                                              originSetNum != null) {
                                            await cubit.updateSetRestSecs(
                                              setPosition: originSetPos,
                                              setNumber: originSetNum,
                                              restSecs: restTime,
                                            );
                                            if (!mounted ||
                                                cubit.state.error != null) {
                                              return;
                                            }
                                          }
                                        } else if (_loggedReps <= 0) {
                                          await cubit.updateSetRestSecs(
                                            setPosition:
                                                activeState.currentSetPosition,
                                            setNumber:
                                                activeState.currentSetNumber,
                                            restSecs: restTime,
                                          );
                                          if (!mounted ||
                                              cubit.state.error != null) {
                                            return;
                                          }
                                        } else {
                                          await cubit.logExerciseSet(
                                            position:
                                                workoutSetExercise.position,
                                            reps: _loggedReps,
                                            weight: _loggedWeightGrams,
                                            setNumber:
                                                activeState.currentSetNumber,
                                            restSecs: restTime,
                                            difficulty:
                                                WorkoutSetExerciseDifficulty.create(
                                                  value: _loggedDifficultyValue,
                                                  type: _loggedDifficultyType,
                                                ),
                                          );
                                          if (!mounted ||
                                              cubit.state.error != null) {
                                            return;
                                          }
                                        }

                                        await _clearPersistedDraft(
                                          cubit.state.workoutRecord?.id,
                                        );
                                        if (!mounted) return;
                                        if (alreadyAdvanced) {
                                          cubit.stopRest();
                                        } else {
                                          cubit.nextExercise();
                                        }
                                      } finally {
                                        if (mounted) {
                                          setState(
                                            () => _isAdvancingStep = false,
                                          );
                                        }
                                      }
                                    },
                                  )
                                else
                                  () {
                                    final initialLog =
                                        activeState.initialLogValues;
                                    return ActiveSetExerciseLog(
                                      key: _strengthLogKey,
                                      units: units,
                                      initialDifficultyType:
                                          _draftDifficultyType ??
                                          workoutSetExercise.difficulty?.type ??
                                          WorkoutSetExerciseDifficultyType.rir,
                                      initialDifficultyValue:
                                          _draftDifficultyValue ??
                                          workoutSetExercise
                                              .difficulty
                                              ?.value ??
                                          2,
                                      workoutSetExerciseId:
                                          workoutSetExercise.id,
                                      exerciseId: selectedExerciseId!,
                                      setNumber: activeState.currentSetNumber,
                                      initialWeightGrams:
                                          _draftWeightGrams ??
                                          initialLog.weightGrams,
                                      initialReps:
                                          _draftReps ?? initialLog.reps,
                                      target: currentTarget,
                                      weightProgress: activeState
                                          .currentExerciseWeightProgress,
                                      priorSets: activeState
                                          .loggedSetsForCurrentExercise,
                                      showActions: false,
                                      restoreRevision: _draftRestoreRevision,
                                      isLoading: activeState.isLoading,
                                      onDraftChanged:
                                          ({
                                            required int weightGrams,
                                            required int reps,
                                            required WorkoutSetExerciseDifficultyType
                                            difficultyType,
                                            required int difficultyValue,
                                          }) {
                                            _editGeneration++;
                                            _draftWeightGrams = weightGrams;
                                            _draftReps = reps;
                                            _draftDifficultyType =
                                                difficultyType;
                                            _draftDifficultyValue =
                                                difficultyValue;
                                          },
                                      onLogSet:
                                          ({
                                            required weightGrams,
                                            required reps,
                                            required difficulty,
                                          }) async {
                                            if (reps <= 0) {
                                              AppSnackBar.showError(
                                                context,
                                                'Please enter valid reps',
                                              );
                                              return;
                                            }
                                            _editGeneration++;
                                            _loggedWeightGrams = weightGrams;
                                            _loggedReps = reps;
                                            _loggedDifficultyType =
                                                difficulty.type;
                                            _loggedDifficultyValue =
                                                difficulty.value;

                                            final isLastExercise =
                                                activeState
                                                    .currentExercisePosition ==
                                                (currentSet.exercises?.length ??
                                                        1) -
                                                    1;

                                            final cubit = context
                                                .read<ActiveWorkoutCubit>();
                                            await cubit.logExerciseSet(
                                              position:
                                                  workoutSetExercise.position,
                                              reps: reps,
                                              weight: weightGrams,
                                              setNumber:
                                                  activeState.currentSetNumber,
                                              difficulty:
                                                  WorkoutSetExerciseDifficulty.create(
                                                    value: difficulty.value,
                                                    type: difficulty.type,
                                                  ),
                                            );

                                            if (!mounted ||
                                                cubit.state.error != null) {
                                              return;
                                            }
                                            final isLastSetOfWorkout =
                                                activeState
                                                        .currentSetPosition ==
                                                    (activeState
                                                                .workout
                                                                ?.sets
                                                                ?.length ??
                                                            0) -
                                                        1 &&
                                                activeState.currentSetNumber ==
                                                    (currentSet.maxSets ??
                                                        currentSet.minSets);

                                            if (isLastExercise &&
                                                !isLastSetOfWorkout) {
                                              _clearStrengthDraftInputs();
                                              _restStartedAt = clock.now();
                                              _restCursorAlreadyAdvanced =
                                                  false;
                                              _restOriginSetPosition =
                                                  activeState
                                                      .currentSetPosition;
                                              _restOriginSetNumber =
                                                  activeState.currentSetNumber;
                                              _restOriginExercisePosition =
                                                  activeState
                                                      .currentExercisePosition;
                                              _restAdjustmentSecs = 0;
                                              cubit.startRest();
                                              unawaited(
                                                _persistDraft(cubit.state),
                                              );
                                            } else {
                                              await _clearPersistedDraft(
                                                cubit.state.workoutRecord?.id,
                                              );
                                              if (mounted) {
                                                cubit.nextExercise();
                                              }
                                            }
                                          },
                                      isOptional:
                                          currentSet.maxSets != null &&
                                          activeState.currentSetNumber >
                                              currentSet.minSets,
                                      onSkip: () async {
                                        final cubit = context
                                            .read<ActiveWorkoutCubit>();
                                        if (_isAdvancingStep ||
                                            cubit.state.isLoading) {
                                          return;
                                        }
                                        setState(() => _isAdvancingStep = true);
                                        try {
                                          _editGeneration++;
                                          await _clearPersistedDraft(
                                            cubit.state.workoutRecord?.id,
                                          );
                                          if (mounted) {
                                            cubit.skipToNextSet();
                                          }
                                        } finally {
                                          if (mounted) {
                                            setState(
                                              () => _isAdvancingStep = false,
                                            );
                                          }
                                        }
                                      },
                                    );
                                  }(),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
