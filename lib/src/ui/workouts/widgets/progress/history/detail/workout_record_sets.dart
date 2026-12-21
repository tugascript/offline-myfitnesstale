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
import '../../../../../../data/repositories/workouts/dtos/workout_set_record_dto.dart';
import '../../../../../../data/utils/enums.dart';
import '../../../../../core/design_system/design_system.dart';
import './workout_record_set_group.dart';

final class WorkoutRecordSetsData {
  final WorkoutSetDto workoutSet;
  final List<WorkoutSetRecordDto> setRecords;

  const WorkoutRecordSetsData({
    required this.workoutSet,
    required this.setRecords,
  });
}

class WorkoutRecordSets extends StatelessWidget {
  final Units units;
  final bool showTargets;

  final List<WorkoutRecordSetsData> data;

  const WorkoutRecordSets({
    super.key,
    required this.units,
    this.showTargets = true,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(bottom: sizes.spacing),
            child: Text(
              'Sets',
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
          itemBuilder: (_, i) => _KeepAliveRecordGroup(
            key: ValueKey(data[i].workoutSet.id),
            child: WorkoutRecordSetGroup(
              units: units,
              showTargets: showTargets,
              workoutSet: data[i].workoutSet,
              setRecords: data[i].setRecords,
              initiallyExpanded: i == 0,
            ),
          ),
        ),
      ],
    );
  }
}

class _KeepAliveRecordGroup extends StatefulWidget {
  final Widget child;

  const _KeepAliveRecordGroup({super.key, required this.child});

  @override
  State<_KeepAliveRecordGroup> createState() => _KeepAliveRecordGroupState();
}

class _KeepAliveRecordGroupState extends State<_KeepAliveRecordGroup>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
