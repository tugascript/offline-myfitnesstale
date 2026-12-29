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

import '../../../../data/repositories/core/inputs/page_request.dart';
import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../progress/exercise_progress_error_card.dart';
import './exercise_record_card.dart';
import './exercise_records_chart.dart';

/// Sliver displaying exercise-scoped strength history with uncapped full-range
/// Chart loading (visually downsampled by [AppLineChart]) and lazy 50-row List
/// pagination.
class ExerciseRecordsHistory extends StatefulWidget {
  static const int pageSize = HistoryDatePolicy.detailPageSize;

  final Units units;
  final ExerciseDto exercise;
  final ScrollController? scrollController;
  final bool fillRemaining;
  final double bottomClearance;

  const ExerciseRecordsHistory({
    super.key,
    required this.units,
    required this.exercise,
    this.scrollController,
    this.fillRemaining = false,
    this.bottomClearance = 0,
  });

  @override
  State<ExerciseRecordsHistory> createState() => _ExerciseRecordsHistoryState();
}

class _ExerciseRecordsHistoryState extends State<ExerciseRecordsHistory> {
  bool _showChart = true;
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();

    final cubit = context.read<ExerciseRecordCubit>();
    final dateRange = cubit.state.recordPagination.dateRange;
    _dateRange = HistoryDatePolicy.initialRange(
      dateRange,
      preserveNull: cubit.hasRequestedRecordsRange,
    );
    widget.scrollController?.addListener(_onScroll);
    _load(pagination: null);
  }

  @override
  void didUpdateWidget(covariant ExerciseRecordsHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
    if (oldWidget.exercise.id != widget.exercise.id) {
      _load(pagination: _initialPagination);
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (_showChart || !isNearScrollBottom(widget.scrollController)) return;
    _loadMoreIfAvailable();
  }

  PageRequest? get _initialPagination => _showChart
      ? null
      : const PageRequest(limit: ExerciseRecordsHistory.pageSize);

  void _load({required PageRequest? pagination}) {
    context.read<ExerciseRecordCubit>().getExerciseRecords(
      dateRange: HistoryDatePolicy.toRecord(_dateRange),
      exerciseId: widget.exercise.id,
      pagination: pagination,
    );
  }

  void _loadMoreIfAvailable() {
    final state = context.read<ExerciseRecordCubit>().state;
    final matchesExercise =
        state.recordPagination.exerciseId == widget.exercise.id;
    final hasMore =
        matchesExercise &&
        state.exerciseRecords.length < state.recordPagination.total;
    if (!hasMore || state.isRecordsLoading || state.recordsError != null) {
      return;
    }
    _load(
      pagination: PageRequest(
        limit: ExerciseRecordsHistory.pageSize,
        offset: state.exerciseRecords.length,
      ),
    );
  }

  void _onShowChartChanged(bool showChart) {
    if (showChart == _showChart) return;
    setState(() => _showChart = showChart);
    if (!showChart) return;
    final cubit = context.read<ExerciseRecordCubit>();
    final state = cubit.state;
    final matchesExercise =
        state.recordPagination.exerciseId == widget.exercise.id;
    if (!matchesExercise) {
      _load(pagination: null);
      return;
    }
    if (state.isLoadingRecords ||
        !cubit.hasUncappedRecordsLimit ||
        state.exerciseRecords.length < state.recordPagination.total) {
      _load(pagination: null);
    }
  }

  void _applyDateRange(DateTimeRange? nextRange) {
    if (HistoryDatePolicy.isSameCalendarRange(nextRange, _dateRange)) {
      return;
    }
    setState(() => _dateRange = nextRange);
    if (widget.scrollController?.hasClients ?? false) {
      widget.scrollController!.jumpTo(0);
    }
    _load(pagination: _initialPagination);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: sizes.spacing),
        child: RecordHistoryHeader(
          title: 'Records History',
          showChart: _showChart,
          onShowChartChanged: _onShowChartChanged,
          filterBar: HistoryDateRangeFilterBar(
            units: widget.units,
            selectedRange: _dateRange,
            onChanged: _applyDateRange,
          ),
        ),
      ),
    );

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoadingRecords != current.isLoadingRecords ||
          previous.isLoadingMoreRecords != current.isLoadingMoreRecords ||
          previous.recordPagination != current.recordPagination ||
          previous.exerciseRecords != current.exerciseRecords ||
          previous.recordsError != current.recordsError ||
          previous.isMutating != current.isMutating,
      builder: (context, state) {
        final matchesExercise =
            state.recordPagination.exerciseId == widget.exercise.id;
        final isLoading = state.isRecordsLoading;
        final isLoadingMore = matchesExercise && state.isLoadingMoreRecords;
        final records = matchesExercise
            ? state.exerciseRecords
            : const <ExerciseRecordDto>[];
        final total = matchesExercise ? state.recordPagination.total : 0;

        final List<Widget> bodySlivers;
        if (!isLoading && state.recordsError != null && records.isEmpty) {
          bodySlivers = [
            SliverToBoxAdapter(
              child: ExerciseProgressErrorCard(
                message: state.recordsError!.description,
                onRetry: () => _load(
                  pagination: _showChart
                      ? null
                      : const PageRequest(
                          limit: ExerciseRecordsHistory.pageSize,
                        ),
                ),
              ),
            ),
          ];
        } else if (isLoading && !isLoadingMore && records.isEmpty) {
          bodySlivers = [
            SliverToBoxAdapter(child: AppSkeleton.listPlaceholder()),
          ];
        } else if (!isLoading && records.isEmpty) {
          final emptyContent = AppEmptyState.list(
            message: 'Empty history',
            scrollable: !widget.fillRemaining,
            illustration: AppIllustration.compactEmptyState(
              assetPath: _showChart
                  ? 'assets/svgs/empty_states/empty_chart.svg'
                  : 'assets/svgs/empty_states/empty_history.svg',
            ),
          );
          bodySlivers = widget.fillRemaining
              ? [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: widget.bottomClearance),
                      child: emptyContent,
                    ),
                  ),
                ]
              : [SliverToBoxAdapter(child: emptyContent)];
        } else if (_showChart) {
          bodySlivers = [
            SliverToBoxAdapter(
              child: AppCard(
                padding: EdgeInsets.symmetric(
                  horizontal: sizes.padding,
                  vertical: sizes.doublePadding,
                ),
                child: AppSkeleton(
                  enabled: isLoading && !isLoadingMore,
                  child: ExerciseRecordsChart(
                    exercise: widget.exercise,
                    records: records,
                    units: widget.units,
                    isLoading:
                        state.isMutating || (isLoading && !isLoadingMore),
                  ),
                ),
              ),
            ),
            if (matchesExercise && state.recordsError != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: sizes.spacing),
                  child: ExerciseProgressErrorCard(
                    message: state.recordsError!.description,
                    onRetry: () => _load(pagination: null),
                  ),
                ),
              ),
          ];
        } else {
          final hasMore = matchesExercise && records.length < total;
          final lastErrorIsLoadMore = context
              .read<ExerciseRecordCubit>()
              .lastRecordsErrorIsLoadMore;
          bodySlivers = [
            SliverList.separated(
              itemCount: records.length,
              separatorBuilder: (_, _) => SizedBox(height: sizes.halfSpacing),
              itemBuilder: (context, index) => ExerciseRecordCard(
                units: widget.units,
                exercise: widget.exercise,
                record: records[index],
                isLoading: state.isMutating,
              ),
            ),
            RecordHistorySliverFooter(
              isLoadingMore: isLoadingMore,
              hasMore: hasMore,
              errorMessage: matchesExercise
                  ? state.recordsError?.description
                  : null,
              loadMoreButtonKey: const ValueKey('strength-detail-load-more'),
              retryButtonKey: const ValueKey('strength-detail-load-more-retry'),
              onLoadMore: () => _load(
                pagination: PageRequest(
                  limit: ExerciseRecordsHistory.pageSize,
                  offset: records.length,
                ),
              ),
              onRetry: lastErrorIsLoadMore
                  ? () => _load(
                      pagination: PageRequest(
                        limit: ExerciseRecordsHistory.pageSize,
                        offset: records.length,
                      ),
                    )
                  : () => _load(
                      pagination: const PageRequest(
                        limit: ExerciseRecordsHistory.pageSize,
                      ),
                    ),
            ),
          ];
        }

        final isEmpty = !isLoading && records.isEmpty;
        return RecordHistorySliverShell(
          headerSliver: headerSliver,
          bodySlivers: [
            ...bodySlivers,
            if (!(widget.fillRemaining && isEmpty) &&
                widget.bottomClearance > 0)
              SliverToBoxAdapter(
                child: SizedBox(height: widget.bottomClearance),
              ),
          ],
        );
      },
    );
  }
}
