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

import '../../../data/repositories/workout_plans/dtos/workout_plan_dto.dart';
import '../../../data/utils/enums.dart';
import '../../core/design_system/design_system.dart';
import './workout_plan_card.dart';

const _skeletonWorkoutPlan = WorkoutPlanDto(
  id: 0,
  name: 'Loading Workout Plan...',
  currentVersion: 1,
  totalWeeks: 4,
  totalDays: 12,
  totalWorkouts: 12,
  difficulty: Difficulty.beginner,
  isFavorite: false,
  createdBy: CreatedBy.system,
);

void _noopTap() {}

class WorkoutPlansList extends StatelessWidget {
  final bool isLoading;
  final bool isLoadingMore;
  final List<WorkoutPlanDto> workoutPlans;
  final ScrollController? scrollController;

  const WorkoutPlansList({
    super.key,
    required this.isLoading,
    this.isLoadingMore = false,
    required this.workoutPlans,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    if (!isLoading && workoutPlans.isEmpty) {
      return AppEmptyState.list(message: 'No workout plans found');
    }

    final isInitialLoading = isLoading && workoutPlans.isEmpty;

    return AppSkeleton(
      enabled: isInitialLoading,
      child: ListView.builder(
        controller: scrollController,
        itemCount: isInitialLoading
            ? 3
            : workoutPlans.length + (isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (isInitialLoading) {
            return const WorkoutPlanCard(
              plan: _skeletonWorkoutPlan,
              onTap: _noopTap,
            );
          }

          if (index == workoutPlans.length) {
            return const AppSkeleton(
              enabled: true,
              child: WorkoutPlanCard(
                plan: _skeletonWorkoutPlan,
                onTap: _noopTap,
              ),
            );
          }

          final plan = workoutPlans[index];
          return WorkoutPlanCard(
            plan: plan,
            onTap: () => context.push('/workout-plans/${plan.id}'),
          );
        },
      ),
    );
  }
}
