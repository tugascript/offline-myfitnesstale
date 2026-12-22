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
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';

class TrainingAnalyticsSummaryCards extends StatelessWidget {
  final TrainingAnalyticsDto analytics;
  final Units units;

  const TrainingAnalyticsSummaryCards({
    super.key,
    required this.analytics,
    required this.units,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isMetric = units == Units.metric;
    final tonnageDisplay = isMetric
        ? Converters.gramsToKg(analytics.totalTonnageGrams)
        : Converters.gramsToLbs(analytics.totalTonnageGrams);
    final unitSuffix = isMetric ? 'kg' : 'lbs';
    final tonnageLabel = tonnageDisplay >= 999.5
        ? '${(tonnageDisplay / 1000).toStringAsFixed(1)}k $unitSuffix'
        : '${tonnageDisplay.toStringAsFixed(0)} $unitSuffix';

    return AppCard(
      fullWidth: true,
      child: Wrap(
        spacing: sizes.spacing,
        runSpacing: sizes.spacing,
        children: [
          AppMetricTile(
            key: const ValueKey('analytics-sessions-metric'),
            label: 'Sessions',
            value:
                '${analytics.totalSessions} '
                '(${analytics.strengthSessions}S · ${analytics.cardioSessions}C)',
            icon: Icons.fitness_center,
            iconColor: colors.primary,
          ),
          AppMetricTile(
            key: const ValueKey('analytics-sets-metric'),
            label: 'Strength Sets',
            value: analytics.totalStrengthSets.toString(),
            icon: Icons.repeat,
            iconColor: colors.accentPurple,
          ),
          AppMetricTile(
            key: const ValueKey('analytics-tonnage-metric'),
            label: 'Tonnage',
            value: tonnageLabel,
            icon: Icons.scale,
            iconColor: colors.accentTeal,
          ),
          AppMetricTile(
            key: const ValueKey('analytics-cardio-metric'),
            label: 'Cardio Time',
            value: Formatters.formatDuration(analytics.totalCardioDurationSecs),
            icon: Icons.timer_outlined,
            iconColor: colors.accentOrange,
          ),
        ],
      ),
    );
  }
}
