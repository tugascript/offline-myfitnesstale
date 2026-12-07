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

import '../../../../data/repositories/exercises/dtos/cardio_goal_dto.dart';
import '../../../../data/repositories/exercises/inputs/cardio_goal_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../utils/nullable.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/layout/app_modal.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import 'cardio_goal_form.dart';

class EditCardioGoalModal extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final CardioGoalDto existingGoal;

  const EditCardioGoalModal({
    super.key,
    required this.sizes,
    required this.existingGoal,
  });

  Future<void> _onSubmit(
    BuildContext context, {
    String? name,
    required CardioBaseMode mode,
    required int targetQuantity,
    required int targetDurationSecs,
    required int exerciseId,
  }) async {
    final cubit = context.read<ExerciseRecordCubit>();
    final success = await cubit.updateCardioGoal(
      existingGoal.id,
      CardioGoalInput(
        name: Nullable(name),
        mode: mode,
        targetQuantity: targetQuantity,
        targetDurationSecs: targetDurationSecs,
        status: existingGoal.status,
        exerciseId: existingGoal.exerciseId,
        startDate: existingGoal.startDate,
        completedAt: Nullable(existingGoal.completedAt),
      ),
    );

    if (!context.mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
      return;
    }

    final theme = Theme.of(context);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          cubit.state.error?.description ?? 'Failed to save cardio goal',
          style: TextStyle(fontSize: sizes.fontSize),
        ),
        backgroundColor: theme.colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final details = existingGoal.exercise?.details;
    final unit = details is CardioExerciseDetails ? details.unit : null;

    return AppModal(
      sizes: sizes,
      title: 'Edit Cardio Goal',
      icon: Icons.directions_run,
      child: BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
        builder: (context, state) => CardioGoalForm(
          sizes: sizes,
          initialName: existingGoal.name,
          initialMode: existingGoal.mode,
          initialQuantity: existingGoal.targetQuantity,
          initialDurationSecs: existingGoal.targetDurationSecs,
          initialExerciseId: existingGoal.exerciseId,
          initialUnit: unit,
          isLoading: state.isLoading,
          submitLabel: 'UPDATE CARDIO GOAL',
          submitIcon: Icons.save,
          onSubmit:
              ({
                name,
                required mode,
                required targetQuantity,
                required targetDurationSecs,
                required exerciseId,
              }) => _onSubmit(
                context,
                name: name,
                mode: mode,
                targetQuantity: targetQuantity,
                targetDurationSecs: targetDurationSecs,
                exerciseId: exerciseId,
              ),
        ),
      ),
    );
  }
}
