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

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/design_system/design_system.dart';

class PlanStatisticsWidget extends StatelessWidget {
  final int completedWorkouts;
  final int totalWorkouts;
  final double progressPercentage;
  final int completedWeeks;
  final int totalWeeks;

  const PlanStatisticsWidget({
    super.key,
    required this.completedWorkouts,
    required this.totalWorkouts,
    required this.progressPercentage,
    required this.completedWeeks,
    required this.totalWeeks,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final halfSpacing = sizes.halfSpacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Statistics',
          style: TextStyle(
            fontSize: sizes.subtitleFontSize,
            fontWeight: FontWeight.bold,
            color: colors.textMuted,
          ),
        ),
        SizedBox(height: sizes.spacing),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                context,
                'Completed',
                '$completedWorkouts',
                Icons.check_circle,
                colors.success,
              ),
            ),
            SizedBox(width: halfSpacing),
            Expanded(
              child: _buildStatCard(
                context,
                'Total',
                '$totalWorkouts',
                Icons.fitness_center,
                colors.info,
              ),
            ),
          ],
        ),
        SizedBox(height: halfSpacing),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                context,
                'Remaining',
                '${math.max(0, totalWorkouts - completedWorkouts)}',
                Icons.pending,
                colors.accentOrange,
              ),
            ),
            SizedBox(width: halfSpacing),
            Expanded(
              child: _buildStatCard(
                context,
                'Progress',
                '${progressPercentage.clamp(0.0, 100.0).toStringAsFixed(1)}%',
                Icons.trending_up,
                context.appTheme.primaryColor,
              ),
            ),
          ],
        ),
        SizedBox(height: halfSpacing),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                context,
                'Weeks Completed',
                '$completedWeeks',
                Icons.date_range,
                colors.accentPurple,
              ),
            ),
            SizedBox(width: halfSpacing),
            Expanded(
              child: _buildStatCard(
                context,
                'Total Weeks',
                '$totalWeeks',
                Icons.calendar_view_week,
                colors.accentTeal,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final halfSpacing = sizes.halfSpacing;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: sizes.fontSize * 2),
              SizedBox(width: halfSpacing),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: sizes.fontSize,
                    color: colors.textSubtle,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: halfSpacing),
          Text(
            value,
            style: TextStyle(
              fontSize: sizes.titleFontSize,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
