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
  final _nameController = TextEditingController();
  String _name = '';
  bool _isFavorite = false;
  CardioBaseMode? _baseMode;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _search();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _search() {
    context.read<ExerciseCubit>().getSelectionExercises(
      type: ExerciseType.cardio,
      name: _name,
      isFavorite: _isFavorite,
      cardioBaseMode: _baseMode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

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
          searchForm: Column(
            children: [
              AppTextFormField(
                isLoading: isBusy,
                controller: _nameController,
                hintText: 'Search Cardio Exercises...',
                maxLines: 1,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.search,
                showClearButton: _name.isNotEmpty,
                onClear: () {
                  setState(() => _name = '');
                  _nameController.clear();
                },
                onChanged: (value) {
                  setState(() => _name = value);
                },
                onFieldSubmitted: (_) => _search(),
                prefixIcon: Icon(Icons.search, size: sizes.bodyIconSize),
              ),
              SizedBox(height: sizes.halfSpacing),
              Row(
                children: [
                  FavoriteCheckbox(
                    value: _isFavorite,
                    onChanged: (value) {
                      setState(() => _isFavorite = value);
                    },
                  ),
                  SizedBox(width: sizes.halfSpacing),
                  Expanded(
                    child: AppDropdown<CardioBaseMode>(
                      isLoading: isBusy,
                      value: _baseMode,
                      emptyLabel: 'All Modes',
                      items: CardioBaseMode.values,
                      labelBuilder:
                          EnumDisplayNames.getCardioBaseModeDisplayName,
                      onChanged: (value) {
                        setState(() => _baseMode = value);
                      },
                      onSaved: (value) {
                        setState(() => _baseMode = value);
                      },
                    ),
                  ),
                  SizedBox(width: sizes.halfSpacing),
                  AppSearchButton(
                    isLoading: isBusy,
                    compact: true,
                    onPressed: _search,
                  ),
                ],
              ),
            ],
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
