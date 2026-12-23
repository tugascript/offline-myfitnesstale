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
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../progress/exercise_progress_error_card.dart';
import 'cardio_exercise_record_card.dart';

/// Stateless sliver displaying global cardio exercise records. Load ownership
/// belongs to the parent screen (`ExerciseProgressScreen`).
class CardioProgressHistory extends StatelessWidget {
  static const int pageSize = HistoryDatePolicy.globalPageSize;

  final DateTimeRange? dateRange;
  final Units units;
  final ValueChanged<DateTimeRange?> onDateRangeChanged;
  final ValueChanged<int> onOpenExerciseRecords;
  final VoidCallback? onRetry;
  final VoidCallback? onLoadMore;

  const CardioProgressHistory({
    super.key,
    required this.dateRange,
    this.units = Units.metric,
    required this.onDateRangeChanged,
    required this.onOpenExerciseRecords,
    this.onRetry,
    this.onLoadMore,
  });

  void _defaultRetry(BuildContext context) {
    final range = dateRange;
    context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
      dateRange: range != null ? (range.start, range.end) : null,
      limit: pageSize,
      offset: 0,
    );
  }

  void _defaultLoadMore(BuildContext context, int offset) {
    final range = dateRange;
    context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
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
          title: 'Recent Cardio Records',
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
          previous.isLoadingCardioRecords != current.isLoadingCardioRecords ||
          previous.isLoadingMoreCardioRecords !=
              current.isLoadingMoreCardioRecords ||
          previous.hasRequestedCardioScope != current.hasRequestedCardioScope ||
          previous.requestedCardioExerciseId !=
              current.requestedCardioExerciseId ||
          previous.cardioRecordPagination != current.cardioRecordPagination ||
          previous.cardioRecords != current.cardioRecords ||
          previous.cardioRecordsError != current.cardioRecordsError ||
          previous.isMutating != current.isMutating,
      builder: (context, state) {
        final isScoped =
            state.cardioRecordPagination.exerciseId != null ||
            (state.hasRequestedCardioScope &&
                state.requestedCardioExerciseId != null);
        final isLoading = state.isLoadingCardioRecords;
        final isLoadingMore = !isScoped && state.isLoadingMoreCardioRecords;
        final records = !isScoped
            ? state.cardioRecords
            : const <CardioExerciseRecordDto>[];

        if (!isLoading &&
            state.cardioRecordsError != null &&
            (isScoped || records.isEmpty)) {
          return SliverMainAxisGroup(
            slivers: [
              headerSliver,
              SliverToBoxAdapter(
                child: ExerciseProgressErrorCard(
                  message: state.cardioRecordsError!.description,
                  onRetry: onRetry ?? () => _defaultRetry(context),
                ),
              ),
            ],
          );
        }

        if ((isLoading && !isLoadingMore && records.isEmpty) ||
            (isScoped && state.cardioRecordsError == null)) {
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
                  icon: Icons.directions_run,
                  title: 'No Cardio Records',
                  subtitle: 'Open a cardio exercise and tap Log Progress to record a session.',
                ),
              ),
            ],
          );
        }

        final hasMore =
            !isScoped && records.length < state.cardioRecordPagination.total;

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
                  unit: record.exercise?.details is CardioExerciseDetails
                      ? (record.exercise!.details as CardioExerciseDetails).unit
                      : 'units',
                  units: units,
                  onTap: () => onOpenExerciseRecords(record.exerciseId),
                );
              },
            ),
            RecordHistorySliverFooter(
              isLoadingMore: isLoadingMore,
              hasMore: hasMore,
              errorMessage: !isScoped
                  ? state.cardioRecordsError?.description
                  : null,
              loadMoreButtonKey: const ValueKey(
                'cardio-progress-history-load-more',
              ),
              retryButtonKey: const ValueKey(
                'cardio-progress-history-load-more-retry',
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
