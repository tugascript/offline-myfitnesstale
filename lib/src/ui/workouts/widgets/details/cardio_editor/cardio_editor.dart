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

import '../../../../../data/repositories/workouts/inputs/workout_input.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import '../../../../../data/repositories/workouts/inputs/workout_cardio_set_exercise_upsert_input.dart';
import '../../../../../data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../view_models/states/workout_state.dart';
import '../../../view_models/workout_cubit.dart';
import './cardio_set_editor.dart';
import './cardio_set_editor_data.dart';

import '../../../../common/editor_item.dart';
import '../../../../common/editor_workspace.dart';

class CardioEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget? header;
  final bool editingHeader;
  final int workoutId;
  final List<WorkoutCardioSetDto> initialSets;

  const CardioEditor({
    super.key,
    this.creation,
    this.restoreMetadata,
    this.header,
    this.editingHeader = false,
    this.revision = 0,
    required this.workoutId,
    required this.initialSets,
  });

  @override
  State<CardioEditor> createState() => _CardioEditorState();
}

class _CardioEditorState extends State<CardioEditor> {
  late List<WorkoutCardioSetDto> _lastSyncedCardioSets;
  late List<CardioSetEditorData> _displayedSets;
  bool _isCompleting = false;

  @override
  void initState() {
    super.initState();
    _lastSyncedCardioSets = List<WorkoutCardioSetDto>.unmodifiable(
      widget.initialSets,
    );
    _displayedSets = _mapSets(_lastSyncedCardioSets);
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.cardio,
    );
  }

  @override
  void didUpdateWidget(covariant CardioEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutId != widget.workoutId) {
      _lastSyncedCardioSets = List<WorkoutCardioSetDto>.unmodifiable(
        widget.initialSets,
      );
      _displayedSets = _mapSets(_lastSyncedCardioSets);
    }
  }

  List<CardioSetEditorData> _mapSets(List<WorkoutCardioSetDto> sets) {
    return sets.map((set) {
      return CardioSetEditorData(
        id: set.id,
        position: set.position,
        setType: set.setType,
        restSecs: set.restSecs,
        rounds: set.rounds,
        exercises: (set.exercises ?? []).map((exercise) {
          final details = exercise.exercise
              ?.getDetails<CardioExerciseDetails>();
          return CardioSetExerciseEditorData(
            id: exercise.id,
            position: exercise.position,
            exerciseId: exercise.exerciseId,
            exerciseName: exercise.exercise?.name,
            exerciseDefaultMode: details?.defaultMode,
            exerciseUnitType: details?.unitType,
            exerciseUnit: details?.unit,
            mode: exercise.mode,
            quantity: exercise.quantity,
            restSecs: exercise.restSecs,
          );
        }).toList(),
      );
    }).toList();
  }

  List<CardioSetEditorData> _normalizeSetPositions(
    List<CardioSetEditorData> sets,
  ) {
    for (int i = 0; i < sets.length; i++) {
      sets[i].position = i + 1;
      for (int j = 0; j < sets[i].exercises.length; j++) {
        sets[i].exercises[j].position = j + 1;
      }
    }
    return sets;
  }

  void _showValidationError(String message) {
    AppSnackBar.showError(context, message);
  }

  final _invalidKey = GlobalKey();
  bool _invalid(CardioSetEditorData v) =>
      v.exercises.isEmpty ||
      v.exercises.any((e) => e.exerciseId == null || e.quantity <= 0);
  Future<bool> _onComplete() async {
    final invalid = _invalidKey.currentContext;
    if (invalid != null) {
      await Scrollable.ensureVisible(invalid, alignment: 0.5);
      if (!mounted) return false;
    }
    if (widget.workoutId == 0 && _displayedSets.isEmpty) {
      AppSnackBar.showError(context, 'Add an exercise before saving.');
      return false;
    }
    if (_isCompleting) {
      return false;
    }

    if (_displayedSets.isEmpty) {
      _showValidationError('Add at least one set before completing.');
      return false;
    }

    if (_displayedSets.any((set) => set.exercises.isEmpty)) {
      _showValidationError('All sets must include at least one exercise.');
      return false;
    }

    if (_displayedSets.any(
      (set) => set.exercises.any((exercise) => exercise.exerciseId == null),
    )) {
      _showValidationError('Select a cardio exercise for all set exercises.');
      return false;
    }

    if (_displayedSets.any(
      (set) => set.exercises.any((exercise) => exercise.quantity <= 0),
    )) {
      _showValidationError('All exercises must have a quantity above 0.');
      return false;
    }

    setState(() {
      _isCompleting = true;
    });

    final normalizedSets = _normalizeSetPositions(
      List<CardioSetEditorData>.from(_displayedSets),
    );

    final workoutCubit = context.read<WorkoutCubit>();
    await workoutCubit.batchUpsertCardioWorkoutSets(
      creation: widget.creation,
      workoutId: widget.workoutId,
      sets: normalizedSets.map((set) {
        final isConstant = set.setType == CardioSetType.constant;
        return WorkoutCardioSetUpsertInput(
          id: set.id,
          setType: set.setType,
          position: set.position,
          restSecs: set.restSecs,
          rounds: isConstant ? 1 : set.rounds,
          exercises: set.exercises.map((exercise) {
            return WorkoutCardioSetExerciseUpsertInput(
              id: exercise.id,
              position: exercise.position,
              exerciseId: exercise.exerciseId!,
              restSecs: isConstant ? 0 : exercise.restSecs,
              mode: exercise.mode,
              quantity: exercise.quantity,
            );
          }).toList(),
        );
      }).toList(),
    );

    if (!mounted) return false;
    final success = workoutCubit.state.error == null;
    if (!success && widget.workoutId == 0) {
      AppSnackBar.showError(
        context,
        workoutCubit.state.error?.description ?? 'Could not save workout.',
      );
    }
    if (success && !context.canPop()) {
      final updated = workoutCubit.state.selectedWorkout;
      if (updated != null && updated.id == widget.workoutId) {
        _lastSyncedCardioSets = List.unmodifiable(updated.cardioSets ?? []);
        _displayedSets = _mapSets(_lastSyncedCardioSets);
      }
    }
    setState(() => _isCompleting = false);
    if (success && widget.header == null && context.canPop()) context.pop();
    return success;
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          previous.selectedWorkout?.id != current.selectedWorkout?.id ||
          !listEquals(
            previous.selectedWorkout?.cardioSets,
            current.selectedWorkout?.cardioSets,
          ) ||
          (previous.isLoading && !current.isLoading),
      listener: (context, state) {
        if (widget.header != null) return;
        if (state.isLoading || state.error != null || _isCompleting) {
          return;
        }

        final selectedWorkout = state.selectedWorkout;
        if (selectedWorkout == null || selectedWorkout.id != widget.workoutId) {
          return;
        }

        final incomingSets = selectedWorkout.cardioSets ?? const [];
        if (listEquals(_lastSyncedCardioSets, incomingSets)) {
          return;
        }

        setState(() {
          _lastSyncedCardioSets = List<WorkoutCardioSetDto>.unmodifiable(
            incomingSets,
          );
          _displayedSets = _mapSets(incomingSets);
        });
      },
      builder: (context, state) {
        Future<void> add() async {
          final type = widget.header == null
              ? CardioSetType.values.first
              : await showAppBottomSheet<CardioSetType>(
                  context: context,
                  builder: (ctx) => AppBottomSheet(
                    title: 'Add activity',
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          for (final type in CardioSetType.values)
                            AppTextButton(
                              label: type.name,
                              onPressed: () => Navigator.of(ctx).pop(type),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
          if (!context.mounted || !mounted || type == null) return;

          final lastSet = _displayedSets.lastOrNull;
          final initial = CardioSetEditorData(
            id: null,
            position: _displayedSets.length + 1,
            setType: type,
            restSecs: lastSet?.restSecs ?? 60,
            rounds: lastSet?.setType == CardioSetType.interval
                ? lastSet!.rounds
                : 1,
            exercises: [],
          );
          if (widget.header == null) {
            setState(() => _displayedSets.add(initial));
            return;
          }
          var draft = initial;
          Widget builder(BuildContext ctx) => StatefulBuilder(
            builder: (ctx, refresh) {
              final done = AppTextButton(
                label: 'Done',
                onPressed: () => Navigator.of(ctx).pop(draft),
              );
              final form = SingleChildScrollView(
                child: CardioSetEditor(
                  setData: draft,
                  isLoading: false,
                  onChanged: (value) => refresh(() => draft = value),
                ),
              );
              if (type == CardioSetType.constant) {
                return AppBottomSheet(
                  title: 'Constant',
                  trailing: done,
                  child: form,
                );
              }
              return AppScaffold(
                title: type.name.toUpperCase(),
                showBackButton: true,
                onBack: () => Navigator.of(ctx).pop(),
                actions: [done],
                body: form,
              );
            },
          );
          final result = type == CardioSetType.constant
              ? await showAppBottomSheet<CardioSetEditorData>(
                  context: context,
                  builder: builder,
                )
              : await Navigator.of(context).push<CardioSetEditorData>(
                  MaterialPageRoute(builder: builder),
                );
          if (mounted && result != null) {
            setState(() => _displayedSets.add(result));
          }
        }

        final list = AppDynamicListInput<CardioSetEditorData>(
          filled: true,
          stackControlsOnCompact: true,
          items: _displayedSets,
          isLoading: state.isLoading || _isCompleting,
          addLabel: 'Add Set',
          keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
          onAdd: add,
          showAdd: widget.header == null,
          duplicate: widget.header == null
              ? null
              : (value) {
                  final copy = CardioSetEditorData.fromDraft(value.toDraft())
                    ..id = null;
                  for (final e in copy.exercises) {
                    e.id = null;
                  }
                  return copy;
                },
          confirmDelete: (_) async =>
              await showAppConfirmationDialog(
                context: context,
                title: 'Delete item?',
                content: 'Remove this item from the workout?',
                onConfirm: () {},
                isDestructive: true,
              ) ??
              false,
          onChanged: (items) {
            setState(() {
              _displayedSets = _normalizeSetPositions(
                List<CardioSetEditorData>.from(items),
              );
            });
          },
          itemBuilder: (context, index, setData) {
            Widget form(
              CardioSetEditorData setData,
              ValueChanged<CardioSetEditorData> replace,
              StateSetter refresh,
            ) {
              return CardioSetEditor(
                setData: setData,
                isLoading: state.isLoading || _isCompleting,
                onChanged: (updatedSet) {
                  replace(updatedSet);
                },
              );
            }

            void commit(CardioSetEditorData updated) {
              setState(() {
                _displayedSets[index] = updated;
              });
            }

            if (widget.header == null) return form(setData, commit, setState);
            return EditorItem<CardioSetEditorData>(
              key:
                  identical(_displayedSets.where(_invalid).firstOrNull, setData)
                  ? _invalidKey
                  : null,
              error: _invalid(setData) ? 'Check exercise and targets' : null,
              title: setData.setType.name.toUpperCase(),
              summary:
                  '${setData.setType == CardioSetType.constant ? '' : '${setData.rounds} rounds · '}${setData.restSecs}s rest${setData.exercises.isEmpty ? '\nChoose exercise' : setData.exercises.map((e) => '\n${e.exerciseName ?? "Choose exercise"} · ${e.quantity} ${e.mode == CardioBaseMode.time ? 's' : (e.exerciseUnit ?? e.mode.name)}').join()}',
              sheet: setData.setType == CardioSetType.constant,
              copy: () => CardioSetEditorData.fromDraft(setData.toDraft()),
              form: form,
              commit: commit,
            );
          },
        );
        if (widget.header == null) {
          return Column(
            children: [
              list,
              SizedBox(height: sizes.halfSpacing),
              AppSaveButtons(
                isLoading: _isCompleting || state.isLoading,
                onCancel: () => context.pop(),
                onSave: _onComplete,
              ),
            ],
          );
        }
        final details = widget.creation;
        return EditorWorkspace(
          editingHeader: widget.editingHeader,
          revision: widget.revision.toString(),
          metadata: details == null
              ? null
              : {
                  'name': details.name,
                  'difficulty': details.difficulty.name,
                  'isFavorite': details.isFavorite,
                  'description': details.description.value,
                  'editorType': details.editorType.name,
                },
          restoreMetadata: widget.restoreMetadata,
          saveMetadata: widget.workoutId == 0 || details == null
              ? null
              : () async {
                  final cubit = context.read<WorkoutCubit>();
                  await cubit.updateWorkout(widget.workoutId, details);
                  return cubit.state.error == null;
                },

          scope:
              'cardio:${widget.workoutId == 0 ? 'new:${widget.creation?.name}' : widget.workoutId}',
          title: 'Edit workout',
          header: widget.header!,
          items: _displayedSets.map((e) => e.toDraft()).toList(),
          restore: (data) => setState(
            () => _displayedSets = data
                .map(CardioSetEditorData.fromDraft)
                .toList(),
          ),
          add: add,
          addLabel: 'Add activity',
          save: _onComplete,
          busy: _isCompleting || state.isLoading,
          child: list,
        );
      },
    );
  }
}
