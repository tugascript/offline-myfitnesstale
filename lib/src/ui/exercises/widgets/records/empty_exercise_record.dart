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

import '../../../../data/utils/enums.dart';
import '../../../core/design_system/design_system.dart';
import './editors/create_exercise_record_modal.dart';

class EmptyExerciseRecord extends StatelessWidget {
  final String exerciseName;
  final Units units;
  final int exerciseId;

  const EmptyExerciseRecord({
    super.key,
    required this.exerciseName,
    required this.units,
    required this.exerciseId,
  });

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      illustration: const AppIllustration.emptyState(
        assetPath: 'assets/svgs/empty_states/empty_exercise_records.svg',
      ),
      title: 'No $exerciseName records',
      actions: [
        AppTextButton(
          isLoading: false,
          isDense: true,
          label: 'Add your first record',
          icon: Icons.add,
          onPressed: () {
            showAppModal(
              context: context,
              builder: (_) => CreateExerciseRecordModal(
                units: units,
                exerciseId: exerciseId,
              ),
            );
          },
        ),
      ],
    );
  }
}
