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
import '../../../../data/repositories/workouts/dtos/workout_cardio_set_exercise_record_dto.dart';
import '../../../../data/repositories/workouts/inputs/workout_cardio_set_exercise_record_batch_input.dart';
import '../../../../data/repositories/workouts/inputs/workout_cardio_set_record_batch_input.dart';
import '../../../../data/repositories/workouts/inputs/workout_record_batch_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/states/workout_record_state.dart';
import '../../view_models/workout_record_cubit.dart';
import '../details/workout_skeleton_placeholder.dart';
import './workout_cardio_set_exercise_record_form.dart';

class UpdateCardioWorkoutRecordEditor extends StatefulWidget {
  final Units units;
  final List<WorkoutCardioSetDto> cardioSets;
  final int workoutId;
  final int version;
  final int workoutRecordId;

  const UpdateCardioWorkoutRecordEditor({
    super.key,
    required this.units,
    required this.cardioSets,
    required this.workoutId,
    required this.version,
    required this.workoutRecordId,
  });

  @override
  State<UpdateCardioWorkoutRecordEditor> createState() =>
      _UpdateCardioWorkoutRecordEditorState();
}

class _UpdateCardioWorkoutRecordEditorState
    extends State<UpdateCardioWorkoutRecordEditor> {
  final Map<int, Map<int, Map<int, WorkoutCardioSetExerciseRecordBatchInput>>>
  _cardioExercises = {};
  final Map<int, Map<int, int>> _roundRestSecs = {};
  final Map<int, Map<int, ({DateTime startedAt, DateTime? completedAt})>>
  _roundTimestamps = {};

  final _formKey = GlobalKey<FormState>();

  List<WorkoutCardioSetRecordBatchInput> _cardioSets = [];
  DateTime _startedAt = DateTime.now().subtract(const Duration(minutes: 30));
  DateTime _completedAt = DateTime.now();

  void _populateInitialData() {
    final record = context
        .read<WorkoutRecordCubit>()
        .state
        .selectedWorkoutRecord;

    if (record == null || record.id != widget.workoutRecordId) {
      return;
    }

    _cardioExercises.clear();
    _roundRestSecs.clear();
    _roundTimestamps.clear();
    _startedAt = record.startedAt;
    _completedAt =
        record.completedAt ?? _startedAt.add(const Duration(minutes: 30));

    for (final setRecord in record.cardioSetRecords ?? []) {
      final setId = setRecord.workoutCardioSetId;
      final roundNumber = setRecord.roundNumber;

      _roundRestSecs[setId] ??= {};
      _roundRestSecs[setId]![roundNumber] = setRecord.totalRestSecs ?? 0;

      _roundTimestamps[setId] ??= {};
      _roundTimestamps[setId]![roundNumber] = (
        startedAt: setRecord.startedAt,
        completedAt: setRecord.completedAt,
      );

      final exerciseRecords =
          setRecord.exerciseRecords ?? <WorkoutCardioSetExerciseRecordDto>[];
      for (final exRecord in exerciseRecords) {
        _cardioExercises[setId] ??= {};
        _cardioExercises[setId]![roundNumber] ??= {};
        _cardioExercises[setId]![roundNumber]![exRecord
                .workoutCardioSetExerciseId] =
            WorkoutCardioSetExerciseRecordBatchInput(
              workoutCardioSetExerciseId: exRecord.workoutCardioSetExerciseId,
              exerciseId: exRecord.exerciseId,
              position: exRecord.position,
              mode: exRecord.mode,
              quantity: exRecord.quantity,
              durationSecs: exRecord.durationSecs,
              restSecs: exRecord.restSecs,
              rpe: exRecord.rpe,
            );
      }
    }
  }

  void _ensureDefaults() {
    for (
      var blockIndex = 0;
      blockIndex < widget.cardioSets.length;
      blockIndex++
    ) {
      final set = widget.cardioSets[blockIndex];
      _cardioExercises[set.id] ??= {};
      _roundRestSecs[set.id] ??= {};
      final isLastBlock = blockIndex == widget.cardioSets.length - 1;

      for (var round = 1; round <= set.rounds; round++) {
        _cardioExercises[set.id]![round] ??= {};
        final isFinalRoundOfWorkout = isLastBlock && round == set.rounds;
        _roundRestSecs[set.id]![round] ??= isFinalRoundOfWorkout
            ? 0
            : set.restSecs;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _populateInitialData();
    _ensureDefaults();
    _cardioSets = _computeBatchSets();
  }

  List<WorkoutCardioSetRecordBatchInput> _computeBatchSets() {
    final result = <WorkoutCardioSetRecordBatchInput>[];
    for (final set in widget.cardioSets) {
      final roundsMap = _cardioExercises[set.id] ?? {};
      final sortedRounds = roundsMap.keys.toList()..sort();
      for (final roundNumber in sortedRounds) {
        final exercisesMap = roundsMap[roundNumber] ?? {};
        final exercisesList = exercisesMap.values.toList()
          ..sort((a, b) => a.position.compareTo(b.position));
        if (exercisesList.isNotEmpty) {
          final existingTimestamps = _roundTimestamps[set.id]?[roundNumber];
          result.add(
            WorkoutCardioSetRecordBatchInput(
              workoutCardioSetId: set.id,
              roundNumber: roundNumber,
              startedAt: existingTimestamps?.startedAt ?? _startedAt,
              completedAt: existingTimestamps != null
                  ? existingTimestamps.completedAt
                  : _completedAt,
              totalRestSecs: _roundRestSecs[set.id]?[roundNumber] ?? 0,
              exercises: exercisesList,
            ),
          );
        }
      }
    }
    return result;
  }

  void _rebuildBatchSets() {
    setState(() {
      _cardioSets = _computeBatchSets();
    });
  }

  void _includeExercise({
    required WorkoutCardioSetDto set,
    required int roundNumber,
    required WorkoutCardioSetExerciseDto exercise,
    required bool isLastExerciseInRound,
    required bool isLastRoundInBlock,
  }) {
    final showExerciseRest =
        set.setType == CardioSetType.interval &&
        (!isLastExerciseInRound ||
            (!isLastRoundInBlock &&
                set.restSecs == 0 &&
                exercise.restSecs > 0));
    setState(() {
      _cardioExercises[set.id] ??= {};
      _cardioExercises[set.id]![roundNumber] ??= {};
      _cardioExercises[set.id]![roundNumber]![exercise.id] =
          WorkoutCardioSetExerciseRecordBatchInput(
            workoutCardioSetExerciseId: exercise.id,
            exerciseId: exercise.exerciseId,
            position: exercise.position,
            mode: exercise.mode,
            quantity: exercise.quantity,
            durationSecs: exercise.mode == CardioBaseMode.time
                ? exercise.quantity
                : 0,
            restSecs: showExerciseRest ? exercise.restSecs : 0,
            rpe: WorkoutSetExerciseDifficultyType.rpe.defaultValue,
          );
      _cardioSets = _computeBatchSets();
    });
  }

  void _removeExercise({
    required int setId,
    required int roundNumber,
    required int exerciseId,
  }) {
    setState(() {
      _cardioExercises[setId]?[roundNumber]?.remove(exerciseId);
      _cardioSets = _computeBatchSets();
    });
  }

  Future<void> _onSave() async {
    final selectedRecord = context
        .read<WorkoutRecordCubit>()
        .state
        .selectedWorkoutRecord;
    if (selectedRecord == null || selectedRecord.id != widget.workoutRecordId) {
      return;
    }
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

    await context.read<WorkoutRecordCubit>().batchUpdateWorkoutRecord(
      widget.workoutRecordId,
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
    AppSnackBar.showSuccess(context, 'Workout record saved.');
    if (context.canPop()) {
      context.pop();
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

    return BlocConsumer<WorkoutRecordCubit, WorkoutRecordState>(
      listenWhen: (previous, next) =>
          previous.selectedWorkoutRecord != next.selectedWorkoutRecord,
      listener: (context, state) {
        if (state.isLoading) {
          return;
        }
        if (state.selectedWorkoutRecord != null &&
            state.selectedWorkoutRecord!.id == widget.workoutRecordId) {
          setState(() {
            _populateInitialData();
            _ensureDefaults();
          });
          _rebuildBatchSets();
        }
      },
      builder: (context, state) {
        final hasMatchingRecord =
            state.selectedWorkoutRecord?.id == widget.workoutRecordId;

        if (!hasMatchingRecord) {
          if (state.isLoading) {
            return const AppSkeleton(
              enabled: true,
              child: WorkoutSkeletonPlaceholder(
                sectionTitle: 'Update Workout Record',
              ),
            );
          }
          return AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Unable to load workout record',
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: sizes.halfSpacing),
                Text(
                  state.error?.description ??
                      'The requested workout record could not be loaded.',
                  style: TextStyle(fontSize: sizes.fontSize, color: mutedColor),
                ),
                SizedBox(height: sizes.spacing),
                AppOutlinedButton(
                  isLoading: state.isLoading,
                  onPressed: () {
                    context.read<WorkoutRecordCubit>().getWorkoutRecord(
                      widget.workoutRecordId,
                    );
                  },
                  label: 'Retry',
                  icon: Icons.refresh,
                  fullWidth: true,
                ),
              ],
            ),
          );
        }

        final now = DateTime.now();
        final (startFirstDate, startLastDate) = _datePickerBounds(
          _startedAt,
          now,
        );
        final (endFirstDate, endLastDate) = _datePickerBounds(
          _completedAt,
          now,
        );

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
                              firstDate: startFirstDate,
                              lastDate: startLastDate,
                              prefixIcon: Icons.calendar_today,
                              filled: true,
                              isLoading: state.isLoading,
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
                              isLoading: state.isLoading,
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
                              firstDate: endFirstDate,
                              lastDate: endLastDate,
                              prefixIcon: Icons.event_available,
                              filled: true,
                              isLoading: state.isLoading,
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
                              isLoading: state.isLoading,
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
                        final roundExercisesMap =
                            _cardioExercises[set.id]?[roundNumber] ?? const {};
                        final lastLoggedExIndex = exercises.lastIndexWhere(
                          (e) => roundExercisesMap.containsKey(e.id),
                        );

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
                                final loggedEx = roundExercisesMap[exercise.id];
                                final showExerciseRest =
                                    (set.setType == CardioSetType.interval &&
                                        (!isLastExerciseInRound ||
                                            (!isLastRoundInBlock &&
                                                set.restSecs == 0 &&
                                                exercise.restSecs > 0))) ||
                                    (loggedEx?.restSecs ?? 0) > 0;
                                final showRoundRest =
                                    loggedEx != null &&
                                    exIndex == lastLoggedExIndex &&
                                    (!isFinalRoundOfWorkout ||
                                        (_roundRestSecs[set.id]?[roundNumber] ??
                                                0) >
                                            0);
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
                                        if (loggedEx != null)
                                          AppTextButton(
                                            label: 'Remove',
                                            uppercase: false,
                                            isDense: true,
                                            fontWeight: FontWeight.w600,
                                            isLoading: state.isLoading,
                                            onPressed: () => _removeExercise(
                                              setId: set.id,
                                              roundNumber: roundNumber,
                                              exerciseId: exercise.id,
                                            ),
                                          ),
                                      ],
                                    ),
                                    SizedBox(height: sizes.inputSpacing),
                                    if (loggedEx == null)
                                      Wrap(
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: sizes.halfSpacing,
                                        runSpacing: sizes.quarterSpacing,
                                        children: [
                                          Text(
                                            'Not logged — will not be saved.',
                                            style: TextStyle(
                                              fontSize: sizes.fontSize * 0.95,
                                              color: mutedColor,
                                            ),
                                          ),
                                          AppTextButton(
                                            label: 'Log exercise',
                                            uppercase: false,
                                            isDense: true,
                                            fontWeight: FontWeight.w600,
                                            isLoading: state.isLoading,
                                            onPressed: () => _includeExercise(
                                              set: set,
                                              roundNumber: roundNumber,
                                              exercise: exercise,
                                              isLastExerciseInRound:
                                                  isLastExerciseInRound,
                                              isLastRoundInBlock:
                                                  isLastRoundInBlock,
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      WorkoutCardioSetExerciseRecordForm(
                                        key: ValueKey(
                                          'cardio_update_${set.id}_${roundNumber}_${exercise.id}',
                                        ),
                                        isLoading: state.isLoading,
                                        mode: exercise.mode,
                                        unit: unit,
                                        initialQuantity: loggedEx.quantity,
                                        initialDurationSecs:
                                            loggedEx.durationSecs,
                                        initialRpe: loggedEx.rpe,
                                        showExerciseRest: showExerciseRest,
                                        initialExerciseRestSecs:
                                            loggedEx.restSecs,
                                        showRoundRest: showRoundRest,
                                        initialRoundRestSecs:
                                            _roundRestSecs[set
                                                .id]?[roundNumber] ??
                                            set.restSecs,
                                        onRoundRestSecsChanged: showRoundRest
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
                                                      position:
                                                          exercise.position,
                                                      mode: exercise.mode,
                                                      quantity: quantity,
                                                      durationSecs:
                                                          durationSecs,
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
              isLoading: state.isLoading,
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

(DateTime, DateTime) _datePickerBounds(DateTime initialDate, DateTime now) {
  final defaultFirstDate = DateTime(now.year - 1);
  final initialDay = DateTime(
    initialDate.year,
    initialDate.month,
    initialDate.day,
  );
  final firstDate = initialDay.isBefore(defaultFirstDate)
      ? initialDay
      : defaultFirstDate;
  final lastDate = initialDate.isAfter(now) ? initialDate : now;
  return (firstDate, lastDate);
}
