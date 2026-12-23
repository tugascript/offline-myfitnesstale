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

import '../../../../data/repositories/exercises/dtos/cardio_exercise_record_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../progress/exercise_progress_error_card.dart';
import 'cardio_exercise_record_card.dart';
import 'cardio_exercise_records_chart.dart';
import 'edit_cardio_exercise_record_modal.dart';

/// Sliver displaying exercise-scoped cardio history with a 500-record chart
/// cap (plus truncation callout) and lazy 50-row List pagination past 1,000+
/// rows.
class CardioExerciseRecordsHistory extends StatefulWidget {
  static const int chartMaxRecords = HistoryDatePolicy.chartMaxRecords;
  static const int pageSize = HistoryDatePolicy.detailPageSize;

  final ExerciseDto exercise;
  final Units units;
  final ScrollController? scrollController;

  const CardioExerciseRecordsHistory({
    super.key,
    required this.exercise,
    this.units = Units.metric,
    this.scrollController,
  });

  @override
  State<CardioExerciseRecordsHistory> createState() =>
      _CardioExerciseRecordsHistoryState();
}

class _CardioExerciseRecordsHistoryState
    extends State<CardioExerciseRecordsHistory> {
  bool _showChart = true;
  late DateTimeRange _dateRange;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dateRange = DateTimeRange(
      start: now.subtract(const Duration(days: 90)),
      end: now,
    );
    widget.scrollController?.addListener(_onScroll);
    _load(limit: CardioExerciseRecordsHistory.chartMaxRecords, offset: 0);
  }

  @override
  void didUpdateWidget(covariant CardioExerciseRecordsHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
    if (oldWidget.exercise.id != widget.exercise.id) {
      _load(
        limit: _showChart
            ? CardioExerciseRecordsHistory.chartMaxRecords
            : CardioExerciseRecordsHistory.pageSize,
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

  void _load({required int limit, required int offset}) {
    context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
      exerciseId: widget.exercise.id,
      dateRange: (_dateRange.start, _dateRange.end),
      limit: limit,
      offset: offset,
    );
  }

  void _loadMoreIfAvailable() {
    final state = context.read<ExerciseRecordCubit>().state;
    final matchesExercise =
        state.cardioRecordPagination.exerciseId == widget.exercise.id;
    final hasMore =
        matchesExercise &&
        state.cardioRecords.length < state.cardioRecordPagination.total;
    if (!hasMore ||
        state.isLoadingCardioRecords ||
        state.cardioRecordsError != null) {
      return;
    }
    _load(
      limit: CardioExerciseRecordsHistory.pageSize,
      offset: state.cardioRecords.length,
    );
  }

  void _onShowChartChanged(bool showChart) {
    if (showChart == _showChart) return;
    setState(() => _showChart = showChart);
    if (!showChart) return;
    final state = context.read<ExerciseRecordCubit>().state;
    final matchesExercise =
        state.cardioRecordPagination.exerciseId == widget.exercise.id;
    if (!matchesExercise) {
      _load(limit: CardioExerciseRecordsHistory.chartMaxRecords, offset: 0);
      return;
    }
    final needsHydration =
        state.cardioRecords.length < state.cardioRecordPagination.total &&
        state.cardioRecords.length <
            CardioExerciseRecordsHistory.chartMaxRecords;
    if (needsHydration && !state.isLoadingCardioRecords) {
      _load(limit: CardioExerciseRecordsHistory.chartMaxRecords, offset: 0);
    }
  }

  void _onRangeSelected(DateTimeRange picked) {
    if (picked == _dateRange) return;
    if (!HistoryDatePolicy.isWithinMaxRange(picked)) {
      AppSnackBar.showError(
        context,
        'Please select a range of one year or less.',
      );
      return;
    }
    setState(() => _dateRange = picked);
    _load(
      limit: _showChart
          ? CardioExerciseRecordsHistory.chartMaxRecords
          : CardioExerciseRecordsHistory.pageSize,
      offset: 0,
    );
  }

  Future<void> _confirmDelete(int recordId) async {
    final confirmed = await showAppConfirmationDialog(
      context: context,
      title: 'Delete Cardio Record',
      content: 'Are you sure you want to delete this cardio record?',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (confirmed == true && mounted) {
      await context.read<ExerciseRecordCubit>().deleteCardioExerciseRecord(
        recordId,
        exerciseId: widget.exercise.id,
      );
    }
  }

  void _openEditModal(CardioExerciseRecordDto record) {
    showAppModal(
      context: context,
      builder: (_) => EditCardioExerciseRecordModal(
        exercise: widget.exercise,
        record: record,
        units: widget.units,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final details = widget.exercise.details as CardioExerciseDetails;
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
          title: 'Records History',
          showChart: _showChart,
          onShowChartChanged: _onShowChartChanged,
          filterBar: AppDateRangeFilterBar(
            selectedRange: clampedRange,
            formattedRange: dateRangeText,
            firstDate: HistoryDatePolicy.earliestDate,
            lastDate: now,
            selectableDayPredicate: HistoryDatePolicy.isRangeDaySelectable,
            onRangeSelected: _onRangeSelected,
          ),
        ),
      ),
    );

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoadingCardioRecords != current.isLoadingCardioRecords ||
          previous.isLoadingMoreCardioRecords !=
              current.isLoadingMoreCardioRecords ||
          previous.cardioRecordPagination != current.cardioRecordPagination ||
          previous.cardioRecords != current.cardioRecords ||
          previous.cardioRecordsError != current.cardioRecordsError ||
          previous.isMutating != current.isMutating,
      builder: (context, state) {
        final matchesExercise =
            state.cardioRecordPagination.exerciseId == widget.exercise.id;
        final isLoading = state.isLoadingCardioRecords;
        final isLoadingMore =
            matchesExercise && state.isLoadingMoreCardioRecords;
        final records = matchesExercise
            ? state.cardioRecords
            : const <CardioExerciseRecordDto>[];
        final total = matchesExercise ? state.cardioRecordPagination.total : 0;

        if (!isLoading && state.cardioRecordsError != null && records.isEmpty) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: ExerciseProgressErrorCard(
                  message: state.cardioRecordsError!.description,
                  onRetry: () => _load(
                    limit: _showChart
                        ? CardioExerciseRecordsHistory.chartMaxRecords
                        : CardioExerciseRecordsHistory.pageSize,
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
              const SliverToBoxAdapter(
                child: AppEmptyState(
                  icon: Icons.history,
                  title: 'No Records in Range',
                  subtitle: 'Try expanding the date range or log a new record.',
                ),
              ),
            ],
          );
        }

        if (_showChart) {
          final isTruncated =
              total > CardioExerciseRecordsHistory.chartMaxRecords;
          final chartRecords =
              records.length > CardioExerciseRecordsHistory.chartMaxRecords
              ? records.sublist(0, CardioExerciseRecordsHistory.chartMaxRecords)
              : records;

          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isTruncated) ...[
                      AppCallout(
                        key: const ValueKey('cardio-chart-truncation-callout'),
                        tone: AppCalloutTone.info,
                        icon: Icons.info_outline,
                        message:
                            'Showing the latest ${CardioExerciseRecordsHistory.chartMaxRecords} of $total sessions in chart. Narrow the date range or switch to List view to access all records.',
                      ),
                      SizedBox(height: sizes.spacing),
                    ],
                    AppSkeleton(
                      enabled: isLoading && !isLoadingMore,
                      child: CardioExerciseRecordsChart(
                        exercise: widget.exercise,
                        records: chartRecords,
                        units: widget.units,
                        isLoading: state.isMutating,
                        onEdit: _openEditModal,
                        onDelete: (record) => _confirmDelete(record.id),
                      ),
                    ),
                  ],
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
              itemBuilder: (context, index) {
                final record = records[index];
                return CardioExerciseRecordCard(
                  record: record,
                  unit: details.unit,
                  units: widget.units,
                  isMutating: state.isMutating,
                  onEdit: () => _openEditModal(record),
                  onDelete: () => _confirmDelete(record.id),
                );
              },
            ),
            RecordHistorySliverFooter(
              isLoadingMore: isLoadingMore,
              hasMore: hasMore,
              errorMessage: matchesExercise
                  ? state.cardioRecordsError?.description
                  : null,
              loadMoreButtonKey: const ValueKey('cardio-detail-load-more'),
              retryButtonKey: const ValueKey('cardio-detail-load-more-retry'),
              onLoadMore: () => _load(
                limit: CardioExerciseRecordsHistory.pageSize,
                offset: records.length,
              ),
              onRetry: () => _load(
                limit: CardioExerciseRecordsHistory.pageSize,
                offset: records.length,
              ),
            ),
          ],
        );
      },
    );
  }
}
