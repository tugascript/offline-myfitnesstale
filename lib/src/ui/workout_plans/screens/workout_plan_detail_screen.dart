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

import '../../../data/repositories/workout_plans/dtos/workout_plan_day_dto.dart';
import '../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../data/repositories/workout_plans/dtos/workout_plan_week_dto.dart';
import '../../../data/repositories/workout_plans/dtos/workout_plan_workout_dto.dart';
import '../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../data/utils/enums.dart';
import '../../../data/utils/json_data.dart';
import '../../common/common.dart';
import '../../core/design_system/design_system.dart';
import '../view_models/states/workout_plan_record_state.dart';
import '../view_models/states/workout_plan_state.dart';
import '../view_models/workout_plan_cubit.dart';
import '../view_models/workout_plan_record_cubit.dart';
import '../widgets/details/workout_plan_header.dart';
import '../widgets/details/workout_plan_schedule_card.dart';
import './workout_plan_history_screen.dart';

const _skeletonWorkout = WorkoutDto(
  id: 0,
  name: 'Loading Workout Name...',
  muscleGroups: {},
  muscles: TargetMuscles(primary: {}, secondary: {}),
  difficulty: Difficulty.beginner,
  version: 1,
  isFavorite: false,
  totalSets: 3,
  totalReps: 30,
  editorType: EditorType.advanced,
  createdBy: CreatedBy.system,
);

const _skeletonPlanWorkout = WorkoutPlanWorkoutDto(
  id: 0,
  planVersion: 1,
  position: 1,
  workoutId: 0,
  workout: _skeletonWorkout,
);

const _skeletonDays = [
  WorkoutPlanDayDto(
    id: 0,
    planVersion: 1,
    day: 1,
    totalWorkouts: 1,
    isRestDay: false,
    planWorkouts: [_skeletonPlanWorkout],
  ),
  WorkoutPlanDayDto(
    id: 0,
    planVersion: 1,
    day: 2,
    totalWorkouts: 1,
    isRestDay: false,
    planWorkouts: [_skeletonPlanWorkout],
  ),
  WorkoutPlanDayDto(
    id: 0,
    planVersion: 1,
    day: 3,
    totalWorkouts: 0,
    isRestDay: true,
    planWorkouts: [],
  ),
  WorkoutPlanDayDto(
    id: 0,
    planVersion: 1,
    day: 4,
    totalWorkouts: 1,
    isRestDay: false,
    planWorkouts: [_skeletonPlanWorkout],
  ),
  WorkoutPlanDayDto(
    id: 0,
    planVersion: 1,
    day: 5,
    totalWorkouts: 1,
    isRestDay: false,
    planWorkouts: [_skeletonPlanWorkout],
  ),
  WorkoutPlanDayDto(
    id: 0,
    planVersion: 1,
    day: 6,
    totalWorkouts: 0,
    isRestDay: true,
    planWorkouts: [],
  ),
  WorkoutPlanDayDto(
    id: 0,
    planVersion: 1,
    day: 7,
    totalWorkouts: 0,
    isRestDay: true,
    planWorkouts: [],
  ),
];

const _skeletonWorkoutPlan = WorkoutPlanDto(
  id: 0,
  name: 'Loading Workout Plan...',
  description: 'Loading workout plan description placeholder...',
  currentVersion: 1,
  totalWeeks: 2,
  totalDays: 14,
  totalWorkouts: 8,
  difficulty: Difficulty.beginner,
  isFavorite: false,
  createdBy: CreatedBy.system,
  weeks: [
    WorkoutPlanWeekDto(
      id: 0,
      planVersion: 1,
      startWeek: 1,
      endWeek: 1,
      totalDays: 7,
      totalWorkouts: 4,
      scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
      days: _skeletonDays,
    ),
    WorkoutPlanWeekDto(
      id: 0,
      planVersion: 1,
      startWeek: 2,
      endWeek: 2,
      totalDays: 7,
      totalWorkouts: 4,
      scheduleMode: WorkoutPlanWeekScheduleMode.automatic,
      days: _skeletonDays,
    ),
  ],
);

class WorkoutPlanDetailScreen extends StatefulWidget {
  static const String name = 'workout-plan-detail';

  final int workoutPlanId;

  const WorkoutPlanDetailScreen({super.key, required this.workoutPlanId});

  @override
  State<WorkoutPlanDetailScreen> createState() =>
      _WorkoutPlanDetailScreenState();
}

class _WorkoutPlanDetailScreenState extends State<WorkoutPlanDetailScreen> {
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    context.read<WorkoutPlanCubit>().getWorkoutPlan(widget.workoutPlanId);
    final recordCubit = context.read<WorkoutPlanRecordCubit>();
    if (!recordCubit.state.isLoading &&
        recordCubit.state.currentPlanRecord.workoutPlan == null) {
      recordCubit.getLatestActivePlanRecord();
    }
  }

  @override
  void didUpdateWidget(covariant WorkoutPlanDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.workoutPlanId != oldWidget.workoutPlanId) {
      _isDeleting = false;
      context.read<WorkoutPlanCubit>().getWorkoutPlan(widget.workoutPlanId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final colors = context.appColors;
    final route = ModalRoute.of(context);

    return BlocConsumer<WorkoutPlanCubit, WorkoutPlanState>(
      listenWhen: (previous, current) =>
          (route?.isCurrent ?? true) &&
          (previous.selectedWorkoutPlan != current.selectedWorkoutPlan ||
              previous.isDetailLoading != current.isDetailLoading ||
              (previous.error != current.error && current.error != null)),
      buildWhen: (previous, current) {
        if (!(route?.isCurrent ?? true) &&
            current.selectedWorkoutPlan?.id != widget.workoutPlanId) {
          return false;
        }
        return previous.selectedWorkoutPlan != current.selectedWorkoutPlan ||
            previous.isDetailLoading != current.isDetailLoading ||
            previous.error != current.error;
      },
      builder: (context, state) {
        final isSkeletonLoading =
            state.isDetailLoading &&
            (state.selectedWorkoutPlan == null ||
                state.selectedWorkoutPlan!.id != widget.workoutPlanId);

        if (!isSkeletonLoading &&
            (state.selectedWorkoutPlan == null ||
                state.selectedWorkoutPlan!.id != widget.workoutPlanId)) {
          return AppEntityErrorScreen(
            entityName: 'Workout Plan',
            errorDescription:
                state.error?.description ?? 'Workout plan not found',
          );
        }

        final plan = isSkeletonLoading
            ? _skeletonWorkoutPlan
            : state.selectedWorkoutPlan!;

        Future<void> showDuplicateDialog() async {
          if (isSkeletonLoading) return;
          final workoutPlanCubit = context.read<WorkoutPlanCubit>();
          final duplicated = await showDuplicateEntityModal<WorkoutPlanDto>(
            context: context,
            title: 'Duplicate Workout Plan',
            originalName: plan.name,
            onDuplicate: (customName) => workoutPlanCubit.duplicateWorkoutPlan(
              plan.id,
              name: customName,
            ),
          );
          if (duplicated == null || !context.mounted) return;
          AppSnackBar.showSuccess(context, 'Duplicated "${duplicated.name}"');
          context.pushReplacement('/workout-plans/${duplicated.id}');
        }

        return AppScaffold(
          title: isSkeletonLoading ? 'Workout Plan details' : plan.name,
          homeEnabled: !isSkeletonLoading && !_isDeleting,
          isEntity: !isSkeletonLoading,
          scrollable: true,
          body: AppSkeleton(
            enabled: isSkeletonLoading,
            child: Padding(
              padding: EdgeInsets.all(sizes.viewPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Plan Header
                  WorkoutPlanHeader(
                    actionButtonPress: () {
                      final cubit = context.read<WorkoutPlanCubit>();
                      if (cubit.state.isDetailLoading) return;
                      cubit.updateWorkoutPlanFavorite(
                        plan.id,
                        !plan.isFavorite,
                      );
                    },
                    plan: plan,
                  ),
                  SizedBox(height: sizes.betweenSpacing),
                  // Weekly Breakdown
                  Text(
                    'Weekly Breakdown',
                    style: TextStyle(
                      fontSize: sizes.titleFontSize,
                      fontWeight: FontWeight.bold,
                      color: colors.textMuted,
                    ),
                  ),
                  SizedBox(height: sizes.spacing),
                  if (plan.weeks != null && plan.weeks!.isNotEmpty)
                    WorkoutPlanScheduleCard(weeks: plan.weeks!),
                  SizedBox(height: sizes.spacing),
                  BlocBuilder<WorkoutPlanRecordCubit, WorkoutPlanRecordState>(
                    buildWhen: (previous, current) =>
                        previous.isLoading != current.isLoading ||
                        previous.currentPlanRecord.isActiveInProgressPlan(
                              plan.id,
                            ) !=
                            current.currentPlanRecord.isActiveInProgressPlan(
                              plan.id,
                            ),
                    builder: (context, recordState) {
                      final isActive = recordState.currentPlanRecord
                          .isActiveInProgressPlan(plan.id);
                      return AppActionButtons(
                        isLoading:
                            state.isDetailLoading || recordState.isLoading,
                        showMutationButtons: plan.createdBy == CreatedBy.user,
                        onStart: () =>
                            context.push('/workout-plans/${plan.id}/active'),
                        startLabel: isActive ? 'Continue' : 'Start',
                        onEdit: () =>
                            context.push('/workout-plans/${plan.id}/edit'),
                        onDelete: () {
                          final workoutPlanCubit = this.context
                              .read<WorkoutPlanCubit>();
                          final workoutPlanRecordCubit = this.context
                              .read<WorkoutPlanRecordCubit>();
                          showAppConfirmationDialog(
                            context: this.context,
                            title: 'Delete Workout Plan',
                            icon: Icons.delete,
                            isDestructive: true,
                            content: 'Are you sure you want to delete this workout plan? This action cannot be undone.',
                            onConfirm: () async {
                              if (mounted) {
                                setState(() => _isDeleting = true);
                              } else {
                                _isDeleting = true;
                              }
                              final deleted = await workoutPlanCubit
                                  .deleteWorkoutPlan(plan.id);
                              if (!deleted) {
                                if (mounted) {
                                  setState(() => _isDeleting = false);
                                } else {
                                  _isDeleting = false;
                                }
                                return;
                              }
                              await workoutPlanRecordCubit
                                  .handleDeletedWorkoutPlan(plan.id);
                              if (mounted) {
                                Navigator.of(this.context).pop();
                              }
                            },
                          );
                        },
                        onHistory: () => context.push(
                          WorkoutPlanHistoryScreen.location(plan.id),
                        ),
                        onDuplicate: showDuplicateDialog,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
      listener: (context, state) {
        if (state.isDetailLoading) {
          return;
        }

        if (state.error != null) {
          AppSnackBar.showError(context, state.error!.description);
          return;
        }

        if (_isDeleting) {
          return;
        }

        if (state.selectedWorkoutPlan == null ||
            state.selectedWorkoutPlan!.id != widget.workoutPlanId) {
          context.read<WorkoutPlanCubit>().getWorkoutPlan(widget.workoutPlanId);
        }
      },
    );
  }
}
