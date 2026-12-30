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

import '../../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../workouts/view_models/states/workout_state.dart';
import '../../../../workouts/view_models/workout_cubit.dart';
import './workout_plan_workout_search_list.dart';

class WorkoutPlanWorkoutSearchModal extends StatefulWidget {
  final bool isLoading;
  final ExerciseType initialType;
  final void Function(WorkoutDto workout) onWorkoutSelected;

  const WorkoutPlanWorkoutSearchModal({
    super.key,
    required this.isLoading,
    this.initialType = ExerciseType.strength,
    required this.onWorkoutSelected,
  });

  @override
  State<WorkoutPlanWorkoutSearchModal> createState() =>
      _WorkoutPlanWorkoutSearchModalState();
}

class _WorkoutPlanWorkoutSearchModalState
    extends State<WorkoutPlanWorkoutSearchModal> {
  final _formController = ModalSearchFormController();
  late ExerciseType _selectedType;
  String _name = '';
  bool _isFavorite = false;
  List<WorkoutDto>? _lastWorkoutSelection;
  ExerciseType? _lastFilteredType;
  List<WorkoutDto> _cachedWorkouts = const [];
  int _modalRequestedId = 0;

  List<WorkoutDto> _resolveWorkouts(
    List<WorkoutDto> source,
    ExerciseType type,
  ) {
    if (!identical(_lastWorkoutSelection, source) ||
        _lastFilteredType != type) {
      _lastWorkoutSelection = source;
      _lastFilteredType = type;
      final isCardio = type == ExerciseType.cardio;
      _cachedWorkouts = source
          .where((workout) => isCardio ? workout.isCardio : !workout.isCardio)
          .toList(growable: false);
    }
    return _cachedWorkouts;
  }

  void _runSearch({
    required ExerciseType type,
    required String name,
    MuscleGroup? muscleGroup,
    required bool isFavorite,
  }) {
    final cubit = context.read<WorkoutCubit>();
    cubit.getSelectionWorkouts(
      type: type,
      name: name,
      muscleGroup: type == ExerciseType.cardio ? null : muscleGroup,
      isFavorite: isFavorite,
    );
    _modalRequestedId = cubit.state.selectionWorkoutsRequestId;
  }

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _runSearch(type: _selectedType, name: _name, isFavorite: _isFavorite);
    });
  }

  void _onTypeChanged(ExerciseType nextType) {
    _formController.cancelPending();
    setState(() {
      _selectedType = nextType;
    });
    _runSearch(
      type: nextType,
      name: _name,
      muscleGroup: null,
      isFavorite: _isFavorite,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCardio = _selectedType == ExerciseType.cardio;

    return BlocConsumer<WorkoutCubit, WorkoutState>(
      listenWhen: (previous, current) =>
          (previous.isSelectionLoading && !current.isSelectionLoading) ||
          (previous.isLoading && !current.isLoading) ||
          (previous.error != current.error && current.error != null),
      buildWhen: (previous, current) =>
          previous.isSelectionLoading != current.isSelectionLoading ||
          previous.lastCompletedSelectionRequestId !=
              current.lastCompletedSelectionRequestId ||
          previous.isLoading != current.isLoading ||
          previous.workoutSelection != current.workoutSelection ||
          previous.error != current.error,
      listener: (context, state) {
        if (state.isSelectionLoading || state.isLoading) return;
        if (state.error != null) {
          AppSnackBar.showError(context, state.error?.description ?? 'Error');
        }
      },
      builder: (context, state) {
        final isParentSaving = widget.isLoading;
        final isMatched =
            _modalRequestedId == 0 ||
            state.lastCompletedSelectionRequestId == _modalRequestedId;
        final isSearchPending = state.isSelectionLoading || state.isLoading;
        final workouts = _resolveWorkouts(
          state.workoutSelection,
          _selectedType,
        );
        final showSkeleton = isSearchPending && workouts.isEmpty;
        final isRefreshing = isSearchPending && workouts.isNotEmpty;
        final isStale = !isSearchPending && !isMatched && workouts.isNotEmpty;

        return EntitySearchModal(
          title: 'Select Workout',
          icon: isCardio ? Icons.directions_run : Icons.fitness_center,
          header: ExerciseTypeToggle(
            selectedType: _selectedType,
            onChanged: _onTypeChanged,
            enabled: !isParentSaving,
          ),
          searchForm: ModalSearchForm(
            controller: _formController,
            isLoading: isSearchPending,
            isLocked: isParentSaving,
            initialName: _name,
            initialMuscleGroup: null,
            initialIsFavorite: _isFavorite,
            showMuscleGroup: !isCardio,
            onNameChanged: (value) {
              _name = value;
            },
            onIsFavoriteChanged: (value) {
              _isFavorite = value;
            },
            onSubmit:
                ({
                  required String name,
                  required MuscleGroup? muscleGroup,
                  required bool isFavorite,
                }) {
                  _name = name;
                  _isFavorite = isFavorite;
                  _runSearch(
                    type: _selectedType,
                    name: name,
                    muscleGroup: muscleGroup,
                    isFavorite: isFavorite,
                  );
                },
          ),
          results: AbsorbPointer(
            absorbing: isParentSaving,
            child: Opacity(
              opacity: isParentSaving ? 0.6 : 1.0,
              child: LiveSearchResultsFrame(
                isRefreshing: isRefreshing,
                isStale: isStale,
                hasItems: workouts.isNotEmpty,
                child: WorkoutPlanWorkoutSearchList(
                  isLoading: showSkeleton,
                  workouts: workouts,
                  onWorkoutSelected: (workout) {
                    if (isParentSaving || isSearchPending || !isMatched) {
                      return;
                    }
                    widget.onWorkoutSelected(workout);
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
