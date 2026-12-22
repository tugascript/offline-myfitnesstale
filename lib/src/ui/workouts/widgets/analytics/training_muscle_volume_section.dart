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

import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workouts/dtos/training_analytics_dto.dart';
import '../../../../data/utils/display_names.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';

class TrainingMuscleVolumeSection extends StatelessWidget {
  final TrainingAnalyticsDto analytics;

  const TrainingMuscleVolumeSection({super.key, required this.analytics});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final maxSets = analytics.muscleGroupVolumes.fold<double>(
      0,
      (prev, item) => item.avgWeeklySets > prev ? item.avgWeeklySets : prev,
    );

    return AppSection(
      title: 'Weekly Muscle Distribution',
      wrapInCard: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (analytics.heatmapMuscles.primary.isNotEmpty ||
              analytics.heatmapMuscles.secondary.isNotEmpty) ...[
            MusclesDiagram(
              muscles: analytics.heatmapMuscles,
              primaryLegendLabel: 'High volume',
              secondaryLegendLabel: 'Moderate',
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          Text(
            'Muscle group bars show weekly average sets. Heatmap highlights '
            'muscles at ≥50% of peak weekly weighted volume (primary = 1, '
            'secondary = 0.5).',
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textSubtle,
            ),
          ),
          if (analytics.muscleGroupVolumes.isNotEmpty) ...[
            SizedBox(height: sizes.spacing),
            for (final item in analytics.muscleGroupVolumes) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      EnumDisplayNames.getMuscleGroupDisplayName(
                        item.muscleGroup,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(width: sizes.halfSpacing),
                  Text(
                    '${item.avgWeeklySets.toStringAsFixed(1)} sets/wk',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
              SizedBox(height: sizes.quarterSpacing),
              AppLinearProgressBar(
                value: maxSets > 0 ? item.avgWeeklySets / maxSets : 0,
              ),
              SizedBox(height: sizes.halfSpacing),
            ],
          ],
        ],
      ),
    );
  }
}
