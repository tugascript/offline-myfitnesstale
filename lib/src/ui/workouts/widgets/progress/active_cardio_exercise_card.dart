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

import '../../../../data/repositories/core/dtos/picture_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';

class ActiveCardioExerciseCard extends StatelessWidget {
  final CardioSetType setType;
  final int currentBlock;
  final int totalBlocks;
  final int currentRound;
  final int totalRounds;
  final int currentExercise;
  final int totalExercises;
  final String exerciseName;
  final CardioBaseMode mode;
  final int targetQuantity;
  final String? unit;
  final int exerciseRestSecs;
  final int setRestSecs;
  final PictureDto? picture;

  const ActiveCardioExerciseCard({
    super.key,
    required this.setType,
    required this.currentBlock,
    required this.totalBlocks,
    required this.currentRound,
    required this.totalRounds,
    required this.currentExercise,
    required this.totalExercises,
    required this.exerciseName,
    required this.mode,
    required this.targetQuantity,
    this.unit,
    required this.exerciseRestSecs,
    required this.setRestSecs,
    this.picture,
  });

  String _formatTarget() {
    if (mode == CardioBaseMode.time) {
      return Converters.formatDuration(targetQuantity);
    }
    final trimmedUnit = unit?.trim();
    if (trimmedUnit != null && trimmedUnit.isNotEmpty) {
      return '$targetQuantity $trimmedUnit';
    }
    return '$targetQuantity units';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sizes = context.appSizes;
    final showExerciseRest =
        setType == CardioSetType.interval && exerciseRestSecs > 0;
    final showSetRest = setRestSecs > 0;

    return AppCard(
      fullWidth: true,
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
                spacing: sizes.halfSpacing,
                runSpacing: sizes.quarterSpacing,
                children: [
                  CardioSetTypeBadge(setType: setType, isCompact: true),
                  Text(
                    setType == CardioSetType.interval
                        ? 'Round $currentRound of $totalRounds'
                        : 'Block $currentBlock of $totalBlocks',
                    style: TextStyle(
                      fontSize: sizes.smallFontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
              if (totalExercises > 1)
                Text(
                  'Exercise $currentExercise of $totalExercises',
                  style: TextStyle(
                    fontSize: sizes.smallFontSize,
                    color: colors.textMuted,
                  ),
                ),
            ],
          ),
          SizedBox(height: sizes.halfSpacing),
          if (AppPicture.hasValidPicture(picture) &&
              picture!.storage != PictureStorage.network) ...[
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: sizes.mediaMaxHeight * 0.55,
              ),
              child: AppPicture(
                picture: picture!,
                compactFallback: true,
                cacheHeight: 240,
                allowNetwork: false,
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          Text(
            exerciseName,
            style: TextStyle(
              fontSize: sizes.titleFontSize,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
          SizedBox(height: sizes.halfSpacing),
          Wrap(
            spacing: sizes.spacing,
            runSpacing: sizes.quarterSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _CardioPrescriptionItem(
                icon: mode == CardioBaseMode.time
                    ? Icons.schedule
                    : Icons.straighten,
                label: 'Target ${_formatTarget()}',
              ),
              if (showExerciseRest)
                _CardioPrescriptionItem(
                  icon: Icons.timer_outlined,
                  label:
                      'Exercise Rest ${Converters.formatDuration(exerciseRestSecs)}',
                ),
              if (showSetRest)
                _CardioPrescriptionItem(
                  icon: Icons.timer,
                  label: setType == CardioSetType.interval
                      ? 'Round Rest ${Converters.formatDuration(setRestSecs)}'
                      : 'Rest ${Converters.formatDuration(setRestSecs)}',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardioPrescriptionItem extends StatelessWidget {
  final IconData icon;
  final String label;

  const _CardioPrescriptionItem({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: sizes.iconXs, color: colors.textSubtle),
        SizedBox(width: sizes.quarterSpacing),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: colors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
