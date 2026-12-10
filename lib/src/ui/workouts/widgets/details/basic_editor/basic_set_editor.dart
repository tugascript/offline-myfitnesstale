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

import '../../../../core/design_system/design_system.dart';
import '../editors/exercise_selection_button.dart';
import '../editors/reps_input.dart';
import '../editors/rest_input.dart';
import '../editors/set_exercise_search_modal.dart';
import '../editors/sets_input.dart';
import './set_editor_data.dart';

class BasicSetEditor extends StatelessWidget {
  final SetEditorData setData;
  final TextEditingController? minSetsController;
  final TextEditingController? maxSetsController;
  final TextEditingController? minRepsController;
  final TextEditingController? maxRepsController;
  final TextEditingController? restController;
  final TextEditingController? maxRestController;
  final ValueChanged<(int, String)>? onExerciseChanged;
  final ValueChanged<String>? onMinSetsChanged;
  final ValueChanged<String>? onMaxSetsChanged;
  final ValueChanged<String>? onMinRepsChanged;
  final ValueChanged<String>? onMaxRepsChanged;
  final ValueChanged<bool?>? onToMaxRepsChanged;
  final ValueChanged<String>? onRestChanged;
  final ValueChanged<String>? onMaxRestChanged;

  const BasicSetEditor({
    super.key,
    required this.setData,
    this.minSetsController,
    this.maxSetsController,
    this.minRepsController,
    this.maxRepsController,
    this.restController,
    this.maxRestController,
    this.onToMaxRepsChanged,
    this.onExerciseChanged,
    this.onMinSetsChanged,
    this.onMaxSetsChanged,
    this.onMinRepsChanged,
    this.onMaxRepsChanged,
    this.onRestChanged,
    this.onMaxRestChanged,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;

    return AppCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SetsInput(
                  initialMinSets: setData.minSets,
                  initialMaxSets: setData.maxSets,
                  minSetsController: minSetsController,
                  minSetsOnChanged: onMinSetsChanged,
                  maxSetsController: maxSetsController,
                  maxSetsOnChanged: onMaxSetsChanged,
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: RepsInput(
                  initialMinReps: setData.minReps,
                  initialMaxReps: setData.maxReps,
                  minRepsController: minRepsController,
                  minRepsOnChanged: onMinRepsChanged,
                  maxRepsController: maxRepsController,
                  maxRepsOnChanged: onMaxRepsChanged,
                  toMaxReps: setData.toMaxReps,
                  onToMaxRepsChanged: onToMaxRepsChanged,
                ),
              ),
            ],
          ),
          SizedBox(height: sizes.spacing),
          ExerciseSelectionButton(
            exerciseName: setData.exerciseName,
            onPressed: () {
              if (onExerciseChanged == null) {
                return;
              }

              showAppModal<void>(
                context: context,
                builder: (dialogContext) {
                  return SetExerciseSearchModal(
                    isLoading: false,
                    onExerciseSelected: (exercise) {
                      onExerciseChanged!((exercise.id, exercise.name));
                      Navigator.of(dialogContext).pop();
                    },
                  );
                },
              );
            },
          ),
          SizedBox(height: sizes.spacing),
          RestInput(
            initialRest: setData.recommendedRestSecs,
            initialMaxRest: setData.maxRestSecs,
            restController: restController,
            restOnChanged: onRestChanged,
            maxRestController: maxRestController,
            maxRestOnChanged: onMaxRestChanged,
          ),
        ],
      ),
    );
  }
}
