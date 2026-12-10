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
import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../home/view_models/profile_cubit.dart';
import '../../../../home/view_models/states/profile_state.dart';
import './weight_goal_form.dart';

class UpdateWeightGoalCard extends StatelessWidget {
  final WeightGoalDto weightGoal;
  final bool isLoading;
  final String submitLabel;
  final int initialWeight;
  final WeightGoalPhase initialPhase;
  final int? initialFatPercentage;
  final void Function({
    required int weight,
    required WeightGoalPhase phase,
    int? fatPercentage,
  })
  onSubmit;
  final VoidCallback onClose;

  const UpdateWeightGoalCard({
    super.key,
    required this.weightGoal,
    required this.isLoading,
    required this.submitLabel,
    required this.initialWeight,
    required this.initialPhase,
    this.initialFatPercentage,
    required this.onSubmit,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      fullWidth: true,
      padding: EdgeInsets.symmetric(
        horizontal: sizes.padding,
        vertical: sizes.doublePadding,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Current Weight Goal',
                  style: TextStyle(
                    fontSize: sizes.titleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              AppIconButton(
                icon: Icons.close,
                tooltip: 'Close',
                color: colors.textMuted,
                onPressed: onClose,
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          BlocBuilder<ProfileCubit, ProfileState>(
            builder: (context, state) {
              return WeightGoalForm(
                units: state.system?.units ?? Units.metric,
                isLoading: isLoading,
                submitLabel: submitLabel,
                initialWeight: initialWeight,
                initialPhase: initialPhase,
                initialFatPercentage: initialFatPercentage,
                onSubmit: onSubmit,
                submitIcon: Icons.save,
              );
            },
          ),
        ],
      ),
    );
  }
}
