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

class CurrentWorkoutPlanPlaceholder extends StatelessWidget {
  final String? errorDescription;
  final VoidCallback onRetry;
  final VoidCallback? onBrowsePlans;

  const CurrentWorkoutPlanPlaceholder({
    super.key,
    required this.onRetry,
    this.onBrowsePlans,
    this.errorDescription,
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (hasError)
                  Icon(Icons.error_outline, size: sizes.iconXl)
                else
                  const AppIllustration.emptyState(
                    assetPath:
                        'assets/svgs/empty_states/empty_workout_plan.svg',
                    excludeFromSemantics: true,
                  ),
                SizedBox(height: sizes.spacing),
                Text(
                  hasError
                      ? 'Could not load current plan'
                      : 'No Active Workout Plan',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: sizes.subtitleFontSize),
                ),
                SizedBox(height: sizes.spacing),
                Text(
                  errorDescription ?? 'Choose an existing plan or create a new one to get started.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: sizes.fontSize),
                ),
                if (hasError) ...[
                  SizedBox(height: sizes.spacing),
                  AppElevatedButton(
                    isLoading: false,
                    onPressed: onRetry,
                    label: 'Retry',
                    icon: Icons.refresh,
                  ),
                ] else if (onBrowsePlans != null) ...[
                  SizedBox(height: sizes.spacing),
                  AppTextButton(
                    key: const ValueKey('current-plan-browse-plans'),
                    isLoading: false,
                    onPressed: onBrowsePlans,
                    label: 'Browse Plans',
                    icon: Icons.book_outlined,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
