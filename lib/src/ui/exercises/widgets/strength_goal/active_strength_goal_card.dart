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

import '../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../data/repositories/exercises/dtos/strength_goal_dto.dart';
import '../../../../data/utils/enums.dart';
import '../../../../data/utils/exercise_details.dart';
import '../../../../data/utils/json_data.dart';
import '../../../../routing/routes.dart';
import '../../../common/common.dart';
import '../../../core/design_system/design_system.dart';
import '../../../home/view_models/profile_cubit.dart';
import '../../view_models/exercise_record_cubit.dart';
import '../../view_models/states/exercise_record_state.dart';
import '../exercise_record_reps.dart';
import '../max_strength_label.dart';
import '../records/editors/create_exercise_record_modal.dart';
import '../relative_date_label.dart';
import 'edit_strength_goal_modal.dart';
import 'empty_active_strength_goal_card.dart';

final _skeletonStrengthGoal = StrengthGoalDto(
  id: 0,
  name: 'Loading Strength Goal...',
  targetReps: 8,
  targetWeight: 100000,
  targetMaxStrength: 126667,
  exerciseId: 0,
  status: ProgressStatus.inProgress,
  startDate: DateTime(2026, 1, 1),
  exercise: const ExerciseDto(
    id: 0,
    name: 'Loading Exercise Name...',
    description: '',
    details: StrengthExerciseDetails(
      muscleGroup: MuscleGroup.push,
      muscles: TargetMuscles(primary: {}, secondary: {}),
      weightProgress: ExerciseWeightProgress.positive,
    ),
    createdBy: CreatedBy.system,
  ),
);

class ActiveStrengthGoalCard extends StatelessWidget {
  final Units? units;

  const ActiveStrengthGoalCard({super.key, this.units});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;
    final effectiveUnits =
        units ??
        context.watch<ProfileCubit>().state.system?.units ??
        Units.metric;

    return BlocBuilder<ExerciseRecordCubit, ExerciseRecordState>(
      builder: (context, state) {
        final goal = state.activeStrengthGoal;
        final isGoalLoading = state.isActiveGoalLoading;
        final isSkeleton =
            isGoalLoading ||
            (!state.hasLoadedActiveGoal &&
                state.activeGoalError == null &&
                goal == null);

        if (!isGoalLoading && state.activeGoalError != null) {
          return AppEmptyState(
            emoji: '⚠️',
            title: 'Could not load active strength goal',
            actions: [
              AppTextButton(
                key: const ValueKey('active-strength-goal-retry'),
                isLoading: false,
                isDense: true,
                label: 'Retry',
                icon: Icons.refresh,
                onPressed: () {
                  context.read<ExerciseRecordCubit>().getActiveStrengthGoal(
                    exerciseId: state.strengthGoalPagination.exerciseId,
                  );
                },
              ),
            ],
          );
        }

        if (!isGoalLoading && state.hasLoadedActiveGoal && goal == null) {
          return EmptyActiveStrengthGoalCard(isLoading: state.isMutating);
        }

        final displayGoal = goal ?? _skeletonStrengthGoal;
        return ActiveGoalCard(
          title: 'Latest Active Goal',
          isLoading: isSkeleton,
          trailing: !isSkeleton && goal != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppEditIconButton(
                      isLoading: state.isLoading,
                      onEdit: () {
                        showAppModal(
                          context: context,
                          builder: (_) =>
                              EditStrengthGoalModal(existingGoal: goal),
                        );
                      },
                    ),
                    SizedBox(width: sizes.quarterSpacing),
                    AppDeleteIconButton(
                      key: const ValueKey('active-strength-goal-delete-btn'),
                      isLoading: state.isLoading,
                      onDelete: () {
                        showAppConfirmationDialog(
                          context: context,
                          title: 'Delete Strength Goal',
                          icon: Icons.delete,
                          content: 'Are you sure you want to delete this strength goal?',
                          confirmLabel: 'Delete',
                          isDestructive: true,
                          onConfirm: () {
                            context
                                .read<ExerciseRecordCubit>()
                                .deleteStrengthGoal(goal.id);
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
                    Icon(Icons.sports_gymnastics, size: sizes.subtitleIconSize),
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
              LayoutBuilder(
                builder: (context, constraints) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: constraints.maxWidth.isFinite
                          ? constraints.maxWidth
                          : 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      spacing: sizes.halfSpacing,
                      children: [
                        ExerciseRecordReps(
                          units: effectiveUnits,
                          reps: displayGoal.targetReps,
                          weight: displayGoal.targetWeight,
                        ),
                        MaxStrengthLabel(
                          units: effectiveUnits,
                          maxStrength: displayGoal.targetMaxStrength,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(height: sizes.spacing),
              Row(
                children: [
                  Expanded(
                    child: AppElevatedButton(
                      key: const ValueKey(
                        'active-strength-goal-records-add-btn',
                      ),
                      isLoading: state.isLoading,
                      fullWidth: true,
                      label: 'Add a Record',
                      icon: Icons.add,
                      isDense: true,
                      onPressed: isSkeleton || goal == null
                          ? null
                          : () {
                              showAppModal(
                                context: context,
                                builder: (_) => CreateExerciseRecordModal(
                                  units: effectiveUnits,
                                  exerciseId: displayGoal.exerciseId,
                                ),
                              );
                            },
                    ),
                  ),
                  SizedBox(width: sizes.spacing),
                  Expanded(
                    child: AppOutlinedButton(
                      key: const ValueKey('active-strength-goal-records-btn'),
                      isLoading: state.isLoading,
                      label: 'Records',
                      icon: Icons.history,
                      isDense: true,
                      filled: true,
                      color: theme.colorScheme.secondary,
                      onPressed: isSkeleton || goal == null
                          ? null
                          : () {
                              context.push(
                                Routes.exerciseRecords.name.replaceFirst(
                                  ':id',
                                  displayGoal.exerciseId.toString(),
                                ),
                              );
                            },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
