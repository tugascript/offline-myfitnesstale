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
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../../exercises/view_models/states/exercise_state.dart';
import './set_exercise_search_list.dart';

class SetExerciseSearchModal extends StatefulWidget {
  final int capacity;
  final ValueChanged<List<ExerciseDto>>? onSelected;
  final bool isLoading;
  final MuscleGroup? initialMuscleGroup;
  final ValueChanged<ExerciseDto> onExerciseSelected;
  final String? title;
  final String? confirmLabel;

  const SetExerciseSearchModal({
    super.key,
    this.capacity = 1,
    this.onSelected,
    required this.isLoading,
    required this.onExerciseSelected,
    this.initialMuscleGroup,
    this.title,
    this.confirmLabel,
  });

  @override
  State<SetExerciseSearchModal> createState() => _SetExerciseSearchModalState();
}

class _SetExerciseSearchModalState extends State<SetExerciseSearchModal> {
  final _selection = <ExerciseDto>[];
  List<ExerciseDto>? _lastExerciseSelection;
  List<ExerciseDto> _cachedStrengthExercises = const [];
  int _modalRequestedId = 0;

  List<ExerciseDto> _resolveStrengthExercises(List<ExerciseDto> source) {
    if (!identical(_lastExerciseSelection, source)) {
      _lastExerciseSelection = source;
      _cachedStrengthExercises = source
          .where((exercise) => exercise.type == ExerciseType.strength)
          .toList(growable: false);
    }
    return _cachedStrengthExercises;
  }

  void _runSearch({
    String name = '',
    MuscleGroup? muscleGroup,
    bool isFavorite = false,
  }) {
    final cubit = context.read<ExerciseCubit>();
    cubit.getSelectionExercises(
      type: ExerciseType.strength,
      name: name,
      muscleGroup: muscleGroup,
      isFavorite: isFavorite,
    );
    _modalRequestedId = cubit.state.selectionExercisesRequestId;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _runSearch(muscleGroup: widget.initialMuscleGroup);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExerciseCubit, ExerciseState>(
      listenWhen: (previous, current) =>
          (previous.isSelectionLoading && !current.isSelectionLoading) ||
          (previous.isLoading && !current.isLoading) ||
          (previous.error != current.error && current.error != null),
      buildWhen: (previous, current) =>
          previous.isSelectionLoading != current.isSelectionLoading ||
          previous.lastCompletedSelectionRequestId !=
              current.lastCompletedSelectionRequestId ||
          previous.isLoading != current.isLoading ||
          previous.exerciseSelection != current.exerciseSelection ||
          previous.error != current.error,
      listener: (context, state) {
        if (state.isSelectionLoading || state.isLoading) {
          return;
        }

        if (state.error != null) {
          AppSnackBar.showError(
            context,
            state.error?.description ?? 'Something went wrong',
          );
        }
      },
      builder: (context, state) {
        final sizes = context.appSizes;
        final isParentSaving = widget.isLoading;
        final isMatched =
            _modalRequestedId == 0 ||
            state.lastCompletedSelectionRequestId == _modalRequestedId;
        final isSearchPending = state.isSelectionLoading || state.isLoading;
        final strengthExercises = _resolveStrengthExercises(
          state.exerciseSelection,
        );
        final showSkeleton = isSearchPending && strengthExercises.isEmpty;
        final isRefreshing = isSearchPending && strengthExercises.isNotEmpty;
        final isStale =
            !isSearchPending && !isMatched && strengthExercises.isNotEmpty;

        return EntitySearchModal(
          title: widget.onSelected == null
              ? (widget.title ?? 'Select Exercise')
              : '${widget.title ?? 'Select exercises'} (${_selection.length}/${widget.capacity})',
          icon: Icons.fitness_center,
          searchForm: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_selection.isNotEmpty) ...[
                AppCallout(
                  tone: AppCalloutTone.accent,
                  padding: EdgeInsets.all(sizes.halfPadding),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final (index, exercise) in _selection.indexed)
                              Padding(
                                padding: EdgeInsets.only(
                                  right: sizes.quarterSpacing,
                                ),
                                child: AppChip(
                                  label: '${index + 1}. ${exercise.name}',
                                  isCompact: true,
                                  onDeleted: isParentSaving
                                      ? null
                                      : () => setState(
                                          () => _selection.removeAt(index),
                                        ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      AppElevatedButton(
                        label: widget.confirmLabel ?? 'Add selected',
                        icon: Icons.check,
                        isDense: true,
                        fullWidth: true,
                        onPressed: isParentSaving
                            ? null
                            : () =>
                                  widget.onSelected?.call(List.of(_selection)),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: sizes.halfSpacing),
              ],
              ModalSearchForm(
                isLoading: isSearchPending,
                isLocked: isParentSaving,
                initialName: '',
                initialMuscleGroup: widget.initialMuscleGroup,
                initialIsFavorite: false,
                onSubmit:
                    ({
                      required String name,
                      required MuscleGroup? muscleGroup,
                      required bool isFavorite,
                    }) {
                      _runSearch(
                        name: name,
                        muscleGroup: muscleGroup,
                        isFavorite: isFavorite,
                      );
                    },
              ),
            ],
          ),
          results: AbsorbPointer(
            absorbing: isParentSaving,
            child: Opacity(
              opacity: isParentSaving ? 0.6 : 1.0,
              child: LiveSearchResultsFrame(
                isRefreshing: isRefreshing,
                isStale: isStale,
                hasItems: strengthExercises.isNotEmpty,
                child: SetExerciseSearchList(
                  isLoading: showSkeleton,
                  exercises: strengthExercises,
                  selectedIds: {for (final e in _selection) e.id},
                  onExerciseSelected: (exercise) {
                    if (isParentSaving ||
                        isSearchPending ||
                        !isMatched ||
                        exercise.type != ExerciseType.strength) {
                      return;
                    }
                    if (widget.onSelected != null) {
                      final existingIndex = _selection.indexWhere(
                        (e) => e.id == exercise.id,
                      );
                      if (existingIndex != -1) {
                        setState(() => _selection.removeAt(existingIndex));
                        return;
                      }
                      if (_selection.length < widget.capacity) {
                        setState(() => _selection.add(exercise));
                      } else {
                        AppSnackBar.showInfo(
                          context,
                          'Maximum ${widget.capacity} exercises selected.',
                        );
                      }
                      return;
                    }
                    widget.onExerciseSelected(exercise);
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
