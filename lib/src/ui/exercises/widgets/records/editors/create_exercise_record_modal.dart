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

import '../../../../../data/repositories/exercises/inputs/exercise_record_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../view_models/exercise_record_cubit.dart';
import '../../../view_models/states/exercise_record_state.dart';
import './exercise_record_form.dart';

class CreateExerciseRecordModal extends StatefulWidget {
  final Units units;
  final int exerciseId;

  const CreateExerciseRecordModal({
    super.key,
    required this.units,
    required this.exerciseId,
  });

  @override
  State<CreateExerciseRecordModal> createState() =>
      _CreateExerciseRecordModalState();
}

class _CreateExerciseRecordModalState extends State<CreateExerciseRecordModal> {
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
    required int exerciseId,
    required int weight,
    required int reps,
    required DateTime date,
  }) async {
    setState(() => _errorMessage = null);
    final cubit = context.read<ExerciseRecordCubit>();
    final created = await cubit.createExerciseRecord(
      ExerciseRecordInput(
        exerciseId: exerciseId,
        weight: weight,
        reps: reps,
        recordDate: date,
      ),
    );
    if (!mounted) return;
    if (created) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _errorMessage =
          cubit.state.error?.description ?? 'Failed to save exercise record';
    });
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      builder: (context, state) {
        final isBusy = state.isLoading;
        final latest =
            state.latestExerciseRecord?.exerciseId == widget.exerciseId
            ? state.latestExerciseRecord
            : null;

        return PopScope(
          canPop: _allowPop || (!isBusy && !_isDirty),
          onPopInvokedWithResult: (didPop, _) {
            if (didPop || isBusy) return;
            if (_isDirty) {
              _confirmDiscardAndPop();
            }
          },
          child: AppModal(
            title: 'Create Exercise Record',
            icon: Icons.trending_up,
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
                ExerciseRecordForm(
                  units: widget.units,
                  exerciseId: widget.exerciseId,
                  isLoading: isBusy,
                  submitLabel: 'CREATE EXERCISE RECORD',
                  initialDate: DateTime.now(),
                  initialWeight: latest?.weight,
                  initialReps: latest?.reps ?? 1,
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
