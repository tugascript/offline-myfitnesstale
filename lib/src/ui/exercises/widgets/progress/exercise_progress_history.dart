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

  const ExerciseProgressHistory({
    super.key,
    required this.units,
    required this.dateRange,
    required this.onDateRangeChanged,
    required this.onOpenExerciseRecords,
    this.onRetry,
    this.onLoadMore,
  });

  void _defaultRetry(BuildContext context) {
    final range = dateRange;
    context.read<ExerciseRecordCubit>().getExerciseRecords(
      dateRange: range != null ? (range.start, range.end) : null,
      limit: pageSize,
      offset: 0,
    );
  }

  void _defaultLoadMore(BuildContext context, int offset) {
    final range = dateRange;
    context.read<ExerciseRecordCubit>().getExerciseRecords(
      dateRange: range != null ? (range.start, range.end) : null,
      limit: pageSize,
      offset: offset,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final now = DateTime.now();
    final presets = HistoryDatePolicy.buildPresets(now: now);
    final activePresetLabel = HistoryDatePolicy.matchingPresetLabel(
      dateRange,
      presets,
    );
    final pickerInitialRange = HistoryDatePolicy.clampInitialRange(
      dateRange,
      now: now,
    );
    final dateRangeText = HistoryDatePolicy.formatRangeLabel(units, dateRange);

    final headerSliver = SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.only(bottom: sizes.spacing),
        child: RecordHistoryHeader(
          title: 'Exercise Records',
          filterBar: AppDateRangeFilterBar(
            selectedRange: pickerInitialRange,
            formattedRange: dateRangeText,
            firstDate: HistoryDatePolicy.earliestDate,
            lastDate: now,
            presets: presets,
            activePresetLabel: activePresetLabel,
            onPresetSelected: (preset) {
              if (preset.range == dateRange) return;
              onDateRangeChanged(preset.range);
            },
            onRangeSelected: (picked) {
              if (picked == dateRange) return;
              onDateRangeChanged(picked);
            },
          ),
        ),
      ),
    );

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      buildWhen: (previous, current) =>
          previous.isLoadingRecords != current.isLoadingRecords ||
          previous.isLoadingMoreRecords != current.isLoadingMoreRecords ||
          previous.hasRequestedRecordsScope !=
              current.hasRequestedRecordsScope ||
          previous.requestedRecordsExerciseId !=
              current.requestedRecordsExerciseId ||
          previous.recordPagination != current.recordPagination ||
          previous.exerciseRecords != current.exerciseRecords ||
          previous.recordsError != current.recordsError ||
          previous.isMutating != current.isMutating,
      builder: (context, state) {
        final isScoped =
            state.recordPagination.exerciseId != null ||
            (state.hasRequestedRecordsScope &&
                state.requestedRecordsExerciseId != null);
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

        if (!isLoading &&
            state.recordsError != null &&
            (isScoped || records.isEmpty)) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: ExerciseProgressErrorCard(
                  message: state.recordsError!.description,
                  onRetry: onRetry ?? () => _defaultRetry(context),
                ),
              ),
            ],
          );
        }

        if ((isLoading && !isLoadingMore && records.isEmpty) ||
            (isScoped && state.recordsError == null)) {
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
                  height: AppBreakPoint.fromContext(context).height / 3,
                  message: 'Empty history',
                  icon: Icons.history,
                ),
              ),
            ],
          );
        }

        return SliverMainAxisGroup(
          slivers: [
            headerSliver,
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
              onRetry:
                  onLoadMore ?? () => _defaultLoadMore(context, records.length),
            ),
          ],
        );
      },
    );
  }
}
