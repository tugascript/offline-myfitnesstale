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

import '../../../core/design_system/design_system.dart';

class ActivePlanProgressSummary extends StatefulWidget {
  final String planName;
  final String? description;
  final int completedWorkouts;
  final int totalWorkouts;
  final double progressPercentage;
  final int completedWeeks;
  final int totalWeeks;

  const ActivePlanProgressSummary({
    super.key,
    required this.planName,
    this.description,
    required this.completedWorkouts,
    required this.totalWorkouts,
    required this.progressPercentage,
    required this.completedWeeks,
    required this.totalWeeks,
  });

  @override
  State<ActivePlanProgressSummary> createState() =>
      _ActivePlanProgressSummaryState();
}

class _ActivePlanProgressSummaryState extends State<ActivePlanProgressSummary> {
  bool _notesExpanded = false;

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final clampedPct = widget.progressPercentage.clamp(0.0, 100.0);
    final trimmedNotes = widget.description?.trim();
    final hasNotes = trimmedNotes != null && trimmedNotes.isNotEmpty;

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  widget.planName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              AppBadge(
                label: '${clampedPct.toStringAsFixed(0)}%',
                color: colors.primaryEmphasis,
                isCompact: true,
              ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          AppSegmentedGauge(
            value: clampedPct / 100.0,
            segments: 14,
            color: colors.primaryEmphasis,
            trackColor: context.appTheme.colorScheme.surfaceContainerHighest,
            semanticsLabel: 'Plan progress',
            semanticsValue: '${clampedPct.toStringAsFixed(0)}%',
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.quarterSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _SummaryMetric(
                icon: Icons.fitness_center,
                text:
                    '${widget.completedWorkouts}/${widget.totalWorkouts} workouts',
              ),
              _SummaryMetric(
                icon: Icons.calendar_view_week,
                text: 'Weeks ${widget.completedWeeks}/${widget.totalWeeks}',
              ),
            ],
          ),
          if (hasNotes) ...[
            SizedBox(height: sizes.halfSpacing),
            InkWell(
              borderRadius: BorderRadius.zero,
              onTap: () => setState(() => _notesExpanded = !_notesExpanded),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: sizes.minTapTarget),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: sizes.quarterSpacing),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Notes',
                        style: TextStyle(
                          fontSize: sizes.smallFontSize,
                          fontWeight: FontWeight.w600,
                          color: colors.textMuted,
                        ),
                      ),
                      Icon(
                        _notesExpanded ? Icons.expand_less : Icons.expand_more,
                        size: sizes.iconSm,
                        color: colors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_notesExpanded) ...[
              SizedBox(height: sizes.quarterSpacing),
              Text(
                trimmedNotes,
                style: TextStyle(
                  fontSize: sizes.smallFontSize,
                  color: colors.textSubtle,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final IconData icon;
  final String text;

  const _SummaryMetric({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: sizes.iconXs, color: colors.textMuted),
        SizedBox(width: sizes.quarterSpacing),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
