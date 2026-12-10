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
import 'package:intl/intl.dart';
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

  const WorkoutPlanRecordHistory({
    super.key,
    required this.units,
    this.workoutPlanId,
    this.workoutPlanVersion,
  });

  @override
  State<WorkoutPlanRecordHistory> createState() =>
      _WorkoutPlanRecordHistoryState();
}

class _WorkoutPlanRecordHistoryState extends State<WorkoutPlanRecordHistory> {
  static const int _pageSize = 20;
  late DateTimeRange _dateRange;

  @override
  void initState() {
    super.initState();

    final cubit = context.read<WorkoutPlanRecordCubit>();
    final dateRange = cubit.state.pagination.dateRange;
    final now = DateTime.now();
    _dateRange = DateTimeRange(
      start: dateRange?.$1 ?? now.subtract(const Duration(days: 90)),
      end: dateRange?.$2 ?? now,
    );
    cubit.getWorkoutPlanRecords(
      workoutPlanId: widget.workoutPlanId,
      dateRange: (_dateRange.start, _dateRange.end),
      limit: _pageSize,
      offset: 0,
    );
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanRecordHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutPlanId != widget.workoutPlanId) {
      final cubit = context.read<WorkoutPlanRecordCubit>();
      cubit.getWorkoutPlanRecords(
        workoutPlanId: widget.workoutPlanId,
        progressStatus: cubit.state.pagination.progressStatus,
        dateRange: (_dateRange.start, _dateRange.end),
        limit: _pageSize,
        offset: 0,
      );
    }
  }

  String _formatDate(DateTime date) {
    switch (widget.units) {
      case Units.metric:
        return DateFormat('dd/MM/yyyy').format(date);
      case Units.imperial:
        return DateFormat('MM/dd/yyyy').format(date);
    }
  }

  Future<void> _handleRangeSelected(DateTimeRange picked) async {
    if (picked == _dateRange) {
      return;
    }

    setState(() {
      _dateRange = picked;
    });
    if (mounted) {
      await context.read<WorkoutPlanRecordCubit>().getWorkoutPlanRecords(
        workoutPlanId: widget.workoutPlanId,
        dateRange: (_dateRange.start, _dateRange.end),
        limit: _pageSize,
        offset: 0,
      );
    }
  }

  void _loadMore(WorkoutPlanRecordState state) {
    if (state.isLoadingHistory || state.historyError != null) {
      return;
    }
    context.read<WorkoutPlanRecordCubit>().getWorkoutPlanRecords(
      workoutPlanId: widget.workoutPlanId,
      progressStatus: state.pagination.progressStatus,
      dateRange: (_dateRange.start, _dateRange.end),
      limit: state.pagination.limit,
      offset: state.planRecords.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final breakPoint = AppBreakPoint.fromContext(context);
    final dateRangeText =
        '${_formatDate(_dateRange.start)} - ${_formatDate(_dateRange.end)}';

    return RecordHistorySection(
      title: 'Plan Records',
      wrapInCard: false,
      filterBar: AppDateRangeFilterBar(
        selectedRange: _dateRange,
        formattedRange: dateRangeText,
        firstDate: DateTime(2025),
        lastDate: DateTime.now(),
        onRangeSelected: _handleRangeSelected,
      ),
      child: BlocBuilder<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
        builder: (context, state) {
          if (!state.isLoadingHistory &&
              state.planRecords.isEmpty &&
              state.historyError != null) {
            return AppEmptyState(
              emoji: '⚠️',
              title: 'Could not load workout plan history',
              actions: [
                AppTextButton(
                  key: const ValueKey('workout-plan-history-retry'),
                  isLoading: false,
                  isDense: true,
                  label: 'Retry',
                  icon: Icons.refresh,
                  onPressed: () {
                    context
                        .read<WorkoutPlanRecordCubit>()
                        .getWorkoutPlanRecords(
                          workoutPlanId: widget.workoutPlanId,
                          progressStatus: state.pagination.progressStatus,
                          dateRange: (_dateRange.start, _dateRange.end),
                          limit: _pageSize,
                          offset: 0,
                        );
                  },
                ),
              ],
            );
          }

          if (!state.isLoadingHistory && state.planRecords.isEmpty) {
            return AppEmptyState.list(
              height: breakPoint.height / 3,
              message: 'No Plan History',
              icon: Icons.history,
            );
          }

          return SizedBox(
            height: breakPoint.height / 2.35,
            child: SingleWorkoutPlanRecordList(
              units: widget.units,
              isLoading: state.isLoadingHistory,
              isMutating: state.isLoading,
              planRecords: state.planRecords,
              pagination: state.pagination,
              workoutPlanId: widget.workoutPlanId,
              workoutPlanVersion: widget.workoutPlanVersion,
              onLoadMore: () => _loadMore(state),
              loadMoreError: state.historyError?.description,
              onRetryLoadMore: () {
                context.read<WorkoutPlanRecordCubit>().getWorkoutPlanRecords(
                  workoutPlanId: widget.workoutPlanId,
                  progressStatus: state.pagination.progressStatus,
                  dateRange: (_dateRange.start, _dateRange.end),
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
          );
        },
      ),
    );
  }
}
