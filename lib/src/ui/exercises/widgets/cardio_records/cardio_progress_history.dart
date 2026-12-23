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
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../progress/exercise_progress_error_card.dart';
import 'cardio_exercise_record_card.dart';

class CardioProgressHistory extends StatefulWidget {
  static const int pageSize = 20;

  final DateTimeRange dateRange;
  final Units units;
  final ValueChanged<DateTimeRange> onDateRangeChanged;
  final ValueChanged<int> onOpenExerciseRecords;

  const CardioProgressHistory({
    super.key,
    required this.dateRange,
    this.units = Units.metric,
    required this.onDateRangeChanged,
    required this.onOpenExerciseRecords,
  });

  @override
  State<CardioProgressHistory> createState() => _CardioProgressHistoryState();
}

class _CardioProgressHistoryState extends State<CardioProgressHistory> {
  bool _refetchTriggered = false;
  bool _waitingForPostFrame = false;

  @override
  void initState() {
    super.initState();
    _load(offset: 0);
  }

  void _load({required int offset}) {
    _refetchTriggered = false;
    context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
      dateRange: (widget.dateRange.start, widget.dateRange.end),
      limit: CardioProgressHistory.pageSize,
      offset: offset,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final now = DateTime.now();
    final oneYearAgo = now.subtract(const Duration(days: 365));
    final firstDate = DateTime(2025).isAfter(oneYearAgo)
        ? DateTime(2025)
        : oneYearAgo;
    final initialStart = widget.dateRange.start.isBefore(firstDate)
        ? firstDate
        : (widget.dateRange.start.isAfter(now) ? now : widget.dateRange.start);
    final initialEnd = widget.dateRange.end.isAfter(now)
        ? now
        : (widget.dateRange.end.isBefore(initialStart)
              ? initialStart
              : widget.dateRange.end);
    final dateRangeText =
        '${Formatters.formatDate(widget.units, widget.dateRange.start)} - '
        '${Formatters.formatDate(widget.units, widget.dateRange.end)}';

    return AppSection(
      title: 'Recent Cardio Records',
      wrapInCard: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDateRangeFilterBar(
            selectedRange: DateTimeRange(start: initialStart, end: initialEnd),
            formattedRange: dateRangeText,
            firstDate: firstDate,
            lastDate: now,
            onRangeSelected: (picked) {
              if (picked == widget.dateRange) return;
              if (picked.end.difference(picked.start).inDays > 365) {
                AppSnackBar.showError(
                  context,
                  'Please select a range of one year or less.',
                );
                return;
              }
              widget.onDateRangeChanged(picked);
              context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
                dateRange: (picked.start, picked.end),
                limit: CardioProgressHistory.pageSize,
                offset: 0,
              );
            },
          ),
          SizedBox(height: sizes.spacing),
          BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
            buildWhen: (previous, current) =>
                previous.isLoadingCardioRecords !=
                    current.isLoadingCardioRecords ||
                previous.cardioRecordPagination !=
                    current.cardioRecordPagination ||
                previous.cardioRecords != current.cardioRecords ||
                previous.cardioRecordsError != current.cardioRecordsError ||
                previous.isMutating != current.isMutating,
            builder: (context, state) {
              final isLoading = state.isLoadingCardioRecords;
              final isScoped = state.cardioRecordPagination.exerciseId != null;
              final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
              if (!isScoped) {
                _refetchTriggered = false;
                _waitingForPostFrame = false;
              } else if (!isLoading && isCurrentRoute && !_refetchTriggered) {
                _refetchTriggered = true;
                _waitingForPostFrame = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  _waitingForPostFrame = false;
                  context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
                    dateRange: (widget.dateRange.start, widget.dateRange.end),
                    limit: CardioProgressHistory.pageSize,
                    offset: 0,
                  );
                });
              }

              final records = !isScoped
                  ? state.cardioRecords
                  : const <CardioExerciseRecordDto>[];
              final effectiveLoading =
                  isLoading ||
                  _waitingForPostFrame ||
                  (isScoped && state.cardioRecordsError == null);

              if (!effectiveLoading &&
                  state.cardioRecordsError != null &&
                  (isScoped || records.isEmpty)) {
                return ExerciseProgressErrorCard(
                  message: state.cardioRecordsError!.description,
                  onRetry: () {
                    context
                        .read<ExerciseRecordCubit>()
                        .getCardioExerciseRecords(
                          dateRange: (
                            widget.dateRange.start,
                            widget.dateRange.end,
                          ),
                          limit: CardioProgressHistory.pageSize,
                          offset: 0,
                        );
                  },
                );
              }

              if (!effectiveLoading && records.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.directions_run,
                  title: 'No Cardio Records',
                  subtitle: 'Open a cardio exercise and tap Log Progress to record a session.',
                );
              }

              if (effectiveLoading && records.isEmpty) {
                return AppSkeleton.listPlaceholder();
              }

              final hasMore =
                  !isScoped &&
                  records.length < state.cardioRecordPagination.total;

              return AppSkeleton(
                enabled: effectiveLoading,
                child: Column(
                  children: [
                    for (final record in records) ...[
                      CardioExerciseRecordCard(
                        record: record,
                        unit: record.exercise?.details is CardioExerciseDetails
                            ? (record.exercise!.details
                                      as CardioExerciseDetails)
                                  .unit
                            : 'units',
                        units: widget.units,
                        onTap: () =>
                            widget.onOpenExerciseRecords(record.exerciseId),
                      ),
                      SizedBox(height: sizes.halfSpacing),
                    ],
                    if (hasMore)
                      AppOutlinedButton(
                        fullWidth: true,
                        isLoading: effectiveLoading,
                        label: 'Load More',
                        onPressed: () => _load(offset: records.length),
                      ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
