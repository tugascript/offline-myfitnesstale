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
import '../workout_set_exercise_difficulty_input.dart';
import 'cardio_rpe_input.dart';

class ActiveEffortSheetRow extends StatelessWidget {
  final String displayValue;
  final bool isLoading;
  final void Function(BuildContext context) onTap;

  const ActiveEffortSheetRow._({
    super.key,
    required this.displayValue,
    required this.isLoading,
    required this.onTap,
  });

  factory ActiveEffortSheetRow.strength({
    Key? key,
    required WorkoutSetExerciseDifficultyType type,
    required int value,
    required bool isLoading,
    required void Function(WorkoutSetExerciseDifficultyType type, int value)
    onChanged,
  }) {
    final formatted = type == WorkoutSetExerciseDifficultyType.rmp
        ? '$value% ${type.value}'
        : '$value ${type.value}';
    return ActiveEffortSheetRow._(
      key: key,
      displayValue: formatted,
      isLoading: isLoading,
      onTap: (ctx) => _openStrengthSheet(
        ctx,
        initialType: type,
        initialValue: value,
        onChanged: onChanged,
      ),
    );
  }

  factory ActiveEffortSheetRow.cardio({
    Key? key,
    required int rpe,
    required bool isLoading,
    required ValueChanged<int> onChanged,
  }) {
    return ActiveEffortSheetRow._(
      key: key,
      displayValue: 'RPE $rpe',
      isLoading: isLoading,
      onTap: (ctx) =>
          _openCardioSheet(ctx, initialRpe: rpe, onChanged: onChanged),
    );
  }

  static Future<void> _openStrengthSheet(
    BuildContext context, {
    required WorkoutSetExerciseDifficultyType initialType,
    required int initialValue,
    required void Function(WorkoutSetExerciseDifficultyType type, int value)
    onChanged,
  }) async {
    var currentType = initialType;
    var currentValue = initialValue;

    final confirmed = await showAppBottomSheet<bool>(
      context: context,
      builder: (sheetContext) {
        final sizes = sheetContext.appSizes;
        return AppBottomSheet(
          title: 'Effort',
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WorkoutSetExerciseDifficultyInput(
                  initialDifficultyType: initialType,
                  initialDifficultyValue: initialValue,
                  onChanged: (type, value) {
                    currentType = type;
                    currentValue = value;
                  },
                ),
                SizedBox(height: sizes.spacing),
                AppElevatedButton(
                  label: 'Done',
                  fullWidth: true,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed == true) {
      onChanged(currentType, currentValue);
    }
  }

  static Future<void> _openCardioSheet(
    BuildContext context, {
    required int initialRpe,
    required ValueChanged<int> onChanged,
  }) async {
    var currentRpe = initialRpe;

    final confirmed = await showAppBottomSheet<bool>(
      context: context,
      builder: (sheetContext) {
        final sizes = sheetContext.appSizes;
        return AppBottomSheet(
          title: 'Effort (RPE)',
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CardioRpeInput(
                  initialRpe: initialRpe,
                  onChanged: (value) {
                    currentRpe = value;
                  },
                ),
                SizedBox(height: sizes.spacing),
                AppElevatedButton(
                  label: 'Done',
                  fullWidth: true,
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (confirmed == true) {
      onChanged(currentRpe);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Semantics(
      button: true,
      label: 'Effort: $displayValue',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          border: Border.all(color: colors.borderSubtle),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: isLoading ? null : () => onTap(context),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: sizes.minTapTarget),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: sizes.halfPadding,
                  vertical: sizes.thirdPadding,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.bolt,
                      size: sizes.iconSm,
                      color: colors.textMuted,
                    ),
                    SizedBox(width: sizes.halfSpacing),
                    Expanded(
                      child: Text(
                        'Effort',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        displayValue,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(width: sizes.quarterSpacing),
                    Icon(
                      Icons.tune,
                      size: sizes.iconSm,
                      color: colors.textSubtle,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
