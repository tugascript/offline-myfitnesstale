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
import './weight_records_chart.dart';
import './weight_records_list.dart';

const int maxWeightHistoryRangeDays = 365;

bool isWeightHistoryRangeDaySelectable(
  DateTime day,
  DateTime? selectedStartDay,
  DateTime? selectedEndDay,
) {
  final anchor = selectedStartDay ?? selectedEndDay;
  if (anchor == null) return true;
  return day.difference(anchor).inDays.abs() <= maxWeightHistoryRangeDays;
}

class WeightRecordsHistory extends StatefulWidget {
  final Units units;

  const WeightRecordsHistory({super.key, required this.units});

  @override
  State<WeightRecordsHistory> createState() => _WeightRecordsHistoryState();
}

class _WeightRecordsHistoryState extends State<WeightRecordsHistory> {
  bool _showChart = true;
  late DateTimeRange _dateRange;
  List<WeightRecordDto>? _cachedSourceRecords;
  List<WeightRecordDto> _cachedReversedRecords = const [];

  List<WeightRecordDto> _reversedFor(List<WeightRecordDto> source) {
    if (!identical(_cachedSourceRecords, source) &&
        !listEquals(_cachedSourceRecords, source)) {
      _cachedSourceRecords = source;
      _cachedReversedRecords = source.reversed.toList(growable: false);
    }
    return _cachedReversedRecords;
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
    _dateRange = _clampDateRange(initialRange);
    final matchesCachedRange =
        dateRange != null &&
        dateRange.$1 == _dateRange.start &&
        dateRange.$2 == _dateRange.end;
    if (cubit.state.weightRecords.isEmpty || !matchesCachedRange) {
      cubit.getWeightRecords(
        dateRange: (_dateRange.start, _dateRange.end),
        limit: 1000,
        offset: 0,
      );
    }
  }

  DateTimeRange _clampDateRange(DateTimeRange range) {
    if (range.duration.inDays <= maxWeightHistoryRangeDays) {
      return range;
    }
    return DateTimeRange(
      start: range.end.subtract(
        const Duration(days: maxWeightHistoryRangeDays),
      ),
      end: range.end,
    );
  }

  Future<void> _handleRangeSelected(DateTimeRange picked) async {
    final clamped = _clampDateRange(picked);
    if (clamped == _dateRange) {
      return;
    }

    setState(() {
      _dateRange = clamped;
    });
    if (mounted) {
      await context.read<WeightRecordCubit>().getWeightRecords(
        dateRange: (_dateRange.start, _dateRange.end),
        limit: 1000,
        offset: 0,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final breakPoint = AppBreakPoint.fromContext(context);
    final dateRangeText =
        '${Formatters.formatDate(widget.units, _dateRange.start)} - ${Formatters.formatDate(widget.units, _dateRange.end)}';

    return RecordHistorySection(
      title: 'Weight Records History',
      showChart: _showChart,
      onShowChartChanged: (value) {
        setState(() {
          _showChart = value;
        });
      },
      filterBar: AppDateRangeFilterBar(
        selectedRange: _dateRange,
        formattedRange: dateRangeText,
        firstDate: DateTime(2025),
        lastDate: DateTime.now(),
        selectableDayPredicate: isWeightHistoryRangeDaySelectable,
        onRangeSelected: _handleRangeSelected,
      ),
      child: BlocBuilder<WeightRecordCubit, WeightRecordState>(
        builder: (context, state) {
          if (!state.isLoadingRecords && state.recordsError != null) {
            return AppCard(
              fullWidth: true,
              child: AppErrorState(
                title: 'Could not load weight records history',
                description: state.recordsError!.description,
                actionLabel: 'Retry',
                actionIcon: Icons.refresh,
                actionButtonKey: const ValueKey('weight-records-history-retry'),
                onAction: () {
                  context.read<WeightRecordCubit>().getWeightRecords(
                    dateRange: (_dateRange.start, _dateRange.end),
                    limit: 1000,
                    offset: 0,
                  );
                },
              ),
            );
          }

          if (!state.isLoadingRecords && state.weightRecords.isEmpty) {
            return AppEmptyState.list(
              height: breakPoint.height / 3,
              message: 'Empty history',
              icon: _showChart ? Icons.auto_graph : Icons.history,
            );
          }

          if (_showChart) {
            return AppCard(
              fullWidth: true,
              padding: EdgeInsets.symmetric(
                horizontal: sizes.padding,
                vertical: sizes.doublePadding,
              ),
              child: AppSkeleton(
                enabled: state.isLoadingRecords,
                child: state.isLoadingRecords
                    ? SizedBox(
                        height: (breakPoint.height / 2.5).clamp(240.0, 380.0),
                        width: double.infinity,
                        child: ColoredBox(color: colors.surfaceVariant),
                      )
                    : WeightRecordsChart(
                        records: _reversedFor(state.weightRecords),
                        units: widget.units,
                      ),
              ),
            );
          }

          return WeightRecordsList(
            units: widget.units,
            records: state.weightRecords,
            isLoading: state.isLoadingRecords,
            isMutating: state.isMutating,
          );
        },
      ),
    );
  }
}
