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
import '../../../../data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import '../../../../data/repositories/workouts/inputs/workout_record_batch_input.dart';
import '../../../../data/repositories/workouts/inputs/workout_set_exercise_record_batch_input.dart';
import '../../../../data/repositories/workouts/inputs/workout_set_record_batch_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/json_data.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/detail_number.dart';
import '../../../core/widgets/layout/app_outlined_button.dart';
import '../../../core/widgets/layout/app_text_form_field.dart';
import '../../view_models/states/workout_record_state.dart';
import '../../view_models/workout_record_cubit.dart';
import './workout_set_exercise_option_choice.dart';
import './workout_set_exercise_record_form.dart';

class UpdateWorkoutRecordEditor extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final Units units;
  final List<WorkoutSetDto> sets;
  final int workoutId;
  final int version;
  final int workoutRecordId;

  const UpdateWorkoutRecordEditor({
    super.key,
    required this.sizes,
    required this.units,
    required this.sets,
    required this.workoutId,
    required this.version,
    required this.workoutRecordId,
  });

  @override
  State<UpdateWorkoutRecordEditor> createState() =>
      _UpdateWorkoutRecordEditorState();
}

class _UpdateWorkoutRecordEditorState extends State<UpdateWorkoutRecordEditor> {
  // Map of WorkoutSetId -> Map of IterationNumber -> Map of WorkoutSetExerciseId -> SetExerciseRecord
  final Map<int, Map<int, Map<int, WorkoutSetExerciseRecordBatchInput>>>
  _setExercises = {};

  final _formKey = GlobalKey<FormState>();
  final _startTimeController = TextEditingController();
  final _endTimeController = TextEditingController();

  List<WorkoutSetRecordBatchInput> _sets = [];
  DateTime _startedAt = DateTime.now().subtract(const Duration(hours: 1));
  DateTime _completedAt = DateTime.now();

  /// WorkoutSetId -> iteration number -> rest seconds after that round
  final Map<int, Map<int, int>> _iterationRestSecs = {};

  /// Optional iterations (set id -> iteration numbers) the user chose not to log.
  final Map<int, Set<int>> _skippedOptionalIterations = {};

  /// WorkoutSetExerciseId -> recorded (or default) ExerciseId for that slot.
  final Map<int, int> _selectedExerciseIds = {};

  /// WorkoutSetExerciseId -> exercise name from the loaded record (fallback if
  /// the recorded exercise isn't loaded on template options).
  final Map<int, String> _recordedExerciseNames = {};

  void _initDefaultSelectedExerciseIds() {
    for (final set in widget.sets) {
      for (final exercise in set.exercises ?? const <WorkoutSetExerciseDto>[]) {
        _selectedExerciseIds.putIfAbsent(
          exercise.id,
          () => exercise.exerciseId,
        );
      }
    }
  }

  String _resolveExerciseDisplayName(WorkoutSetExerciseDto exercise) {
    final selectedId = _selectedExerciseIds[exercise.id] ?? exercise.exerciseId;
    final recordedName = _recordedExerciseNames[exercise.id];
    final resolved = WorkoutSetExerciseOptionChoice.resolveSelected(
      exercise,
      selectedId,
    );
    if (resolved.exerciseId == selectedId && resolved.exercise != null) {
      return resolved.name;
    }
    return recordedName ?? resolved.name;
  }

  void _populateInitialData() {
    final record = context
        .read<WorkoutRecordCubit>()
        .state
        .selectedWorkoutRecord;

    if (record == null || record.id != widget.workoutRecordId) {
      return;
    }

    _startedAt = record.startedAt;
    _completedAt = record.completedAt ?? DateTime.now();
    _selectedExerciseIds.clear();
    _recordedExerciseNames.clear();
    _initDefaultSelectedExerciseIds();

    final sortedSetRecords = List.of(record.setRecords ?? const [])
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
    final seenSlots = <int>{};

    for (final setRecord in sortedSetRecords) {
      final setId = setRecord.workoutSetId;
      final iterationNumber = setRecord.setNumber;

      _iterationRestSecs[setId] ??= {};
      _iterationRestSecs[setId]![iterationNumber] =
          setRecord.totalRestSecs ?? 0;

      final setDto = widget.sets.firstWhere(
        (s) => s.id == setId,
        orElse: () => widget.sets.first,
      );

      final setDtos =
          setRecord.setExerciseRecords ?? <WorkoutSetExerciseRecordDto>[];
      for (final exRecord in setDtos) {
        if (seenSlots.add(exRecord.workoutSetExerciseId)) {
          _selectedExerciseIds[exRecord.workoutSetExerciseId] =
              exRecord.exerciseId;
          final recordedName = exRecord.exercise?.name;
          if (recordedName != null) {
            _recordedExerciseNames[exRecord.workoutSetExerciseId] =
                recordedName;
          }
        }
        final slotExerciseId =
            _selectedExerciseIds[exRecord.workoutSetExerciseId] ??
            exRecord.exerciseId;

        int position = 0;
        if (setDto.exercises != null) {
          final idx = setDto.exercises!.indexWhere(
            (e) => e.id == exRecord.workoutSetExerciseId,
          );
          if (idx != -1) {
            position = setDto.exercises![idx].position;
          }
        }

        _setExercises[setId] ??= {};
        _setExercises[setId]![iterationNumber] ??= {};
        _setExercises[setId]![iterationNumber]![exRecord.workoutSetExerciseId] =
            WorkoutSetExerciseRecordBatchInput(
              workoutSetExerciseId: exRecord.workoutSetExerciseId,
              exerciseId: slotExerciseId,
              position: position,
              weight: exRecord.weightGrams,
              reps: exRecord.reps,
              difficulty: exRecord.difficulty,
            );
      }
    }

    for (final setEntry in _setExercises.values) {
      for (final iterationEntry in setEntry.values) {
        for (final slotId in iterationEntry.keys.toList()) {
          final existing = iterationEntry[slotId]!;
          final slotExerciseId = _selectedExerciseIds[slotId];
          if (slotExerciseId != null && existing.exerciseId != slotExerciseId) {
            iterationEntry[slotId] = WorkoutSetExerciseRecordBatchInput(
              workoutSetExerciseId: existing.workoutSetExerciseId,
              exerciseId: slotExerciseId,
              position: existing.position,
              weight: existing.weight,
              reps: existing.reps,
              difficulty: existing.difficulty,
            );
          }
        }
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _initDefaultSelectedExerciseIds();
    _populateInitialData();
    _startTimeController.text = _formatDateTime(widget.units, _startedAt);
    _endTimeController.text = _formatDateTime(widget.units, _completedAt);
    for (final set in widget.sets) {
      _setExercises[set.id] ??= {};
      _iterationRestSecs[set.id] ??= {};
      final int iterations = set.maxSets ?? set.minSets;
      for (int i = 1; i <= iterations; i++) {
        _setExercises[set.id]![i] ??= {};
        _iterationRestSecs[set.id]![i] ??= set.recommendedRestSecs;
      }
    }
  }

  @override
  void dispose() {
    _startTimeController.dispose();
    _endTimeController.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    if (_sets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log at least one set.')),
      );
      return;
    }

    await context.read<WorkoutRecordCubit>().batchUpdateWorkoutRecord(
      widget.workoutRecordId,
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err.description)));
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Workout record saved.')));
    context.pop();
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

  @override
  Widget build(BuildContext context) {
    if (widget.sets.isEmpty) {
      return const Text('No sets found for this workout.');
    }

    return BlocConsumer<WorkoutRecordCubit, WorkoutRecordState>(
      listenWhen: (previous, next) =>
          previous.selectedWorkoutRecord != next.selectedWorkoutRecord,
      listener: (context, state) {
        if (state.isLoading) {
          return;
        }
        if (state.error != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.error!.description)));
          return;
        }
        if (state.selectedWorkoutRecord != null &&
            state.selectedWorkoutRecord!.id == widget.workoutRecordId) {
          setState(() {
            _populateInitialData();
            _startTimeController.text = _formatDateTime(
              widget.units,
              _startedAt,
            );
            _endTimeController.text = _formatDateTime(
              widget.units,
              _completedAt,
            );
            for (final set in widget.sets) {
              _setExercises[set.id] ??= {};
              _iterationRestSecs[set.id] ??= {};
              final int iterations = set.maxSets ?? set.minSets;
              for (int i = 1; i <= iterations; i++) {
                _setExercises[set.id]![i] ??= {};
                _iterationRestSecs[set.id]![i] ??= set.recommendedRestSecs;
              }
            }
          });
          _updateChanges();
        }
      },
      builder: (context, state) {
        final repsGrey =
            Theme.of(context).colorScheme.brightness == Brightness.dark
            ? Colors.grey.shade400
            : Colors.grey.shade600;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: EdgeInsets.all(widget.sizes.padding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Text(
                      'Duration',
                      style: TextStyle(
                        fontSize: widget.sizes.subtitleFontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: widget.sizes.spacing),
                    Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          AppTextFormField(
                            fontSize: widget.sizes.fontSize,
                            padding: widget.sizes.padding,
                            labelText: "Start Time",
                            controller: _startTimeController,
                            readOnly: true,
                            filled: true,
                            isLoading: state.isLoading,
                            onTap: () async {
                              final now = DateTime.now();
                              final date = await showDatePicker(
                                context: context,
                                initialDate: _startedAt,
                                firstDate: DateTime(now.year - 1),
                                lastDate: now,
                              );
                              if (date != null && context.mounted) {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay.fromDateTime(
                                    _startedAt,
                                  ),
                                );
                                if (time != null) {
                                  setState(() {
                                    _startedAt = DateTime(
                                      date.year,
                                      date.month,
                                      date.day,
                                      time.hour,
                                      time.minute,
                                    );
                                    _startTimeController.text = _formatDateTime(
                                      widget.units,
                                      _startedAt,
                                    );
                                  });
                                  _updateChanges();
                                }
                              }
                            },
                            prefixIcon: Icon(
                              Icons.calendar_today,
                              size: widget.sizes.fontSize * 1.2,
                            ),
                          ),
                          SizedBox(height: widget.sizes.inputSpacing),
                          AppTextFormField(
                            fontSize: widget.sizes.fontSize,
                            padding: widget.sizes.padding,
                            labelText: "End Time",
                            controller: _endTimeController,
                            filled: true,
                            readOnly: true,
                            isLoading: state.isLoading,
                            onTap: () async {
                              final now = DateTime.now();
                              final date = await showDatePicker(
                                context: context,
                                initialDate: _completedAt,
                                firstDate: DateTime(now.year - 1),
                                lastDate: now,
                              );
                              if (date != null && context.mounted) {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay.fromDateTime(
                                    _completedAt,
                                  ),
                                );
                                if (time != null) {
                                  setState(() {
                                    _completedAt = DateTime(
                                      date.year,
                                      date.month,
                                      date.day,
                                      time.hour,
                                      time.minute,
                                    );
                                    _endTimeController.text = _formatDateTime(
                                      widget.units,
                                      _completedAt,
                                    );
                                  });
                                  _updateChanges();
                                }
                              }
                            },
                            prefixIcon: Icon(
                              Icons.event_available,
                              size: widget.sizes.fontSize * 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: widget.sizes.spacing),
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
                      Icon(Icons.repeat, size: widget.sizes.fontSize * 1.2),
                      Text(
                        ' Sets ${prevTotalSets + 1} - ${prevTotalSets + totalSets}',
                        style: TextStyle(
                          fontSize: widget.sizes.subtitleFontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: widget.sizes.spacing),
                  Card(
                    margin: EdgeInsets.only(bottom: widget.sizes.spacing),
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
                          padding: EdgeInsets.all(widget.sizes.padding),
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
                                        fontSize: widget.sizes.fontSize,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  if (optional && !skipped)
                                    TextButton(
                                      onPressed: state.isLoading
                                          ? null
                                          : () => _skipOptionalIteration(
                                              set,
                                              iterationNumber,
                                            ),
                                      child: Text(
                                        'Skip',
                                        style: TextStyle(
                                          fontSize: widget.sizes.fontSize,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  if (optional && skipped)
                                    TextButton(
                                      onPressed: state.isLoading
                                          ? null
                                          : () => _includeOptionalIteration(
                                              set,
                                              iterationNumber,
                                            ),
                                      child: Text(
                                        'Log this set',
                                        style: TextStyle(
                                          fontSize: widget.sizes.fontSize,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              SizedBox(height: widget.sizes.spacing),
                              if (optional && skipped) ...[
                                Text(
                                  'This set will not be saved.',
                                  style: TextStyle(
                                    fontSize: widget.sizes.fontSize * 0.95,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ] else
                                ...exercises.asMap().entries.map((entry) {
                                  final index = entry.key;
                                  final exercise = entry.value;

                                  final loggedEx =
                                      _setExercises[set
                                          .id]?[iterationNumber]?[exercise.id];

                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          DetailNumber(
                                            number: index + 1,
                                            fontSize: widget.sizes.fontSize,
                                          ),
                                          SizedBox(width: widget.sizes.spacing),
                                          Text(
                                            Formatters.formatReps(
                                              minReps: exercise.minReps,
                                              toMax: exercise.toMaxReps,
                                              maxReps: exercise.maxReps,
                                            ),
                                            style: TextStyle(
                                              fontSize: widget.sizes.fontSize,
                                              color: repsGrey,
                                            ),
                                          ),
                                          Icon(
                                            Icons.close,
                                            size: widget.sizes.fontSize * 0.9,
                                            color: repsGrey,
                                          ),
                                          Flexible(
                                            child: Text(
                                              ' ${_resolveExerciseDisplayName(exercise)}',
                                              style: TextStyle(
                                                fontSize: widget.sizes.fontSize,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              softWrap: true,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(
                                        height: widget.sizes.inputSpacing,
                                      ),
                                      WorkoutSetExerciseRecordForm(
                                        key: ValueKey(
                                          '${set.id}_${iterationNumber}_${exercise.id}',
                                        ),
                                        sizes: widget.sizes,
                                        units: widget.units,
                                        isLoading: state.isLoading,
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
                                              final selectedExerciseId =
                                                  _selectedExerciseIds[exercise
                                                      .id] ??
                                                  exercise.exerciseId;
                                              setState(() {
                                                _setExercises[set
                                                    .id]![iterationNumber]![exercise
                                                    .id] = WorkoutSetExerciseRecordBatchInput(
                                                  workoutSetExerciseId:
                                                      exercise.id,
                                                  exerciseId:
                                                      selectedExerciseId,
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
                                        SizedBox(height: widget.sizes.spacing),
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
            SizedBox(height: widget.sizes.spacing),
            AppOutlinedButton(
              sizes: widget.sizes,
              isLoading: state.isLoading,
              onPressed: _onSave,
              label: 'Save workout record',
              icon: Icons.save,
            ),
          ],
        );
      },
    );
  }
}

String _formatDateTime(Units unit, DateTime dateTime) {
  switch (unit) {
    case Units.metric:
      return DateFormat("dd/MM/yyyy HH:mm").format(dateTime);
    case Units.imperial:
      return DateFormat("MM/dd/yyyy hh:mm a").format(dateTime);
  }
}
