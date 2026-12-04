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
import 'package:skeletonizer/skeletonizer.dart';

import '../../../../data/repositories/exercises/dtos/cardio_goal_dto.dart';
import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../core/sizes/data_display_sizes.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/layout/app_elevated_button.dart';
import '../../../core/widgets/layout/app_text_button.dart';
import '../../../core/widgets/layout/delete_icon_button.dart';
import '../../../core/widgets/layout/edit_icon_button.dart';
import '../../../core/widgets/layout/empty_card.dart';
import '../../../core/widgets/progress_status_badge.dart';
import '../../../home/view_models/profile_cubit.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../cardio_metrics_label.dart';
import '../relative_date_label.dart';
import 'edit_cardio_goal_modal.dart';
import 'empty_active_cardio_goal_card.dart';

final _skeletonCardioGoal = CardioGoalDto(
  id: 0,
  name: 'Loading Cardio Goal...',
  mode: CardioBaseMode.units,
  targetQuantity: 5000,
  targetDurationSecs: 1500,
  exerciseId: 0,
  status: ProgressStatus.inProgress,
  startDate: DateTime(2026, 1, 1),
  exercise: const ExerciseDto(
    id: 0,
    name: 'Loading Exercise Name...',
    description: '',
    details: CardioExerciseDetails(
      defaultMode: CardioBaseMode.units,
      unitType: CardioUnitType.distance,
      unit: 'm',
    ),
    createdBy: CreatedBy.system,
  ),
);

class ActiveCardioGoalCard extends StatelessWidget {
  final ThemeData theme;
  final DataDisplaySizesList sizes;
  final Units? units;

  const ActiveCardioGoalCard({
    super.key,
    required this.theme,
    required this.sizes,
    this.units,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveUnits =
        units ??
        context.watch<ProfileCubit>().state.system?.units ??
        Units.metric;

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      builder: (context, state) {
        final goal = state.activeCardioGoal;
        final isGoalLoading = state.isActiveCardioGoalLoading;
        final isSkeleton =
            isGoalLoading ||
            (!state.hasLoadedActiveCardioGoal &&
                state.activeCardioGoalError == null &&
                goal == null);

        if (!isGoalLoading && state.activeCardioGoalError != null) {
          return EmptyCard(
            sizes: sizes,
            emoji: '⚠️',
            emptyText: 'Could not load active cardio goal',
            actions: [
              AppTextButton(
                key: const ValueKey('active-cardio-goal-retry'),
                isLoading: false,
                sizes: sizes,
                isDense: true,
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: () {
                  context.read<ExerciseRecordCubit>().getActiveCardioGoal(
                    exerciseId: state.cardioGoalPagination.exerciseId,
                  );
                },
              ),
            ],
          );
        }

        if (!isGoalLoading && state.hasLoadedActiveCardioGoal && goal == null) {
          return EmptyActiveCardioGoalCard(
            theme: theme,
            sizes: sizes,
            isLoading: state.isMutating,
          );
        }

        final displayGoal = goal ?? _skeletonCardioGoal;
        final details = displayGoal.exercise?.details;
        final cardioUnit = details is CardioExerciseDetails
            ? details.unit
            : null;

        return Card(
          margin: EdgeInsets.zero,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: sizes.padding,
                vertical: sizes.padding * 2,
              ),
              child: Skeletonizer(
                enabled: isSkeleton,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Latest Active Goal',
                            style: TextStyle(
                              fontSize: sizes.titleFontSize,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!isSkeleton && goal != null) ...[
                          EditIconButton(
                            key: const ValueKey('active-cardio-goal-edit-btn'),
                            sizes: sizes,
                            isLoading: state.isLoading,
                            onEdit: () {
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
                          SizedBox(width: sizes.quarterSpacing),
                          DeleteIconButton(
                            key: const ValueKey(
                              'active-cardio-goal-delete-btn',
                            ),
                            sizes: sizes,
                            isLoading: state.isLoading,
                            onDelete: () {
                              showDialog(
                                context: context,
                                builder: (ctx) => ConfirmationDialog(
                                  title: 'Delete Cardio Goal',
                                  content: 'Are you sure you want to delete this cardio goal?',
                                  confirmLabel: 'Delete',
                                  isDestructive: true,
                                  onConfirm: () {
                                    context
                                        .read<ExerciseRecordCubit>()
                                        .deleteCardioGoal(goal.id);
                                  },
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                    if (displayGoal.exercise != null) ...[
                      SizedBox(height: sizes.halfSpacing),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.directions_run,
                            size: sizes.iconSubtitleFontSize,
                          ),
                          Flexible(
                            child: Text(
                              ' ${displayGoal.exercise!.name}',
                              style: TextStyle(
                                fontSize: sizes.subtitleFontSize,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (displayGoal.name != null &&
                        displayGoal.name!.trim().isNotEmpty) ...[
                      SizedBox(height: sizes.halfSpacing),
                      Text(
                        displayGoal.name!,
                        style: TextStyle(
                          fontSize: displayGoal.exercise != null
                              ? sizes.fontSize
                              : sizes.subtitleFontSize,
                          fontWeight: displayGoal.exercise != null
                              ? FontWeight.w600
                              : FontWeight.bold,
                        ),
                      ),
                    ],
                    SizedBox(height: sizes.spacing),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: sizes.spacing,
                        runSpacing: sizes.halfSpacing,
                        children: [
                          RelativeDateLabel(
                            units: effectiveUnits,
                            date: displayGoal.startDate,
                            fontSize: sizes.fontSize,
                            prefix: 'Started: ',
                            fontWeight: FontWeight.w600,
                          ),
                          ProgressStatusBadge(
                            status: displayGoal.status,
                            sizes: sizes,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: sizes.spacing),
                    CardioMetricsLabel(
                      mode: displayGoal.mode,
                      quantity: displayGoal.targetQuantity,
                      durationSecs: displayGoal.targetDurationSecs,
                      unit: cardioUnit,
                      sizes: sizes,
                    ),
                    SizedBox(height: sizes.spacing),
                    SizedBox(
                      width: double.infinity,
                      child: AppElevatedButton(
                        key: const ValueKey('active-cardio-goal-complete-btn'),
                        isLoading: state.isLoading,
                        sizes: sizes,
                        label: 'Complete Goal',
                        icon: Icons.check,
                        isDense: true,
                        onPressed: isSkeleton || goal == null
                            ? null
                            : () {
                                showDialog(
                                  context: context,
                                  builder: (ctx) => ConfirmationDialog(
                                    title: 'Complete Cardio Goal',
                                    content:
                                        'Mark this cardio goal as completed?',
                                    confirmLabel: 'Complete',
                                    onConfirm: () {
                                      context
                                          .read<ExerciseRecordCubit>()
                                          .completeCardioGoal(goal.id);
                                    },
                                  ),
                                );
                              },
                        theme: theme,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
