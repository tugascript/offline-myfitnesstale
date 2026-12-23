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

import '../../core/design_system/design_system.dart';

/// Formats a converted weekly trend rate with sign prefix, or `'Need 7+ days'`
/// when [convertedRate] is `null`.
String formatWeeklyRate(double? convertedRate, String unitLabel) {
  if (convertedRate == null) {
    return 'Need 7+ days';
  }
  final normalized = convertedRate.abs() < 0.005 ? 0.0 : convertedRate;
  final sign = normalized > 0 ? '+' : '';
  return '$sign${normalized.toStringAsFixed(2)} $unitLabel/wk';
}

/// Shared EWMA trendline metric tiles (`Trend` + `Weekly Rate`) and solid vs.
/// dashed legend row used by strength and weight progression charts.
class EwmaTrendSummary extends StatelessWidget {
  final String trendValue;
  final String weeklyRateValue;
  final String primaryLegendLabel;
  final String trendLegendLabel;
  final Key? trendMetricKey;
  final Key? weeklyRateMetricKey;
  final List<Widget> leadingMetrics;

  const EwmaTrendSummary({
    super.key,
    required this.trendValue,
    required this.weeklyRateValue,
    required this.primaryLegendLabel,
    this.trendLegendLabel = 'Trend (EWMA)',
    this.trendMetricKey,
    this.weeklyRateMetricKey,
    this.leadingMetrics = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: sizes.spacing,
          runSpacing: sizes.halfSpacing,
          children: [
            ...leadingMetrics,
            AppMetricTile(
              key: trendMetricKey,
              label: 'Trend',
              value: trendValue,
              icon: Icons.show_chart,
              iconColor: colors.accentPurple,
            ),
            AppMetricTile(
              key: weeklyRateMetricKey,
              label: 'Weekly Rate',
              value: weeklyRateValue,
              icon: Icons.trending_flat,
              iconColor: colors.textMuted,
            ),
          ],
        ),
        SizedBox(height: sizes.halfSpacing),
        Wrap(
          spacing: sizes.spacing,
          runSpacing: sizes.quarterSpacing,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppChartLegendItem(
              color: theme.colorScheme.primary,
              label: primaryLegendLabel,
            ),
            AppChartLegendItem(
              color: colors.accentPurple,
              label: trendLegendLabel,
              isDashed: true,
            ),
          ],
        ),
      ],
    );
  }
}
