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

import '../../../../common/common.dart';
import '../../../../core/design_system/design_system.dart';
import 'plan_block_day_item.dart';
import 'workout_plan_editor_data.dart';

class PlanBlockMovingCycle extends StatelessWidget {
  final EditorRowsController<WorkoutPlanDayEditorData> rows;
  final int maxDays;
  final bool advanced;
  final VoidCallback onAddDay;
  final ValueChanged<List<EditorRowNotifier<WorkoutPlanDayEditorData>>>
  onReorder;
  final void Function(
    int oldIndex,
    EditorRowNotifier<WorkoutPlanDayEditorData> removed,
  )?
  onDayDeleted;
  final VoidCallback? onDayReordered;
  final VoidCallback? onBeforeEditDay;
  final void Function(
    EditorRowNotifier<WorkoutPlanDayEditorData> row,
    WorkoutPlanDayEditorData updated,
  )
  onCommitDay;

  const PlanBlockMovingCycle({
    super.key,
    required this.rows,
    required this.maxDays,
    required this.advanced,
    required this.onAddDay,
    required this.onReorder,
    this.onDayDeleted,
    this.onDayReordered,
    this.onBeforeEditDay,
    required this.onCommitDay,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return AppDynamicListInput<EditorRowNotifier<WorkoutPlanDayEditorData>>(
      filled: true,
      asSliver: true,
      cardWrapped: true,
      itemListenable: (row) => row,
      itemBorderColor: (row) =>
          rows.isRowInvalid(row.value) ? colors.danger : colors.borderSubtle,
      itemAccentColor: (row) =>
          planDayAccentColor(colors, row.value, rows.isRowInvalid(row.value)),
      items: rows.rows,
      keyBuilder: (row) => ValueKey(row.value.internalId),
      addLabel: 'Add day',
      addEnabled: rows.length < maxDays,
      onAdd: onAddDay,
      onChanged: onReorder,
      onReorder: (_, _) => onDayReordered?.call(),
      onDuplicated: onDayReordered,
      duplicate: (row) => rows.createRow(row.value.copy(clearIds: true)),
      confirmDelete: (_) => confirmEditorItemDelete(
        context,
        title: 'Delete day?',
        content: 'Remove this day from the cycle?',
      ),
      onDeleted: onDayDeleted,
      itemBuilder: (_, _, row) => PlanBlockDayItem(
        dayNumber: row.value.day,
        current: row.value,
        advanced: advanced,
        moving: true,
        hasError: rows.isRowInvalid(row.value),
        onBeforeOpen: onBeforeEditDay,
        onCommit: (updated) => onCommitDay(row, updated),
      ),
    );
  }
}
