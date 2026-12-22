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

import '../../../../../data/repositories/weight/dtos/weight_goal_dto.dart';
import '../../../../../data/repositories/weight/inputs/weight_goal_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../utils/nullable.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../home/view_models/profile_cubit.dart';
import '../../../view_models/states/weight_record_state.dart';
import '../../../view_models/weight_record_cubit.dart';
import './weight_goal_form.dart';

class EditWeightGoalModal extends StatefulWidget {
  final WeightGoalDto weightGoal;

  const EditWeightGoalModal({super.key, required this.weightGoal});

  @override
  State<EditWeightGoalModal> createState() => _EditWeightGoalModalState();
}

class _EditWeightGoalModalState extends State<EditWeightGoalModal> {
  bool _isDirty = false;
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final units = context.select(
      (ProfileCubit c) => c.state.system?.units ?? Units.metric,
    );

    return BlocBuilder<WeightRecordCubit, WeightRecordState>(
      builder: (context, weightRecordState) {
        final isMutating = weightRecordState.isMutating;

        return AppGuardedModal(
          title: 'Edit Weight Goal',
          icon: Icons.flag_outlined,
          isBusy: isMutating,
          isDirty: _isDirty,
          errorMessage: _errorMessage,
          child: WeightGoalForm(
            units: units,
            isLoading: isMutating,
            submitLabel: 'UPDATE WEIGHT GOAL',
            submitIcon: Icons.save,
            initialWeight: widget.weightGoal.targetWeight,
            initialPhase: widget.weightGoal.phase,
            initialFatPercentage: widget.weightGoal.targetFatPercentage,
            onDirtyChanged: (dirty) {
              if (_isDirty != dirty) {
                setState(() => _isDirty = dirty);
              }
            },
            onSubmit: ({required weight, required phase, fatPercentage}) async {
              if (_errorMessage != null) {
                setState(() => _errorMessage = null);
              }
              final cubit = context.read<WeightRecordCubit>();
              final ok = await cubit.updateWeightGoal(
                widget.weightGoal.id,
                WeightGoalInput(
                  targetWeight: weight,
                  phase: phase,
                  targetFatPercentage: Nullable(fatPercentage),
                  startDate: widget.weightGoal.startDate,
                  status: widget.weightGoal.status,
                  completedAt: Nullable(widget.weightGoal.completedAt),
                ),
              );
              if (!context.mounted) return;
              if (ok) {
                Navigator.of(context).pop();
              } else {
                setState(() {
                  _errorMessage =
                      cubit.state.error?.description ??
                      'Failed to update weight goal';
                });
              }
            },
          ),
        );
      },
    );
  }
}
