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

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';

class SetExerciseSearchList extends StatelessWidget {
  final bool isLoading;
  final List<ExerciseDto> exercises;
  final Set<int> selectedIds;
  final ValueChanged<ExerciseDto> onExerciseSelected;

  const SetExerciseSearchList({
    super.key,
    required this.isLoading,
    required this.exercises,
    this.selectedIds = const {},
    required this.onExerciseSelected,
  });

  @override
  Widget build(BuildContext context) {
    return AppPaginatedList<ExerciseDto>(
      items: exercises,
      isLoading: isLoading,
      padding: EdgeInsets.zero,
      separatorSpacing: 0,
      emptyState: AppEmptyState.list(entityName: 'exercises'),
      itemBuilder: (context, exercise, index) {
        return ModalSearchCard(
          name: exercise.name,
          isFavorite: exercise.isFavorite,
          isSelected: selectedIds.contains(exercise.id),
          onTap: () => onExerciseSelected(exercise),
        );
      },
    );
  }
}
