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

import '../../../../core/design_system/design_system.dart';
import '../../../view_models/states/weight_record_state.dart';
import '../../../view_models/weight_record_cubit.dart';
import '../editor/edit_weight_goal_modal.dart';
import './current_weight_goal.dart';
import './empty_weight_goal.dart';

class ActiveWeightGoal extends StatefulWidget {
  const ActiveWeightGoal({super.key});

  @override
  State<ActiveWeightGoal> createState() => _ActiveWeightGoalState();
}

class _ActiveWeightGoalState extends State<ActiveWeightGoal> {
  @override
  void initState() {
    super.initState();
    context.read<WeightRecordCubit>().getActiveWeightGoal();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WeightRecordCubit, WeightRecordState>(
      builder: (context, state) {
        if (!state.isLoadingActiveGoal && state.activeGoalError != null) {
          return AppCard(
            fullWidth: true,
            child: AppErrorState(
              title: 'Could not load active weight goal',
              description: state.activeGoalError?.description,
              actionLabel: 'Retry',
              actionIcon: Icons.refresh,
              actionButtonKey: const ValueKey('active-weight-goal-retry'),
              onAction: () {
                context.read<WeightRecordCubit>().getActiveWeightGoal();
              },
            ),
          );
        }

        final isWaitingForActiveGoal =
            state.isLoadingActiveGoal || !state.hasLoadedActiveGoal;
        if (!isWaitingForActiveGoal && state.activeWeightGoal == null) {
          return const EmptyWeightGoal();
        }

        final activeGoal = state.activeWeightGoal;
        return CurrentWeightGoal(
          weightGoal: activeGoal,
          isLoading: state.isLoadingActiveGoal || activeGoal == null,
          isMutating: state.isMutating,
          onEdit: () {
            if (!state.isLoadingActiveGoal && activeGoal != null) {
              showAppModal(
                context: context,
                builder: (_) => EditWeightGoalModal(weightGoal: activeGoal),
              );
            }
          },
        );
      },
    );
  }
}
