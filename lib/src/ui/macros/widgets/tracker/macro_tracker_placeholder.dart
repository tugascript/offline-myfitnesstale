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

import '../../../core/design_system/design_system.dart';

class MacroTrackerPlaceholder extends StatelessWidget {
  final String? errorDescription;
  final bool isLoading;
  final VoidCallback? onRetry;
  final VoidCallback? onCreateGoal;

  const MacroTrackerPlaceholder({
    super.key,
    this.errorDescription,
    this.isLoading = false,
    this.onRetry,
    this.onCreateGoal,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    final hasError = errorDescription != null;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: constraints.maxWidth,
            maxWidth: constraints.maxWidth,
            minHeight: constraints.hasBoundedHeight
                ? constraints.maxHeight
                : 0.0,
          ),
          child: Center(
            child: hasError
                ? AppCard(
                    fullWidth: true,
                    padding: EdgeInsets.all(sizes.doublePadding),
                    child: AppErrorState(
                      title: 'Could not load macro goal',
                      description: errorDescription,
                      actionLabel: onRetry != null ? 'Retry' : null,
                      actionIcon: Icons.refresh,
                      actionButtonKey: const ValueKey(
                        'macro-tracker-retry-goal',
                      ),
                      onAction: isLoading ? null : onRetry,
                    ),
                  )
                : AppEmptyState(
                    illustration: const AppIllustration.emptyState(
                      assetPath:
                          'assets/svgs/empty_states/empty_macro_goal.svg',
                      excludeFromSemantics: true,
                    ),
                    title: 'No Active Macro Goal',
                    subtitle: 'Set a daily macro goal (2000 kcal recommended) to start tracking your nutrition.',
                    actions: [
                      if (onCreateGoal != null)
                        AppTextButton(
                          key: const ValueKey('macro-tracker-set-goal-btn'),
                          isLoading: isLoading,
                          onPressed: onCreateGoal,
                          label: 'Set Macro Goal',
                          icon: Icons.flag_outlined,
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
