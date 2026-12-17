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

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import '../../../../../data/repositories/workouts/inputs/workout_cardio_set_exercise_upsert_input.dart';
import '../../../../../data/repositories/workouts/inputs/workout_cardio_set_upsert_input.dart';
import '../../../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../view_models/states/workout_state.dart';
import '../../../view_models/workout_cubit.dart';
import '../editors/workout_editor_workspace.dart';
import './cardio_set_editor.dart';
import './cardio_set_editor_data.dart';

class CardioEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget? header;
  final bool editingHeader;
  final bool autoResume;
  final String? draftScope;
  final int workoutId;
  final List<WorkoutCardioSetDto> initialSets;

  const CardioEditor({
    super.key,
    this.creation,
    this.restoreMetadata,
    this.header,
    this.editingHeader = false,
    this.autoResume = false,
    this.draftScope,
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
  int _dataVersion = 0;
  final _invalidKey = GlobalKey();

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
      _dataVersion++;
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

  bool _isActivityInvalid(CardioSetEditorData activity) =>
      activity.exercises.isEmpty ||
      activity.exercises.any(
        (exercise) => exercise.exerciseId == null || exercise.quantity <= 0,
      );

  Future<bool> _onComplete() async {
    final invalidContext = _invalidKey.currentContext;
    if (invalidContext != null) {
      await Scrollable.ensureVisible(invalidContext, alignment: 0.5);
      if (!mounted) return false;
    }
    if (widget.workoutId == 0 && _displayedSets.isEmpty) {
      AppSnackBar.showError(context, 'Add an exercise before saving.');
      return false;
    }
    if (_isCompleting) return false;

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

    setState(() => _isCompleting = true);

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
        _dataVersion++;
      }
    }
    setState(() => _isCompleting = false);
    if (success && widget.header == null && context.canPop()) context.pop();
    return success;
  }

  String _cardioTypeSubtitle(CardioSetType type) => switch (type) {
    CardioSetType.constant => 'Steady-state single cardio activity',
    CardioSetType.interval => 'Multiple activities across timed rounds',
  };

  Future<void> _addActivity() async {
    final type = widget.header == null
        ? CardioSetType.values.first
        : await showEditorChoiceModal<CardioSetType>(
            context,
            title: 'Add activity',
            icon: Icons.directions_run,
            options: [
              for (final type in CardioSetType.values)
                EditorChoiceOption(
                  label: EnumDisplayNames.getCardioSetTypeDisplayName(type),
                  value: type,
                  leading: CardioSetTypeBadge(setType: type),
                  subtitle: _cardioTypeSubtitle(type),
                ),
            ],
          );
    if (!mounted || type == null) return;

    final lastSet = _displayedSets.lastOrNull;
    final initial = CardioSetEditorData(
      id: null,
      position: _displayedSets.length + 1,
      setType: type,
      restSecs: lastSet?.restSecs ?? 60,
      rounds: lastSet?.setType == CardioSetType.interval ? lastSet!.rounds : 1,
      exercises: [],
    );
    if (widget.header == null) {
      setState(() {
        _displayedSets.add(initial);
        _dataVersion++;
      });
      return;
    }

    final result = await openEditorForm<CardioSetEditorData>(
      context,
      title: EnumDisplayNames.getCardioSetTypeDisplayName(type),
      initialValue: initial,
      sheet: type == CardioSetType.constant,
      builder: (_, draft, replace) => CardioSetEditor(
        setData: draft,
        compact: true,
        isLoading: false,
        onChanged: replace,
      ),
    );
    if (mounted && result != null) {
      setState(() {
        _displayedSets.add(result);
        _dataVersion++;
      });
    }
  }

  String _formatActivitySummary(CardioSetEditorData setData) {
    final restStr = '${Converters.formatDuration(setData.restSecs)} rest';
    final prefix = setData.setType == CardioSetType.constant
        ? restStr
        : '${setData.rounds} ${setData.rounds == 1 ? 'round' : 'rounds'} · $restStr';
    final exercisesStr = setData.exercises.isEmpty
        ? '\nChoose exercise'
        : setData.exercises.map((exercise) {
            final qtyStr = exercise.mode == CardioBaseMode.time
                ? Converters.formatDuration(exercise.quantity)
                : '${exercise.quantity} ${exercise.exerciseUnit ?? exercise.mode.name}';
            return '\n${exercise.exerciseName ?? "Choose exercise"} · $qtyStr';
          }).join();
    return '$prefix$exercisesStr';
  }

  Widget _buildActivitiesList(bool isBusy) {
    final colors = context.appColors;
    final invalidIds = <int>{};
    int? firstInvalidId;
    for (final activity in _displayedSets) {
      if (_isActivityInvalid(activity)) {
        invalidIds.add(activity.internalId);
        firstInvalidId ??= activity.internalId;
      }
    }

    return AppDynamicListInput<CardioSetEditorData>(
      filled: true,
      cardWrapped: widget.header != null,
      itemBorderColor: widget.header != null
          ? (item) => invalidIds.contains(item.internalId)
                ? colors.danger
                : colors.borderSubtle
          : null,
      itemAccentColor: widget.header != null
          ? (item) => invalidIds.contains(item.internalId)
                ? colors.danger
                : (item.setType == CardioSetType.interval
                      ? colors.primary
                      : null)
          : null,
      stackControlsOnCompact: true,
      items: _displayedSets,
      isLoading: isBusy,
      addLabel: 'Add Set',
      keyBuilder: (item) => ValueKey(item.id ?? item.internalId),
      onAdd: _addActivity,
      showAdd: widget.header == null,
      duplicate: widget.header == null
          ? null
          : (value) => value.copy(clearIds: true),
      confirmDelete: (_) async =>
          await showAppConfirmationDialog(
            context: context,
            title: 'Delete item?',
            content: 'Remove this item from the workout?',
            confirmLabel: 'Delete',
            isDestructive: true,
          ) ??
          false,
      onChanged: (items) {
        setState(() {
          _displayedSets = _normalizeSetPositions(
            List<CardioSetEditorData>.from(items),
          );
          _dataVersion++;
        });
      },
      itemBuilder: (context, index, setData) {
        Widget form(
          BuildContext _,
          CardioSetEditorData currentSet,
          ValueChanged<CardioSetEditorData> replace,
        ) {
          return CardioSetEditor(
            setData: currentSet,
            compact: widget.header != null,
            isLoading: isBusy,
            onChanged: replace,
          );
        }

        void commit(CardioSetEditorData updated) {
          setState(() {
            final currentIndex = _displayedSets.indexWhere(
              (existing) => existing.internalId == updated.internalId,
            );
            if (currentIndex != -1) {
              _displayedSets[currentIndex] = updated;
              _dataVersion++;
            }
          });
        }

        if (widget.header == null) return form(context, setData, commit);
        final title = EnumDisplayNames.getCardioSetTypeDisplayName(
          setData.setType,
        );
        return EditorItem<CardioSetEditorData>(
          key: setData.internalId == firstInvalidId ? _invalidKey : null,
          framed: false,
          showChevron: true,
          index: index + 1,
          error: invalidIds.contains(setData.internalId)
              ? 'Check exercise and duration/distance'
              : null,
          title: title,
          summary: _formatActivitySummary(setData),
          sheet: setData.setType == CardioSetType.constant,
          copy: () => setData.copy(),
          form: form,
          commit: commit,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          widget.header == null &&
          (previous.selectedWorkout?.id != current.selectedWorkout?.id ||
              !listEquals(
                previous.selectedWorkout?.cardioSets,
                current.selectedWorkout?.cardioSets,
              ) ||
              (previous.isLoading && !current.isLoading)),
      buildWhen: (previous, current) =>
          widget.header == null || previous.isLoading != current.isLoading,
      listener: (context, state) {
        if (widget.header != null ||
            state.isLoading ||
            state.error != null ||
            _isCompleting) {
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
          _dataVersion++;
        });
      },
      builder: (context, state) {
        final isBusy = state.isLoading || _isCompleting;
        final list = _buildActivitiesList(isBusy);

        if (widget.header == null) {
          return Column(
            children: [
              list,
              SizedBox(height: sizes.halfSpacing),
              AppSaveButtons(
                isLoading: isBusy,
                onCancel: () => context.pop(),
                onSave: _onComplete,
              ),
            ],
          );
        }

        return WorkoutEditorWorkspace(
          workoutId: widget.workoutId,
          draftScope: widget.draftScope,
          revision: widget.revision,
          creation: widget.creation,
          header: widget.header!,
          editingHeader: widget.editingHeader,
          autoResume: widget.autoResume,
          restoreMetadata: widget.restoreMetadata,
          sectionTitle: 'Activities',
          itemCount: _displayedSets.length,
          addLabel: 'Add activity',
          onAdd: _addActivity,
          onSave: _onComplete,
          busy: isBusy,
          dataVersion: _dataVersion,
          buildItems: () => _displayedSets.map((set) => set.toDraft()).toList(),
          onRestore: (data) => setState(() {
            _displayedSets = data.map(CardioSetEditorData.fromDraft).toList();
            _dataVersion++;
          }),
          child: _displayedSets.isEmpty
              ? const AppEmptyState(
                  icon: Icons.directions_run,
                  title: 'No activities yet',
                  subtitle:
                      'Tap "Add activity" below to add your first activity.',
                )
              : list,
        );
      },
    );
  }
}
