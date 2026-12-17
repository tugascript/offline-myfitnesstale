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

import '../../../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../../../data/repositories/workouts/inputs/standard_set_input.dart';
import '../../../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../data/utils/exercise_details.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../view_models/states/workout_state.dart';
import '../../../view_models/workout_cubit.dart';
import '../editors/exercise_target_editor_data.dart';
import '../editors/set_exercise_search_modal.dart';
import '../editors/workout_editor_helpers.dart';
import '../editors/workout_editor_workspace.dart';
import '../editors/workout_summary_formatters.dart';
import './basic_set_editor.dart';
import './set_editor_data.dart';

class BasicEditor extends StatefulWidget {
  final WorkoutInput? creation;
  final ValueChanged<Map<String, dynamic>>? restoreMetadata;
  final int revision;
  final Widget? header;
  final bool editingHeader;
  final bool autoResume;
  final String? draftScope;
  final bool initiallyDirty;
  final bool forceFullSave;
  final int workoutId;
  final List<WorkoutSetDto> initialSets;
  final Units units;
  final ValueChanged<List<SetEditorData>>? onDraftSetsChanged;

  const BasicEditor({
    super.key,
    this.creation,
    this.restoreMetadata,
    this.header,
    this.editingHeader = false,
    this.autoResume = false,
    this.draftScope,
    this.initiallyDirty = false,
    this.forceFullSave = false,
    this.revision = 0,
    required this.workoutId,
    required this.initialSets,
    this.units = Units.metric,
    this.onDraftSetsChanged,
  });

  @override
  State<BasicEditor> createState() => _BasicEditorState();
}

class _BasicEditorState extends State<BasicEditor> {
  late List<EditorRowNotifier<SetEditorData>> _rows;
  final List<EditorRowNotifier<SetEditorData>> _ownedNotifiers = [];
  bool _isCompleting = false;
  final _dataVersion = ValueNotifier<int>(0);
  final Set<int> _invalidIds = {};
  int? _firstInvalidId;
  final _invalidKey = GlobalKey();
  final _scrollController = ScrollController();

  EditorRowNotifier<SetEditorData> _newRow(SetEditorData data) {
    final notifier = EditorRowNotifier<SetEditorData>(data);
    _ownedNotifiers.add(notifier);
    return notifier;
  }

  void _recomputeInvalid() {
    _invalidIds.clear();
    _firstInvalidId = null;
    for (final row in _rows) {
      if (_isSetInvalid(row.value)) {
        _invalidIds.add(row.value.internalId);
        _firstInvalidId ??= row.value.internalId;
      }
    }
  }

  void _updateRowInvalidity(SetEditorData item) {
    final isInvalid = _isSetInvalid(item);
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

  void _replaceRows(List<SetEditorData> items) {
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

  SetEditorData _mapSetDto(WorkoutSetDto dto) {
    final exercise = dto.exercises?.firstOrNull;
    final mainTargets = extractMainExerciseTargets(
      exercise?.targets,
      exercise?.exerciseId,
    );
    return SetEditorData(
      id: dto.id,
      position: dto.position,
      minSets: dto.minSets,
      maxSets: dto.maxSets ?? 0,
      minReps: exercise?.minReps ?? 0,
      maxReps: exercise?.maxReps ?? 0,
      recommendedRestSecs: dto.recommendedRestSecs,
      maxRestSecs: dto.maxRestSecs ?? 0,
      toMaxReps: exercise?.toMaxReps ?? false,
      exerciseId: exercise?.exerciseId,
      exerciseName: exercise?.exercise?.name,
      exerciseMuscleGroup: exercise?.exercise
          ?.getDetails<StrengthExerciseDetails>()
          ?.muscleGroup,
      status: SetEditorDataStatus.created,
      setExerciseId: exercise?.id,
      targets: mainTargets,
      targetsModified: false,
    );
  }

  void _notifyDraftSetsChanged() {
    widget.onDraftSetsChanged?.call(
      List<SetEditorData>.unmodifiable(_rows.map((r) => r.value)),
    );
  }

  @override
  void initState() {
    super.initState();
    _replaceRows(widget.initialSets.map(_mapSetDto).toList());
    if (_rows.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notifyDraftSetsChanged();
      });
    }
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.strength,
    );
  }

  Future<void> _saveSets() async {
    final setsToSave = _rows.map((r) => r.value).toList();
    final workoutCubit = context.read<WorkoutCubit>();
    await workoutCubit.batchUpsertBasicWorkoutSets(
      creation: widget.creation,
      workoutId: widget.workoutId,
      sets: setsToSave.map((set) {
        return StandardSetInput(
          id: set.id,
          minSets: set.minSets,
          maxSets: set.maxSets,
          minReps: set.minReps,
          maxReps: set.maxReps,
          toMaxReps: set.toMaxReps,
          recommendedRestSecs: set.recommendedRestSecs,
          maxRestSecs: set.maxRestSecs,
          exerciseId: set.exerciseId!,
          setExerciseId: set.setExerciseId,
          targets: buildTargetsInput(
            targetsModified: set.targetsModified,
            mainTargets: set.targets,
            maxAllowedSets: effectiveMaxSets(set.minSets, set.maxSets),
          ),
        );
      }).toList(),
    );
  }

  bool _isSetInvalid(SetEditorData set) =>
      set.exerciseId == null ||
      set.targets.any((target) => target.targetReps <= 0);

  Future<bool> _onComplete() async {
    final firstInvalidIndex = _rows.indexWhere((r) => _isSetInvalid(r.value));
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

    if (_rows.any((r) => r.value.exerciseId == null)) {
      AppSnackBar.showError(
        context,
        'Select an exercise for all sets before completing.',
      );
      return false;
    }

    if (_rows.any(
      (r) => r.value.targets.any((target) => target.targetReps <= 0),
    )) {
      AppSnackBar.showError(context, 'Target reps must be greater than 0.');
      return false;
    }

    setState(() => _isCompleting = true);

    final workoutCubit = context.read<WorkoutCubit>();
    await _saveSets();

    if (!mounted) return false;
    final success = workoutCubit.state.error == null;
    if (!success && widget.workoutId == 0) {
      AppSnackBar.showError(
        context,
        workoutCubit.state.error?.description ?? 'Could not save workout.',
      );
    }
    setState(() => _isCompleting = false);
    if (success && widget.header == null && context.canPop()) context.pop();
    return success;
  }

  List<SetEditorData> _baseSetsFromState(WorkoutState state) {
    final rawSets = state.selectedWorkout?.id == widget.workoutId
        ? state.selectedWorkout?.sets ?? []
        : (state.workouts
                  .firstWhere(
                    (workout) => workout.id == widget.workoutId,
                    orElse: () => state.selectedWorkout!,
                  )
                  .sets ??
              []);
    return rawSets.map(_mapSetDto).toList();
  }

  Future<void> _addSet(WorkoutState state) async {
    final lastSet = _rows.lastOrNull?.value;
    final item = SetEditorData(
      id: null,
      position: _rows.length + 1,
      minSets: lastSet?.minSets ?? 3,
      maxSets: lastSet?.maxSets ?? 0,
      minReps: lastSet?.minReps ?? 8,
      maxReps: lastSet == null ? 12 : lastSet.maxReps,
      recommendedRestSecs: lastSet?.recommendedRestSecs ?? 90,
      maxRestSecs: lastSet?.maxRestSecs ?? 0,
      toMaxReps: lastSet?.toMaxReps ?? false,
      exerciseName: null,
      exerciseId: null,
      status: SetEditorDataStatus.initial,
      setExerciseId: null,
    );
    await showAppModal<void>(
      context: context,
      builder: (dialogContext) => SetExerciseSearchModal(
        isLoading: state.isLoading,
        onExerciseSelected: (exercise) {
          if (!mounted) return;
          setState(() {
            item.exerciseId = exercise.id;
            item.exerciseName = exercise.name;
            item.exerciseMuscleGroup = exercise
                .getDetails<StrengthExerciseDetails>()
                ?.muscleGroup;
            item.status = SetEditorDataStatus.pending;
            _rows.add(_newRow(item));
            _recomputeInvalid();
          });
          _dataVersion.value++;
          _notifyDraftSetsChanged();
          Navigator.of(dialogContext).pop();
        },
      ),
    );
  }

  Widget _buildSetForm(
    BuildContext formContext,
    SetEditorData item,
    VoidCallback Function(VoidCallback) wrapMutate,
    WorkoutState state,
  ) {
    void mutate(VoidCallback apply) {
      wrapMutate(() {
        if (item.status != SetEditorDataStatus.pending) {
          item.status = SetEditorDataStatus.pending;
        }
        apply();
      })();
    }

    void mutateInt(String raw, ValueChanged<int> apply) {
      final parsed = int.tryParse(raw);
      if (parsed == null) return;
      mutate(() => apply(parsed));
    }

    return BasicSetEditor(
      setData: item,
      units: widget.units,
      wrapInCard: widget.header == null,
      isLoading: _isCompleting || state.isLoading,
      onExerciseChanged: (value) {
        mutate(() {
          if (item.exerciseId != null &&
              item.exerciseId != value.$1 &&
              item.targets.isNotEmpty) {
            item.targets = [];
            item.targetsModified = true;
          }
          item.exerciseId = value.$1;
          item.exerciseName = value.$2;
        });
      },
      onSetsChanged: (minSets, maxSets) async {
        final maxAllowed = effectiveMaxSets(minSets, maxSets);
        if (widget.header != null &&
            pruneTargetsToMaxSets(item.targets, maxAllowed).pruned) {
          final confirmed = await showAppConfirmationDialog(
            context: formContext,
            title: 'Reduce sets?',
            content:
                'Individual targets beyond the new set count will be removed.',
            confirmLabel: 'Reduce',
            isDestructive: true,
          );
          if (confirmed != true || !formContext.mounted) return;
        }
        mutate(() {
          item.minSets = minSets;
          item.maxSets = maxSets;
          final pruned = pruneTargetsToMaxSets(item.targets, maxAllowed);
          if (pruned.pruned) {
            item.targets = pruned.targets;
          }
        });
      },
      onTargetsChanged: (updatedTargets) {
        mutate(() {
          item.targets = updatedTargets;
          item.targetsModified = true;
        });
      },
      onMinRepsChanged: (raw) => mutateInt(raw, (n) => item.minReps = n),
      onMaxRepsChanged: (raw) => mutateInt(raw, (n) => item.maxReps = n),
      onRestChanged: (raw) =>
          mutateInt(raw, (n) => item.recommendedRestSecs = n),
      onMaxRestChanged: (raw) => mutateInt(raw, (n) => item.maxRestSecs = n),
      onToMaxRepsChanged: (value) =>
          mutate(() => item.toMaxReps = value ?? false),
    );
  }

  String _formatSetSummary(SetEditorData item) {
    final setsText = formatSetCountRange(item.minSets, item.maxSets);
    final repsText = formatRepCountRange(
      item.minReps,
      item.maxReps,
      toMaxReps: item.toMaxReps,
    );
    final restText = formatRestDurationRange(
      item.recommendedRestSecs,
      item.maxRestSecs,
    );
    return '$setsText × $repsText · $restText${formatDraftTargets(item.targets, widget.units)}';
  }

  Widget _buildSetsList(WorkoutState state, bool isBusy) {
    final colors = context.appColors;

    return AppDynamicListInput<EditorRowNotifier<SetEditorData>>(
      filled: true,
      asSliver: widget.header != null,
      cardWrapped: widget.header != null,
      itemListenable: (row) => row,
      itemBorderColor: widget.header != null
          ? (row) => _invalidIds.contains(row.value.internalId)
                ? colors.danger
                : colors.borderSubtle
          : null,
      itemAccentColor: widget.header != null
          ? (row) =>
                _invalidIds.contains(row.value.internalId) ? colors.danger : null
          : null,
      items: _rows,
      isLoading: isBusy,
      addLabel: 'Add Set',
      onAdd: () => _addSet(state),
      showAdd: widget.header == null,
      duplicate: widget.header == null
          ? null
          : (row) => _newRow(row.value.copy(clearIds: true)),
      confirmDelete: (row) async {
        final oldIndex = _rows.indexOf(row);
        showUndoRemoveExerciseSnackBar(context, () {
          if (mounted && !_rows.contains(row)) {
            setState(() {
              _rows.insert(
                oldIndex.clamp(0, _rows.length),
                row,
              );
              _recomputeInvalid();
            });
            _dataVersion.value++;
            _notifyDraftSetsChanged();
          }
        });
        return true;
      },
      keyBuilder: (row) => ValueKey(row.value.id ?? row.value.internalId),
      itemBuilder: (context, index, row) {
        final item = row.value;
        void commit(SetEditorData updated) {
          row.update(updated);
          _updateRowInvalidity(updated);
          _dataVersion.value++;
          _notifyDraftSetsChanged();
        }

        if (widget.header == null) {
          return _buildSetForm(
            context,
            item,
            (apply) => () {
              apply();
              row.markChanged();
              _updateRowInvalidity(item);
              _dataVersion.value++;
              _notifyDraftSetsChanged();
            },
            state,
          );
        }
        return EditorItem<SetEditorData>(
          key: item.internalId == _firstInvalidId ? _invalidKey : null,
          framed: false,
          showChevron: true,
          index: index + 1,
          error: _invalidIds.contains(item.internalId)
              ? 'Check exercise and targets'
              : null,
          title: item.exerciseName ?? 'Choose exercise',
          summary: _formatSetSummary(item),
          sheet: true,
          copy: () => item.copy(),
          form: (sheetContext, current, replace) => _buildSetForm(
            sheetContext,
            current,
            (apply) => () {
              apply();
              replace(current);
            },
            state,
          ),
          commit: commit,
        );
      },
      onChanged: (items) {
        if (state.isLoading) return;
        setState(() {
          _rows = List.from(items);
          _recomputeInvalid();
        });
        _dataVersion.value++;
        _notifyDraftSetsChanged();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          widget.header == null &&
          (previous.selectedWorkout != current.selectedWorkout ||
              previous.isLoading != current.isLoading),
      buildWhen: (previous, current) =>
          widget.header == null || previous.isLoading != current.isLoading,
      listener: (context, state) {
        if (widget.header != null || state.isLoading) return;

        if (state.error != null) {
          AppSnackBar.showError(
            context,
            state.error?.description ?? 'Something went wrong',
          );
          return;
        }

        final selectedWorkout = state.selectedWorkout;
        if (selectedWorkout != null && selectedWorkout.id == widget.workoutId) {
          if (_isCompleting) return;
          final sets = selectedWorkout.sets;
          if (sets == null) return;

          if (sets.any((set) => set.setType != WorkoutSetType.standard)) {
            context.pop();
            return;
          }

          final baseSets = _baseSetsFromState(state);
          setState(() {
            _replaceRows(baseSets);
          });
          _dataVersion.value++;
        }
      },
      builder: (context, state) {
        final isBusy = _isCompleting || state.isLoading;
        final list = _buildSetsList(state, isBusy);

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
          initiallyDirty: widget.initiallyDirty,
          forceFullSave: widget.forceFullSave,
          restoreMetadata: widget.restoreMetadata,
          scrollController: _scrollController,
          sectionTitle: 'Exercises',
          itemCount: _rows.length,
          addLabel: 'Add exercise',
          onAdd: () => _addSet(state),
          onSave: _onComplete,
          busy: isBusy,
          dataVersionListenable: _dataVersion,
          buildItems: () => _rows.map((r) => r.value.toDraft()).toList(),
          onRestore: (data) {
            setState(() {
              _replaceRows(data.map(SetEditorData.fromDraft).toList());
            });
            _dataVersion.value++;
            _notifyDraftSetsChanged();
          },
          sliver: _rows.isEmpty ? null : list,
          child: _rows.isEmpty
              ? const AppEmptyState(
                  icon: Icons.fitness_center,
                  title: 'No exercises yet',
                  subtitle:
                      'Tap "Add exercise" below to add your first exercise.',
                )
              : null,
        );
      },
    );
  }
}
