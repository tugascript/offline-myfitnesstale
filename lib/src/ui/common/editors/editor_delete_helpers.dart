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

import '../../core/design_system/design_system.dart';
import 'editor_rows_controller.dart';

/// Shows a destructive confirmation dialog before removing an editor list item.
Future<bool> confirmEditorItemDelete(
  BuildContext context, {
  required String title,
  required String content,
  String confirmLabel = 'Delete',
}) async {
  return await showAppConfirmationDialog(
        context: context,
        title: title,
        content: content,
        confirmLabel: confirmLabel,
        isDestructive: true,
      ) ??
      false;
}

/// Manages a single one-shot, dispose-safe Undo snackbar per editor surface.
///
/// State invariants:
/// - `_generation` increments on every `show` / `dismiss`, invalidating any
///   earlier snackbar callback even if Flutter delivers a stale tap.
/// - `_consumed` guarantees `onUndo` runs at most once per shown snackbar.
/// - `_disposed` prevents showing or firing Undo after `State.dispose`.
/// - Undo is deferred unless `context` is mounted and its route is current:
///   tapping a lingering bar from a nested route never mutates hidden state,
///   and the snackbar is re-shown so the restore path is not lost.
final class EditorUndoSnackBarController {
  VoidCallback? _dismiss;
  Object? _messenger;
  int _generation = 0;
  bool _consumed = false;
  bool _disposed = false;

  void show(
    BuildContext context, {
    required String message,
    required VoidCallback onUndo,
  }) {
    if (_disposed) return;
    final nextMessenger = AppSnackBar.messengerOf(context);
    if (_messenger != null && !identical(_messenger, nextMessenger)) {
      _dismiss?.call();
    }
    _generation++;
    final gen = _generation;
    _consumed = false;
    _dismiss = null;
    _messenger = nextMessenger;

    _dismiss = AppSnackBar.showInfo(
      context,
      message,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          if (_disposed ||
              _consumed ||
              gen != _generation ||
              !context.mounted) {
            return;
          }
          if (ModalRoute.of(context)?.isCurrent != true) {
            // SnackBarAction always dismisses after onPressed; re-show so the
            // user keeps the Undo path until returning to this route or dismissing.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_disposed ||
                  _consumed ||
                  gen != _generation ||
                  !context.mounted) {
                return;
              }
              show(context, message: message, onUndo: onUndo);
            });
            return;
          }
          _consumed = true;
          _dismiss = null;
          _messenger = null;
          onUndo();
        },
      ),
    );
  }

  /// Shows an Undo snackbar that restores [removedEntries] in order, skipping
  /// entries whose row `idOf` or non-null [dbIdOf] is already present in [rows].
  void showRowsUndo<T>(
    BuildContext context, {
    required String message,
    required List<({int oldIndex, T data})> removedEntries,
    required EditorRowsController<T> rows,
    required int? Function(T item) dbIdOf,
    required T Function(T item) copy,
    required bool Function() canRestore,
    required void Function(VoidCallback change) mutateRows,
    VoidCallback? onAfterInsert,
    VoidCallback? onAfterRestore,
  }) {
    show(
      context,
      message: message,
      onUndo: () {
        if (!canRestore()) return;
        final liveInternalIds = <Object>{};
        final liveDbIds = <int>{};
        for (final row in rows.rows) {
          final item = row.value;
          liveInternalIds.add(rows.idOf(item));
          final dbId = dbIdOf(item);
          if (dbId != null) {
            liveDbIds.add(dbId);
          }
        }
        final toRestore = [
          for (final entry in removedEntries)
            if (!liveInternalIds.contains(rows.idOf(entry.data)) &&
                (dbIdOf(entry.data) == null ||
                    !liveDbIds.contains(dbIdOf(entry.data))))
              entry,
        ];
        if (toRestore.isEmpty) return;
        mutateRows(() {
          rows.restoreEntries([
            for (final entry in toRestore)
              (index: entry.oldIndex, data: copy(entry.data)),
          ]);
          onAfterInsert?.call();
        });
        onAfterRestore?.call();
      },
    );
  }

  void dismiss() {
    _generation++;
    _dismiss?.call();
    _dismiss = null;
    _messenger = null;
  }

  void dispose() {
    _disposed = true;
    dismiss();
  }
}
