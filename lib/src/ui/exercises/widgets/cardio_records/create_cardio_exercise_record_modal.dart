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
import '../../../../data/repositories/exercises/inputs/cardio_exercise_record_input.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import 'cardio_exercise_record_form.dart';

class CreateCardioExerciseRecordModal extends StatefulWidget {
  final ExerciseDto exercise;
  final Units units;

  const CreateCardioExerciseRecordModal({
    super.key,
    required this.exercise,
    this.units = Units.metric,
  });

  @override
  State<CreateCardioExerciseRecordModal> createState() =>
      _CreateCardioExerciseRecordModalState();
}

class _CreateCardioExerciseRecordModalState
    extends State<CreateCardioExerciseRecordModal> {
  bool _isDirty = false;
  String? _errorMessage;
  late final DateTime _initialDate;

  @override
  void initState() {
    super.initState();
    _initialDate = DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final details = widget.exercise.details as CardioExerciseDetails;

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      builder: (context, state) {
        final latest =
            state.latestCardioRecord?.exerciseId == widget.exercise.id
            ? state.latestCardioRecord
            : null;
        return AppGuardedModal(
          title: 'Log Cardio Record',
          icon: Icons.directions_run,
          isDirty: _isDirty,
          isBusy: state.isMutating,
          errorMessage: _errorMessage,
          child: CardioExerciseRecordForm(
            initialMode: latest?.mode ?? details.defaultMode,
            initialQuantity: latest?.quantity ?? 0,
            initialDurationSecs: latest?.durationSecs ?? 0,
            initialRpe: latest?.rpe,
            initialRecordDate: _initialDate,
            unit: details.unit,
            units: widget.units,
            isLoading: state.isMutating,
            submitLabel: 'Save Record',
            submitIcon: Icons.save,
            onDirtyChanged: (dirty) => setState(() => _isDirty = dirty),
            onSubmit:
                ({
                  required mode,
                  required quantity,
                  required durationSecs,
                  required rpe,
                  required recordDate,
                }) async {
                  setState(() => _errorMessage = null);
                  final cubit = context.read<ExerciseRecordCubit>();
                  final created = await cubit.createCardioExerciseRecord(
                    CardioExerciseRecordInput(
                      exerciseId: widget.exercise.id,
                      mode: mode,
                      quantity: quantity,
                      durationSecs: durationSecs,
                      rpe: rpe,
                      recordDate: recordDate,
                    ),
                  );
                  if (!context.mounted) return;
                  if (created != null) {
                    Navigator.of(context).pop(true);
                  } else {
                    setState(
                      () => _errorMessage =
                          cubit.state.error?.description ??
                          'Failed to save cardio record',
                    );
                  }
                },
          ),
        );
      },
    );
  }
}
