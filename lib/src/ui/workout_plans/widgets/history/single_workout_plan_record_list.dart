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

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/workout_plans/dtos/workout_plan_record_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/states/workout_plan_record_state.dart';

class SingleWorkoutPlanRecordList extends StatelessWidget {
  final Units units;
  final bool isLoading;
  final bool isMutating;
  final int? workoutPlanId;
  final int? workoutPlanVersion;
  final List<WorkoutPlanRecordDto> planRecords;
  final WorkoutPlanRecordPagination pagination;
  final ScrollController? scrollController;
  final VoidCallback? onLoadMore;
  final String? loadMoreError;
  final VoidCallback? onRetryLoadMore;
  final ValueChanged<WorkoutPlanRecordDto>? onDeleteRecord;
  final bool asSliver;

  const SingleWorkoutPlanRecordList({
    super.key,
    required this.units,
    required this.isLoading,
    this.isMutating = false,
    this.workoutPlanId,
    this.workoutPlanVersion,
    required this.planRecords,
    required this.pagination,
    this.scrollController,
    this.onLoadMore,
    this.loadMoreError,
    this.onRetryLoadMore,
    this.onDeleteRecord,
    this.asSliver = false,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final hasMore = planRecords.length < pagination.total;
    final showLoadingIndicator = isLoading && planRecords.isNotEmpty && hasMore;
    final showLoadMoreError =
        !isLoading &&
        planRecords.isNotEmpty &&
        loadMoreError != null &&
        onRetryLoadMore != null;
    final emptyState = AppEmptyState.list(
      message: 'No plan records found',
      illustration: const AppIllustration.compactEmptyState(
        assetPath: 'assets/svgs/empty_states/empty_history.svg',
      ),
    );

    Widget buildCard(WorkoutPlanRecordDto record) =>
        _SingleWorkoutPlanRecordCard(
          units: units,
          record: record,
          workoutPlanId: workoutPlanId,
          workoutPlanVersion: workoutPlanVersion,
          isMutating: isMutating,
          onDelete: onDeleteRecord != null
              ? () => onDeleteRecord!(record)
              : null,
        );

    Widget buildLoadMoreRetry() => Padding(
      padding: EdgeInsets.all(sizes.padding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            loadMoreError!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: sizes.fontSize),
          ),
          SizedBox(height: sizes.halfSpacing),
          AppTextButton(
            key: const ValueKey('workout-plan-history-load-more-retry'),
            isLoading: false,
            isDense: true,
            label: 'Retry',
            icon: Icons.refresh,
            onPressed: onRetryLoadMore,
          ),
        ],
      ),
    );

    if (asSliver) {
      final isInitialLoading = isLoading && planRecords.isEmpty;
      if (!isInitialLoading && planRecords.isEmpty) {
        return SliverToBoxAdapter(child: emptyState);
      }
      final hasFooter = showLoadingIndicator || showLoadMoreError;
      final itemCount = isInitialLoading
          ? 2
          : planRecords.length + (hasFooter ? 1 : 0);
      return AppSkeleton.sliver(
        enabled: isInitialLoading,
        sliver: SliverList.separated(
          itemCount: itemCount,
          separatorBuilder: (_, _) => SizedBox(height: sizes.margins),
          itemBuilder: (context, index) {
            if (isInitialLoading) {
              return buildCard(WorkoutPlanRecordDto.empty());
            }
            if (index == planRecords.length) {
              if (showLoadMoreError) {
                return buildLoadMoreRetry();
              }
              return AppSkeleton(
                enabled: true,
                child: buildCard(WorkoutPlanRecordDto.empty()),
              );
            }
            return buildCard(planRecords[index]);
          },
        ),
      );
    }

    return AppPaginatedList<WorkoutPlanRecordDto>(
      items: planRecords,
      isLoading: isLoading && planRecords.isEmpty,
      isLoadingMore: showLoadingIndicator,
      hasMore: hasMore && loadMoreError == null,
      onLoadMore: onLoadMore,
      controller: scrollController,
      padding: EdgeInsets.only(bottom: sizes.spacing * 4),
      separatorSpacing: sizes.margins,
      emptyState: emptyState,
      loadingPlaceholder: AppSkeleton(
        enabled: true,
        child: ListView.separated(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.only(bottom: sizes.spacing * 4),
          itemCount: 2,
          separatorBuilder: (_, _) => SizedBox(height: sizes.margins),
          itemBuilder: (_, _) => buildCard(WorkoutPlanRecordDto.empty()),
        ),
      ),
      itemBuilder: (context, record, index) {
        final card = buildCard(record);
        if (showLoadMoreError && index == planRecords.length - 1) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [card, buildLoadMoreRetry()],
          );
        }
        return card;
      },
    );
  }
}

class _SingleWorkoutPlanRecordCard extends StatelessWidget {
  static final DateFormat _localDateFormat = DateFormat.yMMMd().add_jm();

  final Units units;
  final WorkoutPlanRecordDto record;
  final int? workoutPlanId;
  final int? workoutPlanVersion;
  final bool isMutating;
  final VoidCallback? onDelete;

  const _SingleWorkoutPlanRecordCard({
    required this.units,
    required this.record,
    this.workoutPlanId,
    this.workoutPlanVersion,
    this.isMutating = false,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final status = ProgressStatusPresentation.fromStatus(
      record.status,
      theme.brightness,
    );

    return AppCard(
      fullWidth: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (record.workoutPlan != null) ...[
            Text(
              record.workoutPlan!.name,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: sizes.halfSpacing),
          ],
          Row(
            children: [
              Icon(status.icon, color: status.color),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: Text(
                  status.label,
                  style: TextStyle(
                    color: status.color,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text('Version ${record.workoutPlanVersion}'),
            ],
          ),
          SizedBox(height: sizes.spacing),
          Text(
            'Started: ${_localDateFormat.format(record.startedAt.toLocal())}',
          ),
          if (record.completedAt != null) ...[
            SizedBox(height: sizes.spacing / 3),
            Text(
              'Completed: ${_localDateFormat.format(record.completedAt!.toLocal())}',
            ),
          ],
          SizedBox(height: sizes.halfSpacing),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Last reached: Week ${record.currentWeek} • Day ${record.currentDay} • Workout ${record.currentWorkoutPosition}',
                ),
              ),
              if (onDelete != null) ...[
                SizedBox(width: sizes.halfSpacing),
                AppDeleteIconButton(
                  key: ValueKey('workout-plan-record-delete-${record.id}'),
                  size: AppIconButtonSize.small,
                  isLoading: isMutating,
                  onDelete: onDelete!,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
