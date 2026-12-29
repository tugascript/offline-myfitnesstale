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

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../core/design_system/design_system.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/states/workout_record_state.dart';
import '../view_models/states/workout_state.dart';
import '../view_models/workout_cubit.dart';
import '../view_models/workout_record_cubit.dart';
import '../widgets/progress/history/latest_workout_record.dart';
import '../widgets/progress/history/workout_record_history.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  final int? workoutId;
  final int? version;

  const WorkoutHistoryScreen({super.key, this.workoutId, this.version});

  static String location({int? workoutId, int? version}) {
    if (workoutId == null) {
      return Routes.workoutHistory.name;
    }
    if (version == null) {
      return '${Routes.workoutHistory.name}?id=$workoutId';
    }
    return '${Routes.workoutHistory.name}?id=$workoutId&version=$version';
  }

  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadWorkoutIfNeeded();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WorkoutHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutId != widget.workoutId ||
        oldWidget.version != widget.version) {
      _loadWorkoutIfNeeded();
    }
  }

  void _loadWorkoutIfNeeded() {
    if (widget.workoutId != null) {
      final workoutCubit = context.read<WorkoutCubit>();
      if (widget.version == null ||
          workoutCubit.state.selectedWorkout?.id != widget.workoutId ||
          workoutCubit.state.selectedWorkout?.version != widget.version) {
        workoutCubit.getWorkout(widget.workoutId!, version: widget.version);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final isSingleWorkout = widget.workoutId != null;

    return BlocBuilder<WorkoutCubit, WorkoutState>(
      buildWhen: (previous, current) =>
          previous.selectedWorkout != current.selectedWorkout ||
          previous.isLoading != current.isLoading,
      builder: (context, workoutState) {
        final selectedWorkout =
            workoutState.selectedWorkout?.id == widget.workoutId &&
                (widget.version != null || !workoutState.isLoading)
            ? workoutState.selectedWorkout
            : null;
        final workoutVersion = isSingleWorkout
            ? (widget.version ?? selectedWorkout?.version ?? 1)
            : null;

        return AppScaffold(
          title: isSingleWorkout
              ? (selectedWorkout?.name ?? 'Workout History')
              : 'Workout History',
          isEntity: isSingleWorkout,
          scrollable: false,
          body: BlocBuilder<ProfileCubit, ProfileState>(
            buildWhen: (previous, current) =>
                previous.system?.units != current.system?.units,
            builder: (context, profileState) {
              final units = profileState.system?.units ?? Units.metric;
              return BlocListener<WorkoutRecordCubit, WorkoutRecordState>(
                listenWhen: (previous, current) =>
                    (ModalRoute.of(context)?.isCurrent ?? true) &&
                    current.error != null &&
                    current.error != previous.error,
                listener: (context, state) {
                  AppSnackBar.showError(context, state.error!.description);
                },
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        sizes.viewPadding,
                        sizes.viewPadding,
                        sizes.viewPadding,
                        sizes.spacing,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: LatestWorkoutRecord(
                          units: units,
                          workoutId: widget.workoutId,
                          workoutVersion: workoutVersion,
                          isCardio: selectedWorkout?.isCardio,
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.symmetric(
                        horizontal: sizes.viewPadding,
                      ),
                      sliver: WorkoutRecordHistory(
                        units: units,
                        workoutId: widget.workoutId,
                        workoutVersion: workoutVersion,
                        isCardio: selectedWorkout?.isCardio,
                        scrollController: _scrollController,
                        bottomClearance: isSingleWorkout
                            ? sizes.buttonSize * 1.5
                            : sizes.doubleSpacing,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          floatingActionButton: isSingleWorkout
              ? AppFab(
                  key: const ValueKey('workout-record-add'),
                  tooltip: 'Log past workout',
                  onPressed: () {
                    context.push(
                      Routes.createWorkoutRecord.name
                          .replaceFirst(':id', widget.workoutId.toString())
                          .replaceFirst(
                            ':version',
                            (workoutVersion ?? 1).toString(),
                          ),
                    );
                  },
                )
              : null,
        );
      },
    );
  }
}
