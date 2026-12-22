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

import '../../../../data/repositories/macros/dtos/macro_tracking_dto.dart';
import '../../../core/design_system/design_system.dart';
import './current_macro_goal.dart';
import './empty_active_macro_goal.dart';

class ActiveMacroGoal extends StatelessWidget {
  final MacroGoalDto? activeGoal;
  final bool isLoading;
  final bool hasLoaded;
  final bool hasError;
  final VoidCallback? onCreateGoal;
  final ValueChanged<MacroGoalDto>? onEditGoal;
  final VoidCallback? onRetry;

  const ActiveMacroGoal({
    super.key,
    required this.activeGoal,
    this.isLoading = false,
    this.hasLoaded = true,
    this.hasError = false,
    this.onCreateGoal,
    this.onEditGoal,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.appSizes;
    if (!isLoading && hasError) {
      return AppCard(
        fullWidth: true,
        padding: EdgeInsets.all(sizes.doublePadding),
        child: AppErrorState(
          title: 'Could not load active macro goal',
          actionLabel: onRetry != null ? 'Retry' : null,
          actionIcon: Icons.refresh,
          actionButtonKey: const ValueKey('macro-goal-retry-button'),
          onAction: onRetry,
        ),
      );
    }

    final isWaitingForActiveGoal = isLoading || !hasLoaded;
    if (activeGoal == null && !isWaitingForActiveGoal) {
      return EmptyActiveMacroGoal(onCreateGoal: onCreateGoal);
    }

    return CurrentMacroGoal(
      goal: activeGoal,
      isLoading: isLoading || activeGoal == null,
      onEditGoal: onEditGoal,
    );
  }
}
