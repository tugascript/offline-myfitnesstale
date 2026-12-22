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

import '../../../../data/repositories/exercises/dtos/strength_goal_dto.dart';
import '../../../../data/repositories/exercises/inputs/strength_goal_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../utils/nullable.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../home/view_models/profile_cubit.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import 'strength_goal_form.dart';

class EditStrengthGoalModal extends StatefulWidget {
  final StrengthGoalDto existingGoal;

  const EditStrengthGoalModal({super.key, required this.existingGoal});

  @override
  State<EditStrengthGoalModal> createState() => _EditStrengthGoalModalState();
}

class _EditStrengthGoalModalState extends State<EditStrengthGoalModal> {
  bool _isDirty = false;
  bool _allowPop = false;
  bool _isConfirmingDiscard = false;
  String? _errorMessage;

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
    required double targetWeight,
    required int targetReps,
    required int targetMaxStrength,
    required int exerciseId,
  }) async {
    setState(() => _errorMessage = null);
    final profileUnits =
        context.read<ProfileCubit>().state.system?.units ?? Units.metric;
    final targetWeightGrams = profileUnits == Units.imperial
        ? Converters.lbsToGrams(targetWeight)
        : Converters.kgToGrams(targetWeight);

    final cubit = context.read<ExerciseRecordCubit>();
    final success = await cubit.updateStrengthGoal(
      widget.existingGoal.id,
      StrengthGoalInput(
        name: Nullable(name),
        targetWeight: targetWeightGrams,
        targetReps: targetReps,
        targetMaxStrength: targetMaxStrength,
        status: widget.existingGoal.status,
        exerciseId: widget.existingGoal.exerciseId,
        startDate: widget.existingGoal.startDate,
        completedAt: Nullable(widget.existingGoal.completedAt),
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
          cubit.state.error?.description ?? 'Failed to save strength goal';
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final profileUnits =
        context.watch<ProfileCubit>().state.system?.units ?? Units.metric;
    final weightVal = profileUnits == Units.imperial
        ? Converters.gramsToLbs(widget.existingGoal.targetWeight)
        : Converters.gramsToKg(widget.existingGoal.targetWeight);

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
            title: 'Edit Strength Goal',
            icon: Icons.emoji_events_outlined,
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
                StrengthGoalForm(
                  initialName: widget.existingGoal.name,
                  initialWeight: weightVal.toStringAsFixed(1),
                  initialReps: widget.existingGoal.targetReps.toString(),
                  initialExerciseId: widget.existingGoal.exerciseId,
                  isLoading: isBusy,
                  submitLabel: 'UPDATE STRENGTH GOAL',
                  submitIcon: Icons.save,
                  units: profileUnits,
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
