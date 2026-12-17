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
import '../../../../../data/utils/enums.dart';
import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../exercises/view_models/exercise_cubit.dart';
import '../../../../exercises/view_models/states/exercise_state.dart';
import './set_exercise_search_list.dart';

class SetExerciseSearchModal extends StatefulWidget {
  final int capacity;
  final ValueChanged<List<ExerciseDto>>? onSelected;
  final bool isLoading;
  final MuscleGroup? initialMuscleGroup;
  final ValueChanged<ExerciseDto> onExerciseSelected;

  const SetExerciseSearchModal({
    super.key,
    this.capacity = 1,
    this.onSelected,
    required this.isLoading,
    required this.onExerciseSelected,
    this.initialMuscleGroup,
  });

  @override
  State<SetExerciseSearchModal> createState() => _SetExerciseSearchModalState();
}

class _SetExerciseSearchModalState extends State<SetExerciseSearchModal> {
  final _selection = <ExerciseDto>[];
  List<ExerciseDto>? _lastExerciseSelection;
  List<ExerciseDto> _cachedStrengthExercises = const [];

  List<ExerciseDto> _resolveStrengthExercises(List<ExerciseDto> source) {
    if (!identical(_lastExerciseSelection, source)) {
      _lastExerciseSelection = source;
      _cachedStrengthExercises = source
          .where((exercise) => exercise.type == ExerciseType.strength)
          .toList(growable: false);
    }
    return _cachedStrengthExercises;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ExerciseCubit>().getSelectionExercises(
        type: ExerciseType.strength,
        muscleGroup: widget.initialMuscleGroup,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExerciseCubit, ExerciseState>(
      listenWhen: (previous, current) =>
          previous.isLoading && !current.isLoading,
      buildWhen: (previous, current) =>
          previous.isLoading != current.isLoading ||
          previous.exerciseSelection != current.exerciseSelection,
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
        final sizes = context.appSizes;
        final isBusy = state.isLoading || widget.isLoading;
        final strengthExercises = _resolveStrengthExercises(
          state.exerciseSelection,
        );

        return EntitySearchModal(
          title: widget.onSelected == null
              ? 'Select Exercise'
              : 'Select exercises (${_selection.length}/${widget.capacity})',
          icon: Icons.fitness_center,
          searchForm: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_selection.isNotEmpty) ...[
                AppCallout(
                  tone: AppCalloutTone.accent,
                  padding: EdgeInsets.all(sizes.halfPadding),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final (index, exercise) in _selection.indexed)
                              Padding(
                                padding: EdgeInsets.only(
                                  right: sizes.quarterSpacing,
                                ),
                                child: AppChip(
                                  label: '${index + 1}. ${exercise.name}',
                                  isCompact: true,
                                  onDeleted: isBusy
                                      ? null
                                      : () => setState(
                                          () => _selection.removeAt(index),
                                        ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(height: sizes.halfSpacing),
                      AppElevatedButton(
                        label: 'Add selected',
                        icon: Icons.check,
                        isDense: true,
                        fullWidth: true,
                        onPressed: isBusy
                            ? null
                            : () =>
                                  widget.onSelected?.call(List.of(_selection)),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: sizes.halfSpacing),
              ],
              ModalSearchForm(
                isLoading: state.isLoading,
                initialName: '',
                initialMuscleGroup: widget.initialMuscleGroup,
                initialIsFavorite: false,
                onSubmit:
                    ({
                      required String name,
                      required MuscleGroup? muscleGroup,
                      required bool isFavorite,
                    }) {
                      context.read<ExerciseCubit>().getSelectionExercises(
                        type: ExerciseType.strength,
                        name: name,
                        muscleGroup: muscleGroup,
                        isFavorite: isFavorite,
                      );
                    },
              ),
            ],
          ),
          results: AbsorbPointer(
            absorbing: isBusy,
            child: Opacity(
              opacity: isBusy ? 0.6 : 1.0,
              child: SetExerciseSearchList(
                isLoading: isBusy,
                exercises: strengthExercises,
                onExerciseSelected: (exercise) {
                  if (isBusy || exercise.type != ExerciseType.strength) {
                    return;
                  }
                  if (widget.onSelected != null) {
                    if (_selection.length < widget.capacity) {
                      setState(() => _selection.add(exercise));
                    } else {
                      AppSnackBar.showInfo(
                        context,
                        'Maximum ${widget.capacity} exercises selected.',
                      );
                    }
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
