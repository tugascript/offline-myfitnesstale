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

import '../../../../data/repositories/workouts/dtos/workout_set_exercise_target_dto.dart';
import '../../../../data/services/common.dart';
import '../../../../data/utils/dates.dart';
import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/converters.dart';
import '../../../core/utils/formatters.dart';
import '../../view_models/states/workout_state.dart';
import '../../view_models/workout_cubit.dart';

class WorkoutTargetHistoryModal extends StatefulWidget {
  final int workoutId;
  final int workoutSetExerciseId;
  final int primaryExerciseId;
  final String exerciseName;
  final Units units;

  const WorkoutTargetHistoryModal({
    super.key,
    required this.workoutId,
    required this.workoutSetExerciseId,
    required this.primaryExerciseId,
    required this.exerciseName,
    this.units = Units.metric,
  });

  @override
  State<WorkoutTargetHistoryModal> createState() =>
      _WorkoutTargetHistoryModalState();
}

class _WorkoutTargetHistoryModalState extends State<WorkoutTargetHistoryModal> {
  late final WorkoutCubit _workoutCubit;

  @override
  void initState() {
    super.initState();
    _workoutCubit = context.read<WorkoutCubit>();
    _loadPage(kDefaultOffset);
  }

  @override
  void dispose() {
    if (!_workoutCubit.isClosed) {
      _workoutCubit.clearTargetHistory();
    }
    super.dispose();
  }

  void _loadPage(int offset) {
    _workoutCubit.getWorkoutSetExerciseTargetHistory(
      workoutSetExerciseId: widget.workoutSetExerciseId,
      exerciseId: widget.primaryExerciseId,
      limit: kDefaultLimit,
      offset: offset,
    );
  }

  String _formatTargetValue(WorkoutSetExerciseTargetDto entry) {
    if (entry.isCleared) {
      return 'Cleared';
    }
    final unitLabel = widget.units == Units.imperial ? 'lb' : 'kg';
    final displayWeight = widget.units == Units.imperial
        ? Converters.gramsToLbs(entry.targetWeight!)
        : Converters.gramsToKg(entry.targetWeight!);
    final weightStr = Formatters.formatWeight(displayWeight);
    return '$weightStr $unitLabel × ${entry.targetReps!}';
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WorkoutSetExerciseTargetDto entry,
  ) async {
    final scopeLabel = entry.setNumber == null
        ? 'All sets'
        : 'Set ${entry.setNumber}';
    final content = entry.isCleared
        ? 'Delete $scopeLabel cleared entry? The previous target in history will become active again.'
        : 'Delete $scopeLabel target (${_formatTargetValue(entry)})? Earlier targets in history will remain intact.';
    await showAppConfirmationDialog(
      context: context,
      title: 'Delete Target',
      icon: Icons.delete,
      content: content,
      confirmLabel: 'Delete',
      isDestructive: true,
      onConfirm: () async {
        final success = await _workoutCubit.deleteWorkoutTarget(
          workoutId: widget.workoutId,
          targetId: entry.id,
        );
        if (!mounted) return;
        if (!success && context.mounted) {
          AppSnackBar.showError(
            context,
            _workoutCubit.state.error?.description ?? 'Failed to delete target',
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;

    return BlocBuilder<WorkoutCubit, WorkoutState>(
      builder: (context, state) {
        final bool canClose = !state.isSavingTargets;
        final bool matchesScope =
            state.targetHistorySetExerciseId == widget.workoutSetExerciseId;

        Widget buildContent() {
          if (!matchesScope || state.isLoadingTargetHistory) {
            return AppSkeleton(
              enabled: true,
              child: AppSkeleton.listPlaceholder(itemCount: 3),
            );
          }

          final historyError = state.targetHistoryError;
          if (historyError != null) {
            final retryOffset =
                state.targetHistoryQuery?.offset ?? kDefaultOffset;
            return AppErrorState(
              title: 'Failed to load target history',
              description: historyError.description,
              actionLabel: 'Retry',
              actionIcon: Icons.refresh,
              onAction: state.isSavingTargets
                  ? null
                  : () => _loadPage(retryOffset),
            );
          }

          final entries = state.targetHistory;
          if (entries.isEmpty) {
            return const AppEmptyState(
              title: 'No target history yet',
              subtitle: 'Saved target changes will appear here.',
              icon: Icons.track_changes,
              variant: AppEmptyStateVariant.inline,
            );
          }

          final query = state.targetHistoryQuery;
          final int limit = query?.limit ?? kDefaultLimit;
          final int offset = query?.offset ?? kDefaultOffset;
          final int total = query?.total ?? entries.length;
          final int currentPage = (offset ~/ limit) + 1;
          final int totalPages = (total / limit).ceil().clamp(1, 9999);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < entries.length; i++) ...[
                if (i > 0) AppDivider(color: colors.borderSubtle),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: sizes.halfSpacing),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: sizes.halfSpacing,
                              runSpacing: sizes.quarterSpacing,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                AppBadge(
                                  label: entries[i].setNumber == null
                                      ? 'All sets'
                                      : 'Set ${entries[i].setNumber}',
                                  color: colors.primaryEmphasis,
                                  isCompact: true,
                                ),
                                Text(
                                  _formatTargetValue(entries[i]),
                                  style: TextStyle(
                                    fontSize: sizes.fontSize,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: sizes.quarterSpacing),
                            Text(
                              Formatters.formatRelativeDateTime(
                                widget.units,
                                DateUtilities.getDateFromUnix(
                                  entries[i].effectiveFrom,
                                ),
                              ),
                              style: TextStyle(
                                fontSize: sizes.smallFontSize,
                                color: colors.textSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppDeleteIconButton(
                        tooltip: 'Delete target',
                        isLoading: state.isSavingTargets,
                        onDelete: () => _confirmDelete(context, entries[i]),
                      ),
                    ],
                  ),
                ),
              ],
              if (total > limit) ...[
                SizedBox(height: sizes.halfSpacing),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: sizes.halfSpacing,
                  runSpacing: sizes.quarterSpacing,
                  children: [
                    AppOutlinedButton(
                      label: 'Previous',
                      isDense: true,
                      onPressed: !state.isSavingTargets && offset > 0
                          ? () => _loadPage((offset - limit).clamp(0, total))
                          : null,
                    ),
                    Text(
                      'Page $currentPage of $totalPages',
                      style: TextStyle(
                        fontSize: sizes.smallFontSize,
                        color: colors.textSubtle,
                      ),
                    ),
                    AppOutlinedButton(
                      label: 'Next',
                      isDense: true,
                      onPressed:
                          !state.isSavingTargets && (query?.hasMore ?? false)
                          ? () => _loadPage(offset + limit)
                          : null,
                    ),
                  ],
                ),
              ],
            ],
          );
        }

        return PopScope(
          canPop: canClose,
          child: AppModal(
            title: '${widget.exerciseName} History',
            icon: Icons.history,
            canClose: canClose,
            child: buildContent(),
          ),
        );
      },
    );
  }
}
