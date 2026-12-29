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

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/core/inputs/page_request.dart';
import '../../../../data/repositories/weight/dtos/weight_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/states/weight_record_state.dart';
import '../../view_models/weight_record_cubit.dart';
import './weight_record_card.dart';
import './weight_records_chart.dart';

/// Sliver displaying body-weight history with uncapped full-range Chart
/// loading (visually downsampled by [AppLineChart]) and lazy 50-row List
/// pagination.
class WeightRecordsHistory extends StatefulWidget {
  static const int pageSize = HistoryDatePolicy.detailPageSize;

  final Units units;
  final ScrollController? scrollController;
  final bool fillRemaining;
  final double bottomClearance;

  const WeightRecordsHistory({
    super.key,
    required this.units,
    this.scrollController,
    this.fillRemaining = false,
    this.bottomClearance = 0,
  });

  @override
  State<WeightRecordsHistory> createState() => _WeightRecordsHistoryState();
}

class _WeightRecordsHistoryState extends State<WeightRecordsHistory> {
  bool _showChart = true;
  DateTimeRange? _dateRange;
  List<WeightRecordDto>? _cachedSourceRecords;
  List<WeightRecordDto> _cachedReversedChartRecords = const [];

  List<WeightRecordDto> _reversedChartRecords(List<WeightRecordDto> source) {
    if (identical(_cachedSourceRecords, source)) {
      return _cachedReversedChartRecords;
    }
    if (listEquals(_cachedSourceRecords, source)) {
      _cachedSourceRecords = source;
      return _cachedReversedChartRecords;
    }
    _cachedSourceRecords = source;
    _cachedReversedChartRecords = source.reversed.toList(growable: false);
    return _cachedReversedChartRecords;
  }

  PageRequest? get _initialPagination => _showChart
      ? null
      : const PageRequest(limit: WeightRecordsHistory.pageSize);

  @override
  void initState() {
    super.initState();

    final cubit = context.read<WeightRecordCubit>();
    final dateRange = cubit.state.recordPagination.dateRange;
    _dateRange = HistoryDatePolicy.initialRange(
      dateRange,
      preserveNull: cubit.hasRequestedRecordsRange,
    );
    widget.scrollController?.addListener(_onScroll);
    _load(pagination: null);
  }

  @override
  void didUpdateWidget(covariant WeightRecordsHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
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

  void _load({required PageRequest? pagination}) {
    context.read<WeightRecordCubit>().getWeightRecords(
      dateRange: HistoryDatePolicy.toRecord(_dateRange),
      pagination: pagination,
    );
  }

  void _loadMoreIfAvailable() {
    final state = context.read<WeightRecordCubit>().state;
    final hasMore = state.weightRecords.length < state.recordPagination.total;
    if (!hasMore || state.isLoadingRecords || state.recordsError != null) {
      return;
    }
    _load(
      pagination: PageRequest(
        limit: WeightRecordsHistory.pageSize,
        offset: state.weightRecords.length,
      ),
    );
  }

  void _onShowChartChanged(bool showChart) {
    if (showChart == _showChart) return;
    setState(() => _showChart = showChart);
    if (!showChart) return;
    final cubit = context.read<WeightRecordCubit>();
    final state = cubit.state;
    if (state.isLoadingRecords ||
        !cubit.hasUncappedRecordsLimit ||
        state.weightRecords.length < state.recordPagination.total) {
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
    final colors = context.appColors;
    final breakPoint = AppBreakPoint.fromContext(context);

    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: sizes.spacing),
        child: RecordHistoryHeader(
          title: 'Weight Records History',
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

    return BlocBuilder<WeightRecordCubit, WeightRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoadingRecords != current.isLoadingRecords ||
          previous.isLoadingMoreRecords != current.isLoadingMoreRecords ||
          previous.weightRecords != current.weightRecords ||
          previous.recordPagination != current.recordPagination ||
          previous.recordsError != current.recordsError ||
          previous.isMutating != current.isMutating,
      builder: (context, state) {
        final isLoading = state.isLoadingRecords;
        final isLoadingMore = state.isLoadingMoreRecords;
        final records = state.weightRecords;
        final total = state.recordPagination.total;

        final List<Widget> bodySlivers;
        if (!isLoading && state.recordsError != null && records.isEmpty) {
          bodySlivers = [
            SliverToBoxAdapter(
              child: AppCard(
                fullWidth: true,
                child: AppErrorState(
                  title: 'Could not load weight records history',
                  description: state.recordsError!.description,
                  actionLabel: 'Retry',
                  actionIcon: Icons.refresh,
                  actionButtonKey: const ValueKey(
                    'weight-records-history-retry',
                  ),
                  onAction: () => _load(pagination: _initialPagination),
                ),
              ),
            ),
          ];
        } else if (isLoading && !isLoadingMore && records.isEmpty) {
          bodySlivers = [
            SliverToBoxAdapter(
              child: _showChart
                  ? AppCard(
                      fullWidth: true,
                      padding: EdgeInsets.symmetric(
                        horizontal: sizes.padding,
                        vertical: sizes.doublePadding,
                      ),
                      child: AppSkeleton(
                        enabled: true,
                        child: SizedBox(
                          height: (breakPoint.height / 2.5).clamp(240.0, 380.0),
                          width: double.infinity,
                          child: ColoredBox(color: colors.surfaceVariant),
                        ),
                      ),
                    )
                  : AppSkeleton.listPlaceholder(),
            ),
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
                fullWidth: true,
                padding: EdgeInsets.symmetric(
                  horizontal: sizes.padding,
                  vertical: sizes.doublePadding,
                ),
                child: AppSkeleton(
                  enabled: isLoading && !isLoadingMore,
                  child: WeightRecordsChart(
                    records: _reversedChartRecords(records),
                    units: widget.units,
                  ),
                ),
              ),
            ),
          ];
        } else {
          final hasMore = records.length < total;
          bodySlivers = [
            SliverList.separated(
              itemCount: records.length,
              separatorBuilder: (_, _) => SizedBox(height: sizes.halfSpacing),
              itemBuilder: (context, index) => WeightRecordCard(
                record: records[index],
                units: widget.units,
                isMutating: state.isMutating,
              ),
            ),
            RecordHistorySliverFooter(
              isLoadingMore: isLoadingMore,
              hasMore: hasMore,
              errorMessage: state.recordsError?.description,
              loadMoreButtonKey: const ValueKey('weight-detail-load-more'),
              retryButtonKey: const ValueKey('weight-detail-load-more-retry'),
              onLoadMore: () => _load(
                pagination: PageRequest(
                  limit: WeightRecordsHistory.pageSize,
                  offset: records.length,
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
