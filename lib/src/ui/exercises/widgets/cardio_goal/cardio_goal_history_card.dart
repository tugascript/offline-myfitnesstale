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

import '../../../../data/repositories/exercises/dtos/cardio_goal_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/layout/app_icon_button.dart';
import '../../../core/widgets/layout/delete_icon_button.dart';
import '../../../core/widgets/layout/edit_icon_button.dart';
import '../../../core/widgets/layout/list_card.dart';
import '../../../core/widgets/progress_status_badge.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../cardio_metrics_label.dart';
import '../relative_date_label.dart';
import 'edit_cardio_goal_modal.dart';

class CardioGoalHistoryCard extends StatelessWidget {
  final ThemeData theme;
  final DataDisplaySizesList sizes;
  final Units units;
  final CardioGoalDto goal;
  final bool isSkeleton;
  final bool isMutating;

  const CardioGoalHistoryCard({
    super.key,
    required this.theme,
    required this.sizes,
    required this.units,
    required this.goal,
    this.isSkeleton = false,
    this.isMutating = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasExercise = goal.exercise != null;
    final hasName = goal.name != null && goal.name!.trim().isNotEmpty;
    final displayDate = goal.completedAt ?? goal.startDate;
    final disableActions = isSkeleton || isMutating;
    final details = goal.exercise?.details;
    final cardioUnit = details is CardioExerciseDetails ? details.unit : null;

    return ListCard(
      key: isSkeleton ? null : ValueKey('cardio-goal-history-${goal.id}'),
      margin: sizes.margins / 2,
      padding: sizes.padding,
      children: [
        if (hasExercise || hasName) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      hasExercise
                          ? Icons.directions_run
                          : Icons.emoji_events_outlined,
                      size: hasExercise
                          ? sizes.subtitleFontSize * 1.2
                          : sizes.iconSubtitleFontSize,
                    ),
                    Flexible(
                      child: Text(
                        hasExercise
                            ? ' ${goal.exercise!.name}'
                            : ' ${goal.name!}',
                        style: TextStyle(
                          fontSize: sizes.subtitleFontSize,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              ProgressStatusBadge(status: goal.status, sizes: sizes),
            ],
          ),
          if (hasExercise && hasName) ...[
            SizedBox(height: sizes.halfSpacing),
            Text(
              goal.name!,
              style: TextStyle(
                fontSize: sizes.fontSize,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
          SizedBox(height: sizes.spacing),
        ],
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: sizes.spacing,
            runSpacing: sizes.halfSpacing,
            children: [
              RelativeDateLabel(
                units: units,
                date: displayDate,
                fontSize: sizes.fontSize,
              ),
              if (!hasExercise && !hasName)
                ProgressStatusBadge(status: goal.status, sizes: sizes),
              CardioMetricsLabel(
                mode: goal.mode,
                quantity: goal.targetQuantity,
                durationSecs: goal.targetDurationSecs,
                unit: cardioUnit,
                sizes: sizes,
              ),
            ],
          ),
        ),
        SizedBox(height: sizes.spacing),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            if (goal.status == ProgressStatus.inProgress)
              AppIconButton(
                key: isSkeleton
                    ? null
                    : ValueKey('cardio-goal-history-complete-${goal.id}'),
                sizes: sizes,
                small: true,
                isLoading: disableActions,
                color: theme.colorScheme.primary,
                icon: Icons.check,
                tooltip: 'Complete Goal',
                onPressed: disableActions
                    ? null
                    : () {
                        showDialog(
                          context: context,
                          builder: (ctx) => ConfirmationDialog(
                            title: 'Complete Cardio Goal',
                            content: 'Mark this cardio goal as completed?',
                            confirmLabel: 'Complete',
                            onConfirm: () {
                              context
                                  .read<ExerciseRecordCubit>()
                                  .completeCardioGoal(goal.id);
                            },
                          ),
                        );
                      },
              ),
            EditIconButton(
              key: isSkeleton
                  ? null
                  : ValueKey('cardio-goal-history-edit-${goal.id}'),
              sizes: sizes,
              small: true,
              isLoading: disableActions,
              onEdit: () {
                if (disableActions) return;
                showDialog(
                  context: context,
                  builder: (ctx) => EditCardioGoalModal(
                    theme: theme,
                    sizes: sizes,
                    existingGoal: goal,
                  ),
                );
              },
            ),
            DeleteIconButton(
              key: isSkeleton
                  ? null
                  : ValueKey('cardio-goal-history-delete-${goal.id}'),
              sizes: sizes,
              small: true,
              isLoading: disableActions,
              onDelete: () {
                if (disableActions) return;
                showDialog(
                  context: context,
                  builder: (ctx) => ConfirmationDialog(
                    title: 'Delete Past Goal',
                    content: 'Are you sure you want to delete this historical cardio goal?',
                    confirmLabel: 'Delete',
                    isDestructive: true,
                    onConfirm: () {
                      context.read<ExerciseRecordCubit>().deleteCardioGoal(
                        goal.id,
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}
