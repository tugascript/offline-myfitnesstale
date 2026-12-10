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
import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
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
  final Units? units;

  const ActiveCardioGoalCard({super.key, this.units});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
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
          return AppEmptyState(
            emoji: '⚠️',
            title: 'Could not load active cardio goal',
            actions: [
              AppTextButton(
                key: const ValueKey('active-cardio-goal-retry'),
                isLoading: false,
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
          return EmptyActiveCardioGoalCard(isLoading: state.isMutating);
        }

        final displayGoal = goal ?? _skeletonCardioGoal;
        final details = displayGoal.exercise?.details;
        final cardioUnit = details is CardioExerciseDetails
            ? details.unit
            : null;

        return ActiveGoalCard(
          title: 'Latest Active Goal',
          isLoading: isSkeleton,
          trailing: !isSkeleton && goal != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppEditIconButton(
                      key: const ValueKey('active-cardio-goal-edit-btn'),
                      isLoading: state.isLoading,
                      onEdit: () {
                        showAppModal(
                          context: context,
                          builder: (_) =>
                              EditCardioGoalModal(existingGoal: goal),
                        );
                      },
                    ),
                    SizedBox(width: sizes.quarterSpacing),
                    AppDeleteIconButton(
                      key: const ValueKey('active-cardio-goal-delete-btn'),
                      isLoading: state.isLoading,
                      onDelete: () {
                        showAppConfirmationDialog(
                          context: context,
                          title: 'Delete Cardio Goal',
                          icon: Icons.delete,
                          content: 'Are you sure you want to delete this cardio goal?',
                          confirmLabel: 'Delete',
                          isDestructive: true,
                          onConfirm: () {
                            context
                                .read<ExerciseRecordCubit>()
                                .deleteCardioGoal(goal.id);
                          },
                        );
                      },
                    ),
                  ],
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (displayGoal.exercise != null) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.directions_run, size: sizes.subtitleIconSize),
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
                      prefix: 'Started: ',
                      fontWeight: FontWeight.w600,
                    ),
                    ProgressStatusBadge(status: displayGoal.status),
                  ],
                ),
              ),
              SizedBox(height: sizes.spacing),
              CardioMetricsLabel(
                mode: displayGoal.mode,
                quantity: displayGoal.targetQuantity,
                durationSecs: displayGoal.targetDurationSecs,
                unit: cardioUnit,
              ),
              SizedBox(height: sizes.spacing),
              AppElevatedButton(
                key: const ValueKey('active-cardio-goal-complete-btn'),
                isLoading: state.isLoading,
                fullWidth: true,
                label: 'Complete Goal',
                icon: Icons.check,
                isDense: true,
                onPressed: isSkeleton || goal == null
                    ? null
                    : () {
                        showAppConfirmationDialog(
                          context: context,
                          title: 'Complete Cardio Goal',
                          content: 'Mark this cardio goal as completed?',
                          confirmLabel: 'Complete',
                          onConfirm: () {
                            context
                                .read<ExerciseRecordCubit>()
                                .completeCardioGoal(goal.id);
                          },
                        );
                      },
              ),
            ],
          ),
        );
      },
    );
  }
}
