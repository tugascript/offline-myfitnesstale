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
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../../exercises/view_models/states/exercise_state.dart';
import '../editors/set_exercise_search_list.dart';

class CardioExerciseSearchModal extends StatefulWidget {
  final bool isLoading;
  final ValueChanged<ExerciseDto> onExerciseSelected;

  const CardioExerciseSearchModal({
    super.key,
    required this.isLoading,
    required this.onExerciseSelected,
  });

  @override
  State<CardioExerciseSearchModal> createState() =>
      _CardioExerciseSearchModalState();
}

class _CardioExerciseSearchModalState extends State<CardioExerciseSearchModal> {
  final _formController = ModalSearchFormController();
  CardioBaseMode? _baseMode;
  List<ExerciseDto>? _lastExerciseSelection;
  List<ExerciseDto> _cachedCardioExercises = const [];
  int _modalRequestedId = 0;

  List<ExerciseDto> _resolveCardioExercises(List<ExerciseDto> source) {
    if (!identical(_lastExerciseSelection, source)) {
      _lastExerciseSelection = source;
      _cachedCardioExercises = source
          .where((exercise) => exercise.type == ExerciseType.cardio)
          .toList(growable: false);
    }
    return _cachedCardioExercises;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _search(name: '', isFavorite: false);
    });
  }

  void _search({required String name, required bool isFavorite}) {
    final cubit = context.read<ExerciseCubit>();
    cubit.getSelectionExercises(
      type: ExerciseType.cardio,
      name: name,
      isFavorite: isFavorite,
      cardioBaseMode: _baseMode,
    );
    _modalRequestedId = cubit.state.selectionExercisesRequestId;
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
        final isParentSaving = widget.isLoading;
        final isMatched =
            _modalRequestedId == 0 ||
            state.lastCompletedSelectionRequestId == _modalRequestedId;
        final isSearchPending = state.isSelectionLoading || state.isLoading;
        final cardioExercises = _resolveCardioExercises(
          state.exerciseSelection,
        );
        final showSkeleton = isSearchPending && cardioExercises.isEmpty;
        final isRefreshing = isSearchPending && cardioExercises.isNotEmpty;
        final isStale =
            !isSearchPending && !isMatched && cardioExercises.isNotEmpty;

        return EntitySearchModal(
          title: 'Select Cardio Exercise',
          icon: Icons.directions_run,
          searchForm: ModalSearchForm(
            controller: _formController,
            isLoading: isSearchPending,
            isLocked: isParentSaving,
            initialName: '',
            initialMuscleGroup: null,
            initialIsFavorite: false,
            showMuscleGroup: false,
            hintText: 'Search Cardio Exercises...',
            extraFilter: AppDropdown<CardioBaseMode>(
              isLoading: isParentSaving,
              value: _baseMode,
              emptyLabel: 'All Modes',
              items: CardioBaseMode.values,
              labelBuilder: EnumDisplayNames.getCardioBaseModeDisplayName,
              onChanged: (value) {
                setState(() => _baseMode = value);
                _formController.submitNow(force: true);
              },
            ),
            onSubmit: ({required name, muscleGroup, required isFavorite}) {
              _search(name: name, isFavorite: isFavorite);
            },
          ),
          results: AbsorbPointer(
            absorbing: isParentSaving,
            child: Opacity(
              opacity: isParentSaving ? 0.6 : 1.0,
              child: LiveSearchResultsFrame(
                isRefreshing: isRefreshing,
                isStale: isStale,
                hasItems: cardioExercises.isNotEmpty,
                child: SetExerciseSearchList(
                  isLoading: showSkeleton,
                  exercises: cardioExercises,
                  onExerciseSelected: (exercise) {
                    if (isParentSaving ||
                        isSearchPending ||
                        !isMatched ||
                        exercise.type != ExerciseType.cardio) {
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
