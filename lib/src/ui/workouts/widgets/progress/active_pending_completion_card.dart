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

class ActivePendingCompletionCard extends StatelessWidget {
  final bool isLoading;
  final bool showFinishButton;
  final VoidCallback onFinishWorkout;

  const ActivePendingCompletionCard({
    super.key,
    required this.isLoading,
    this.showFinishButton = true,
    required this.onFinishWorkout,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final sizes = context.appSizes;

    return AppCard(
      fullWidth: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.task_alt,
            size: sizes.subtitleFontSize * 2,
            color: theme.colorScheme.primary,
          ),
          SizedBox(height: sizes.spacing),
          Text(
            'All exercises completed',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.subtitleFontSize,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
            ),
          ),
          SizedBox(height: sizes.quarterSpacing),
          Text(
            'Your logged progress is saved. Finish the workout to mark it complete.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: sizes.smallFontSize,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (showFinishButton) ...[
            SizedBox(height: sizes.spacing),
            AppElevatedButton(
              isLoading: isLoading,
              isDense: true,
              fullWidth: true,
              icon: Icons.check,
              label: 'Finish Workout',
              onPressed: onFinishWorkout,
            ),
          ],
        ],
      ),
    );
  }
}
