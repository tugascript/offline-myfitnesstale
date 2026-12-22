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

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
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
  late final DateTime _initialDate = DateTime.now();
  ExerciseRecordDto? _fetchedLatest;
  bool _isDirty = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<ExerciseRecordCubit>();
    final state = cubit.state;
    final alreadyMatches =
        state.latestExerciseRecord?.exerciseId == widget.exerciseId ||
        (state.latestExerciseId == widget.exerciseId &&
            !state.isLoadingLatest &&
            state.latestError == null);
    if (!alreadyMatches) {
      unawaited(_loadLatestRecord(cubit));
    }
  }

  Future<void> _loadLatestRecord(ExerciseRecordCubit cubit) async {
    final fetched = await cubit.fetchLatestExerciseRecord(widget.exerciseId);
    if (!mounted || fetched == null) return;
    setState(() => _fetchedLatest = fetched);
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
    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      builder: (context, state) {
        final isBusy = state.isLoading;
        final latest =
            state.latestExerciseRecord?.exerciseId == widget.exerciseId
            ? state.latestExerciseRecord
            : _fetchedLatest;

        return AppGuardedModal(
          title: 'Create Exercise Record',
          icon: Icons.trending_up,
          isBusy: isBusy,
          isDirty: _isDirty,
          errorMessage: _errorMessage,
          child: ExerciseRecordForm(
            units: widget.units,
            exerciseId: widget.exerciseId,
            isLoading: isBusy,
            submitLabel: 'CREATE EXERCISE RECORD',
            initialDate: _initialDate,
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
        );
      },
    );
  }
}
