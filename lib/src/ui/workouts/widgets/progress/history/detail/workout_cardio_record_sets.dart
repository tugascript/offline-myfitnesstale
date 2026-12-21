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

import '../../../../../../data/repositories/workouts/dtos/workout_cardio_set_dto.dart';
import '../../../../../../data/repositories/workouts/dtos/workout_cardio_set_record_dto.dart';
import '../../../../../core/design_system/design_system.dart';
import './workout_cardio_record_set_group.dart';

final class WorkoutCardioRecordSetsData {
  final WorkoutCardioSetDto workoutCardioSet;
  final List<WorkoutCardioSetRecordDto> cardioSetRecords;

  const WorkoutCardioRecordSetsData({
    required this.workoutCardioSet,
    required this.cardioSetRecords,
  });
}

class WorkoutCardioRecordSets extends StatelessWidget {
  final List<WorkoutCardioRecordSetsData> data;

  const WorkoutCardioRecordSets({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: sizes.spacing),
            child: Text(
              'Rounds',
              style: TextStyle(
                fontSize: sizes.titleFontSize,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.start,
            ),
          ),
        ),
        SliverList.builder(
          itemCount: data.length,
          itemBuilder: (_, i) => _KeepAliveCardioRecordGroup(
            key: ValueKey(data[i].workoutCardioSet.id),
            child: WorkoutCardioRecordSetGroup(
              workoutCardioSet: data[i].workoutCardioSet,
              cardioSetRecords: data[i].cardioSetRecords,
              initiallyExpanded: i == 0,
            ),
          ),
        ),
      ],
    );
  }
}

class _KeepAliveCardioRecordGroup extends StatefulWidget {
  final Widget child;

  const _KeepAliveCardioRecordGroup({super.key, required this.child});

  @override
  State<_KeepAliveCardioRecordGroup> createState() =>
      _KeepAliveCardioRecordGroupState();
}

class _KeepAliveCardioRecordGroupState
    extends State<_KeepAliveCardioRecordGroup>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
