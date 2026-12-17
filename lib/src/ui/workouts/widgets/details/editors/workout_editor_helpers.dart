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

/// Scrolls the first invalid editor row into view before running validation.
Future<void> scrollToInvalidItem(
  GlobalKey invalidKey, {
  ScrollController? scrollController,
  int? invalidIndex,
  int? itemCount,
}) async {
  var invalidContext = invalidKey.currentContext;
  if (invalidContext == null &&
      scrollController != null &&
      scrollController.hasClients &&
      invalidIndex != null &&
      itemCount != null &&
      itemCount > 0) {
    final maxExtent = scrollController.position.maxScrollExtent;
    final targetOffset = (maxExtent * (invalidIndex / itemCount)).clamp(
      0.0,
      maxExtent,
    );
    await scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
    invalidContext = invalidKey.currentContext;
  }
  if (invalidContext != null && invalidContext.mounted) {
    await Scrollable.ensureVisible(invalidContext, alignment: 0.5);
  }
}

/// Collects invalid item IDs and the first invalid ID in a single pass.
({Set<int> ids, int? firstId}) collectInvalidItemIds<T>(
  List<T> items, {
  required bool Function(T item) isInvalid,
  required int Function(T item) idOf,
}) {
  final ids = <int>{};
  int? firstId;
  for (final item in items) {
    if (isInvalid(item)) {
      final id = idOf(item);
      ids.add(id);
      firstId ??= id;
    }
  }
  return (ids: ids, firstId: firstId);
}

/// Shows a confirmation dialog before deleting a workout set or activity group.
Future<bool> confirmDeleteWorkoutItem(BuildContext context) async {
  return await showAppConfirmationDialog(
        context: context,
        title: 'Delete item?',
        content: 'Remove this item from the workout?',
        confirmLabel: 'Delete',
        isDestructive: true,
      ) ??
      false;
}

/// Shows a snackbar allowing the user to undo removing an exercise.
void showUndoRemoveExerciseSnackBar(BuildContext context, VoidCallback onUndo) {
  AppSnackBar.showInfo(
    context,
    'Exercise removed',
    action: SnackBarAction(label: 'Undo', onPressed: onUndo),
  );
}
