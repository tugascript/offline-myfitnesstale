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
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_cubit.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import 'cardio_goal_form.dart';

class CreateCardioGoalModal extends StatefulWidget {
  final int? exerciseId;
  final CardioBaseMode initialMode;
  final String? initialUnit;

  const CreateCardioGoalModal({
    super.key,
    this.exerciseId,
    this.initialMode = CardioBaseMode.units,
    this.initialUnit,
  });

  @override
  State<CreateCardioGoalModal> createState() => _CreateCardioGoalModalState();
}

class _CreateCardioGoalModalState extends State<CreateCardioGoalModal> {
  bool _isDirty = false;
  bool _allowPop = false;
  bool _isConfirmingDiscard = false;
  String? _errorMessage;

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

  Future<void> _confirmDiscardAndPop() async {
    if (_isConfirmingDiscard || !mounted) return;
    _isConfirmingDiscard = true;
    try {
      final discard = await showAppConfirmationDialog(
        context: context,
        title: 'Discard changes?',
        content: 'You have unsaved changes. Discard them?',
        confirmLabel: 'Discard',
        isDestructive: true,
      );
      if (discard == true && mounted) {
        setState(() => _allowPop = true);
        Navigator.of(context).pop();
      }
    } finally {
      _isConfirmingDiscard = false;
    }
  }

  Future<void> _onSubmit({
    String? name,
    required CardioBaseMode mode,
    required int targetQuantity,
    required int targetDurationSecs,
    required int exerciseId,
  }) async {
    setState(() => _errorMessage = null);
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
      setState(() => _allowPop = true);
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _errorMessage =
          cubit.state.error?.description ?? 'Failed to save cardio goal';
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final showExerciseSelection = widget.exerciseId == null;
    final exercises = showExerciseSelection
        ? context
              .watch<ExerciseCubit>()
              .state
              .exerciseSelection
              .where((exercise) => exercise.type == ExerciseType.cardio)
              .toList()
        : const <ExerciseDto>[];

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      builder: (context, state) {
        final isBusy = state.isLoading;
        return PopScope(
          canPop: _allowPop || (!isBusy && !_isDirty),
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || isBusy) return;
            if (_isDirty) {
              _confirmDiscardAndPop();
            }
          },
          child: AppModal(
            title: 'Create Cardio Goal',
            icon: Icons.directions_run,
            canClose: !isBusy,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errorMessage case final errorMessage?) ...[
                  AppCallout(
                    tone: AppCalloutTone.danger,
                    icon: Icons.error_outline,
                    message: errorMessage,
                  ),
                  SizedBox(height: sizes.spacing),
                ],
                CardioGoalForm(
                  initialMode: widget.initialMode,
                  initialExerciseId: widget.exerciseId,
                  initialUnit: widget.initialUnit,
                  exercises: exercises,
                  showExerciseSelection: showExerciseSelection,
                  isLoading: isBusy,
                  submitLabel: 'CREATE CARDIO GOAL',
                  onDirtyChanged: (dirty) {
                    setState(() {
                      _isDirty = dirty;
                      if (_errorMessage != null) _errorMessage = null;
                    });
                  },
                  onSubmit: _onSubmit,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
