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
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../home/view_models/profile_cubit.dart';
import '../../../../home/view_models/states/profile_state.dart';
import '../../../view_models/weight_record_cubit.dart';
import '../goal_date.dart';

class CurrentWeightGoal extends StatelessWidget {
  final WeightGoalDto? weightGoal;
  final bool isLoading;
  final bool isMutating;
  final VoidCallback onEdit;

  const CurrentWeightGoal({
    super.key,
    required this.weightGoal,
    required this.isLoading,
    this.isMutating = false,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        final units = state.system?.units ?? Units.metric;
        final bodyFat = weightGoal?.targetFatPercentage;

        return ActiveGoalCard(
          title: 'Current Weight Goal',
          isLoading: isLoading || weightGoal == null,
          isActionLoading: isMutating,
          editButtonKey: const ValueKey('active-weight-goal-edit'),
          onEdit: onEdit,
          deleteButtonKey: const ValueKey('active-weight-goal-delete'),
          onDelete: () {
            final cubit = context.read<WeightRecordCubit>();
            final goalId = weightGoal?.id;
            showAppConfirmationDialog(
              context: context,
              title: 'Delete Weight Goal',
              icon: Icons.delete,
              confirmLabel: 'Delete',
              isDestructive: true,
              content: 'Are you sure you want to delete this weight goal? This action cannot be undone.',
              onConfirm: () {
                if (goalId != null) {
                  cubit.deleteWeightGoal(goalId);
                }
              },
            );
          },
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: sizes.doubleSpacing,
                runSpacing: sizes.halfSpacing,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.monitor_weight, size: sizes.subtitleIconSize),
                      SizedBox(width: sizes.quarterSpacing),
                      Text(
                        Formatters.formatWeightGrams(
                          units,
                          weightGoal?.targetWeight ?? 0,
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: sizes.subtitleFontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (bodyFat != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.water_drop_outlined,
                          size: sizes.subtitleIconSize,
                        ),
                        SizedBox(width: sizes.quarterSpacing),
                        Text(
                          Formatters.formatBodyFatPercent(bodyFat),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: sizes.subtitleFontSize,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              SizedBox(height: sizes.spacing),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: sizes.halfSpacing,
                runSpacing: sizes.halfSpacing,
                children: [
                  GoalPhaseBadge(
                    phase: weightGoal?.phase,
                    isCompact: false,
                    fontWeight: FontWeight.bold,
                  ),
                  ProgressStatusBadge(
                    status: weightGoal?.status ?? ProgressStatus.inProgress,
                    isCompact: false,
                    fontWeight: FontWeight.bold,
                  ),
                ],
              ),
              SizedBox(height: sizes.spacing),
              Wrap(
                alignment: WrapAlignment.spaceEvenly,
                spacing: sizes.spacing,
                runSpacing: sizes.halfSpacing,
                children: [
                  GoalDate(
                    icon: Icons.flag_outlined,
                    units: units,
                    date: weightGoal?.startDate,
                  ),
                  if (weightGoal?.completedAt != null)
                    GoalDate(
                      icon: Icons.emoji_events_outlined,
                      units: units,
                      date: weightGoal?.completedAt,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
