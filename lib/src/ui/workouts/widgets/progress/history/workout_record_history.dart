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

import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../view_models/states/workout_record_state.dart';
import '../../../view_models/workout_record_cubit.dart';
import './single_workout_record_list.dart';

class WorkoutRecordHistory extends StatefulWidget {
  final Units units;
  final int? workoutId;
  final int? workoutVersion;
  final bool? isCardio;

  const WorkoutRecordHistory({
    super.key,
    required this.units,
    this.workoutId,
    this.workoutVersion,
    this.isCardio,
  });

  @override
  State<WorkoutRecordHistory> createState() => _WorkoutRecordHistoryState();
}

class _WorkoutRecordHistoryState extends State<WorkoutRecordHistory> {
  late DateTimeRange _dateRange;

  @override
  void initState() {
    super.initState();

    final cubit = context.read<WorkoutRecordCubit>();
    final dateRange = cubit.state.pagination.dateRange;
    final now = DateTime.now();
    _dateRange = DateTimeRange(
      start: dateRange?.$1 ?? now.subtract(const Duration(days: 90)),
      end: dateRange?.$2 ?? now,
    );
    cubit.getWorkoutRecords(
      workoutId: widget.workoutId,
      dateRange: (_dateRange.start, _dateRange.end),
      skipSkipped: true,
      limit: 20,
      offset: 0,
    );
  }

  @override
  void didUpdateWidget(covariant WorkoutRecordHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workoutId != widget.workoutId) {
      context.read<WorkoutRecordCubit>().getWorkoutRecords(
        workoutId: widget.workoutId,
        dateRange: (_dateRange.start, _dateRange.end),
        skipSkipped: true,
        limit: 20,
        offset: 0,
      );
    }
  }

  String _formatDate(DateTime date) {
    switch (widget.units) {
      case Units.metric:
        return DateFormat("dd/MM/yyyy").format(date);
      case Units.imperial:
        return DateFormat("MM/dd/yyyy").format(date);
    }
  }

  Future<void> _onDateRangeSelected(DateTimeRange picked) async {
    if (picked == _dateRange) {
      return;
    }
    setState(() {
      _dateRange = picked;
    });
    if (mounted) {
      await context.read<WorkoutRecordCubit>().getWorkoutRecords(
        workoutId: widget.workoutId,
        dateRange: (_dateRange.start, _dateRange.end),
        skipSkipped: true,
        limit: 20,
        offset: 0,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final dateRangeText =
        "${_formatDate(_dateRange.start)} - ${_formatDate(_dateRange.end)}";

    return RecordHistorySection(
      title: 'Workout Records',
      wrapInCard: false,
      filterBar: AppDateRangeFilterBar(
        selectedRange: _dateRange,
        formattedRange: dateRangeText,
        firstDate: DateTime(2025),
        lastDate: DateTime.now(),
        onRangeSelected: _onDateRangeSelected,
      ),
      child: BlocBuilder<WorkoutRecordCubit, WorkoutRecordState>(
        builder: (context, state) {
          if (!state.isLoadingRecords && state.recordsError != null) {
            return AppEmptyState(
              emoji: '⚠️',
              title: 'Could not load workout records',
              actions: [
                AppTextButton(
                  key: const ValueKey('workout-records-history-retry'),
                  isLoading: false,
                  isDense: true,
                  label: 'Retry',
                  icon: Icons.refresh,
                  onPressed: () {
                    context.read<WorkoutRecordCubit>().getWorkoutRecords(
                      workoutId: widget.workoutId,
                      dateRange: (_dateRange.start, _dateRange.end),
                      skipSkipped: true,
                      limit: 20,
                      offset: 0,
                    );
                  },
                ),
              ],
            );
          }

          if (!state.isLoadingRecords && state.workoutRecords.isEmpty) {
            return AppEmptyState.list(
              height: screenHeight / 3,
              message: 'Empty history',
              icon: Icons.history,
            );
          }

          return SizedBox(
            height: screenHeight / 2.35,
            child: SingleWorkoutRecordList(
              units: widget.units,
              isLoading: state.isLoadingRecords,
              workoutRecords: state.workoutRecords,
              pagination: state.pagination,
              workoutId: widget.workoutId,
              workoutVersion: widget.workoutVersion,
              isCardio: widget.isCardio,
              onLoadMore: () {
                context.read<WorkoutRecordCubit>().getWorkoutRecords(
                  workoutId: widget.workoutId,
                  dateRange: (_dateRange.start, _dateRange.end),
                  skipSkipped: true,
                  limit: 20,
                  offset: state.workoutRecords.length,
                );
              },
            ),
          );
        },
      ),
    );
  }
}
