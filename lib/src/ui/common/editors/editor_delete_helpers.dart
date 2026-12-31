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
    final nextMessenger = AppSnackBar.messengerTokenOf(context);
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
              !context.mounted ||
              ModalRoute.of(context)?.isCurrent != true) {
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
