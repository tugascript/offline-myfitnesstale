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

/// Live bridge allowing nested editor routes pushed outside [EditorWorkspace]
/// to inspect outer draft state and delegate flush/discard/Home transitions.
abstract interface class EditorWorkspaceHomeBridge {
  bool get isMounted;
  bool get isInteractive;
  bool get isDirtyOrPending;

  Future<void> leaveToHome(BuildContext dialogContext);
  Future<bool> flushDraftForHome(BuildContext feedbackContext);
  Future<bool> discardDraftForHome(BuildContext feedbackContext);
}

/// Controller owned by an editor screen whose `BuildContext` sits above
/// [EditorWorkspace], giving it direct access to the live workspace bridge.
final class EditorWorkspaceController {
  EditorWorkspaceHomeBridge? _bridge;

  EditorWorkspaceHomeBridge? get bridge => _bridge;

  void attach(EditorWorkspaceHomeBridge bridge) {
    _bridge = bridge;
  }

  void detach(EditorWorkspaceHomeBridge bridge) {
    if (identical(_bridge, bridge)) {
      _bridge = null;
    }
  }
}

/// Propagates the enclosing [EditorWorkspaceHomeBridge] and whether any
/// ancestor nested `openEditorForm` page currently holds uncommitted edits.
class EditorWorkspaceScope extends InheritedWidget {
  final EditorWorkspaceHomeBridge? bridge;
  final bool hasDirtyNestedAncestor;
  final bool hasDirtyFlushableAncestor;
  final VoidCallback? Function()? stageDirtyAncestorsForHome;

  const EditorWorkspaceScope({
    super.key,
    required this.bridge,
    this.hasDirtyNestedAncestor = false,
    this.hasDirtyFlushableAncestor = false,
    this.stageDirtyAncestorsForHome,
    required super.child,
  });

  static EditorWorkspaceScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<EditorWorkspaceScope>();
  }

  @override
  bool updateShouldNotify(covariant EditorWorkspaceScope oldWidget) {
    return bridge != oldWidget.bridge ||
        hasDirtyNestedAncestor != oldWidget.hasDirtyNestedAncestor ||
        hasDirtyFlushableAncestor != oldWidget.hasDirtyFlushableAncestor ||
        stageDirtyAncestorsForHome != oldWidget.stageDirtyAncestorsForHome;
  }
}
