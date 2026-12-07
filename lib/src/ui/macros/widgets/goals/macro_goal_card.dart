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
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/goal_phase_badge.dart';
import '../../view_models/macro_tracking_cubit.dart';
import './macro_goal_type_badge.dart';

class MacroGoalCard extends StatelessWidget {
  final DataDisplaySizesList sizes;
  final MacroGoalDto macroGoal;
  final bool isSkeleton;

  const MacroGoalCard({
    super.key,
    required this.sizes,
    required this.macroGoal,
    this.isSkeleton = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.colorScheme.brightness == Brightness.dark;
    final calorieSummary = macroGoal.goalType == MacroGoalType.calorieCycling
        ? '${macroGoal.targetCalories} kcal avg'
        : '${macroGoal.targetCalories} kcal';
    final macroSummary =
        'P: ${macroGoal.targetProtein}g • '
        'C: ${macroGoal.targetCarbs}g • '
        'F: ${macroGoal.targetFat}g'
        '${macroGoal.targetWaterIntakeMl != null ? ' • Water: ${macroGoal.targetWaterIntakeMl}ml' : ''}';

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.symmetric(vertical: sizes.margins / 2),
      child: Padding(
        padding: EdgeInsets.all(sizes.padding),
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
                    spacing: sizes.halfSpacing,
                    fontSize: sizes.fontSize,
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
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: sizes.spacing),
            Row(
              children: [
                Expanded(
                  child: MacroGoalTypeBadge(
                    goalType: macroGoal.goalType,
                    spacing: sizes.halfSpacing,
                    fontSize: sizes.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(width: sizes.spacing),
                IconButton(
                  tooltip: 'Delete Macro Goal',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.delete,
                    size: sizes.titleFontSize,
                    color: isDark ? Colors.red[400] : Colors.red[600],
                  ),
                  onPressed: isSkeleton
                      ? null
                      : () {
                          showDialog<void>(
                            context: context,
                            builder: (_) => ConfirmationDialog(
                              title: 'Delete Macro Goal',
                              icon: Icons.delete,
                              isDestructive: true,
                              content: 'Are you sure you want to delete this macro goal? This action cannot be undone.',
                              onConfirm: () {
                                context
                                    .read<MacroTrackingCubit>()
                                    .deleteMacroGoal(macroGoal.id);
                              },
                            ),
                          );
                        },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
