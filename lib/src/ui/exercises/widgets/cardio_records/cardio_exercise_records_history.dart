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

class CardioExerciseRecordsHistory extends StatefulWidget {
  final ExerciseDto exercise;
  final Units units;

  const CardioExerciseRecordsHistory({
    super.key,
    required this.exercise,
    this.units = Units.metric,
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
    _load();
  }

  @override
  void didUpdateWidget(covariant CardioExerciseRecordsHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id) {
      _load();
    }
  }

  void _load() {
    context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
      exerciseId: widget.exercise.id,
      dateRange: (_dateRange.start, _dateRange.end),
      limit: 1000,
      offset: 0,
    );
  }

  void _onRangeSelected(DateTimeRange picked) {
    if (picked == _dateRange) return;
    if (picked.end.difference(picked.start).inDays > 365) {
      AppSnackBar.showError(
        context,
        'Please select a range of one year or less.',
      );
      return;
    }
    setState(() => _dateRange = picked);
    _load();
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

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final details = widget.exercise.details as CardioExerciseDetails;
    final now = DateTime.now();
    final oneYearAgo = now.subtract(const Duration(days: 365));
    final firstDate = DateTime(2025).isAfter(oneYearAgo)
        ? DateTime(2025)
        : oneYearAgo;
    final initialStart = _dateRange.start.isBefore(firstDate)
        ? firstDate
        : (_dateRange.start.isAfter(now) ? now : _dateRange.start);
    final initialEnd = _dateRange.end.isAfter(now)
        ? now
        : (_dateRange.end.isBefore(initialStart)
              ? initialStart
              : _dateRange.end);
    final dateRangeText =
        '${Formatters.formatDate(widget.units, _dateRange.start)} - '
        '${Formatters.formatDate(widget.units, _dateRange.end)}';

    return RecordHistorySection(
      title: 'Records History',
      showChart: _showChart,
      onShowChartChanged: (value) => setState(() => _showChart = value),
      filterBar: AppDateRangeFilterBar(
        selectedRange: DateTimeRange(start: initialStart, end: initialEnd),
        formattedRange: dateRangeText,
        firstDate: firstDate,
        lastDate: now,
        onRangeSelected: _onRangeSelected,
      ),
      child: BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
        buildWhen: (previous, current) =>
            previous.isLoadingCardioRecords != current.isLoadingCardioRecords ||
            previous.cardioRecordPagination != current.cardioRecordPagination ||
            previous.cardioRecords != current.cardioRecords ||
            previous.cardioRecordsError != current.cardioRecordsError ||
            previous.isMutating != current.isMutating,
        builder: (context, state) {
          final isLoading = state.isLoadingCardioRecords;
          final records =
              state.cardioRecordPagination.exerciseId == widget.exercise.id
              ? state.cardioRecords
              : const <CardioExerciseRecordDto>[];

          if (!isLoading &&
              state.cardioRecordsError != null &&
              records.isEmpty) {
            return ExerciseProgressErrorCard(
              message: state.cardioRecordsError!.description,
              onRetry: _load,
            );
          }

          if (!isLoading && records.isEmpty) {
            return const AppEmptyState(
              icon: Icons.history,
              title: 'No Records in Range',
              subtitle: 'Try expanding the date range or log a new record.',
            );
          }

          if (isLoading && records.isEmpty) {
            return AppSkeleton.listPlaceholder();
          }

          if (_showChart) {
            return AppSkeleton(
              enabled: isLoading,
              child: CardioExerciseRecordsChart(
                exercise: widget.exercise,
                records: records,
                units: widget.units,
                isLoading: state.isMutating,
                onEdit: (record) {
                  showAppModal(
                    context: context,
                    builder: (_) => EditCardioExerciseRecordModal(
                      exercise: widget.exercise,
                      record: record,
                      units: widget.units,
                    ),
                  );
                },
                onDelete: (record) => _confirmDelete(record.id),
              ),
            );
          }

          return AppSkeleton(
            enabled: isLoading,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: records.length,
              separatorBuilder: (_, _) => SizedBox(height: sizes.halfSpacing),
              itemBuilder: (context, index) {
                final record = records[index];
                return CardioExerciseRecordCard(
                  record: record,
                  unit: details.unit,
                  units: widget.units,
                  isMutating: state.isMutating,
                  onEdit: () {
                    showAppModal(
                      context: context,
                      builder: (_) => EditCardioExerciseRecordModal(
                        exercise: widget.exercise,
                        record: record,
                        units: widget.units,
                      ),
                    );
                  },
                  onDelete: () => _confirmDelete(record.id),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
