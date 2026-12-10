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

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/macro_tracking_cubit.dart';
import './macro_goal_type_badge.dart';

class MacroGoalCard extends StatelessWidget {
  final MacroGoalDto macroGoal;
  final bool isSkeleton;

  const MacroGoalCard({
    super.key,
    required this.macroGoal,
    this.isSkeleton = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final calorieSummary = macroGoal.goalType == MacroGoalType.calorieCycling
        ? '${macroGoal.targetCalories} kcal avg'
        : '${macroGoal.targetCalories} kcal';
    final macroSummary =
        'P: ${macroGoal.targetProtein}g • '
        'C: ${macroGoal.targetCarbs}g • '
        'F: ${macroGoal.targetFat}g'
        '${macroGoal.targetWaterIntakeMl != null ? ' • Water: ${macroGoal.targetWaterIntakeMl}ml' : ''}';

    return AppCard(
      margin: EdgeInsets.symmetric(vertical: sizes.margins / 2),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.max,
            children: [
              Expanded(
                child: Text(
                  calorieSummary,
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  softWrap: true,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(width: sizes.spacing),
              Expanded(
                child: GoalPhaseBadge(
                  phase: macroGoal.phase,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          Text(
            macroGoal.name,
            style: TextStyle(
              fontSize: sizes.fontSize,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: sizes.quarterSpacing),
          Text(
            macroSummary,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: sizes.spacing),
          Row(
            children: [
              Expanded(
                child: MacroGoalTypeBadge(
                  goalType: macroGoal.goalType,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(width: sizes.spacing),
              AppDeleteIconButton(
                tooltip: 'Delete Macro Goal',
                isLoading: isSkeleton,
                onDelete: isSkeleton
                    ? null
                    : () {
                        showAppConfirmationDialog(
                          context: context,
                          title: 'Delete Macro Goal',
                          icon: Icons.delete,
                          isDestructive: true,
                          content: 'Are you sure you want to delete this macro goal? This action cannot be undone.',
                          onConfirm: () {
                            context.read<MacroTrackingCubit>().deleteMacroGoal(
                              macroGoal.id,
                            );
                          },
                        );
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
