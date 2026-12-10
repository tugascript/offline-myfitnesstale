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

import '../../../../data/repositories/workouts/inputs/workout_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/states/workout_state.dart';
import '../../view_models/workout_cubit.dart';
import './workout_base_form.dart';

class CreateWorkoutDialog extends StatelessWidget {
  final EditorType initialEditorType;

  const CreateWorkoutDialog({
    super.key,
    this.initialEditorType = EditorType.basic,
  });

  @override
  Widget build(BuildContext context) {
    return AppModal(
      title: 'Create Workout',
      icon: Icons.fitness_center,
      child: BlocBuilder<WorkoutCubit, WorkoutState>(
        builder: (context, state) {
          return WorkoutBaseForm(
            isLoading: state.isLoading,
            isEditing: false,
            submitLabel: "CREATE WORKOUT",
            initialName: "",
            initialIsFavorite: false,
            initialDifficulty: Difficulty.beginner,
            initialEditorType: initialEditorType,
            onSubmit:
                ({
                  required String name,
                  required bool isFavorite,
                  required Difficulty difficulty,
                  required EditorType editorType,
                  String? description,
                }) async {
                  final workoutCubit = context.read<WorkoutCubit>();
                  await workoutCubit.createWorkout(
                    WorkoutInput(
                      name: name,
                      isFavorite: isFavorite,
                      difficulty: difficulty,
                      editorType: editorType,
                      description: Nullable(description),
                    ),
                  );
                  await Future.delayed(const Duration(milliseconds: 10));

                  if (context.mounted) {
                    final cubitState = workoutCubit.state;
                    if (cubitState.error != null) {
                      AppSnackBar.showError(
                        context,
                        cubitState.error!.description,
                      );
                      Navigator.of(context).pop();
                    } else {
                      Navigator.of(context).pop();
                      if (cubitState.selectedWorkout != null) {
                        context.push(
                          "/workouts/${cubitState.selectedWorkout!.id}/edit",
                        );
                      }
                    }
                  }
                },
          );
        },
      ),
    );
  }
}
