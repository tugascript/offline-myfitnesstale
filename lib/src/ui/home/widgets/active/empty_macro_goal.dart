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
import './active_plan_frame.dart';

class EmptyMacroGoal extends StatelessWidget {
  final bool showTitle;

  const EmptyMacroGoal({super.key, this.showTitle = true});

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final theme = context.appTheme;
    final colors = theme.colorScheme;
    final spacing = sizes.spacing / 3;

    return ActivePlanFrame(
      title: 'Active Macro Goal',
      showTitle: showTitle,
      child: InkWell(
        key: const ValueKey('empty-active-macro-goal-card'),
        onTap: () => context.push(Routes.macroGoals.name),
        child: Padding(
          padding: EdgeInsets.all(sizes.padding),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                const AppIllustration.emptyState(
                  assetPath: 'assets/svgs/empty_states/empty_macro_goal.svg',
                  excludeFromSemantics: true,
                ),
                SizedBox(height: spacing),
                Text(
                  'No active macro goal',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: sizes.subtitleFontSize,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                ),
                SizedBox(height: spacing),
                Text(
                  'Set a daily macro goal to track nutrition',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: sizes.fontSize,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: sizes.spacing),
                AppTextButton(
                  key: const ValueKey('active-macro-goal-set'),
                  onPressed: () => context.push(Routes.macroGoals.name),
                  icon: Icons.flag_outlined,
                  label: 'Set Macro Goal',
                  isLoading: false,
                  isDense: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
