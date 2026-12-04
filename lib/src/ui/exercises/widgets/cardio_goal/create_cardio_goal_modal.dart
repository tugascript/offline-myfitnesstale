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

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/exercises/inputs/cardio_goal_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/layout/app_modal.dart';
import '../../view_models/exercise_cubit.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import 'cardio_goal_form.dart';

class CreateCardioGoalModal extends StatefulWidget {
  final ThemeData theme;
  final DataDisplaySizesList sizes;
  final int? exerciseId;
  final CardioBaseMode initialMode;
  final String? initialUnit;

  const CreateCardioGoalModal({
    super.key,
    required this.theme,
    required this.sizes,
    this.exerciseId,
    this.initialMode = CardioBaseMode.units,
    this.initialUnit,
  });

  @override
  State<CreateCardioGoalModal> createState() => _CreateCardioGoalModalState();
}

class _CreateCardioGoalModalState extends State<CreateCardioGoalModal> {
  @override
  void initState() {
    super.initState();
    if (widget.exerciseId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<ExerciseCubit>().getSelectionExercises(
          type: ExerciseType.cardio,
        );
      });
    }
  }

  Future<void> _onSubmit({
    String? name,
    required CardioBaseMode mode,
    required int targetQuantity,
    required int targetDurationSecs,
    required int exerciseId,
  }) async {
    final cubit = context.read<ExerciseRecordCubit>();
    final success = await cubit.createCardioGoal(
      CardioGoalInput(
        exerciseId: exerciseId,
        name: Nullable(name),
        mode: mode,
        targetQuantity: targetQuantity,
        targetDurationSecs: targetDurationSecs,
        startDate: DateTime.now(),
        status: ProgressStatus.inProgress,
      ),
    );

    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
      return;
    }

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          cubit.state.error?.description ?? 'Failed to save cardio goal',
          style: TextStyle(fontSize: widget.sizes.fontSize),
        ),
        backgroundColor: widget.theme.colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showExerciseSelection = widget.exerciseId == null;
    final exercises = showExerciseSelection
        ? context
              .watch<ExerciseCubit>()
              .state
              .exerciseSelection
              .where((exercise) => exercise.type == ExerciseType.cardio)
              .toList()
        : const <ExerciseDto>[];

    return AppModal(
      theme: widget.theme,
      sizes: widget.sizes,
      child: BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
        builder: (context, state) => CardioGoalForm(
          theme: widget.theme,
          sizes: widget.sizes,
          initialMode: widget.initialMode,
          initialExerciseId: widget.exerciseId,
          initialUnit: widget.initialUnit,
          exercises: exercises,
          showExerciseSelection: showExerciseSelection,
          isLoading: state.isLoading,
          submitLabel: 'CREATE CARDIO GOAL',
          onSubmit: _onSubmit,
        ),
      ),
    );
  }
}
