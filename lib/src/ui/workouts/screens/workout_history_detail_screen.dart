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
  int? _hydratedTargetsAsOf;
  int? _hydratedWorkoutRequestId;
  int? _inFlightTargetsAsOf;
  int? _failedTargetsAsOf;
  String? _targetsLoadError;
  int _syncToken = 0;
  int? _pendingWorkoutRequestId;

  Future<void> _syncHistoricalWorkoutTargets(
    DateTime startedAt, {
    bool forceRetry = false,
    bool fromInitState = false,
  }) async {
    final asOf = DateUtilities.getDateUnix(startedAt);
    if (!forceRetry &&
        (_hydratedTargetsAsOf == asOf ||
            _inFlightTargetsAsOf == asOf ||
            _failedTargetsAsOf == asOf)) {
      return;
    }

    final int token = ++_syncToken;
    _inFlightTargetsAsOf = asOf;
    _failedTargetsAsOf = null;
    _targetsLoadError = null;
    if (_hydratedTargetsAsOf != asOf) {
      _hydratedTargetsAsOf = null;
      _hydratedWorkoutRequestId = null;
    }
    if (!fromInitState && mounted) {
      setState(() {});
    }

    final future = _workoutCubit.getWorkout(
      widget.workoutId,
      version: widget.version,
      targetsAsOf: asOf,
      refresh: true,
    );
    final int requestId = _workoutCubit.state.selectedWorkoutRequestId;
    _pendingWorkoutRequestId = requestId;
    await future;
    if (!mounted || _syncToken != token) return;
    if (_pendingWorkoutRequestId == requestId) {
      _pendingWorkoutRequestId = null;
    }

    final currentState = _workoutCubit.state;
    final selected = currentState.selectedWorkout;
    final bool succeeded =
        currentState.selectedWorkoutRequestId == requestId &&
        currentState.error == null &&
        selected != null &&
        selected.id == widget.workoutId &&
        selected.version == widget.version;

    setState(() {
      _inFlightTargetsAsOf = null;
      if (succeeded) {
        _hydratedTargetsAsOf = asOf;
        _hydratedWorkoutRequestId = requestId;
        _failedTargetsAsOf = null;
        _targetsLoadError = null;
      } else {
        _hydratedTargetsAsOf = null;
        _hydratedWorkoutRequestId = null;
        _failedTargetsAsOf = asOf;
        _targetsLoadError =
            currentState.error?.description ??
            'Failed to load historical targets.';
      }
    });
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
      _syncHistoricalWorkoutTargets(
        selectedRecord.startedAt,
        fromInitState: true,
      );
    } else {
      workoutRecordCubit.getWorkoutRecord(widget.workoutRecordId);
    }
  }

  @override
  void didUpdateWidget(covariant WorkoutHistoryDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutId != widget.workoutId ||
        oldWidget.workoutRecordId != widget.workoutRecordId ||
        oldWidget.version != widget.version) {
      _syncToken++;
      _hydratedTargetsAsOf = null;
      _hydratedWorkoutRequestId = null;
      _inFlightTargetsAsOf = null;
      _failedTargetsAsOf = null;
      _targetsLoadError = null;
      _pendingWorkoutRequestId = null;
      final workoutRecordCubit = context.read<WorkoutRecordCubit>();
      final selectedRecord = workoutRecordCubit.state.selectedWorkoutRecord;
      if (selectedRecord != null &&
          selectedRecord.id == widget.workoutRecordId) {
        _syncHistoricalWorkoutTargets(selectedRecord.startedAt);
      } else {
        workoutRecordCubit.getWorkoutRecord(widget.workoutRecordId);
      }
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
      buildWhen: (previous, current) =>
          previous.system?.units != current.system?.units,
      builder: (context, profileState) {
        return BlocBuilder<WorkoutCubit, WorkoutState>(
          buildWhen: (previous, current) =>
              previous.selectedWorkout != current.selectedWorkout ||
              previous.selectedWorkoutRequestId !=
                  current.selectedWorkoutRequestId ||
              previous.isDetailLoading != current.isDetailLoading ||
              previous.error != current.error,
          builder: (context, workoutState) {
            final isCardio = workoutState.selectedWorkout?.isCardio ?? false;
            return AppScaffold(
              title: workoutState.selectedWorkout?.name ?? 'Workout Details',
              scrollable: false,
              body: BlocConsumer<WorkoutRecordCubit, WorkoutRecordState>(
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
                  final int? recordAsOf =
                      (selectedRecord != null &&
                          selectedRecord.id == widget.workoutRecordId)
                      ? DateUtilities.getDateUnix(selectedRecord.startedAt)
                      : null;
                  if (recordAsOf != null &&
                      _hydratedTargetsAsOf != recordAsOf &&
                      _inFlightTargetsAsOf != recordAsOf &&
                      _failedTargetsAsOf != recordAsOf) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        _syncHistoricalWorkoutTargets(
                          selectedRecord!.startedAt,
                        );
                      }
                    });
                  }
                  final bool targetsHydrated =
                      recordAsOf != null &&
                      _hydratedTargetsAsOf == recordAsOf &&
                      _hydratedWorkoutRequestId ==
                          workoutState.selectedWorkoutRequestId &&
                      workoutState.selectedWorkout?.id == widget.workoutId &&
                      workoutState.selectedWorkout?.version == widget.version;
                  final bool showTargetLoadError =
                      !isCardio &&
                      recordAsOf != null &&
                      _failedTargetsAsOf == recordAsOf &&
                      _inFlightTargetsAsOf == null;
                  final Map<int, List<WorkoutSetRecordDto>> setRecordsMap =
                      selectedRecord?.setRecords
                          ?.fold<Map<int, List<WorkoutSetRecordDto>>>(
                            {},
                            (map, s) => map
                              ..update(
                                s.workoutSetId,
                                (value) => value..add(s),
                                ifAbsent: () => [s],
                              ),
                          ) ??
                      const {};

                  final Map<int, List<WorkoutCardioSetRecordDto>>
                  cardioSetRecordsMap =
                      selectedRecord?.cardioSetRecords
                          ?.fold<Map<int, List<WorkoutCardioSetRecordDto>>>(
                            {},
                            (map, s) => map
                              ..update(
                                s.workoutCardioSetId,
                                (value) => value..add(s),
                                ifAbsent: () => [s],
                              ),
                          ) ??
                      const {};

                  return CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.all(sizes.viewPadding),
                        sliver: SliverMainAxisGroup(
                          slivers: [
                            SliverToBoxAdapter(
                              child: Column(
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
                                    units:
                                        profileState.system?.units ??
                                        Units.metric,
                                    isLoading: workoutRecordState.isLoading,
                                    workoutRecord: workoutRecordState
                                        .selectedWorkoutRecord,
                                    isCardio:
                                        workoutState.selectedWorkout?.isCardio,
                                  ),
                                  SizedBox(height: sizes.spacing),
                                ],
                              ),
                            ),
                            if (isCardio)
                              WorkoutCardioRecordSets(
                                data:
                                    workoutState.selectedWorkout?.cardioSets
                                        ?.where(
                                          (set) =>
                                              cardioSetRecordsMap[set.id] !=
                                              null,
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
                            else ...[
                              if (showTargetLoadError)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      bottom: sizes.spacing,
                                    ),
                                    child: AppCallout(
                                      tone: AppCalloutTone.danger,
                                      icon: Icons.error_outline,
                                      message:
                                          _targetsLoadError ??
                                          'Failed to load historical targets.',
                                      action: AppOutlinedButton(
                                        label: 'Retry',
                                        icon: Icons.refresh,
                                        isDense: true,
                                        onPressed: () =>
                                            _syncHistoricalWorkoutTargets(
                                              selectedRecord!.startedAt,
                                              forceRetry: true,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              WorkoutRecordSets(
                                units:
                                    profileState.system?.units ?? Units.metric,
                                showTargets: targetsHydrated,
                                data:
                                    workoutState.selectedWorkout?.sets
                                        ?.where(
                                          (set) =>
                                              setRecordsMap[set.id] != null,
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
                            ],
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.only(top: sizes.spacing),
                                child: AppMutationButtons(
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
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}
