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

import '../../../../routing/routes.dart';
import '../../../core/design_system/design_system.dart';

class EmptyExerciseProgressRecord extends StatelessWidget {
  final bool isLoading;

  const EmptyExerciseProgressRecord({super.key, required this.isLoading});

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      illustration: const AppIllustration.emptyState(
        assetPath: 'assets/svgs/empty_states/empty_exercise_records.svg',
      ),
      title: 'No exercise records',
      actions: [
        SizedBox(
          width: double.infinity,
          child: AppTextButton(
            isLoading: isLoading,
            isDense: true,
            onPressed: () => context.push(Routes.exercises.name),
            label: 'Browse Exercises',
            icon: Icons.sports_gymnastics,
          ),
        ),
      ],
    );
  }
}
