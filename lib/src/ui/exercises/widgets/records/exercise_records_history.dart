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

  const ExerciseRecordsHistory({
    super.key,
    required this.units,
    required this.exercise,
    this.scrollController,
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
    final now = DateTime.now();
    _dateRange = dateRange != null
        ? DateTimeRange(start: dateRange.$1, end: dateRange.$2)
        : DateTimeRange(
            start: now.subtract(
              const Duration(days: HistoryDatePolicy.defaultRangeDays),
            ),
            end: now,
          );
    widget.scrollController?.addListener(_onScroll);
    _load(limit: null, offset: 0);
  }

  @override
  void didUpdateWidget(covariant ExerciseRecordsHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
    if (oldWidget.exercise.id != widget.exercise.id) {
      _load(
        limit: _showChart ? null : ExerciseRecordsHistory.pageSize,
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
    if (_showChart) return;
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients) return;
    final position = controller.position;
    if (position.maxScrollExtent <= 0) return;
    if (position.pixels < position.maxScrollExtent * 0.9) return;
    _loadMoreIfAvailable();
  }

  void _load({required int? limit, required int offset}) {
    final range = _dateRange;
    context.read<ExerciseRecordCubit>().getExerciseRecords(
      dateRange: range != null ? (range.start, range.end) : null,
      exerciseId: widget.exercise.id,
      limit: limit,
      offset: offset,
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
      limit: ExerciseRecordsHistory.pageSize,
      offset: state.exerciseRecords.length,
    );
  }

  void _onShowChartChanged(bool showChart) {
    if (showChart == _showChart) return;
    setState(() => _showChart = showChart);
    if (!showChart) return;
    final state = context.read<ExerciseRecordCubit>().state;
    final matchesExercise =
        state.recordPagination.exerciseId == widget.exercise.id;
    if (!matchesExercise) {
      _load(limit: null, offset: 0);
      return;
    }
    if (state.exerciseRecords.length < state.recordPagination.total &&
        !state.isRecordsLoading) {
      _load(limit: null, offset: 0);
    }
  }

  void _applyDateRange(DateTimeRange? nextRange) {
    if (nextRange == _dateRange) {
      return;
    }
    setState(() => _dateRange = nextRange);
    _load(
      limit: _showChart ? null : ExerciseRecordsHistory.pageSize,
      offset: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final breakPoint = AppBreakPoint.fromContext(context);
    final now = DateTime.now();
    final presets = HistoryDatePolicy.buildPresets(now: now);
    final activePresetLabel = HistoryDatePolicy.matchingPresetLabel(
      _dateRange,
      presets,
    );
    final pickerInitialRange = HistoryDatePolicy.clampInitialRange(
      _dateRange,
      now: now,
    );
    final dateRangeText = HistoryDatePolicy.formatRangeLabel(
      widget.units,
      _dateRange,
    );

    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: sizes.spacing),
        child: RecordHistoryHeader(
          title: 'Records History',
          showChart: _showChart,
          onShowChartChanged: _onShowChartChanged,
          filterBar: AppDateRangeFilterBar(
            selectedRange: pickerInitialRange,
            formattedRange: dateRangeText,
            firstDate: HistoryDatePolicy.earliestDate,
            lastDate: now,
            presets: presets,
            activePresetLabel: activePresetLabel,
            onPresetSelected: (preset) => _applyDateRange(preset.range),
            onRangeSelected: _applyDateRange,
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

        if (!isLoading && state.recordsError != null && records.isEmpty) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: ExerciseProgressErrorCard(
                  message: state.recordsError!.description,
                  onRetry: () => _load(
                    limit: _showChart ? null : ExerciseRecordsHistory.pageSize,
                    offset: 0,
                  ),
                ),
              ),
            ],
          );
        }

        if (isLoading && !isLoadingMore && records.isEmpty) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(child: AppSkeleton.listPlaceholder()),
            ],
          );
        }

        if (!isLoading && records.isEmpty) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: AppEmptyState.list(
                  height: breakPoint.height / 3,
                  message: 'Empty history',
                  icon: _showChart ? Icons.auto_graph : Icons.history,
                ),
              ),
            ],
          );
        }

        if (_showChart) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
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
                      isLoading: isLoading && !isLoadingMore,
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final hasMore = matchesExercise && records.length < total;

        return SliverMainAxisGroup(
          slivers: [
            headerSliver,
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
                limit: ExerciseRecordsHistory.pageSize,
                offset: records.length,
              ),
              onRetry: () => _load(
                limit: ExerciseRecordsHistory.pageSize,
                offset: records.length,
              ),
            ),
          ],
        );
      },
    );
  }
}
