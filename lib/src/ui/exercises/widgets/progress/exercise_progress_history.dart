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
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import './exercise_progress_error_card.dart';
import './exercise_progress_record_card.dart';

/// Stateless sliver displaying global strength exercise records. Load ownership
/// belongs to the parent screen (`ExerciseProgressScreen`).
class ExerciseProgressHistory extends StatelessWidget {
  static const int pageSize = HistoryDatePolicy.globalPageSize;

  final Units units;
  final DateTimeRange? dateRange;
  final ValueChanged<DateTimeRange?> onDateRangeChanged;
  final Future<void> Function(int exerciseId) onOpenExerciseRecords;
  final VoidCallback? onRetry;
  final VoidCallback? onLoadMore;
  final bool fillRemaining;
  final double bottomClearance;

  const ExerciseProgressHistory({
    super.key,
    required this.units,
    required this.dateRange,
    required this.onDateRangeChanged,
    required this.onOpenExerciseRecords,
    this.onRetry,
    this.onLoadMore,
    this.fillRemaining = false,
    this.bottomClearance = 0,
  });

  void _defaultRetry(BuildContext context) {
    final range = dateRange;
    context.read<ExerciseRecordCubit>().getExerciseRecords(
      dateRange: range != null ? (range.start, range.end) : null,
      pagination: const PageRequest(limit: pageSize),
    );
  }

  void _defaultLoadMore(BuildContext context, int offset) {
    context.read<ExerciseRecordCubit>().getExerciseRecords(
      dateRange: HistoryDatePolicy.toRecord(dateRange),
      pagination: PageRequest(limit: pageSize, offset: offset),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: sizes.spacing),
        child: RecordHistoryHeader(
          title: 'Exercise Records',
          filterBar: HistoryDateRangeFilterBar(
            units: units,
            selectedRange: dateRange,
            onChanged: onDateRangeChanged,
          ),
        ),
      ),
    );

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoadingRecords != current.isLoadingRecords ||
          previous.isLoadingMoreRecords != current.isLoadingMoreRecords ||
          previous.requestedRecordsExerciseId !=
              current.requestedRecordsExerciseId ||
          previous.recordPagination != current.recordPagination ||
          previous.exerciseRecords != current.exerciseRecords ||
          previous.recordsError != current.recordsError,
      builder: (context, state) {
        final isScoped = state.isRecordsScoped;
        final isLoading = state.isRecordsLoading;
        final records = !isScoped
            ? state.exerciseRecords
            : const <ExerciseRecordDto>[];
        final hasMore =
            !isScoped && records.length < state.recordPagination.total;
        final isLoadingMore =
            !isScoped &&
            (state.isLoadingMoreRecords ||
                (isLoading && records.isNotEmpty && hasMore));

        final List<Widget> bodySlivers;
        if (!isLoading &&
            state.recordsError != null &&
            (isScoped || records.isEmpty)) {
          bodySlivers = [
            SliverToBoxAdapter(
              child: ExerciseProgressErrorCard(
                message: state.recordsError!.description,
                onRetry: onRetry ?? () => _defaultRetry(context),
              ),
            ),
          ];
        } else if ((isLoading && !isLoadingMore && records.isEmpty) ||
            (isScoped && state.recordsError == null)) {
          bodySlivers = [
            SliverToBoxAdapter(child: AppSkeleton.listPlaceholder()),
          ];
        } else if (!isLoading && records.isEmpty) {
          final emptyContent = AppEmptyState.list(
            message: 'Empty history',
            scrollable: !fillRemaining,
            illustration: const AppIllustration.compactEmptyState(
              assetPath: 'assets/svgs/empty_states/empty_history.svg',
            ),
          );
          bodySlivers = fillRemaining
              ? [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: bottomClearance),
                      child: emptyContent,
                    ),
                  ),
                ]
              : [SliverToBoxAdapter(child: emptyContent)];
        } else {
          bodySlivers = [
            SliverList.separated(
              itemCount: records.length,
              separatorBuilder: (_, _) => SizedBox(height: sizes.halfSpacing),
              itemBuilder: (context, index) => ExerciseProgressRecordCard(
                units: units,
                record: records[index],
                onTapExercise: onOpenExerciseRecords,
              ),
            ),
            RecordHistorySliverFooter(
              isLoadingMore: isLoadingMore,
              hasMore: hasMore,
              errorMessage: !isScoped ? state.recordsError?.description : null,
              loadMoreButtonKey: const ValueKey(
                'exercise-progress-history-load-more',
              ),
              retryButtonKey: const ValueKey(
                'exercise-progress-history-load-more-retry',
              ),
              onLoadMore:
                  onLoadMore ?? () => _defaultLoadMore(context, records.length),
            ),
          ];
        }

        final isEmpty = !isLoading && records.isEmpty;
        return RecordHistorySliverShell(
          headerSliver: headerSliver,
          bodySlivers: [
            ...bodySlivers,
            if (!(fillRemaining && isEmpty) && bottomClearance > 0)
              SliverToBoxAdapter(child: SizedBox(height: bottomClearance)),
          ],
        );
      },
    );
  }
}
