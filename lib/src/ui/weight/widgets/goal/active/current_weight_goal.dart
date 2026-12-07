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
import 'package:skeletonizer/skeletonizer.dart';

import '../../../../../data/repositories/weight/dtos/weight_goal_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/sizes/data_display_sizes.dart';
import '../../../../core/utils/converters.dart';
import '../../../../core/widgets/confirmation_dialog.dart';
import '../../../../home/view_models/profile_cubit.dart';
import '../../../../home/view_models/states/profile_state.dart';
import '../../../view_models/weight_record_cubit.dart';
import '../../../../core/widgets/goal_phase_badge.dart';
import '../goal_date.dart';
import '../goal_status_badge.dart';

class CurrentWeightGoal extends StatelessWidget {
  final DataDisplaySizesList sizes;

  final WeightGoalDto? weightGoal;
  final bool isLoading;
  final VoidCallback onEdit;

  const CurrentWeightGoal({
    super.key,
    required this.weightGoal,
    required this.isLoading,
    required this.sizes,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: sizes.padding,
            vertical: sizes.padding * 2,
          ),
          child: BlocBuilder<ProfileCubit, ProfileState>(
            builder: (context, state) {
              final theme = Theme.of(context);
              String displayWeight() {
                switch (state.system?.units) {
                  case Units.imperial:
                    return "${Converters.gramsToLbs(weightGoal?.targetWeight ?? 0).toStringAsFixed(2)} LBS";
                  case Units.metric:
                  case null:
                    return "${Converters.gramsToKg(weightGoal?.targetWeight ?? 0).toStringAsFixed(2)} KG";
                }
              }

              String displayBodyFatPercentage() {
                if (weightGoal?.targetFatPercentage == null) {
                  return "";
                }

                return " - ${Converters.intPercentToDouble(weightGoal!.targetFatPercentage!).toStringAsFixed(2)}%";
              }

              return Skeletonizer(
                enabled: isLoading || weightGoal == null,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          "Current Weight Goal",
                          style: TextStyle(
                            fontSize: sizes.titleFontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          key: const ValueKey('active-weight-goal-edit'),
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.edit_outlined,
                            size: sizes.titleFontSize * 1.2,
                            color:
                                theme.colorScheme.brightness == Brightness.dark
                                ? Colors.grey[400]
                                : Colors.grey[600],
                          ),
                          onPressed: onEdit,
                        ),
                      ],
                    ),
                    SizedBox(height: sizes.spacing),
                    Text(
                      displayWeight() + displayBodyFatPercentage(),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: sizes.subtitleFontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: sizes.spacing),
                    Row(
                      children: [
                        Expanded(
                          child: GoalPhaseBadge(
                            phase: weightGoal?.phase,
                            spacing: sizes.spacing / 2,
                            fontSize: sizes.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: sizes.spacing),
                        Expanded(
                          child: GoalStatusBadge(
                            status: weightGoal?.status,
                            spacing: sizes.spacing / 2,
                            fontSize: sizes.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: sizes.spacing),
                    Row(
                      children: [
                        Expanded(
                          child: GoalDate(
                            icon: Icons.flag_outlined,
                            units: state.system?.units ?? Units.imperial,
                            date: weightGoal?.startDate,
                            fontSize: sizes.fontSize,
                          ),
                        ),
                        if (weightGoal?.completedAt != null) ...[
                          SizedBox(width: sizes.spacing),
                          Expanded(
                            child: GoalDate(
                              icon: Icons.emoji_events_outlined,
                              units: state.system?.units ?? Units.imperial,
                              date: weightGoal?.completedAt,
                              fontSize: sizes.fontSize,
                            ),
                          ),
                        ],
                        SizedBox(width: sizes.spacing),
                        IconButton(
                          key: const ValueKey('active-weight-goal-delete'),
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.delete,
                            size: sizes.titleFontSize,
                            color:
                                theme.colorScheme.brightness == Brightness.dark
                                ? Colors.red[400]
                                : Colors.red[600],
                          ),
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => ConfirmationDialog(
                                title: 'Delete Weight Goal',
                                icon: Icons.delete,
                                isDestructive: true,
                                content: 'Are you sure you want to delete this weight goal? This action cannot be undone.',
                                onConfirm: () async {
                                  if (weightGoal != null) {
                                    await context
                                        .read<WeightRecordCubit>()
                                        .deleteWeightGoal(weightGoal!.id);
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
