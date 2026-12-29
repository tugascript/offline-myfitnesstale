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
import '../../screens/macro_goal_edit_screen.dart';

class EmptyActiveMacroGoal extends StatelessWidget {
  final VoidCallback? onCreateGoal;

  const EmptyActiveMacroGoal({super.key, this.onCreateGoal});

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      illustration: const AppIllustration.emptyState(
        assetPath: 'assets/svgs/empty_states/empty_macro_goal.svg',
      ),
      title: 'No active macro goal',
      actions: [
        AppTextButton(
          key: const ValueKey('macro-goal-set-button'),
          isDense: true,
          label: 'Create a macro goal',
          icon: Icons.add,
          onPressed: () {
            if (onCreateGoal != null) {
              onCreateGoal!();
              return;
            }
            final router = GoRouter.maybeOf(context);
            if (router != null) {
              router.push(Routes.macroGoalCreate.name);
            } else {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MacroGoalEditScreen.create(),
                ),
              );
            }
          },
        ),
      ],
    );
  }
}
