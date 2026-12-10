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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_cardio_set_exercise_dto.dart';
import '../../../../data/repositories/workouts/inputs/workout_cardio_set_exercise_record_batch_input.dart';
import '../../../../data/repositories/workouts/inputs/workout_cardio_set_record_batch_input.dart';
import '../../../../data/repositories/workouts/inputs/workout_record_batch_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import '../../../workout_plans/view_models/workout_plan_record_cubit.dart';
import '../../view_models/states/workout_record_state.dart';
import '../../view_models/workout_record_cubit.dart';
import './workout_cardio_set_exercise_record_form.dart';

class CreateCardioWorkoutRecordEditor extends StatefulWidget {
  final Units units;
  final int workoutId;
  final int version;
  final List<WorkoutCardioSetDto> cardioSets;
  final int? workoutPlanRecordId;
  final int? week;
  final int? day;
  final int? workoutPosition;

  const CreateCardioWorkoutRecordEditor({
    super.key,
    required this.units,
    required this.workoutId,
    required this.version,
    required this.cardioSets,
    this.workoutPlanRecordId,
    this.week,
    this.day,
    this.workoutPosition,
  });

  @override
  State<CreateCardioWorkoutRecordEditor> createState() =>
      _CreateCardioWorkoutRecordEditorState();
}

class _CreateCardioWorkoutRecordEditorState
    extends State<CreateCardioWorkoutRecordEditor> {
  final Map<int, Map<int, Map<int, WorkoutCardioSetExerciseRecordBatchInput>>>
  _cardioExercises = {};
  final Map<int, Map<int, int>> _roundRestSecs = {};

  final _formKey = GlobalKey<FormState>();

  List<WorkoutCardioSetRecordBatchInput> _cardioSets = [];
  DateTime _startedAt = DateTime.now().subtract(const Duration(minutes: 30));
  DateTime _completedAt = DateTime.now();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    for (
      var blockIndex = 0;
      blockIndex < widget.cardioSets.length;
      blockIndex++
    ) {
      final set = widget.cardioSets[blockIndex];
      _cardioExercises[set.id] = {};
      _roundRestSecs[set.id] = {};
      final isLastBlock = blockIndex == widget.cardioSets.length - 1;

      for (var round = 1; round <= set.rounds; round++) {
        _cardioExercises[set.id]![round] = {};
        final isFinalRoundOfWorkout = isLastBlock && round == set.rounds;
        _roundRestSecs[set.id]![round] = isFinalRoundOfWorkout
            ? 0
            : set.restSecs;
      }
    }
  }

  void _rebuildBatchSets() {
    final result = <WorkoutCardioSetRecordBatchInput>[];
    for (final set in widget.cardioSets) {
      final roundsMap = _cardioExercises[set.id] ?? {};
      final sortedRounds = roundsMap.keys.toList()..sort();
      for (final roundNumber in sortedRounds) {
        final exercisesMap = roundsMap[roundNumber] ?? {};
        final exercisesList = exercisesMap.values.toList()
          ..sort((a, b) => a.position.compareTo(b.position));
        if (exercisesList.isNotEmpty) {
          result.add(
            WorkoutCardioSetRecordBatchInput(
              workoutCardioSetId: set.id,
              roundNumber: roundNumber,
              startedAt: _startedAt,
              completedAt: _completedAt,
              totalRestSecs: _roundRestSecs[set.id]?[roundNumber] ?? 0,
              exercises: exercisesList,
            ),
          );
        }
      }
    }
    setState(() {
      _cardioSets = result;
    });
  }

  Future<void> _onSave() async {
    if (_isSubmitting) return;
    if (!_completedAt.isAfter(_startedAt)) {
      AppSnackBar.showError(context, 'End time must be after start time.');
      return;
    }
    if (_cardioSets.isEmpty) {
      AppSnackBar.showError(context, 'Please log at least one round.');
      return;
    }
    for (final setInput in _cardioSets) {
      for (final exercise in setInput.exercises) {
        if (exercise.mode == CardioBaseMode.units && exercise.quantity <= 0) {
          AppSnackBar.showError(
            context,
            'Completed units must be greater than 0 for unit-based exercises.',
          );
          return;
        }
      }
    }

    setState(() {
      _isSubmitting = true;
    });
    var shouldResetSubmitting = true;

    try {
      final record = await context
          .read<WorkoutRecordCubit>()
          .batchCreateWorkoutRecord(
            WorkoutRecordBatchInput(
              workoutId: widget.workoutId,
              version: widget.version,
              startedAt: _startedAt,
              completedAt: _completedAt,
              cardioSets: _cardioSets,
            ),
          );
      if (!mounted) return;
      final err = context.read<WorkoutRecordCubit>().state.error;
      if (err != null) {
        AppSnackBar.showError(context, err.description);
        return;
      }

      final planRecordId = widget.workoutPlanRecordId;
      final week = widget.week;
      final day = widget.day;
      final workoutPosition = widget.workoutPosition;
      if (record != null &&
          planRecordId != null &&
          week != null &&
          day != null &&
          workoutPosition != null) {
        final linked = await context
            .read<WorkoutPlanRecordCubit>()
            .completePlanWorkout(
              workoutPlanRecordId: planRecordId,
              workoutRecordId: record.id,
              week: week,
              day: day,
              workoutPosition: workoutPosition,
              startedAt: _startedAt,
            );
        if (!mounted) return;
        if (!linked) {
          final planError = context
              .read<WorkoutPlanRecordCubit>()
              .state
              .error
              ?.description;
          AppSnackBar.showError(
            context,
            planError ??
                'Workout saved, but it could not be added to the plan.',
          );
          if (context.canPop()) {
            shouldResetSubmitting = false;
            context.pop();
          }
          return;
        }
      }

      AppSnackBar.showSuccess(
        context,
        planRecordId == null
            ? 'Workout record saved.'
            : 'Workout record saved and added to the plan.',
      );
      if (context.canPop()) {
        shouldResetSubmitting = false;
        context.pop();
      }
    } finally {
      if (shouldResetSubmitting && mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  String _formatTarget(WorkoutCardioSetExerciseDto exercise) {
    if (exercise.mode == CardioBaseMode.time) {
      return Converters.formatDuration(exercise.quantity);
    }
    final unit = exercise.exercise
        ?.getDetails<CardioExerciseDetails>()
        ?.unit
        .trim();
    if (unit != null && unit.isNotEmpty) {
      return '${exercise.quantity} $unit';
    }
    return '${exercise.quantity} units';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cardioSets.isEmpty) {
      return const Text('No cardio blocks found for this workout.');
    }

    final sizes = context.appSizes;
    final mutedColor = context.appTheme.colorScheme.onSurfaceVariant;

    return BlocBuilder<WorkoutRecordCubit, WorkoutRecordState>(
      builder: (context, state) {
        final isLoading = state.isLoading || _isSubmitting;
        final now = DateTime.now();
        final firstDate = DateTime(now.year - 1);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Duration',
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: sizes.spacing),
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        AppResponsiveFields(
                          children: [
                            AppDatePickerField(
                              labelText: 'Start Date',
                              displayValue: Formatters.formatDate(
                                widget.units,
                                _startedAt,
                              ),
                              initialDate: _startedAt,
                              firstDate: firstDate,
                              lastDate: now,
                              prefixIcon: Icons.calendar_today,
                              filled: true,
                              isLoading: isLoading,
                              onDateSelected: (date) {
                                setState(() {
                                  _startedAt = DateTime(
                                    date.year,
                                    date.month,
                                    date.day,
                                    _startedAt.hour,
                                    _startedAt.minute,
                                  );
                                });
                                _rebuildBatchSets();
                              },
                            ),
                            AppTimePickerField(
                              labelText: 'Start Time',
                              displayValue: _formatTime(
                                widget.units,
                                _startedAt,
                              ),
                              initialTime: TimeOfDay.fromDateTime(_startedAt),
                              prefixIcon: Icons.access_time,
                              filled: true,
                              isLoading: isLoading,
                              onTimeSelected: (time) {
                                setState(() {
                                  _startedAt = DateTime(
                                    _startedAt.year,
                                    _startedAt.month,
                                    _startedAt.day,
                                    time.hour,
                                    time.minute,
                                  );
                                });
                                _rebuildBatchSets();
                              },
                            ),
                          ],
                        ),
                        SizedBox(height: sizes.inputSpacing),
                        AppResponsiveFields(
                          children: [
                            AppDatePickerField(
                              labelText: 'End Date',
                              displayValue: Formatters.formatDate(
                                widget.units,
                                _completedAt,
                              ),
                              initialDate: _completedAt,
                              firstDate: firstDate,
                              lastDate: now,
                              prefixIcon: Icons.event_available,
                              filled: true,
                              isLoading: isLoading,
                              onDateSelected: (date) {
                                setState(() {
                                  _completedAt = DateTime(
                                    date.year,
                                    date.month,
                                    date.day,
                                    _completedAt.hour,
                                    _completedAt.minute,
                                  );
                                });
                                _rebuildBatchSets();
                              },
                            ),
                            AppTimePickerField(
                              labelText: 'End Time',
                              displayValue: _formatTime(
                                widget.units,
                                _completedAt,
                              ),
                              initialTime: TimeOfDay.fromDateTime(_completedAt),
                              prefixIcon: Icons.access_time,
                              filled: true,
                              isLoading: isLoading,
                              onTimeSelected: (time) {
                                setState(() {
                                  _completedAt = DateTime(
                                    _completedAt.year,
                                    _completedAt.month,
                                    _completedAt.day,
                                    time.hour,
                                    time.minute,
                                  );
                                });
                                _rebuildBatchSets();
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: sizes.spacing),
            ...widget.cardioSets.asMap().entries.map((blockEntry) {
              final blockIndex = blockEntry.key;
              final set = blockEntry.value;
              final exercises = set.exercises;
              if (exercises == null || exercises.isEmpty) {
                return const SizedBox.shrink();
              }
              final isLastBlock = blockIndex == widget.cardioSets.length - 1;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: sizes.halfSpacing,
                    runSpacing: sizes.quarterSpacing,
                    children: [
                      CardioSetTypeBadge(setType: set.setType),
                      Text(
                        'Block ${blockIndex + 1} (${set.rounds} ${set.rounds == 1 ? 'round' : 'rounds'})',
                        style: TextStyle(
                          fontSize: sizes.subtitleFontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: sizes.spacing),
                  AppCard(
                    margin: EdgeInsets.only(bottom: sizes.spacing),
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: List<Widget>.generate(set.rounds, (roundIdx) {
                        final roundNumber = roundIdx + 1;
                        final isFinalRoundOfWorkout =
                            isLastBlock && roundNumber == set.rounds;

                        return Padding(
                          padding: EdgeInsets.all(sizes.padding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Round $roundNumber',
                                style: TextStyle(
                                  fontSize: sizes.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: sizes.spacing),
                              ...exercises.asMap().entries.map((entry) {
                                final exIndex = entry.key;
                                final exercise = entry.value;
                                final isLastExerciseInRound =
                                    exIndex == exercises.length - 1;
                                final isLastRoundInBlock =
                                    roundNumber == set.rounds;
                                final loggedEx =
                                    _cardioExercises[set
                                        .id]?[roundNumber]?[exercise.id];
                                final showExerciseRest =
                                    set.setType == CardioSetType.interval &&
                                    (!isLastExerciseInRound ||
                                        (!isLastRoundInBlock &&
                                            set.restSecs == 0 &&
                                            exercise.restSecs > 0));
                                final unit = exercise.exercise
                                    ?.getDetails<CardioExerciseDetails>()
                                    ?.unit;

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      spacing: sizes.halfSpacing,
                                      runSpacing: sizes.quarterSpacing,
                                      children: [
                                        AppDetailNumber(number: exIndex + 1),
                                        Text(
                                          exercise.exercise?.name ??
                                              'Unknown Exercise',
                                          style: TextStyle(
                                            fontSize: sizes.fontSize,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          '(${_formatTarget(exercise)})',
                                          style: TextStyle(
                                            fontSize: sizes.fontSize,
                                            color: mutedColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: sizes.inputSpacing),
                                    WorkoutCardioSetExerciseRecordForm(
                                      key: ValueKey(
                                        'cardio_create_${set.id}_${roundNumber}_${exercise.id}',
                                      ),
                                      isLoading: isLoading,
                                      mode: exercise.mode,
                                      unit: unit,
                                      initialQuantity:
                                          loggedEx?.quantity ??
                                          exercise.quantity,
                                      initialDurationSecs:
                                          loggedEx?.durationSecs ??
                                          (exercise.mode == CardioBaseMode.time
                                              ? exercise.quantity
                                              : 0),
                                      initialRpe:
                                          loggedEx?.rpe ??
                                          WorkoutSetExerciseDifficultyType
                                              .rpe
                                              .defaultValue,
                                      showExerciseRest: showExerciseRest,
                                      initialExerciseRestSecs:
                                          loggedEx?.restSecs ??
                                          exercise.restSecs,
                                      showRoundRest:
                                          isLastExerciseInRound &&
                                          !isFinalRoundOfWorkout,
                                      initialRoundRestSecs:
                                          _roundRestSecs[set
                                              .id]?[roundNumber] ??
                                          set.restSecs,
                                      onRoundRestSecsChanged:
                                          isLastExerciseInRound &&
                                              !isFinalRoundOfWorkout
                                          ? (secs) {
                                              setState(() {
                                                _roundRestSecs[set
                                                        .id]![roundNumber] =
                                                    secs;
                                              });
                                              _rebuildBatchSets();
                                            }
                                          : null,
                                      onValuesChanged:
                                          ({
                                            required int quantity,
                                            required int durationSecs,
                                            required int restSecs,
                                            required int rpe,
                                          }) {
                                            setState(() {
                                              _cardioExercises[set
                                                      .id]![roundNumber]![exercise
                                                      .id] =
                                                  WorkoutCardioSetExerciseRecordBatchInput(
                                                    workoutCardioSetExerciseId:
                                                        exercise.id,
                                                    exerciseId:
                                                        exercise.exerciseId,
                                                    position: exercise.position,
                                                    mode: exercise.mode,
                                                    quantity: quantity,
                                                    durationSecs: durationSecs,
                                                    restSecs: restSecs,
                                                    rpe: rpe,
                                                  );
                                            });
                                            _rebuildBatchSets();
                                          },
                                    ),
                                    if (!isLastExerciseInRound)
                                      SizedBox(height: sizes.spacing),
                                  ],
                                );
                              }),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              );
            }),
            SizedBox(height: sizes.spacing),
            AppOutlinedButton(
              isLoading: isLoading,
              onPressed: _onSave,
              label: 'Save workout record',
              icon: Icons.save,
              fullWidth: true,
            ),
          ],
        );
      },
    );
  }
}

String _formatTime(Units unit, DateTime dateTime) {
  switch (unit) {
    case Units.metric:
      return DateFormat('HH:mm').format(dateTime);
    case Units.imperial:
      return DateFormat('hh:mm a').format(dateTime);
  }
}
