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
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/utils/enums.dart';
import '../../../routing/routes.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../../home/view_models/profile_cubit.dart';
import '../../home/view_models/states/profile_state.dart';
import '../view_models/exercise_record_cubit.dart';
import '../view_models/states/exercise_record_state.dart';
import '../widgets/cardio_records/cardio_progress_history.dart';
import '../widgets/progress/exercise_progress_history.dart';
import '../widgets/progress/latest_exercise_progress_record.dart';

class ExerciseProgressScreen extends StatefulWidget {
  final ExerciseType initialType;

  const ExerciseProgressScreen({
    super.key,
    this.initialType = ExerciseType.strength,
  });

  @override
  State<ExerciseProgressScreen> createState() => _ExerciseProgressScreenState();
}

class _ExerciseProgressScreenState extends State<ExerciseProgressScreen> {
  final ScrollController _scrollController = ScrollController();
  DateTimeRange? _dateRange;
  late ExerciseType _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.initialType;
    final cubit = context.read<ExerciseRecordCubit>();
    final dateRange = _selectedType == ExerciseType.cardio
        ? cubit.state.cardioRecordPagination.dateRange
        : cubit.state.recordPagination.dateRange;
    final now = DateTime.now();
    _dateRange = dateRange != null
        ? DateTimeRange(start: dateRange.$1, end: dateRange.$2)
        : DateTimeRange(
            start: now.subtract(
              const Duration(days: HistoryDatePolicy.defaultRangeDays),
            ),
            end: now,
          );
    _scrollController.addListener(_onScroll);
    _loadActiveTab(offset: 0);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent <= 0) return;
    if (position.pixels < position.maxScrollExtent * 0.9) return;

    final cubit = context.read<ExerciseRecordCubit>();
    final state = cubit.state;
    if (_selectedType == ExerciseType.cardio) {
      final isGlobal =
          state.cardioRecordPagination.exerciseId == null &&
          (!state.hasRequestedCardioScope ||
              state.requestedCardioExerciseId == null);
      final hasMore =
          isGlobal &&
          state.cardioRecords.length < state.cardioRecordPagination.total;
      if (hasMore &&
          !state.isLoadingCardioRecords &&
          state.cardioRecordsError == null) {
        _loadGlobalCardio(offset: state.cardioRecords.length);
      }
      return;
    }

    final isGlobal =
        state.recordPagination.exerciseId == null &&
        (!state.hasRequestedRecordsScope ||
            state.requestedRecordsExerciseId == null);
    final hasMore =
        isGlobal && state.exerciseRecords.length < state.recordPagination.total;
    if (hasMore && !state.isLoadingRecords && state.recordsError == null) {
      _loadGlobalStrength(offset: state.exerciseRecords.length);
    }
  }

  Future<void> _loadActiveTab({required int offset}) {
    if (_selectedType == ExerciseType.cardio) {
      return _loadGlobalCardio(offset: offset);
    }
    return _loadGlobalStrength(offset: offset);
  }

  Future<void> _loadGlobalStrength({required int offset}) {
    final range = _dateRange;
    return context.read<ExerciseRecordCubit>().getExerciseRecords(
      dateRange: range != null ? (range.start, range.end) : null,
      limit: HistoryDatePolicy.globalPageSize,
      offset: offset,
    );
  }

  Future<void> _loadGlobalCardio({required int offset}) {
    final range = _dateRange;
    return context.read<ExerciseRecordCubit>().getCardioExerciseRecords(
      dateRange: range != null ? (range.start, range.end) : null,
      limit: HistoryDatePolicy.globalPageSize,
      offset: offset,
    );
  }

  Future<void> _onDateRangeChanged(DateTimeRange? picked) async {
    if (HistoryDatePolicy.isSameCalendarRange(picked, _dateRange)) return;
    setState(() => _dateRange = picked);
    await _loadActiveTab(offset: 0);
  }

  Future<void> _openExerciseRecords(int exerciseId) async {
    await context.push<void>(
      Routes.exerciseRecords.name.replaceFirst(':id', exerciseId.toString()),
    );
    if (!mounted) {
      return;
    }

    final cubit = context.read<ExerciseRecordCubit>();
    if (_selectedType == ExerciseType.cardio) {
      await _loadGlobalCardio(offset: 0);
      return;
    }
    await Future.wait([
      cubit.getLatestExerciseRecord(),
      _loadGlobalStrength(offset: 0),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppScaffold(
      title: 'Exercise Progress',
      scrollable: false,
      body: BlocBuilder<ProfileCubit, ProfileState>(
        buildWhen: (previous, current) =>
            previous.system?.units != current.system?.units,
        builder: (context, profileState) {
          final units = profileState.system?.units ?? Units.metric;

          return BlocListener<ExerciseRecordCubit, ExerciseRecordState>(
            listenWhen: (previous, current) =>
                (ModalRoute.of(context)?.isCurrent ?? true) &&
                current.error != null &&
                current.error != previous.error,
            listener: (context, state) {
              if (state.error != null) {
                AppSnackBar.showError(context, state.error!.description);
              }
            },
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.all(sizes.viewPadding),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ExerciseTypeToggle(
                              key: const ValueKey(
                                'exercise-progress-type-toggle',
                              ),
                              selectedType: _selectedType,
                              onChanged: (type) {
                                if (type == _selectedType) return;
                                setState(() => _selectedType = type);
                                _loadActiveTab(offset: 0);
                              },
                            ),
                            SizedBox(height: sizes.spacing),
                          ],
                        ),
                      ),
                      if (_selectedType == ExerciseType.strength) ...[
                        SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LatestExerciseProgressRecord(
                                units: units,
                                onOpenExerciseRecords: _openExerciseRecords,
                              ),
                              SizedBox(height: sizes.spacing),
                            ],
                          ),
                        ),
                        ExerciseProgressHistory(
                          units: units,
                          dateRange: _dateRange,
                          onDateRangeChanged: _onDateRangeChanged,
                          onOpenExerciseRecords: _openExerciseRecords,
                          onRetry: () => _loadGlobalStrength(offset: 0),
                          onLoadMore: () => _loadGlobalStrength(
                            offset: context
                                .read<ExerciseRecordCubit>()
                                .state
                                .exerciseRecords
                                .length,
                          ),
                        ),
                      ] else ...[
                        CardioProgressHistory(
                          dateRange: _dateRange,
                          units: units,
                          onDateRangeChanged: _onDateRangeChanged,
                          onOpenExerciseRecords: _openExerciseRecords,
                          onRetry: () => _loadGlobalCardio(offset: 0),
                          onLoadMore: () => _loadGlobalCardio(
                            offset: context
                                .read<ExerciseRecordCubit>()
                                .state
                                .cardioRecords
                                .length,
                          ),
                        ),
                      ],
                      SliverToBoxAdapter(
                        child: SizedBox(height: sizes.doubleSpacing),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
