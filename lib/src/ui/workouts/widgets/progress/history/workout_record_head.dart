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

import '../../../../../data/repositories/workouts/dtos/workout_record_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../../core/utils/formatters.dart';

class WorkoutRecordHead extends StatelessWidget {
  final Units units;

  final bool isLoading;
  final WorkoutRecordDto? workoutRecord;
  final bool? isCardio;

  const WorkoutRecordHead({
    super.key,
    required this.units,
    required this.isLoading,
    required this.workoutRecord,
    this.isCardio,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final isCardioWorkout =
        isCardio ?? workoutRecord?.workout?.isCardio ?? false;

    return AppSkeleton(
      enabled: isLoading || workoutRecord == null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (workoutRecord?.workout != null) ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isCardioWorkout ? Icons.directions_run : Icons.fitness_center,
                  size: sizes.subtitleIconSize,
                ),
                Flexible(
                  child: Text(
                    " ${workoutRecord!.workout!.name}",
                    style: TextStyle(
                      fontSize: sizes.subtitleFontSize,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            SizedBox(height: sizes.spacing),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            mainAxisSize: MainAxisSize.max,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_today, size: sizes.iconSm),
                    Flexible(
                      child: Text(
                        " ${Formatters.formatDateTimeRange(units, workoutRecord?.startedAt ?? DateTime.now(), workoutRecord?.completedAt)}",
                        style: TextStyle(
                          fontSize: sizes.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (workoutRecord?.completedAt != null) ...[
                SizedBox(width: sizes.spacing),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule, size: sizes.iconSm),
                    Text(
                      " ${Formatters.formatDuration(workoutRecord!.completedAt!.difference(workoutRecord!.startedAt).inSeconds)}",
                      style: TextStyle(
                        fontSize: sizes.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          SizedBox(height: sizes.spacing),
          if (isCardioWorkout)
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Expanded(
                  child: AppMetricTile(
                    leading: Icon(Icons.repeat, size: sizes.iconSm),
                    label: 'Total Rounds',
                    value: (workoutRecord?.totalSets ?? 0).toString(),
                  ),
                ),
                Expanded(
                  child: AppMetricTile(
                    leading: Icon(Icons.timer, size: sizes.iconSm),
                    label: 'Total Rest',
                    value: Formatters.formatDuration(
                      workoutRecord?.totalRestSecs ?? 0,
                    ),
                  ),
                ),
              ],
            )
          else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Expanded(
                  child: AppMetricTile(
                    leading: Icon(Icons.scale, size: sizes.iconSm),
                    label: 'Total Volume',
                    value:
                        (units == Units.metric
                                ? Converters.gramsToKg(
                                    workoutRecord?.totalVolume ?? 0,
                                  ).round()
                                : Converters.gramsToLbs(
                                    workoutRecord?.totalVolume ?? 0,
                                  ).round())
                            .toString(),
                  ),
                ),
                Expanded(
                  child: AppMetricTile(
                    leading: Icon(Icons.timer, size: sizes.iconSm),
                    label: 'Total Rest',
                    value: Formatters.formatDuration(
                      workoutRecord?.totalRestSecs ?? 0,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: sizes.spacing),
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Expanded(
                  child: AppMetricTile(
                    leading: Icon(Icons.repeat, size: sizes.iconSm),
                    label: 'Total Sets',
                    value: (workoutRecord?.totalSets ?? 0).toString(),
                  ),
                ),
                Expanded(
                  child: AppMetricTile(
                    leading: Icon(Icons.repeat_one, size: sizes.iconSm),
                    label: 'Total Reps',
                    value: (workoutRecord?.totalReps ?? 0).toString(),
                  ),
                ),
              ],
            ),
            if (workoutRecord != null) ...[
              SizedBox(height: sizes.spacing),
              MusclesCarousel(muscles: workoutRecord!.muscles),
            ],
          ],
        ],
      ),
    );
  }
}
