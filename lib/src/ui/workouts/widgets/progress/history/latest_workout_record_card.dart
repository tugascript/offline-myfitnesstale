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

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workouts/dtos/workout_record_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import './workout_record_head.dart';

class LatestWorkoutRecordCard extends StatelessWidget {
  final Units units;

  final bool isLoading;
  final int? workoutId;
  final int? workoutVersion;
  final bool? isCardio;
  final WorkoutRecordDto? workoutRecord;

  const LatestWorkoutRecordCard({
    super.key,
    required this.units,
    required this.isLoading,
    required this.workoutId,
    required this.workoutVersion,
    this.isCardio,
    required this.workoutRecord,
  });

  @override
  Widget build(BuildContext context) {
    return LatestRecordCard(
      title: 'Latest Record',
      isLoading: isLoading || workoutRecord == null,
      showChevron: true,
      onTap: () {
        if (workoutRecord == null) {
          return;
        }

        final targetWorkoutId = workoutId ?? workoutRecord!.workoutId;
        context.push(
          '/workouts/$targetWorkoutId/history/${workoutRecord!.version}/records/${workoutRecord?.id}',
        );
      },
      child: WorkoutRecordHead(
        units: units,
        isLoading: isLoading,
        workoutRecord: workoutRecord,
        isCardio: isCardio,
      ),
    );
  }
}
