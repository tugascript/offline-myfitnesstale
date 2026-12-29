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
import '../../../../data/repositories/exercises/dtos/cardio_exercise_record_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../progress/exercise_progress_error_card.dart';
import 'cardio_exercise_record_card.dart';
import 'cardio_exercise_records_chart.dart';
import 'edit_cardio_exercise_record_modal.dart';

/// Sliver displaying exercise-scoped cardio history with uncapped full-range
/// Chart loading (visually downsampled by [AppLineChart]) and lazy 50-row List
/// pagination.
class CardioExerciseRecordsHistory extends StatefulWidget {
  static const int pageSize = HistoryDatePolicy.detailPageSize;

  final ExerciseDto exercise;
  final Units units;
  final ScrollController? scrollController;
  final bool fillRemaining;
  final double bottomClearance;

  const CardioExerciseRecordsHistory({
    super.key,
    required this.exercise,
    this.units = Units.metric,
    this.scrollController,
    this.fillRemaining = false,
    this.bottomClearance = 0,
  });

  @override
  State<CardioExerciseRecordsHistory> createState() =>
      _CardioExerciseRecordsHistoryState();
}

class _CardioExerciseRecordsHistoryState
    extends State<CardioExerciseRecordsHistory> {
  bool _showChart = true;
  DateTimeRange? _dateRange;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<ExerciseRecordCubit>();
    final dateRange = cubit.state.cardioRecordPagination.dateRange;
    _dateRange = HistoryDatePolicy.initialRange(
      dateRange,
      preserveNull: cubit.hasRequestedCardioRecordsRange,
    );
    widget.scrollController?.addListener(_onScroll);
    _load(pagination: null);
  }

  @override
  void didUpdateWidget(covariant CardioExerciseRecordsHistory oldWidget) {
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
      : const PageRequest(limit: CardioExerciseRecordsHistory.pageSize);

  void _load({required PageRequest? pagination}) {
    context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
      exerciseId: widget.exercise.id,
      dateRange: HistoryDatePolicy.toRecord(_dateRange),
      pagination: pagination,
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
      pagination: PageRequest(
        limit: CardioExerciseRecordsHistory.pageSize,
        offset: state.cardioRecords.length,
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
        state.cardioRecordPagination.exerciseId == widget.exercise.id;
    if (!matchesExercise) {
      _load(pagination: null);
      return;
    }
    if (state.isLoadingCardioRecords ||
        !cubit.hasUncappedCardioRecordsLimit ||
        state.cardioRecords.length < state.cardioRecordPagination.total) {
      _load(pagination: null);
    }
  }

  void _applyDateRange(DateTimeRange? nextRange) {
    if (HistoryDatePolicy.isSameCalendarRange(nextRange, _dateRange)) return;
    setState(() => _dateRange = nextRange);
    if (widget.scrollController?.hasClients ?? false) {
      widget.scrollController!.jumpTo(0);
    }
    _load(pagination: _initialPagination);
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

        final List<Widget> bodySlivers;
        if (!isLoading && state.cardioRecordsError != null && records.isEmpty) {
          bodySlivers = [
            SliverToBoxAdapter(
              child: ExerciseProgressErrorCard(
                message: state.cardioRecordsError!.description,
                onRetry: () => _load(
                  pagination: _showChart
                      ? null
                      : const PageRequest(
                          limit: CardioExerciseRecordsHistory.pageSize,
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
            message: 'No Records in Range',
            subtitle: 'Try expanding the date range or log a new record.',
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
              child: AppSkeleton(
                enabled: isLoading && !isLoadingMore,
                child: CardioExerciseRecordsChart(
                  exercise: widget.exercise,
                  records: records,
                  units: widget.units,
                  isLoading: state.isMutating,
                  onEdit: _openEditModal,
                  onDelete: (record) => _confirmDelete(record.id),
                ),
              ),
            ),
          ];
        } else {
          final hasMore = matchesExercise && records.length < total;
          bodySlivers = [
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
                pagination: PageRequest(
                  limit: CardioExerciseRecordsHistory.pageSize,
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
