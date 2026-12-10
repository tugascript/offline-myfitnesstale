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

import '../../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../../data/repositories/workouts/dtos/workout_set_exercise_dto.dart';
import '../../../../data/repositories/workouts/inputs/workout_record_batch_input.dart';
import '../../../../data/repositories/workouts/inputs/workout_set_exercise_record_batch_input.dart';
import '../../../../data/repositories/workouts/inputs/workout_set_record_batch_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import '../../../workout_plans/view_models/workout_plan_record_cubit.dart';
import '../../view_models/states/workout_record_state.dart';
import '../../view_models/workout_record_cubit.dart';
import './workout_set_exercise_option_choice.dart';
import './workout_set_exercise_option_modal.dart';
import './workout_set_exercise_record_form.dart';

class CreateWorkoutRecordEditor extends StatefulWidget {
  final Units units;

  final int workoutId;
  final int version;
  final List<WorkoutSetDto> sets;
  final int? workoutPlanRecordId;
  final int? week;
  final int? day;
  final int? workoutPosition;

  const CreateWorkoutRecordEditor({
    super.key,
    required this.units,
    required this.workoutId,
    required this.version,
    required this.sets,
    this.workoutPlanRecordId,
    this.week,
    this.day,
    this.workoutPosition,
  });

  @override
  State<CreateWorkoutRecordEditor> createState() =>
      _CreateWorkoutRecordEditorState();
}

class _CreateWorkoutRecordEditorState extends State<CreateWorkoutRecordEditor> {
  // Map of WorkoutSetId -> Map of IterationNumber -> Map of WorkoutSetExerciseId -> SetExerciseRecord
  final Map<int, Map<int, Map<int, WorkoutSetExerciseRecordBatchInput>>>
  _setExercises = {};

  /// WorkoutSetExerciseId -> selected exerciseId for all sets in its group.
  final Map<int, int> _selectedExerciseIds = {};

  final _formKey = GlobalKey<FormState>();

  List<WorkoutSetRecordBatchInput> _sets = [];
  DateTime _startedAt = DateTime.now().subtract(const Duration(hours: 1));
  DateTime _completedAt = DateTime.now();
  bool _isSubmitting = false;

  /// WorkoutSetId -> iteration number -> rest seconds after that round
  final Map<int, Map<int, int>> _iterationRestSecs = {};

  /// Optional iterations (set id -> iteration numbers) the user chose not to log.
  final Map<int, Set<int>> _skippedOptionalIterations = {};

  @override
  void initState() {
    super.initState();
    for (final set in widget.sets) {
      _setExercises[set.id] = {};
      _iterationRestSecs[set.id] = {};
      for (final exercise in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
        _selectedExerciseIds[exercise.id] = exercise.exerciseId;
      }
      final int iterations = set.maxSets ?? set.minSets;
      for (int i = 1; i <= iterations; i++) {
        _setExercises[set.id]![i] = {};
        _iterationRestSecs[set.id]![i] = set.recommendedRestSecs;
      }
    }
  }

  Future<void> _onSave() async {
    if (_isSubmitting) return;
    if (_completedAt.isBefore(_startedAt)) {
      AppSnackBar.showError(context, 'End time must be after start time.');
      return;
    }
    if (_sets.isEmpty) {
      AppSnackBar.showError(context, 'Please log at least one set.');
      return;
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
              sets: _sets,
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

  void _updateChanges() {
    final List<WorkoutSetRecordBatchInput> result = [];
    for (final set in widget.sets) {
      final iterationsMap = _setExercises[set.id] ?? {};
      for (final entry in iterationsMap.entries) {
        final iterationNumber = entry.key;
        final exercisesMap = entry.value;

        final exercisesList = exercisesMap.values.toList()
          ..sort((a, b) => a.position.compareTo(b.position));

        if (exercisesList.isNotEmpty) {
          result.add(
            WorkoutSetRecordBatchInput(
              workoutSetId: set.id,
              setNumber: iterationNumber,
              startedAt: _startedAt,
              completedAt: _completedAt,
              totalRestSecs: _iterationRestSecs[set.id]?[iterationNumber] ?? 0,
              exercises: exercisesList,
            ),
          );
        }
      }
    }
    setState(() {
      _sets = result;
    });
  }

  bool _iterationIsOptional(WorkoutSetDto set, int iterationNumber) {
    final max = set.maxSets;
    if (max == null || max <= set.minSets) return false;
    return iterationNumber > set.minSets;
  }

  void _skipOptionalIteration(WorkoutSetDto set, int iterationNumber) {
    setState(() {
      _skippedOptionalIterations
          .putIfAbsent(set.id, () => <int>{})
          .add(iterationNumber);
      _setExercises[set.id]![iterationNumber] = {};
    });
    _updateChanges();
  }

  void _includeOptionalIteration(WorkoutSetDto set, int iterationNumber) {
    setState(() {
      _skippedOptionalIterations[set.id]?.remove(iterationNumber);
    });
    _updateChanges();
  }

  void _selectExerciseOption({
    required WorkoutSetDto set,
    required WorkoutSetExerciseDto exercise,
    required int newExerciseId,
  }) {
    if (!WorkoutSetExerciseOptionChoice.isAllowedExerciseId(
      exercise,
      newExerciseId,
    )) {
      return;
    }
    if ((_selectedExerciseIds[exercise.id] ?? exercise.exerciseId) ==
        newExerciseId) {
      return;
    }

    setState(() {
      _selectedExerciseIds[exercise.id] = newExerciseId;
      final iterationsMap = _setExercises[set.id];
      if (iterationsMap != null) {
        for (final exercisesMap in iterationsMap.values) {
          final existing = exercisesMap[exercise.id];
          if (existing != null) {
            exercisesMap[exercise.id] = WorkoutSetExerciseRecordBatchInput(
              workoutSetExerciseId: existing.workoutSetExerciseId,
              exerciseId: newExerciseId,
              position: existing.position,
              weight: existing.weight,
              reps: existing.reps,
              difficulty: existing.difficulty,
            );
          }
        }
      }
    });
    _updateChanges();
  }

  Future<void> _openExerciseOptionPicker({
    required WorkoutSetDto set,
    required WorkoutSetExerciseDto exercise,
  }) async {
    final choices = WorkoutSetExerciseOptionChoice.fromSetExercise(exercise);
    if (choices.length <= 1) return;

    final currentSelectedId =
        _selectedExerciseIds[exercise.id] ?? exercise.exerciseId;
    final pickedId = await WorkoutSetExerciseOptionModal.show(
      context: context,
      choices: choices,
      selectedExerciseId: currentSelectedId,
    );
    if (!mounted || pickedId == null) return;
    _selectExerciseOption(
      set: set,
      exercise: exercise,
      newExerciseId: pickedId,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sets.isEmpty) {
      return const Text('No sets found for this workout.');
    }

    final sizes = context.appSizes;
    final colors = context.appColors;
    final theme = context.appTheme;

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
                mainAxisAlignment: MainAxisAlignment.start,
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
                                _updateChanges();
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
                                _updateChanges();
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
                                _updateChanges();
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
                                _updateChanges();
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
            ...widget.sets.map<Widget>((set) {
              final exercises = set.exercises;
              if (exercises == null || exercises.isEmpty) {
                return const SizedBox.shrink();
              }

              final int prevTotalSets = widget.sets
                  .take(widget.sets.indexOf(set))
                  .fold(0, (sum, set) => sum + (set.maxSets ?? set.minSets));
              final int totalSets = (set.maxSets ?? set.minSets) * set.position;
              final int iterations = set.maxSets ?? set.minSets;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.repeat, size: sizes.iconSm),
                      Flexible(
                        child: Text(
                          ' Sets ${prevTotalSets + 1} - ${prevTotalSets + totalSets}',
                          style: TextStyle(
                            fontSize: sizes.subtitleFontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: sizes.spacing),
                  AppCard(
                    margin: EdgeInsets.only(bottom: sizes.spacing),
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: List<Widget>.generate(iterations, (
                        iterationIndex,
                      ) {
                        final iterationNumber = iterationIndex + 1;
                        final optional = _iterationIsOptional(
                          set,
                          iterationNumber,
                        );
                        final skipped =
                            _skippedOptionalIterations[set.id]?.contains(
                              iterationNumber,
                            ) ??
                            false;

                        return Padding(
                          padding: EdgeInsets.all(sizes.padding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Text(
                                      optional
                                          ? 'Set $iterationNumber (optional)'
                                          : 'Set $iterationNumber',
                                      style: TextStyle(
                                        fontSize: sizes.fontSize,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  if (optional && !skipped)
                                    AppTextButton(
                                      label: 'Skip',
                                      uppercase: false,
                                      isDense: true,
                                      fontWeight: FontWeight.w600,
                                      isLoading: isLoading,
                                      onPressed: () => _skipOptionalIteration(
                                        set,
                                        iterationNumber,
                                      ),
                                    ),
                                  if (optional && skipped)
                                    AppTextButton(
                                      label: 'Log this set',
                                      uppercase: false,
                                      isDense: true,
                                      fontWeight: FontWeight.w600,
                                      isLoading: isLoading,
                                      onPressed: () =>
                                          _includeOptionalIteration(
                                            set,
                                            iterationNumber,
                                          ),
                                    ),
                                ],
                              ),
                              SizedBox(height: sizes.spacing),
                              if (optional && skipped) ...[
                                Text(
                                  'This set will not be saved.',
                                  style: TextStyle(
                                    fontSize: sizes.fontSize * 0.95,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ] else
                                ...exercises.asMap().entries.map((entry) {
                                  final index = entry.key;
                                  final exercise = entry.value;

                                  final loggedEx =
                                      _setExercises[set
                                          .id]?[iterationNumber]?[exercise.id];
                                  final selectedChoice =
                                      WorkoutSetExerciseOptionChoice.resolveSelected(
                                        exercise,
                                        _selectedExerciseIds[exercise.id],
                                      );
                                  final canChangeExercise =
                                      iterationNumber == 1 &&
                                      WorkoutSetExerciseOptionChoice.hasAlternatives(
                                        exercise,
                                      );

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          AppDetailNumber(number: index + 1),
                                          SizedBox(width: sizes.spacing),
                                          Text(
                                            Formatters.formatReps(
                                              minReps: exercise.minReps,
                                              toMax: exercise.toMaxReps,
                                              maxReps: exercise.maxReps,
                                            ),
                                            style: TextStyle(
                                              fontSize: sizes.fontSize,
                                              color: colors.textSubtle,
                                            ),
                                          ),
                                          Icon(
                                            Icons.close,
                                            size: sizes.fontSize * 0.9,
                                            color: colors.textSubtle,
                                          ),
                                          Flexible(
                                            child: Text(
                                              ' ${selectedChoice.name}',
                                              style: TextStyle(
                                                fontSize: sizes.fontSize,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              softWrap: true,
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 2,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (canChangeExercise) ...[
                                        SizedBox(height: sizes.quarterSpacing),
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: AppTextButton(
                                            isLoading: isLoading,
                                            isDense: true,
                                            isSecondary: true,
                                            icon: Icons.swap_horiz,
                                            label: 'Change exercise',
                                            onPressed: () =>
                                                _openExerciseOptionPicker(
                                                  set: set,
                                                  exercise: exercise,
                                                ),
                                          ),
                                        ),
                                      ],
                                      SizedBox(height: sizes.inputSpacing),
                                      WorkoutSetExerciseRecordForm(
                                        key: ValueKey(
                                          '${set.id}_${iterationNumber}_${exercise.id}',
                                        ),
                                        units: widget.units,
                                        isLoading: isLoading,
                                        initialWeight: loggedEx?.weight ?? 0,
                                        initialReps: loggedEx?.reps ?? 0,
                                        initialDifficulty:
                                            loggedEx?.difficulty.value ?? 8,
                                        initialDifficultyType:
                                            loggedEx?.difficulty.type ??
                                            WorkoutSetExerciseDifficultyType
                                                .rpe,
                                        showIterationRest:
                                            index == exercises.length - 1 &&
                                            iterationNumber != iterations,
                                        initialRestSecs:
                                            _iterationRestSecs[set
                                                .id]?[iterationNumber] ??
                                            set.recommendedRestSecs,
                                        onRestSecsChanged:
                                            index == exercises.length - 1
                                            ? (secs) {
                                                setState(() {
                                                  _iterationRestSecs[set
                                                          .id]![iterationNumber] =
                                                      secs;
                                                });
                                                _updateChanges();
                                              }
                                            : null,
                                        onValuesChanged:
                                            ({
                                              required double weight,
                                              required int reps,
                                              required WorkoutSetExerciseDifficulty
                                              difficulty,
                                            }) {
                                              setState(() {
                                                _setExercises[set
                                                    .id]![iterationNumber]![exercise
                                                    .id] = WorkoutSetExerciseRecordBatchInput(
                                                  workoutSetExerciseId:
                                                      exercise.id,
                                                  exerciseId:
                                                      _selectedExerciseIds[exercise
                                                          .id] ??
                                                      exercise.exerciseId,
                                                  position: exercise.position,
                                                  weight:
                                                      widget.units ==
                                                          Units.metric
                                                      ? Converters.kgToGrams(
                                                          weight,
                                                        )
                                                      : Converters.lbsToGrams(
                                                          weight,
                                                        ),
                                                  reps: reps,
                                                  difficulty: difficulty,
                                                );
                                              });
                                              _updateChanges();
                                            },
                                      ),
                                      if (index < exercises.length - 1)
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
