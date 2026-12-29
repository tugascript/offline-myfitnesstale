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

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workouts/dtos/workout_record_dto.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/converters.dart';
import '../../../../core/utils/formatters.dart';
import '../../../view_models/states/workout_record_state.dart';

class SingleWorkoutRecordList extends StatelessWidget {
  final Units units;
  final bool isLoading;
  final int? workoutId;
  final int? workoutVersion;
  final bool? isCardio;
  final List<WorkoutRecordDto> workoutRecords;
  final WorkoutRecordPagination pagination;
  final ScrollController? scrollController;
  final VoidCallback? onLoadMore;
  final bool asSliver;

  const SingleWorkoutRecordList({
    super.key,
    required this.units,
    required this.isLoading,
    this.workoutId,
    this.workoutVersion,
    this.isCardio,
    required this.workoutRecords,
    required this.pagination,
    this.scrollController,
    this.onLoadMore,
    this.asSliver = false,
  });

  @override
  Widget build(BuildContext context) {
    final emptyState = AppEmptyState.list(
      message: 'No workout records found',
      illustration: const AppIllustration.compactEmptyState(
        assetPath: 'assets/svgs/empty_states/empty_history.svg',
      ),
    );

    if (asSliver) {
      final isInitialLoading = isLoading && workoutRecords.isEmpty;
      final isLoadingMore = isLoading && workoutRecords.isNotEmpty;
      if (!isInitialLoading && workoutRecords.isEmpty) {
        return SliverToBoxAdapter(child: emptyState);
      }
      final itemCount = isInitialLoading
          ? 2
          : workoutRecords.length + (isLoadingMore ? 1 : 0);
      return AppSkeleton.sliver(
        enabled: isInitialLoading,
        sliver: SliverList.builder(
          itemCount: itemCount,
          itemBuilder: (context, index) {
            if (isInitialLoading || index >= workoutRecords.length) {
              final card = _SingleWorkoutRecordCard(
                units: units,
                workoutRecord: WorkoutRecordDto.empty(),
                workoutId: workoutId,
                workoutVersion: workoutVersion,
                isCardio: isCardio,
              );
              return isLoadingMore
                  ? AppSkeleton(enabled: true, child: card)
                  : card;
            }
            return _SingleWorkoutRecordCard(
              units: units,
              workoutRecord: workoutRecords[index],
              workoutId: workoutId,
              workoutVersion: workoutVersion,
              isCardio: isCardio,
            );
          },
        ),
      );
    }

    return AppPaginatedList<WorkoutRecordDto>(
      items: workoutRecords,
      isLoading: isLoading,
      isLoadingMore: isLoading && workoutRecords.isNotEmpty,
      hasMore: pagination.total > workoutRecords.length,
      onLoadMore: onLoadMore,
      controller: scrollController,
      padding: EdgeInsets.zero,
      separatorSpacing: 0,
      emptyState: emptyState,
      loadingPlaceholder: AppSkeleton(
        enabled: true,
        child: ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 2,
          itemBuilder: (context, index) => _SingleWorkoutRecordCard(
            units: units,
            workoutRecord: WorkoutRecordDto.empty(),
            workoutId: workoutId,
            workoutVersion: workoutVersion,
            isCardio: isCardio,
          ),
        ),
      ),
      itemBuilder: (context, record, index) => _SingleWorkoutRecordCard(
        units: units,
        workoutRecord: record,
        workoutId: workoutId,
        workoutVersion: workoutVersion,
        isCardio: isCardio,
      ),
    );
  }
}

class _SingleWorkoutRecordCard extends StatelessWidget {
  final Units units;

  final WorkoutRecordDto workoutRecord;
  final int? workoutId;
  final int? workoutVersion;
  final bool? isCardio;

  const _SingleWorkoutRecordCard({
    required this.units,
    required this.workoutRecord,
    required this.workoutId,
    required this.workoutVersion,
    this.isCardio,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final isCardioWorkout =
        isCardio ?? workoutRecord.workout?.isCardio ?? false;

    return AppCard.listItem(
      onTap: () {
        final targetWorkoutId = workoutId ?? workoutRecord.workoutId;
        context.push(
          '/workouts/$targetWorkoutId/history/${workoutRecord.version}/records/${workoutRecord.id}',
        );
      },
      children: [
        if (workoutRecord.workout != null) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isCardioWorkout ? Icons.directions_run : Icons.fitness_center,
                size: sizes.subtitleIconSize,
              ),
              Flexible(
                child: Text(
                  " ${workoutRecord.workout!.name}",
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.max,
          children: [
            Icon(Icons.calendar_today, size: sizes.iconSm),
            Flexible(
              child: Text(
                " ${Formatters.formatDateTimeRange(units, workoutRecord.startedAt, workoutRecord.completedAt)}",
                style: TextStyle(
                  fontSize: sizes.fontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: sizes.spacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.max,
          children: [
            if (isCardioWorkout) ...[
              Expanded(
                child: AppMetricTile(
                  leading: Icon(Icons.repeat, size: sizes.iconSm),
                  label: 'Total Rounds',
                  value: workoutRecord.totalSets.toString(),
                ),
              ),
              Expanded(
                child: workoutRecord.completedAt != null
                    ? AppMetricTile(
                        leading: Icon(Icons.schedule, size: sizes.iconSm),
                        label: 'Total Duration',
                        value: Formatters.formatDuration(
                          workoutRecord.completedAt!
                              .difference(workoutRecord.startedAt)
                              .inSeconds,
                        ),
                      )
                    : AppMetricTile(
                        leading: Icon(Icons.timer, size: sizes.iconSm),
                        label: 'Total Rest',
                        value: Formatters.formatDuration(
                          workoutRecord.totalRestSecs,
                        ),
                      ),
              ),
            ] else ...[
              Expanded(
                child: AppMetricTile(
                  leading: Icon(Icons.repeat, size: sizes.iconSm),
                  label: 'Total Sets',
                  value: workoutRecord.totalSets.toString(),
                ),
              ),
              Expanded(
                child: AppMetricTile(
                  leading: Icon(Icons.scale, size: sizes.iconSm),
                  label: 'Total Volume',
                  value:
                      (units == Units.metric
                              ? Converters.gramsToKg(workoutRecord.totalVolume)
                                    .round()
                              : Converters.gramsToLbs(workoutRecord.totalVolume)
                                    .round())
                          .toString(),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
