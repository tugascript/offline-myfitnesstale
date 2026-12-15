import '../../../common/unpublished_editors.dart';
import './basic_editor/basic_editor.dart';
import './advanced_editor/advanced_editor.dart';
import './cardio_editor/cardio_editor.dart';
import '../../../home/view_models/profile_cubit.dart';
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
    Future<void> open({
      required String name,
      required bool isFavorite,
      required Difficulty difficulty,
      required EditorType editorType,
      String? description,
    }) async {
      final input = WorkoutInput(
        name: name,
        isFavorite: isFavorite,
        difficulty: difficulty,
        editorType: editorType,
        description: Nullable(description),
      );
      final router = GoRouter.of(context);
      final cubit = context.read<WorkoutCubit>();
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => switch (editorType) {
            EditorType.basic => BasicEditor(
              workoutId: 0,
              creation: input,
              initialSets: const [],
              header: Text(name),
              units:
                  context.read<ProfileCubit>().state.system?.units ??
                  Units.metric,
            ),
            EditorType.advanced => AdvancedEditor(
              workoutId: 0,
              creation: input,
              initialSets: const [],
              header: Text(name),
              units:
                  context.read<ProfileCubit>().state.system?.units ??
                  Units.metric,
            ),
            EditorType.cardio => CardioEditor(
              workoutId: 0,
              creation: input,
              initialSets: const [],
              header: Text(name),
            ),
          },
        ),
      );
      if (!context.mounted) return;
      final id = cubit.state.selectedWorkout?.id;
      Navigator.of(context).pop();
      if (saved == true && id != null) router.push('/workouts/$id');
    }

    return AppModal(
      title: 'Create Workout',
      icon: Icons.fitness_center,
      child: BlocBuilder<WorkoutCubit, WorkoutState>(
        builder: (context, state) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UnpublishedEditors(
                kinds: const ['basic', 'advanced', 'cardio'],
                onSelect: (data) => open(
                  name: data['name'] as String,
                  isFavorite: data['isFavorite'] as bool,
                  difficulty: Difficulty.values.byName(
                    data['difficulty'] as String,
                  ),
                  description: data['description'] as String?,
                  editorType: EditorType.values.byName(
                    data['editorType'] as String,
                  ),
                ),
              ),
              WorkoutBaseForm(
                isLoading: state.isLoading,
                isEditing: false,
                submitLabel: "CREATE WORKOUT",
                initialName: "",
                initialIsFavorite: false,
                initialDifficulty: Difficulty.beginner,
                initialEditorType: initialEditorType,
                onSubmit: open,
              ),
            ],
          );
        },
      ),
    );
  }
}
