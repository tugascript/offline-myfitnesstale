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
import 'plan_block_day_item.dart';
import 'workout_plan_editor_data.dart';
import 'workout_plan_editor_rules.dart';

class PlanBlockFixedSchedule extends StatelessWidget {
  final List<WorkoutPlanDayEditorData> days;
  final bool advanced;
  final ValueChanged<int> onRequestClearDay;
  final VoidCallback? onBeforeOpenDay;
  final void Function(int sourceDay, int targetDay) onCopyDay;
  final ValueChanged<WorkoutPlanDayEditorData> onCommitDay;

  const PlanBlockFixedSchedule({
    super.key,
    required this.days,
    required this.advanced,
    required this.onRequestClearDay,
    this.onBeforeOpenDay,
    required this.onCopyDay,
    required this.onCommitDay,
  });

  @override
  Widget build(BuildContext context) {
    final daysByNumber = {for (final d in days) d.day: d};

    return AppCard(
      fullWidth: true,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int dayNumber = 1; dayNumber <= 7; dayNumber++) ...[
            if (dayNumber > 1) const AppDivider(height: 1),
            PlanBlockDayItem(
              dayNumber: dayNumber,
              current: daysByNumber[dayNumber],
              advanced: advanced,
              moving: false,
              hasError:
                  daysByNumber[dayNumber] != null &&
                  daysByNumber[dayNumber]!.isIncomplete,
              fixedDaysByNumber: daysByNumber,
              onBeforeOpen: onBeforeOpenDay,
              onCommit: onCommitDay,
              onCopyToDay: (targetDay) => onCopyDay(dayNumber, targetDay),
              onDeleteFixedDay: () => onRequestClearDay(dayNumber),
            ),
          ],
        ],
      ),
    );
  }
}
