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

import '../../../../../data/repositories/weight/inputs/weight_goal_input.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../../utils/nullable.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../home/view_models/profile_cubit.dart';
import '../../../../home/view_models/states/profile_state.dart';
import '../../../view_models/states/weight_record_state.dart';
import '../../../view_models/weight_record_cubit.dart';
import './weight_goal_form.dart';

class CreateWeightGoalModal extends StatefulWidget {
  const CreateWeightGoalModal({super.key});

  @override
  State<CreateWeightGoalModal> createState() => _CreateWeightGoalModalState();
}

class _CreateWeightGoalModalState extends State<CreateWeightGoalModal> {
  String? _errorMessage;

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, profileState) {
        return BlocBuilder<WeightRecordCubit, WeightRecordState>(
          builder: (context, weightRecordState) {
            final isMutating = weightRecordState.isMutating;

            return PopScope(
              canPop: !isMutating,
              child: AppModal(
                title: 'Create Weight Goal',
                icon: Icons.flag_outlined,
                canClose: !isMutating,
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
                    WeightGoalForm(
                      isLoading: isMutating,
                      submitLabel: 'CREATE WEIGHT GOAL',
                      initialWeight: null,
                      initialPhase: WeightGoalPhase.cut,
                      onSubmit:
                          ({
                            required phase,
                            required weight,
                            fatPercentage,
                          }) async {
                            if (_errorMessage != null) {
                              setState(() {
                                _errorMessage = null;
                              });
                            }
                            final cubit = context.read<WeightRecordCubit>();
                            final ok = await cubit.createWeightGoal(
                              WeightGoalInput(
                                targetWeight: weight,
                                targetFatPercentage: Nullable(fatPercentage),
                                startDate: DateTime.now(),
                                phase: phase,
                              ),
                            );
                            if (!context.mounted) return;
                            if (ok) {
                              Navigator.of(context).pop();
                            } else {
                              setState(() {
                                _errorMessage =
                                    cubit.state.error?.description ??
                                    'Failed to create weight goal';
                              });
                            }
                          },
                      units: profileState.system?.units ?? Units.metric,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
