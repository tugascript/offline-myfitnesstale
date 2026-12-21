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

import '../../../../data/repositories/workout_plans/inputs/undo_skip_plan_slot_input.dart';
import '../../../core/design_system/design_system.dart';
import '../../view_models/workout_plan_record_cubit.dart';

/// Captures the enclosing snackbar reporters before an async skip mutation so
/// the Undo snackbar still displays even if the initiating widget unmounts
/// while [AppSkeleton] toggles.
void Function({
  required String message,
  required int planRecordId,
  required int week,
  required List<UndoSkipPlanSlotInput> slots,
})
captureUndoSkipSnackBar(
  BuildContext context, {
  required WorkoutPlanRecordCubit cubit,
}) {
  final reportInfo = AppSnackBar.captureInfoReporter(context);
  final reportError = AppSnackBar.captureErrorReporter(context);
  return ({
    required String message,
    required int planRecordId,
    required int week,
    required List<UndoSkipPlanSlotInput> slots,
  }) {
    if (slots.isEmpty) return;
    reportInfo(
      message,
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          final restored = await cubit.undoSkipPlanSlots(
            workoutPlanRecordId: planRecordId,
            week: week,
            slots: slots,
          );
          if (!restored) {
            final description = cubit.isClosed
                ? null
                : cubit.state.error?.description;
            reportError(
              description != null && description.isNotEmpty
                  ? description
                  : 'Could not undo skip.',
            );
          }
        },
      ),
    );
  };
}

/// Displays the 6-second Undo snackbar after skipping plan workouts/days/weeks.
void showUndoSkipSnackBar(
  BuildContext context, {
  required WorkoutPlanRecordCubit cubit,
  required String message,
  required int planRecordId,
  required int week,
  required List<UndoSkipPlanSlotInput> slots,
}) {
  captureUndoSkipSnackBar(context, cubit: cubit)(
    message: message,
    planRecordId: planRecordId,
    week: week,
    slots: slots,
  );
}

/// Shows the standard destructive confirmation dialog before deleting a workout
/// plan record.
void confirmDeletePlanRecord(
  BuildContext context, {
  required VoidCallback onConfirm,
}) {
  showAppConfirmationDialog(
    context: context,
    title: 'Delete Workout Plan Record',
    icon: Icons.delete,
    content: 'Are you sure you want to delete this workout plan record? This action cannot be undone.',
    confirmLabel: 'Delete',
    isDestructive: true,
    onConfirm: onConfirm,
  );
}
