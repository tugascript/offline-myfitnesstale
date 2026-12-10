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

import '../../../../../../data/repositories/workouts/dtos/workout_set_dto.dart';
import '../../../../../../data/repositories/workouts/dtos/workout_set_exercise_record_dto.dart';
import '../../../../../../data/repositories/workouts/dtos/workout_set_record_dto.dart';
import '../../../../../../data/utils/enums.dart';
import '../../../../../common/common.dart';
import '../../../../../core/design_system/design_system.dart';
import '../../../../../core/utils/converters.dart';
import '../../../../../core/utils/formatters.dart';

class WorkoutRecordSetGroup extends StatelessWidget {
  final Units units;
  final bool initiallyExpanded;

  final WorkoutSetDto workoutSet;
  final List<WorkoutSetRecordDto> setRecords;

  const WorkoutRecordSetGroup({
    super.key,
    required this.units,
    required this.initiallyExpanded,
    required this.workoutSet,
    required this.setRecords,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return AppCard(
      margin: EdgeInsets.symmetric(vertical: sizes.margins / 2),
      padding: EdgeInsets.zero,
      child: AppExpandingSection(
        dense: true,
        initiallyExpanded: initiallyExpanded,
        visualDensity: VisualDensity.compact,
        contentPadding: EdgeInsets.zero,
        titleWidget: WorkoutSetSummary(
          workoutsColor: colors.textMuted,
          restTimeColor: colors.textSubtle,
          workoutSet: workoutSet,
        ),
        children: [
          for (final setRecord in setRecords)
            _WorkoutRecordSet(units: units, setRecord: setRecord),
        ],
      ),
    );
  }
}

class _WorkoutRecordSet extends StatelessWidget {
  final Units units;
  final WorkoutSetRecordDto setRecord;

  const _WorkoutRecordSet({required this.units, required this.setRecord});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: sizes.halfSpacing),
      child: ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        leading: AppDetailNumber(number: setRecord.setNumber, large: true),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final setExerciseRecord
                in setRecord.setExerciseRecords ?? []) ...[
              _WorkoutRecordSetExercise(
                units: units,
                setExerciseRecord: setExerciseRecord,
              ),
              SizedBox(height: sizes.spacing),
            ],
            Row(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(Icons.schedule, size: sizes.iconSm),
                      Text(
                        ' ${Formatters.formatDuration(setRecord.completedAt?.difference(setRecord.startedAt).inSeconds ?? 0)}',
                        style: TextStyle(fontSize: sizes.fontSize),
                      ),
                    ],
                  ),
                ),
                if (setRecord.totalRestSecs != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.timer,
                        size: sizes.iconSm,
                        color: colors.textSubtle,
                      ),
                      Text(
                        ' ${Formatters.formatDuration(setRecord.totalRestSecs!)}',
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          color: colors.textSubtle,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutRecordSetExercise extends StatelessWidget {
  final Units units;

  final WorkoutSetExerciseRecordDto setExerciseRecord;

  const _WorkoutRecordSetExercise({
    required this.units,
    required this.setExerciseRecord,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final isMetric = units == Units.metric;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${isMetric ? Formatters.formatWeight(Converters.gramsToKg(setExerciseRecord.weightGrams)) : Formatters.formatWeight(Converters.gramsToLbs(setExerciseRecord.weightGrams))}${isMetric ? 'KG' : 'LBS'}',
              style: TextStyle(
                fontSize: sizes.fontSize,
                color: colors.textSubtle,
              ),
            ),
            Icon(
              Icons.remove,
              color: colors.textSubtle,
              size: sizes.fontSize * 0.9,
            ),
            Text(
              '${setExerciseRecord.reps}',
              style: TextStyle(
                fontSize: sizes.fontSize,
                color: colors.textSubtle,
              ),
            ),
            Icon(
              Icons.close,
              color: colors.textSubtle,
              size: sizes.fontSize * 0.9,
            ),
          ],
        ),
        Flexible(
          child: Text(
            ' ${setExerciseRecord.exercise?.name ?? 'Unknown Exercise'} ',
            style: TextStyle(fontSize: sizes.fontSize),
            softWrap: true,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ),
        _WorkoutRecordDifficulty(
          difficultyType: setExerciseRecord.difficulty.type,
          difficultyValue: setExerciseRecord.difficulty.value,
        ),
      ],
    );
  }
}

class _WorkoutRecordDifficulty extends StatelessWidget {
  final WorkoutSetExerciseDifficultyType difficultyType;
  final int difficultyValue;

  const _WorkoutRecordDifficulty({
    required this.difficultyType,
    required this.difficultyValue,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final color = context.appColors.danger;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.bolt, size: sizes.iconSm, color: color),
        Text(
          '$difficultyValue ${difficultyType.value}',
          style: TextStyle(fontSize: sizes.fontSize, color: color),
        ),
      ],
    );
  }
}
