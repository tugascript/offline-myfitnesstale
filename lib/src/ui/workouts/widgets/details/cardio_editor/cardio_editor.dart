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
import '../editors/workout_editor_helpers.dart';
import '../editors/workout_editor_workspace.dart';
import './cardio_set_editor.dart';
import './cardio_set_editor_data.dart';

class CardioEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget header;
  final bool editingHeader;
  final bool autoResume;
  final String? draftScope;
  final int workoutId;
  final List<WorkoutCardioSetDto> initialSets;

  const CardioEditor({
    super.key,
    this.creation,
    this.restoreMetadata,
    required this.header,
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
  late List<EditorRowNotifier<CardioSetEditorData>> _rows;
  final List<EditorRowNotifier<CardioSetEditorData>> _ownedNotifiers = [];
  bool _isCompleting = false;
  final _dataVersion = ValueNotifier<int>(0);
  final Set<int> _invalidIds = {};
  int? _firstInvalidId;
  final _invalidKey = GlobalKey();
  final _scrollController = ScrollController();

  EditorRowNotifier<CardioSetEditorData> _newRow(CardioSetEditorData data) {
    final notifier = EditorRowNotifier<CardioSetEditorData>(data);
    _ownedNotifiers.add(notifier);
    return notifier;
  }

  void _recomputeInvalid() {
    _invalidIds.clear();
    _firstInvalidId = null;
    for (final row in _rows) {
      if (_isActivityInvalid(row.value)) {
        _invalidIds.add(row.value.internalId);
        _firstInvalidId ??= row.value.internalId;
      }
    }
  }

  void _updateRowInvalidity(CardioSetEditorData item) {
    final isInvalid = _isActivityInvalid(item);
    final wasInvalid = _invalidIds.contains(item.internalId);
    if (isInvalid == wasInvalid) return;
    if (isInvalid) {
      _invalidIds.add(item.internalId);
      _firstInvalidId ??= item.internalId;
    } else {
      _invalidIds.remove(item.internalId);
      if (_firstInvalidId == item.internalId) {
        _firstInvalidId = _rows
            .where((r) => _invalidIds.contains(r.value.internalId))
            .map((r) => r.value.internalId)
            .firstOrNull;
      }
    }
  }

  void _replaceRows(List<CardioSetEditorData> items) {
    _rows = items.map(_newRow).toList();
    _recomputeInvalid();
  }

  @override
  void dispose() {
    for (final notifier in _ownedNotifiers) {
      notifier.dispose();
    }
    _dataVersion.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _replaceRows(_mapSets(widget.initialSets));
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.cardio,
    );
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
    final firstInvalidIndex = _rows.indexWhere(
      (r) => _isActivityInvalid(r.value),
    );
    await scrollToInvalidItem(
      _invalidKey,
      scrollController: _scrollController,
      invalidIndex: firstInvalidIndex == -1 ? null : firstInvalidIndex,
      itemCount: _rows.length,
    );
    if (!mounted) return false;
    if (widget.workoutId == 0 && _rows.isEmpty) {
      AppSnackBar.showError(context, 'Add an exercise before saving.');
      return false;
    }
    if (_isCompleting) return false;

    if (_rows.isEmpty) {
      _showValidationError('Add at least one set before completing.');
      return false;
    }

    if (_rows.any((r) => r.value.exercises.isEmpty)) {
      _showValidationError('All sets must include at least one exercise.');
      return false;
    }

    if (_rows.any(
      (r) => r.value.exercises.any((exercise) => exercise.exerciseId == null),
    )) {
      _showValidationError('Select a cardio exercise for all set exercises.');
      return false;
    }

    if (_rows.any(
      (r) => r.value.exercises.any((exercise) => exercise.quantity <= 0),
    )) {
      _showValidationError('All exercises must have a quantity above 0.');
      return false;
    }

    setState(() => _isCompleting = true);

    final normalizedSets = _normalizeSetPositions(
      _rows.map((r) => r.value).toList(),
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
        _replaceRows(_mapSets(updated.cardioSets ?? const []));
        _dataVersion.value++;
      }
    }
    setState(() => _isCompleting = false);
    return success;
  }

  String _cardioTypeSubtitle(CardioSetType type) => switch (type) {
    CardioSetType.constant => 'Steady-state single cardio activity',
    CardioSetType.interval => 'Multiple activities across timed rounds',
  };

  Future<void> _addActivity() async {
    final type = await showEditorChoiceModal<CardioSetType>(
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

    final lastSet = _rows.lastOrNull?.value;
    final initial = CardioSetEditorData(
      id: null,
      position: _rows.length + 1,
      setType: type,
      restSecs: lastSet?.restSecs ?? 60,
      rounds: lastSet?.setType == CardioSetType.interval ? lastSet!.rounds : 1,
      exercises: [],
    );

    final result = await openEditorForm<CardioSetEditorData>(
      context,
      title: EnumDisplayNames.getCardioSetTypeDisplayName(type),
      initialValue: initial,
      sheet: type == CardioSetType.constant,
      builder: (_, draft, replace) =>
          CardioSetEditor(setData: draft, isLoading: false, onChanged: replace),
    );
    if (mounted && result != null) {
      setState(() {
        _rows.add(_newRow(result));
        _recomputeInvalid();
      });
      _dataVersion.value++;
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

    return AppDynamicListInput<EditorRowNotifier<CardioSetEditorData>>(
      filled: true,
      asSliver: true,
      cardWrapped: true,
      itemListenable: (row) => row,
      itemBorderColor: (row) => _invalidIds.contains(row.value.internalId)
          ? colors.danger
          : colors.borderSubtle,
      itemAccentColor: (row) => _invalidIds.contains(row.value.internalId)
          ? colors.danger
          : (row.value.setType == CardioSetType.interval
                ? colors.primary
                : null),
      stackControlsOnCompact: true,
      items: _rows,
      isLoading: isBusy,
      addLabel: 'Add Set',
      keyBuilder: (row) => ValueKey(row.value.id ?? row.value.internalId),
      onAdd: _addActivity,
      showAdd: false,
      duplicate: (row) => _newRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) => confirmDeleteWorkoutItem(context),
      onChanged: (items) {
        final normalized = _normalizeSetPositions(
          items.map((row) => row.value).toList(),
        );
        for (int i = 0; i < items.length; i++) {
          items[i].update(normalized[i]);
        }
        setState(() {
          _rows = List<EditorRowNotifier<CardioSetEditorData>>.from(items);
          _recomputeInvalid();
        });
        _dataVersion.value++;
      },
      itemBuilder: (context, index, row) {
        final setData = row.value;
        Widget form(
          BuildContext _,
          CardioSetEditorData currentSet,
          ValueChanged<CardioSetEditorData> replace,
        ) {
          return CardioSetEditor(
            setData: currentSet,
            isLoading: isBusy,
            onChanged: replace,
          );
        }

        void commit(CardioSetEditorData updated) {
          row.update(updated);
          _updateRowInvalidity(updated);
          _dataVersion.value++;
        }

        final title = EnumDisplayNames.getCardioSetTypeDisplayName(
          setData.setType,
        );
        return EditorItem<CardioSetEditorData>(
          key: setData.internalId == _firstInvalidId ? _invalidKey : null,
          framed: false,
          showChevron: true,
          index: index + 1,
          error: _invalidIds.contains(setData.internalId)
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
    return BlocSelector<WorkoutCubit, WorkoutState, bool>(
      selector: (state) => state.isLoading,
      builder: (context, stateLoading) {
        final isBusy = stateLoading || _isCompleting;

        return WorkoutEditorWorkspace(
          workoutId: widget.workoutId,
          draftScope: widget.draftScope,
          revision: widget.revision,
          creation: widget.creation,
          header: widget.header,
          editingHeader: widget.editingHeader,
          autoResume: widget.autoResume,
          restoreMetadata: widget.restoreMetadata,
          scrollController: _scrollController,
          sectionTitle: 'Activities',
          itemCount: _rows.length,
          addLabel: 'Add activity',
          onAdd: _addActivity,
          onSave: _onComplete,
          busy: isBusy,
          dataVersionListenable: _dataVersion,
          buildItems: () => _rows.map((r) => r.value.toDraft()).toList(),
          onRestore: (data) {
            setState(() {
              _replaceRows(data.map(CardioSetEditorData.fromDraft).toList());
            });
            _dataVersion.value++;
          },
          sliver: _rows.isEmpty ? null : _buildActivitiesList(isBusy),
          child: _rows.isEmpty
              ? const AppEmptyState(
                  icon: Icons.directions_run,
                  title: 'No activities yet',
                  subtitle:
                      'Tap "Add activity" below to add your first activity.',
                )
              : null,
        );
      },
    );
  }
}
