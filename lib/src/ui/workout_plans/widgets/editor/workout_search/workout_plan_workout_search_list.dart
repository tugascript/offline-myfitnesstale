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

import 'package:material_ui/material_ui.dart';

import '../../../../../data/repositories/workouts/dtos/workout_dto.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';

class WorkoutPlanWorkoutSearchList extends StatelessWidget {
  final bool isLoading;
  final List<WorkoutDto> workouts;
  final void Function(WorkoutDto workout) onWorkoutSelected;

  const WorkoutPlanWorkoutSearchList({
    super.key,
    required this.isLoading,
    required this.workouts,
    required this.onWorkoutSelected,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppPaginatedList<WorkoutDto>(
      items: workouts,
      isLoading: isLoading,
      padding: EdgeInsets.zero,
      separatorSpacing: sizes.halfSpacing,
      loadingPlaceholder: AppSkeleton.listPlaceholder(
        itemCount: 3,
        padding: EdgeInsets.zero,
      ),
      emptyState: AppEmptyState.list(entityName: 'workouts'),
      itemBuilder: (context, workout, index) {
        return ModalSearchCard(
          name: workout.name,
          isFavorite: workout.isFavorite,
          onTap: () => onWorkoutSelected(workout),
        );
      },
    );
  }
}
