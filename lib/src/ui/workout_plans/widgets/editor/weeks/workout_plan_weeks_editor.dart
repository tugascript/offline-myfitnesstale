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
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_day_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_week_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/inputs/workout_plan_workout_batch_create_input.dart';
import '../../../../../data/repositories/workout_plans/utils/workout_plan_schedule_utils.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/sizes/data_display_sizes.dart';
import '../../../../core/widgets/editors/save_buttons.dart';
import '../../../../core/widgets/layout/dynamic_list_input.dart';
import '../../../../workouts/view_models/workout_cubit.dart';
import '../../../view_models/states/workout_plan_state.dart';
import '../../../view_models/workout_plan_cubit.dart';
import './workout_plan_editor_data.dart';
import './workout_plan_week_editor.dart';

class WorkoutPlanWeeksEditor extends StatefulWidget {
  final DataDisplaySizesList sizes;
  final int workoutPlanId;
  final int currentVersion;
  final WorkoutPlanScheduleType scheduleType;
  final List<WorkoutPlanWeekDto> initialWeeks;

  const WorkoutPlanWeeksEditor({
    super.key,
    required this.sizes,
    required this.workoutPlanId,
    required this.currentVersion,
    this.scheduleType = WorkoutPlanScheduleType.fixed,
    required this.initialWeeks,
  });

  @override
  State<WorkoutPlanWeeksEditor> createState() => _WorkoutPlanWeeksEditorState();
}

class _WorkoutPlanWeeksEditorState extends State<WorkoutPlanWeeksEditor> {
  List<WorkoutPlanWeekEditorData> _weeks = [];
  List<WorkoutPlanWeekEditorData> _baselineWeeks = [];
  String _baselineFingerprint = '';
  String _baselineSeed = '';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _resetFromWidget();
    context.read<WorkoutCubit>().getSelectionWorkouts(
      type: ExerciseType.strength,
    );
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanWeeksEditor oldWidget) {
    super.didUpdateWidget(oldWidget);

    final seed = _seedFromWidget();
    if (seed != _baselineSeed) {
      _resetFromWidget();
    }
  }

  String _seedFromWidget() {
    return '${widget.workoutPlanId}:${widget.currentVersion}:${widget.scheduleType.value}';
  }

  List<WorkoutPlanWeekEditorData> _mapWeeks(List<WorkoutPlanWeekDto> weeks) {
    return weeks.map(WorkoutPlanWeekEditorData.fromDto).toList();
  }

  List<WorkoutPlanWeekEditorData> _cloneWeeks(
    List<WorkoutPlanWeekEditorData> weeks,
  ) {
    return weeks.map((w) => w.copy()).toList();
  }

  void _resetFromWidget() {
    final mappedWeeks = _mapWeeks(widget.initialWeeks);
    _weeks = _cloneWeeks(mappedWeeks);
    _baselineWeeks = _cloneWeeks(mappedWeeks);
    _baselineFingerprint = _buildEditorFingerprint(_baselineWeeks);
    _baselineSeed = _seedFromWidget();
  }

  String _buildEditorFingerprint(List<WorkoutPlanWeekEditorData> weeks) {
    final sortedWeeks = _cloneWeeks(weeks)
      ..sort((a, b) => a.startWeek.compareTo(b.startWeek));

    final weekParts = sortedWeeks
        .map((week) {
          final sortedDays = week.days.map((d) => d.copy()).toList()
            ..sort((a, b) => a.day.compareTo(b.day));

          final dayParts = sortedDays
              .map((day) {
                final workoutParts = day.workouts
                    .map(
                      (workout) =>
                          '${workout.workoutId ?? 0}:${workout.timeOfDay?.value ?? ''}:${workout.isOptional ? 1 : 0}',
                    )
                    .join(',');
                return '${day.day}|${day.isRestDay ? 1 : 0}|${day.isOptional ? 1 : 0}|$workoutParts';
              })
              .join(';');

          return '${week.startWeek}-${week.endWeek}|${week.phase?.value ?? ''}|$dayParts';
        })
        .join('||');

    return weekParts;
  }

  String? _validateWeeks(List<WorkoutPlanWeekEditorData> weeks) {
    if (weeks.isEmpty) {
      return 'At least one week block is required';
    }

    final sortedWeeks = _cloneWeeks(weeks)
      ..sort((a, b) => a.startWeek.compareTo(b.startWeek));

    for (int i = 0; i < sortedWeeks.length; i++) {
      final week = sortedWeeks[i];

      if (week.startWeek < 1 ||
          week.endWeek < week.startWeek ||
          week.endWeek > week.startWeek + 11) {
        return 'Invalid week range. Each block must span 1 to 12 weeks';
      }

      if (i > 0) {
        final previous = sortedWeeks[i - 1];
        if (week.startWeek != previous.endWeek + 1) {
          return 'Week blocks must be contiguous and cannot overlap or leave gaps';
        }
      }

      final isMoving = widget.scheduleType == WorkoutPlanScheduleType.moving;
      final maxDays = WorkoutPlanScheduleUtils.maxDaysForWeekBlock(
        scheduleMode: isMoving
            ? WorkoutPlanWeekScheduleMode.moving
            : WorkoutPlanWeekScheduleMode.manual,
        startWeek: week.startWeek,
        endWeek: week.endWeek,
      );

      if (isMoving && week.days.isEmpty) {
        return 'A moving-days cycle must have at least 1 day';
      }

      if (week.days.length > maxDays) {
        return isMoving
            ? 'A moving-days cycle can have at most $maxDays days'
            : 'A week can have at most 7 days';
      }

      final seenDays = <int>{};
      for (final day in week.days) {
        if (day.day < 1 || day.day > maxDays) {
          return 'Day must be between 1 and $maxDays';
        }
        if (!seenDays.add(day.day)) {
          return 'Day numbers must be unique within a week';
        }

        if (day.isRestDay && day.isOptional) {
          return 'Rest days cannot be optional';
        }

        if (day.isRestDay && day.workouts.isNotEmpty) {
          return 'Rest days cannot have workouts';
        }

        if (!day.isRestDay &&
            (day.workouts.isEmpty || day.workouts.length > 3)) {
          return 'Workout days must include between 1 and 3 workouts';
        }

        if (!day.isRestDay && day.workouts.any((w) => w.workoutId == null)) {
          return 'All workouts must be selected before saving';
        }
      }
    }

    return null;
  }

  WorkoutPlanWeekScheduleMode _resolveScheduleMode(
    WorkoutPlanWeekEditorData week,
  ) {
    if (widget.scheduleType == WorkoutPlanScheduleType.moving) {
      return WorkoutPlanWeekScheduleMode.moving;
    }
    if (week.days.length == WorkoutPlanScheduleUtils.maxFixedDaysPerWeek) {
      return WorkoutPlanWeekScheduleMode.manual;
    }
    if (week.days.any((d) => d.isRestDay)) {
      return WorkoutPlanWeekScheduleMode.hybrid;
    }
    return WorkoutPlanWeekScheduleMode.automatic;
  }

  List<WorkoutPlanWeekBatchCreateInput> _toBatchInputs(
    List<WorkoutPlanWeekEditorData> weeks,
  ) {
    final sortedWeeks = _cloneWeeks(weeks)
      ..sort((a, b) => a.startWeek.compareTo(b.startWeek));

    return sortedWeeks.map((week) {
      final sortedDays = week.days.map((d) => d.copy()).toList()
        ..sort((a, b) => a.day.compareTo(b.day));

      return WorkoutPlanWeekBatchCreateInput(
        startWeek: week.startWeek,
        endWeek: week.endWeek,
        phase: week.phase,
        scheduleMode: _resolveScheduleMode(week),
        days: sortedDays.map((day) {
          return WorkoutPlanDayBatchCreateInput(
            day: day.day,
            isRestDay: day.isRestDay,
            isOptional: day.isRestDay ? false : day.isOptional,
            workouts: day.workouts
                .map(
                  (workout) => WorkoutPlanWorkoutBatchCreateInput(
                    workoutId: workout.workoutId!,
                    timeOfDay: workout.timeOfDay,
                    isOptional: day.isOptional || workout.isOptional,
                  ),
                )
                .toList(),
          );
        }).toList(),
      );
    }).toList();
  }

  void _showSnackBar(String message, {Color? backgroundColor}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: backgroundColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<WorkoutPlanCubit, WorkoutPlanState>(
      listenWhen: (previous, current) =>
          previous.selectedWorkoutPlan != current.selectedWorkoutPlan ||
          previous.isLoading != current.isLoading,
      builder: (context, state) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DynamicListInput<WorkoutPlanWeekEditorData>(
              filled: true,
              items: _weeks,
              fontSize: widget.sizes.fontSize,
              padding: widget.sizes.padding,
              spacing: widget.sizes.spacing,
              handlesPadding: widget.sizes.padding / 2,
              isLoading: state.isLoading || _isSaving,
              addLabel: 'Add Week Block',
              keyBuilder: (item) => ValueKey(item.internalId),
              onAdd: () {
                final previous = _weeks.lastOrNull;
                final int start = previous != null ? previous.endWeek + 1 : 1;
                final created = WorkoutPlanWeekEditorData(
                  startWeek: start,
                  endWeek: start,
                  initiallyExpanded: true,
                  days: [
                    WorkoutPlanDayEditorData(
                      day: 1,
                      isRestDay: false,
                      initiallyExpanded: true,
                      workouts: [],
                    ),
                  ],
                );
                setState(() {
                  _weeks.add(created);
                });
              },
              onChanged: (items) {
                final reorderedWeeks = <WorkoutPlanWeekEditorData>[];
                int currentStart = 1;
                for (final week in items) {
                  final span = week.endWeek - week.startWeek;
                  final updated = week.copy()
                    ..startWeek = currentStart
                    ..endWeek = currentStart + span;
                  reorderedWeeks.add(updated);
                  currentStart = updated.endWeek + 1;
                }
                setState(() {
                  _weeks = reorderedWeeks;
                });
              },
              itemBuilder: (context, index, week) {
                return WorkoutPlanWeekEditor(
                  sizes: widget.sizes,
                  isLoading: state.isLoading || _isSaving,
                  index: index,
                  scheduleType: widget.scheduleType,
                  week: week,
                  onChanged: (updatedWeek) {
                    final updatedWeeks = List<WorkoutPlanWeekEditorData>.from(
                      _weeks,
                    );
                    updatedWeeks[index] = updatedWeek;

                    // Cascade the week changes forward to maintain contiguous blocks
                    int currentStart = updatedWeek.endWeek + 1;
                    for (int i = index + 1; i < updatedWeeks.length; i++) {
                      final nextWeek = updatedWeeks[i];
                      final span = nextWeek.endWeek - nextWeek.startWeek;
                      updatedWeeks[i] = nextWeek.copy()
                        ..startWeek = currentStart
                        ..endWeek = currentStart + span;
                      currentStart = updatedWeeks[i].endWeek + 1;
                    }

                    setState(() {
                      _weeks = updatedWeeks;
                    });
                  },
                );
              },
            ),
            SizedBox(height: widget.sizes.spacing / 2),
            SaveButtons(
              sizes: widget.sizes,
              isLoading: state.isLoading || _isSaving,
              onCancel: () {
                if (_isSaving || state.isLoading) {
                  return;
                }

                if (context.canPop()) {
                  context.pop();
                  return;
                }

                context.go("/workout-plans/${widget.workoutPlanId}");
              },
              onSave: () async {
                if (_isSaving || state.isLoading) {
                  return;
                }

                final validationError = _validateWeeks(_weeks);
                if (validationError != null) {
                  _showSnackBar(validationError, backgroundColor: Colors.red);
                  return;
                }

                final currentFingerprint = _buildEditorFingerprint(_weeks);
                if (currentFingerprint == _baselineFingerprint) {
                  if (context.canPop()) {
                    context.pop();
                    return;
                  }

                  context.go("/workout-plans/${widget.workoutPlanId}");
                  return;
                }

                setState(() {
                  _isSaving = true;
                });

                await context
                    .read<WorkoutPlanCubit>()
                    .createWorkoutPlanVersionWithWeeks(
                      workoutPlanId: widget.workoutPlanId,
                      weeks: _toBatchInputs(_weeks),
                    );

                if (context.mounted) {
                  if (context.read<WorkoutPlanCubit>().state.error != null) {
                    setState(() {
                      _isSaving = false;
                    });
                    return;
                  }

                  if (context.canPop()) {
                    context.pop();
                    return;
                  }

                  context.go("/workout-plans/${widget.workoutPlanId}");
                }
              },
            ),
          ],
        );
      },
      listener: (context, state) {
        if (state.isLoading) {
          return;
        }

        if (state.error != null) {
          _showSnackBar(state.error!.description, backgroundColor: Colors.red);
        }
      },
    );
  }
}
