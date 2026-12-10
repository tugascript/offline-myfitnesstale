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

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../progress/exercise_progress_error_card.dart';
import './exercise_records_chart.dart';
import './exercise_records_list.dart';

class ExerciseRecordsHistory extends StatefulWidget {
  final Units units;
  final ExerciseDto exercise;

  const ExerciseRecordsHistory({
    super.key,
    required this.units,
    required this.exercise,
  });

  @override
  State<ExerciseRecordsHistory> createState() => _ExerciseRecordsHistoryState();
}

class _ExerciseRecordsHistoryState extends State<ExerciseRecordsHistory> {
  bool _showChart = true;
  late DateTimeRange _dateRange;

  @override
  void initState() {
    super.initState();

    final cubit = context.read<ExerciseRecordCubit>();
    final dateRange = cubit.state.recordPagination.dateRange;
    final now = DateTime.now();
    _dateRange = DateTimeRange(
      start: dateRange?.$1 ?? now.subtract(const Duration(days: 90)),
      end: dateRange?.$2 ?? now,
    );
    cubit.getExerciseRecords(
      dateRange: (_dateRange.start, _dateRange.end),
      exerciseId: widget.exercise.id,
      limit: 1000,
      offset: 0,
    );
  }

  @override
  void didUpdateWidget(covariant ExerciseRecordsHistory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id) {
      context.read<ExerciseRecordCubit>().getExerciseRecords(
        dateRange: (_dateRange.start, _dateRange.end),
        exerciseId: widget.exercise.id,
        limit: 1000,
        offset: 0,
      );
    }
  }

  Future<void> _onRangeSelected(DateTimeRange picked) async {
    if (picked == _dateRange) {
      return;
    }

    final difference = picked.end.difference(picked.start).inDays;
    if (difference > 365) {
      if (mounted) {
        AppSnackBar.showError(
          context,
          'Please select a range of one year or less.',
        );
      }
      return;
    }

    setState(() {
      _dateRange = picked;
    });
    if (mounted) {
      await context.read<ExerciseRecordCubit>().getExerciseRecords(
        exerciseId: widget.exercise.id,
        dateRange: (_dateRange.start, _dateRange.end),
        limit: 1000,
        offset: 0,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final breakPoint = AppBreakPoint.fromContext(context);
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
        "${Formatters.formatDate(widget.units, _dateRange.start)} - ${Formatters.formatDate(widget.units, _dateRange.end)}";

    return RecordHistorySection(
      title: 'Records History',
      wrapInCard: false,
      showChart: _showChart,
      onShowChartChanged: (value) {
        setState(() {
          _showChart = value;
        });
      },
      filterBar: AppDateRangeFilterBar(
        selectedRange: DateTimeRange(start: initialStart, end: initialEnd),
        formattedRange: dateRangeText,
        firstDate: firstDate,
        lastDate: now,
        onRangeSelected: _onRangeSelected,
      ),
      child: BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
        builder: (context, state) {
          final isLoading = state.isRecordsLoading;
          final records =
              state.recordPagination.exerciseId == widget.exercise.id
              ? state.exerciseRecords
              : const <ExerciseRecordDto>[];

          if (!isLoading && state.recordsError != null) {
            return ExerciseProgressErrorCard(
              message: state.recordsError!.description,
              onRetry: () {
                context.read<ExerciseRecordCubit>().getExerciseRecords(
                  dateRange: (_dateRange.start, _dateRange.end),
                  exerciseId: widget.exercise.id,
                  limit: 1000,
                  offset: 0,
                );
              },
            );
          }

          if (!isLoading && records.isEmpty) {
            return AppEmptyState.list(
              height: breakPoint.height / 3,
              message: 'Empty history',
              icon: _showChart ? Icons.auto_graph : Icons.history,
            );
          }

          return SizedBox(
            height: breakPoint.height / 2.375,
            width: double.infinity,
            child: !_showChart
                ? ExerciseRecordsList(
                    units: widget.units,
                    exercise: widget.exercise,
                    records: records,
                    isLoading: isLoading,
                    isMutating: state.isLoading,
                  )
                : AppCard(
                    padding: EdgeInsets.symmetric(
                      horizontal: sizes.padding,
                      vertical: sizes.doublePadding,
                    ),
                    child: ExerciseRecordsChart(
                      exercise: widget.exercise,
                      records: records,
                      units: widget.units,
                      isLoading: isLoading,
                    ),
                  ),
          );
        },
      ),
    );
  }
}
