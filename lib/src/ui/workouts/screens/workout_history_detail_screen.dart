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

import '../../../data/repositories/workouts/dtos/workout_cardio_set_record_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_set_record_dto.dart';
import '../../../data/utils/dates.dart';
import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../core/design_system/design_system.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/states/workout_record_state.dart';
import '../view_models/states/workout_state.dart';
import '../view_models/workout_cubit.dart';
import '../view_models/workout_record_cubit.dart';
import '../widgets/progress/history/detail/workout_cardio_record_sets.dart';
import '../widgets/progress/history/detail/workout_record_head_card.dart';
import '../widgets/progress/history/detail/workout_record_sets.dart';

class WorkoutHistoryDetailScreen extends StatefulWidget {
  final int workoutId;
  final int workoutRecordId;
  final int version;

  const WorkoutHistoryDetailScreen({
    super.key,
    required this.workoutId,
    required this.workoutRecordId,
    required this.version,
  });

  @override
  State<WorkoutHistoryDetailScreen> createState() =>
      _WorkoutHistoryDetailScreenState();
}

class _WorkoutHistoryDetailScreenState
    extends State<WorkoutHistoryDetailScreen> {
  late final WorkoutCubit _workoutCubit;
  int? _syncedTargetsAsOf;
  int? _pendingWorkoutRequestId;

  Future<void> _syncHistoricalWorkoutTargets(DateTime startedAt) async {
    final asOf = DateUtilities.getDateUnix(startedAt);
    if (_syncedTargetsAsOf == asOf) return;
    _syncedTargetsAsOf = asOf;
    final future = _workoutCubit.getWorkout(
      widget.workoutId,
      version: widget.version,
      targetsAsOf: asOf,
      refresh: true,
    );
    final int requestId = _workoutCubit.state.selectedWorkoutRequestId;
    _pendingWorkoutRequestId = requestId;
    await future;
    if (_pendingWorkoutRequestId == requestId) {
      _pendingWorkoutRequestId = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _workoutCubit = context.read<WorkoutCubit>();

    final workoutRecordCubit = context.read<WorkoutRecordCubit>();
    final selectedRecord = workoutRecordCubit.state.selectedWorkoutRecord;
    final hasRecord =
        selectedRecord != null && selectedRecord.id == widget.workoutRecordId;

    if (hasRecord) {
      _syncHistoricalWorkoutTargets(selectedRecord.startedAt);
    } else {
      workoutRecordCubit.getWorkoutRecord(widget.workoutRecordId);
    }
  }

  @override
  void dispose() {
    if (_pendingWorkoutRequestId != null && !_workoutCubit.isClosed) {
      _workoutCubit.cancelSelectedWorkoutRequest(_pendingWorkoutRequestId!);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, profileState) {
        return BlocBuilder<WorkoutCubit, WorkoutState>(
          builder: (context, workoutState) {
            final isCardio = workoutState.selectedWorkout?.isCardio ?? false;
            return AppScaffold(
              title: workoutState.selectedWorkout?.name ?? 'Workout Details',
              scrollable: true,
              body: Padding(
                padding: EdgeInsets.all(sizes.viewPadding),
                child: BlocConsumer<WorkoutRecordCubit, WorkoutRecordState>(
                  listenWhen: (previous, current) =>
                      current.selectedWorkoutRecord?.id ==
                          widget.workoutRecordId &&
                      previous.selectedWorkoutRecord !=
                          current.selectedWorkoutRecord,
                  listener: (context, workoutRecordState) {
                    final record = workoutRecordState.selectedWorkoutRecord;
                    if (record != null) {
                      _syncHistoricalWorkoutTargets(record.startedAt);
                    }
                  },
                  builder: (context, workoutRecordState) {
                    final selectedRecord =
                        workoutRecordState.selectedWorkoutRecord;
                    if (selectedRecord != null &&
                        selectedRecord.id == widget.workoutRecordId &&
                        _syncedTargetsAsOf == null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          _syncHistoricalWorkoutTargets(
                            selectedRecord.startedAt,
                          );
                        }
                      });
                    }
                    final Map<int, List<WorkoutSetRecordDto>> setRecordsMap =
                        workoutRecordState.selectedWorkoutRecord?.setRecords
                            ?.fold<Map<int, List<WorkoutSetRecordDto>>>(
                              {},
                              (map, s) => map
                                ..update(
                                  s.workoutSetId,
                                  (value) => value..add(s),
                                  ifAbsent: () => [s],
                                ),
                            ) ??
                        {};

                    final Map<int, List<WorkoutCardioSetRecordDto>>
                    cardioSetRecordsMap =
                        workoutRecordState
                            .selectedWorkoutRecord
                            ?.cardioSetRecords
                            ?.fold<Map<int, List<WorkoutCardioSetRecordDto>>>(
                              {},
                              (map, s) => map
                                ..update(
                                  s.workoutCardioSetId,
                                  (value) => value..add(s),
                                  ifAbsent: () => [s],
                                ),
                            ) ??
                        {};

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Record details',
                          style: TextStyle(
                            fontSize: sizes.titleFontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: sizes.spacing),
                        WorkoutRecordHeadCard(
                          units: profileState.system?.units ?? Units.metric,
                          isLoading: workoutRecordState.isLoading,
                          workoutRecord:
                              workoutRecordState.selectedWorkoutRecord,
                          isCardio: workoutState.selectedWorkout?.isCardio,
                        ),
                        SizedBox(height: sizes.spacing),
                        if (isCardio)
                          WorkoutCardioRecordSets(
                            data:
                                workoutState.selectedWorkout?.cardioSets
                                    ?.where(
                                      (set) =>
                                          cardioSetRecordsMap[set.id] != null,
                                    )
                                    .map(
                                      (set) => WorkoutCardioRecordSetsData(
                                        workoutCardioSet: set,
                                        cardioSetRecords:
                                            cardioSetRecordsMap[set.id]!,
                                      ),
                                    )
                                    .toList() ??
                                [],
                          )
                        else
                          WorkoutRecordSets(
                            units: profileState.system?.units ?? Units.metric,
                            data:
                                workoutState.selectedWorkout?.sets
                                    ?.where(
                                      (set) => setRecordsMap[set.id] != null,
                                    )
                                    .map(
                                      (set) => WorkoutRecordSetsData(
                                        workoutSet: set,
                                        setRecords: setRecordsMap[set.id]!,
                                      ),
                                    )
                                    .toList() ??
                                [],
                          ),
                        SizedBox(height: sizes.spacing),
                        AppMutationButtons(
                          horizontalPadding: 0,
                          isLoading: workoutRecordState.isLoading,
                          onEdit: () {
                            context.push(
                              Routes.updateWorkoutRecord.name
                                  .replaceFirst(
                                    ':workoutId',
                                    widget.workoutId.toString(),
                                  )
                                  .replaceFirst(
                                    ':version',
                                    widget.version.toString(),
                                  )
                                  .replaceFirst(
                                    ':workoutRecordId',
                                    widget.workoutRecordId.toString(),
                                  ),
                            );
                          },
                          onDelete: () {
                            showAppConfirmationDialog(
                              context: context,
                              title: 'Delete workout record',
                              icon: Icons.delete,
                              isDestructive: true,
                              content: 'Are you sure you want to delete this workout record? This action cannot be undone.',
                              onConfirm: () {
                                context
                                    .read<WorkoutRecordCubit>()
                                    .deleteWorkoutRecord(
                                      widget.workoutRecordId,
                                    );
                                context.pop();
                              },
                            );
                          },
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}
