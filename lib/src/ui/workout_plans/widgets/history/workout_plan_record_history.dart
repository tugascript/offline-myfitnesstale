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
import 'package:material_ui/material_ui.dart';

import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/states/workout_plan_record_state.dart';
import '../../view_models/workout_plan_record_cubit.dart';
import './single_workout_plan_record_list.dart';

class WorkoutPlanRecordHistory extends StatefulWidget {
  final Units units;
  final int? workoutPlanId;
  final int? workoutPlanVersion;
  final ScrollController? scrollController;
  final bool fillRemaining;
  final double bottomClearance;

  const WorkoutPlanRecordHistory({
    super.key,
    required this.units,
    this.workoutPlanId,
    this.workoutPlanVersion,
    this.scrollController,
    this.fillRemaining = true,
    this.bottomClearance = 0,
  });

  @override
  State<WorkoutPlanRecordHistory> createState() =>
      _WorkoutPlanRecordHistoryState();
}

class _WorkoutPlanRecordHistoryState extends State<WorkoutPlanRecordHistory> {
  static const int _pageSize = 20;
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();

    final cubit = context.read<WorkoutPlanRecordCubit>();
    final dateRange = cubit.state.pagination.dateRange;
    _dateRange = HistoryDatePolicy.initialRange(
      dateRange,
      preserveNull: cubit.hasRequestedRecordsRange,
    );
    widget.scrollController?.addListener(_onScroll);
    cubit.getWorkoutPlanRecords(
      workoutPlanId: widget.workoutPlanId,
      dateRange: _dateRange != null
          ? (_dateRange!.start, _dateRange!.end)
          : null,
      limit: _pageSize,
      offset: 0,
    );
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanRecordHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
    if (oldWidget.workoutPlanId != widget.workoutPlanId) {
      final cubit = context.read<WorkoutPlanRecordCubit>();
      final range = _dateRange;
      cubit.getWorkoutPlanRecords(
        workoutPlanId: widget.workoutPlanId,
        progressStatus: cubit.state.pagination.progressStatus,
        dateRange: range != null ? (range.start, range.end) : null,
        limit: _pageSize,
        offset: 0,
      );
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (!isNearScrollBottom(widget.scrollController)) return;

    final state = context.read<WorkoutPlanRecordCubit>().state;
    final hasMore = state.planRecords.length < state.pagination.total;
    if (!hasMore || state.isLoadingHistory || state.historyError != null) {
      return;
    }
    _loadMore(state);
  }

  Future<void> _handleRangeSelected(DateTimeRange? picked) async {
    if (HistoryDatePolicy.isSameCalendarRange(picked, _dateRange)) {
      return;
    }

    setState(() {
      _dateRange = picked;
    });
    if (widget.scrollController?.hasClients ?? false) {
      widget.scrollController!.jumpTo(0);
    }
    if (mounted) {
      final range = _dateRange;
      await context.read<WorkoutPlanRecordCubit>().getWorkoutPlanRecords(
        workoutPlanId: widget.workoutPlanId,
        dateRange: range != null ? (range.start, range.end) : null,
        limit: _pageSize,
        offset: 0,
      );
    }
  }

  void _loadMore(WorkoutPlanRecordState state) {
    if (state.isLoadingHistory || state.historyError != null) {
      return;
    }
    final range = _dateRange;
    context.read<WorkoutPlanRecordCubit>().getWorkoutPlanRecords(
      workoutPlanId: widget.workoutPlanId,
      progressStatus: state.pagination.progressStatus,
      dateRange: range != null ? (range.start, range.end) : null,
      limit: state.pagination.limit,
      offset: state.planRecords.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: sizes.spacing),
        child: RecordHistoryHeader(
          title: 'Plan Records',
          filterBar: HistoryDateRangeFilterBar(
            units: widget.units,
            selectedRange: _dateRange,
            onChanged: _handleRangeSelected,
          ),
        ),
      ),
    );

    return BlocBuilder<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoadingHistory != current.isLoadingHistory ||
          previous.isLoading != current.isLoading ||
          previous.planRecords != current.planRecords ||
          previous.pagination != current.pagination ||
          previous.historyError != current.historyError,
      builder: (context, state) {
        if (!state.isLoadingHistory &&
            state.planRecords.isEmpty &&
            state.historyError != null) {
          return RecordHistorySliverShell(
            headerSliver: headerSliver,
            bottomClearance: widget.bottomClearance,
            bodySlivers: [
              SliverToBoxAdapter(
                child: AppCard(
                  fullWidth: true,
                  child: AppErrorState(
                    title: 'Could not load workout plan history',
                    description: state.historyError!.description,
                    actionLabel: 'Retry',
                    actionIcon: Icons.refresh,
                    actionButtonKey: const ValueKey(
                      'workout-plan-history-retry',
                    ),
                    onAction: () {
                      context
                          .read<WorkoutPlanRecordCubit>()
                          .getWorkoutPlanRecords(
                            workoutPlanId: widget.workoutPlanId,
                            progressStatus: state.pagination.progressStatus,
                            dateRange: _dateRange != null
                                ? (_dateRange!.start, _dateRange!.end)
                                : null,
                            limit: _pageSize,
                            offset: 0,
                          );
                    },
                  ),
                ),
              ),
            ],
          );
        }

        if (!state.isLoadingHistory && state.planRecords.isEmpty) {
          return RecordHistorySliverShell.empty(
            headerSliver: headerSliver,
            fillRemaining: widget.fillRemaining,
            bottomClearance: widget.bottomClearance,
            child: AppEmptyState.list(
              message: 'No Plan History',
              scrollable: !widget.fillRemaining,
              illustration: const AppIllustration.compactEmptyState(
                assetPath: 'assets/svgs/empty_states/empty_history.svg',
              ),
            ),
          );
        }

        return RecordHistorySliverShell(
          headerSliver: headerSliver,
          bottomClearance: widget.bottomClearance,
          bodySlivers: [
            SingleWorkoutPlanRecordList(
              units: widget.units,
              isLoading: state.isLoadingHistory,
              isMutating: state.isLoading,
              planRecords: state.planRecords,
              pagination: state.pagination,
              workoutPlanId: widget.workoutPlanId,
              workoutPlanVersion: widget.workoutPlanVersion,
              asSliver: true,
              loadMoreError: state.historyError?.description,
              onRetryLoadMore: () {
                context.read<WorkoutPlanRecordCubit>().getWorkoutPlanRecords(
                  workoutPlanId: widget.workoutPlanId,
                  progressStatus: state.pagination.progressStatus,
                  dateRange: _dateRange != null
                      ? (_dateRange!.start, _dateRange!.end)
                      : null,
                  limit: state.pagination.limit,
                  offset: state.planRecords.length,
                );
              },
              onDeleteRecord: (record) {
                final cubit = context.read<WorkoutPlanRecordCubit>();
                showAppConfirmationDialog(
                  context: context,
                  title: 'Delete Workout Plan Record',
                  icon: Icons.delete,
                  content: 'Are you sure you want to delete this workout plan record? This action cannot be undone.',
                  confirmLabel: 'Delete',
                  isDestructive: true,
                  onConfirm: () {
                    cubit.deleteWorkoutPlanRecord(record.id);
                  },
                );
              },
            ),
          ],
        );
      },
    );
  }
}
