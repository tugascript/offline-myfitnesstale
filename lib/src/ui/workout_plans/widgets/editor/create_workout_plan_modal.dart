import '../../../common/unpublished_editors.dart';
import './weeks/workout_plan_weeks_editor.dart';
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

import '../../../../data/repositories/workout_plans/inputs/workout_plan_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/states/workout_plan_state.dart';
import '../../view_models/workout_plan_cubit.dart';
import './workout_plan_base_form.dart';

class CreateWorkoutPlanModal extends StatelessWidget {
  const CreateWorkoutPlanModal({super.key});

  @override
  Widget build(BuildContext context) {
    Future<void> open({
      required String name,
      required bool isFavorite,
      required Difficulty difficulty,
      required WorkoutPlanScheduleType scheduleType,
      String? description,
    }) async {
      final input = WorkoutPlanInput(
        name: name,
        isFavorite: isFavorite,
        difficulty: difficulty,
        scheduleType: scheduleType,
        description: Nullable(description),
      );
      final router = GoRouter.of(context);
      final cubit = context.read<WorkoutPlanCubit>();
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => WorkoutPlanWeeksEditor(
            workoutPlanId: 0,
            creation: input,
            currentVersion: 0,
            scheduleType: scheduleType,
            initialWeeks: const [],
            header: Text(name),
          ),
        ),
      );
      if (!context.mounted) return;
      final id = cubit.state.selectedWorkoutPlan?.id;
      Navigator.of(context).pop();
      if (saved == true && id != null) router.push('/workout-plans/$id');
    }

    return AppModal(
      title: 'Create Workout Plan',
      icon: Icons.event_note,
      child: BlocBuilder<WorkoutPlanCubit, WorkoutPlanState>(
        builder: (context, state) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UnpublishedEditors(
                kinds: const ['plan'],
                onSelect: (data) => open(
                  name: data['name'] as String,
                  isFavorite: data['isFavorite'] as bool,
                  difficulty: Difficulty.values.byName(
                    data['difficulty'] as String,
                  ),
                  description: data['description'] as String?,
                  scheduleType: WorkoutPlanScheduleType.values.byName(
                    data['scheduleType'] as String,
                  ),
                ),
              ),
              WorkoutPlanBaseForm(
                isLoading: state.isLoading,
                submitLabel: 'CREATE WORKOUT PLAN',
                initialName: '',
                initialIsFavorite: false,
                initialDifficulty: Difficulty.beginner,
                initialDescription: null,
                onSubmit: open,
              ),
            ],
          );
        },
      ),
    );
  }
}
