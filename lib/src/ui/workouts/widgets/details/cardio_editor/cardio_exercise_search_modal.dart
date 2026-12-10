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

import '../../../../../data/repositories/exercises/dtos/exercise_dto.dart';
import '../../../../../data/utils/display_names.dart';
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../../exercises/view_models/states/exercise_state.dart';
import '../editors/set_exercise_search_list.dart';

class CardioExerciseSearchModal extends StatefulWidget {
  final bool isLoading;
  final ValueChanged<ExerciseDto> onExerciseSelected;

  const CardioExerciseSearchModal({
    super.key,
    required this.isLoading,
    required this.onExerciseSelected,
  });

  @override
  State<CardioExerciseSearchModal> createState() =>
      _CardioExerciseSearchModalState();
}

class _CardioExerciseSearchModalState extends State<CardioExerciseSearchModal> {
  CardioBaseMode? _baseMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _search(name: '', isFavorite: false);
    });
  }

  void _search({required String name, required bool isFavorite}) {
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.cardio,
      name: name,
      isFavorite: isFavorite,
      cardioBaseMode: _baseMode,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExerciseCubit, ExerciseState>(
      listenWhen: (previous, current) =>
          previous.isLoading && !current.isLoading,
      listener: (context, state) {
        if (state.isLoading) {
          return;
        }
        if (state.error != null) {
          AppSnackBar.showError(
            context,
            state.error?.description ?? 'Something went wrong',
          );
        }
      },
      builder: (context, state) {
        final isBusy = state.isLoading || widget.isLoading;
        final cardioExercises = state.exerciseSelection
            .where((exercise) => exercise.type == ExerciseType.cardio)
            .toList();

        return EntitySearchModal(
          title: 'Select Cardio Exercise',
          icon: Icons.directions_run,
          searchForm: ModalSearchForm(
            isLoading: isBusy,
            initialName: '',
            initialMuscleGroup: null,
            initialIsFavorite: false,
            showMuscleGroup: false,
            hintText: 'Search Cardio Exercises...',
            extraFilter: AppDropdown<CardioBaseMode>(
              isLoading: isBusy,
              value: _baseMode,
              emptyLabel: 'All Modes',
              items: CardioBaseMode.values,
              labelBuilder: EnumDisplayNames.getCardioBaseModeDisplayName,
              onChanged: (value) {
                setState(() => _baseMode = value);
              },
            ),
            onSubmit: ({required name, muscleGroup, required isFavorite}) {
              _search(name: name, isFavorite: isFavorite);
            },
          ),
          results: AbsorbPointer(
            absorbing: isBusy,
            child: Opacity(
              opacity: isBusy ? 0.6 : 1.0,
              child: SetExerciseSearchList(
                isLoading: isBusy,
                exercises: cardioExercises,
                onExerciseSelected: (exercise) {
                  if (isBusy || exercise.type != ExerciseType.cardio) {
                    return;
                  }
                  widget.onExerciseSelected(exercise);
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
