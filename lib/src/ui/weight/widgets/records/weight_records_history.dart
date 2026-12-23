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

import '../../../../data/repositories/weight/dtos/weight_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/states/weight_record_state.dart';
import '../../view_models/weight_record_cubit.dart';
import './weight_record_card.dart';
import './weight_records_chart.dart';

const int maxWeightHistoryRangeDays = HistoryDatePolicy.maxRangeDays;

bool isWeightHistoryRangeDaySelectable(
  DateTime day,
  DateTime? selectedStartDay,
  DateTime? selectedEndDay,
) => HistoryDatePolicy.isRangeDaySelectable(
  day,
  selectedStartDay,
  selectedEndDay,
);

/// Sliver displaying body-weight history with a 500-record chart cap (plus
/// truncation callout) and lazy 50-row List pagination past 1,000+ rows.
class WeightRecordsHistory extends StatefulWidget {
  static const int chartMaxRecords = HistoryDatePolicy.chartMaxRecords;
  static const int pageSize = HistoryDatePolicy.detailPageSize;

  final Units units;
  final ScrollController? scrollController;

  const WeightRecordsHistory({
    super.key,
    required this.units,
    this.scrollController,
  });

  @override
  State<WeightRecordsHistory> createState() => _WeightRecordsHistoryState();
}

class _WeightRecordsHistoryState extends State<WeightRecordsHistory> {
  bool _showChart = true;
  late DateTimeRange _dateRange;
  List<WeightRecordDto>? _cachedSourceRecords;
  List<WeightRecordDto> _cachedReversedChartRecords = const [];

  List<WeightRecordDto> _reversedChartSlice(List<WeightRecordDto> source) {
    final slice = source.length > WeightRecordsHistory.chartMaxRecords
        ? source.sublist(0, WeightRecordsHistory.chartMaxRecords)
        : source;
    if (!identical(_cachedSourceRecords, slice) &&
        !listEquals(_cachedSourceRecords, slice)) {
      _cachedSourceRecords = slice;
      _cachedReversedChartRecords = slice.reversed.toList(growable: false);
    }
    return _cachedReversedChartRecords;
  }

  @override
  void initState() {
    super.initState();

    final cubit = context.read<WeightRecordCubit>();
    final dateRange = cubit.state.recordPagination.dateRange;
    final now = DateTime.now();
    final initialRange = DateTimeRange(
      start: dateRange?.$1 ?? now.subtract(const Duration(days: 90)),
      end: dateRange?.$2 ?? now,
    );
    _dateRange = HistoryDatePolicy.clampRangeToMaxWindow(
      HistoryDatePolicy.clampInitialRange(initialRange, now: now),
    );
    final matchesCachedRange =
        dateRange != null &&
        dateRange.$1 == _dateRange.start &&
        dateRange.$2 == _dateRange.end;
    widget.scrollController?.addListener(_onScroll);
    if (cubit.state.weightRecords.isEmpty || !matchesCachedRange) {
      _load(limit: WeightRecordsHistory.chartMaxRecords, offset: 0);
    }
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
    if (_showChart) return;
    final controller = widget.scrollController;
    if (controller == null || !controller.hasClients) return;
    final position = controller.position;
    if (position.maxScrollExtent <= 0) return;
    if (position.pixels < position.maxScrollExtent * 0.9) return;
    _loadMoreIfAvailable();
  }

  void _load({required int limit, required int offset}) {
    context.read<WeightRecordCubit>().getWeightRecords(
      dateRange: (_dateRange.start, _dateRange.end),
      limit: limit,
      offset: offset,
    );
  }

  void _loadMoreIfAvailable() {
    final state = context.read<WeightRecordCubit>().state;
    final hasMore = state.weightRecords.length < state.recordPagination.total;
    if (!hasMore || state.isLoadingRecords || state.recordsError != null) {
      return;
    }
    _load(
      limit: WeightRecordsHistory.pageSize,
      offset: state.weightRecords.length,
    );
  }

  void _onShowChartChanged(bool showChart) {
    if (showChart == _showChart) return;
    setState(() => _showChart = showChart);
    if (!showChart) return;
    final state = context.read<WeightRecordCubit>().state;
    final needsHydration =
        state.weightRecords.length < state.recordPagination.total &&
        state.weightRecords.length < WeightRecordsHistory.chartMaxRecords;
    if (needsHydration && !state.isLoadingRecords) {
      _load(limit: WeightRecordsHistory.chartMaxRecords, offset: 0);
    }
  }

  void _handleRangeSelected(DateTimeRange picked) {
    final clamped = HistoryDatePolicy.clampRangeToMaxWindow(picked);
    if (clamped == _dateRange) {
      return;
    }
    setState(() => _dateRange = clamped);
    _load(
      limit: _showChart
          ? WeightRecordsHistory.chartMaxRecords
          : WeightRecordsHistory.pageSize,
      offset: 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final breakPoint = AppBreakPoint.fromContext(context);
    final now = DateTime.now();
    final clampedRange = HistoryDatePolicy.clampInitialRange(
      _dateRange,
      now: now,
    );
    final dateRangeText =
        '${Formatters.formatDate(widget.units, _dateRange.start)} - '
        '${Formatters.formatDate(widget.units, _dateRange.end)}';

    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: sizes.spacing),
        child: RecordHistoryHeader(
          title: 'Weight Records History',
          showChart: _showChart,
          onShowChartChanged: _onShowChartChanged,
          filterBar: AppDateRangeFilterBar(
            selectedRange: clampedRange,
            formattedRange: dateRangeText,
            firstDate: HistoryDatePolicy.earliestDate,
            lastDate: now,
            selectableDayPredicate: HistoryDatePolicy.isRangeDaySelectable,
            onRangeSelected: _handleRangeSelected,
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

        if (!isLoading && state.recordsError != null && records.isEmpty) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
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
                    onAction: () => _load(
                      limit: _showChart
                          ? WeightRecordsHistory.chartMaxRecords
                          : WeightRecordsHistory.pageSize,
                      offset: 0,
                    ),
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
                            height: (breakPoint.height / 2.5).clamp(
                              240.0,
                              380.0,
                            ),
                            width: double.infinity,
                            child: ColoredBox(color: colors.surfaceVariant),
                          ),
                        ),
                      )
                    : AppSkeleton.listPlaceholder(),
              ),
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
          final isTruncated = total > WeightRecordsHistory.chartMaxRecords;

          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isTruncated) ...[
                      AppCallout(
                        key: const ValueKey('weight-chart-truncation-callout'),
                        tone: AppCalloutTone.info,
                        icon: Icons.info_outline,
                        message:
                            'Showing the latest ${WeightRecordsHistory.chartMaxRecords} of $total weigh-ins in chart. Narrow the date range or switch to List view to access all records.',
                      ),
                      SizedBox(height: sizes.spacing),
                    ],
                    AppCard(
                      fullWidth: true,
                      padding: EdgeInsets.symmetric(
                        horizontal: sizes.padding,
                        vertical: sizes.doublePadding,
                      ),
                      child: AppSkeleton(
                        enabled: isLoading && !isLoadingMore,
                        child: WeightRecordsChart(
                          records: _reversedChartSlice(records),
                          units: widget.units,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        final hasMore = records.length < total;

        return SliverMainAxisGroup(
          slivers: [
            headerSliver,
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
                limit: WeightRecordsHistory.pageSize,
                offset: records.length,
              ),
              onRetry: () => _load(
                limit: WeightRecordsHistory.pageSize,
                offset: records.length,
              ),
            ),
          ],
        );
      },
    );
  }
}
