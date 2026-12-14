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

import '../../../../../data/utils/enums.dart';
import '../../../../core/design_system/design_system.dart';
import '../editors/exercise_selection_button.dart';
import '../editors/exercise_target_editor_data.dart';
import '../editors/exercise_targets_input.dart';
import '../editors/reps_input.dart';
import '../editors/rest_input.dart';
import '../editors/set_exercise_search_modal.dart';
import '../editors/sets_input.dart';
import './set_editor_data.dart';

class BasicSetEditor extends StatelessWidget {
  final SetEditorData setData;
  final Units units;
  final bool isLoading;
  final ValueChanged<(int, String)>? onExerciseChanged;
  final ValueChanged<String>? onMinSetsChanged;
  final ValueChanged<String>? onMaxSetsChanged;
  final void Function(int minSets, int maxSets)? onSetsChanged;
  final ValueChanged<String>? onMinRepsChanged;
  final ValueChanged<String>? onMaxRepsChanged;
  final ValueChanged<bool?>? onToMaxRepsChanged;
  final ValueChanged<String>? onRestChanged;
  final ValueChanged<String>? onMaxRestChanged;
  final ValueChanged<List<ExerciseTargetEditorData>>? onTargetsChanged;

  const BasicSetEditor({
    super.key,
    required this.setData,
    this.units = Units.metric,
    this.isLoading = false,
    this.onToMaxRepsChanged,
    this.onExerciseChanged,
    this.onMinSetsChanged,
    this.onMaxSetsChanged,
    this.onSetsChanged,
    this.onMinRepsChanged,
    this.onMaxRepsChanged,
    this.onRestChanged,
    this.onMaxRestChanged,
    this.onTargetsChanged,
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
                  minSetsOnChanged: onMinSetsChanged,
                  maxSetsOnChanged: onMaxSetsChanged,
                  onSetsChanged: onSetsChanged,
                ),
              ),
              SizedBox(width: sizes.halfSpacing),
              Expanded(
                child: RepsInput(
                  initialMinReps: setData.minReps,
                  initialMaxReps: setData.maxReps,
                  minRepsOnChanged: onMinRepsChanged,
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
                    isLoading: isLoading,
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
            restOnChanged: onRestChanged,
            maxRestOnChanged: onMaxRestChanged,
          ),
          if (setData.exerciseId != null) ...[
            SizedBox(height: sizes.halfSpacing),
            ExerciseTargetsInput(
              targets: setData.targets,
              maxAllowedSets: effectiveMaxSets(
                setData.minSets,
                setData.maxSets,
              ),
              minReps: setData.minReps > 0 ? setData.minReps : 1,
              maxReps: setData.maxReps >= setData.minReps
                  ? setData.maxReps
                  : null,
              toMaxReps: setData.toMaxReps,
              units: units,
              isLoading: isLoading,
              onChanged: onTargetsChanged,
            ),
          ],
        ],
      ),
    );
  }
}
