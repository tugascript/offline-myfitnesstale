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
  final ScrollController? scrollController;
  final bool fillRemaining;
  final double bottomClearance;

  const WorkoutRecordHistory({
    super.key,
    required this.units,
    this.workoutId,
    this.workoutVersion,
    this.isCardio,
    this.scrollController,
    this.fillRemaining = true,
    this.bottomClearance = 0,
  });

  @override
  State<WorkoutRecordHistory> createState() => _WorkoutRecordHistoryState();
}

class _WorkoutRecordHistoryState extends State<WorkoutRecordHistory> {
  static const int _pageSize = 20;
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();

    final cubit = context.read<WorkoutRecordCubit>();
    final dateRange = cubit.state.pagination.dateRange;
    _dateRange = HistoryDatePolicy.initialRange(
      dateRange,
      preserveNull: cubit.hasRequestedRecordsRange,
    );
    widget.scrollController?.addListener(_onScroll);
    cubit.getWorkoutRecords(
      workoutId: widget.workoutId,
      dateRange: _dateRange != null
          ? (_dateRange!.start, _dateRange!.end)
          : null,
      skipSkipped: true,
      limit: _pageSize,
      offset: 0,
    );
  }

  @override
  void didUpdateWidget(covariant WorkoutRecordHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
    if (oldWidget.workoutId != widget.workoutId) {
      final range = _dateRange;
      context.read<WorkoutRecordCubit>().getWorkoutRecords(
        workoutId: widget.workoutId,
        dateRange: range != null ? (range.start, range.end) : null,
        skipSkipped: true,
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

    final cubit = context.read<WorkoutRecordCubit>();
    final state = cubit.state;
    final hasMore = state.workoutRecords.length < state.pagination.total;
    if (!hasMore || state.isLoadingRecords || state.recordsError != null) {
      return;
    }

    final range = _dateRange;
    cubit.getWorkoutRecords(
      workoutId: widget.workoutId,
      dateRange: range != null ? (range.start, range.end) : null,
      skipSkipped: true,
      limit: _pageSize,
      offset: state.workoutRecords.length,
    );
  }

  Future<void> _onDateRangeSelected(DateTimeRange? picked) async {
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
      await context.read<WorkoutRecordCubit>().getWorkoutRecords(
        workoutId: widget.workoutId,
        dateRange: range != null ? (range.start, range.end) : null,
        skipSkipped: true,
        limit: _pageSize,
        offset: 0,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: sizes.spacing),
        child: RecordHistoryHeader(
          title: 'Workout Records',
          filterBar: HistoryDateRangeFilterBar(
            units: widget.units,
            selectedRange: _dateRange,
            onChanged: _onDateRangeSelected,
          ),
        ),
      ),
    );

    return BlocBuilder<WorkoutRecordCubit, WorkoutRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoadingRecords != current.isLoadingRecords ||
          previous.workoutRecords != current.workoutRecords ||
          previous.pagination != current.pagination ||
          previous.recordsError != current.recordsError,
      builder: (context, state) {
        if (!state.isLoadingRecords && state.recordsError != null) {
          return RecordHistorySliverShell(
            headerSliver: headerSliver,
            bottomClearance: widget.bottomClearance,
            bodySlivers: [
              SliverToBoxAdapter(
                child: AppCard(
                  fullWidth: true,
                  child: AppErrorState(
                    title: 'Could not load workout records',
                    description: state.recordsError!.description,
                    actionLabel: 'Retry',
                    actionIcon: Icons.refresh,
                    actionButtonKey: const ValueKey(
                      'workout-records-history-retry',
                    ),
                    onAction: () {
                      final range = _dateRange;
                      context.read<WorkoutRecordCubit>().getWorkoutRecords(
                        workoutId: widget.workoutId,
                        dateRange: range != null
                            ? (range.start, range.end)
                            : null,
                        skipSkipped: true,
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

        if (!state.isLoadingRecords && state.workoutRecords.isEmpty) {
          return RecordHistorySliverShell.empty(
            headerSliver: headerSliver,
            fillRemaining: widget.fillRemaining,
            bottomClearance: widget.bottomClearance,
            child: AppEmptyState.list(
              message: 'Empty history',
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
            SingleWorkoutRecordList(
              units: widget.units,
              isLoading: state.isLoadingRecords,
              workoutRecords: state.workoutRecords,
              pagination: state.pagination,
              workoutId: widget.workoutId,
              workoutVersion: widget.workoutVersion,
              isCardio: widget.isCardio,
              asSliver: true,
            ),
          ],
        );
      },
    );
  }
}
