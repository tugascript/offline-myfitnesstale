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
  late ExerciseType _selectedType;
  String _name = '';
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<WorkoutCubit>().getSelectionWorkouts(
        type: _selectedType,
        name: _name,
        isFavorite: _isFavorite,
      );
    });
  }

  void _onTypeChanged(ExerciseType nextType) {
    setState(() {
      _selectedType = nextType;
    });
    context.read<WorkoutCubit>().getSelectionWorkouts(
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
          previous.isLoading && !current.isLoading,
      listener: (context, state) {
        if (state.error != null) {
          AppSnackBar.showError(context, state.error?.description ?? 'Error');
        }
      },
      builder: (context, state) {
        final isBusy = state.isLoading || widget.isLoading;
        final workouts = state.workoutSelection
            .where((workout) => isCardio ? workout.isCardio : !workout.isCardio)
            .toList();

        return EntitySearchModal(
          title: 'Select Workout',
          icon: isCardio ? Icons.directions_run : Icons.fitness_center,
          header: ExerciseTypeToggle(
            selectedType: _selectedType,
            onChanged: _onTypeChanged,
            enabled: !isBusy,
          ),
          searchForm: ModalSearchForm(
            isLoading: isBusy,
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
                  context.read<WorkoutCubit>().getSelectionWorkouts(
                    type: _selectedType,
                    name: name,
                    muscleGroup: isCardio ? null : muscleGroup,
                    isFavorite: isFavorite,
                  );
                },
          ),
          results: WorkoutPlanWorkoutSearchList(
            isLoading: isBusy,
            workouts: workouts,
            onWorkoutSelected: widget.onWorkoutSelected,
          ),
        );
      },
    );
  }
}
