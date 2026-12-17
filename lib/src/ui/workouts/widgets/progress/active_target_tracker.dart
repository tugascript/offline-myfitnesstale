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

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import 'active_target_evaluation.dart';

class ActiveTargetTracker extends StatelessWidget {
  final String targetLabel;
  final ActiveTargetEvaluation? evaluation;
  final bool isSetOverride;
  final int? setNumber;
  final VoidCallback? onMatch;
  final List<({int setNumber, int weightGrams, int reps, bool? hitTarget})>
  priorSets;
  final Units units;

  const ActiveTargetTracker({
    super.key,
    required this.targetLabel,
    this.evaluation,
    this.isSetOverride = false,
    this.setNumber,
    this.onMatch,
    this.priorSets = const [],
    this.units = Units.metric,
  });

  Color _resolveAccent(AppColorsExtension colors) {
    final eval = evaluation;
    if (eval == null) return colors.primaryEmphasis;
    return switch (eval.status) {
      ActiveTargetMatchStatus.onTarget ||
      ActiveTargetMatchStatus.exceeded => colors.success,
      ActiveTargetMatchStatus.below => colors.warning,
    };
  }

  String _formatPriorSet(
    ({int setNumber, int weightGrams, int reps, bool? hitTarget}) s,
  ) {
    final displayWeight = units == Units.imperial
        ? Converters.gramsToLbs(s.weightGrams)
        : Converters.gramsToKg(s.weightGrams);
    final weightStr = s.weightGrams > 0
        ? Formatters.formatWeight(displayWeight)
        : 'BW';
    final mark = s.hitTarget == true ? ' ✓' : '';
    return 'S${s.setNumber} $weightStr×${s.reps}$mark';
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final accent = _resolveAccent(colors);
    final showMatch =
        evaluation != null && !evaluation!.matchesExactly && onMatch != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        border: Border(
          top: BorderSide(color: colors.borderSubtle),
          right: BorderSide(color: colors.borderSubtle),
          bottom: BorderSide(color: colors.borderSubtle),
          left: BorderSide(color: accent, width: 3),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: sizes.halfPadding,
          vertical: sizes.thirdPadding,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: sizes.halfSpacing,
              runSpacing: sizes.quarterSpacing,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: sizes.quarterSpacing,
                  runSpacing: sizes.quarterSpacing,
                  children: [
                    Icon(
                      Icons.track_changes,
                      size: sizes.iconXs,
                      color: colors.primaryEmphasis,
                    ),
                    Text(
                      targetLabel,
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (isSetOverride && setNumber != null)
                      AppBadge(
                        label: 'Set $setNumber',
                        color: colors.primaryEmphasis,
                        isCompact: true,
                      ),
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: sizes.quarterSpacing,
                  children: [
                    if (evaluation != null)
                      AppBadge(
                        label: evaluation!.statusLabel,
                        color: accent,
                        isCompact: true,
                      ),
                    if (showMatch)
                      AppTextButton(
                        label: 'Match',
                        isDense: true,
                        isSecondary: true,
                        onPressed: onMatch,
                      ),
                  ],
                ),
              ],
            ),
            if (priorSets.isNotEmpty) ...[
              SizedBox(height: sizes.quarterSpacing),
              Wrap(
                spacing: sizes.halfSpacing,
                runSpacing: sizes.quarterSpacing,
                children: [
                  Text(
                    'Logged:',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.textSubtle,
                    ),
                  ),
                  for (final s in priorSets)
                    Text(
                      _formatPriorSet(s),
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: s.hitTarget == true
                            ? colors.success
                            : colors.textMuted,
                        fontWeight: s.hitTarget == true
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
